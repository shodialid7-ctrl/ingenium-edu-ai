import os
import json
import urllib.request
from typing import Literal
from fastapi import FastAPI, HTTPException, Header
from pydantic import BaseModel, Field
from secrets import compare_digest

app = FastAPI(title="INGENIUM EDU AI", version="0.6.0")
PROVIDERS = {
    "openai": ("https://api.openai.com/v1/chat/completions", "OPENAI_API_KEY", "gpt-4o-mini"),
    "deepseek": ("https://api.deepseek.com/chat/completions", "DEEPSEEK_API_KEY", "deepseek-chat"),
    "gemini": ("https://generativelanguage.googleapis.com/v1beta/openai/chat/completions", "GEMINI_API_KEY", "gemini-2.5-flash"),
}
class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=4000)
    provider: Literal["openai", "deepseek", "gemini"] = "gemini"
    language: Literal["ru", "uz", "en"] = "ru"
    consent: bool = False

@app.get("/health")
def health():
    return {"status":"ok","providers":[p for p, (_, k, _) in PROVIDERS.items() if os.getenv(k)]}

@app.post("/chat")
def chat(request: ChatRequest, authorization: str = Header(default="")):
    token = os.getenv("INGENIUM_ACCESS_TOKEN")
    if not token or not compare_digest(authorization.encode(), ("Bearer "+token).encode()):
        raise HTTPException(401, "Unauthorized")
    if not request.consent:
        raise HTTPException(400, "Provider data transfer consent required")
    url, key_name, default_model = PROVIDERS[request.provider]
    key = os.getenv(key_name)
    if not key:
        raise HTTPException(503, "Provider not configured")
    language = {"ru":"Russian","uz":"Uzbek","en":"English"}[request.language]
    payload = {"model":os.getenv(request.provider.upper()+"_MODEL", default_model),
               "messages":[{"role":"system","content":"You are an educational tutor. Explain clearly, acknowledge uncertainty, and answer in "+language},
                           {"role":"user","content":request.message}], "max_tokens":1500}
    req = urllib.request.Request(url, data=json.dumps(payload).encode(), headers={"Authorization":"Bearer "+key,"Content-Type":"application/json"}, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=35) as response:
            raw=response.read(262145)
        if len(raw)>262144:
            raise ValueError("Response too large")
        reply=json.loads(raw)["choices"][0]["message"]["content"]
        if not isinstance(reply,str):
            raise ValueError("Invalid reply")
        return {"reply":reply,"provider":request.provider}
    except Exception:
        raise HTTPException(502,"AI provider request failed") from None

from fastapi import UploadFile, File
from documents import extract_text, MAX_BYTES

@app.post("/documents/extract")
def extract_document(file: UploadFile = File(...), authorization: str = Header(default="")):
    token = os.getenv("INGENIUM_ACCESS_TOKEN")
    if not token or not compare_digest(authorization.encode(), ("Bearer "+token).encode()):
        raise HTTPException(401, "Unauthorized")
    try:
        return {"text": extract_text(file.filename or "", file.file.read(MAX_BYTES+1))}
    except Exception:
        raise HTTPException(422, "Unable to extract document") from None
    finally:
        file.file.close()

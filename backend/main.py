from fastapi import FastAPI
from pydantic import BaseModel, Field
app = FastAPI(title='INGENIUM EDU AI', version='0.1.0')
class ChatRequest(BaseModel):
    message: str = Field(min_length=1,max_length=4000)
@app.get('/health')
def health():
    return {'status':'ok','mode':'demo'}
@app.post('/chat')
def chat(request: ChatRequest):
    return {'reply':'Demo mode: AI provider is not connected.','mode':'demo'}

from io import BytesIO
from zipfile import ZipFile
from pathlib import Path
from pypdf import PdfReader
from docx import Document

MAX_BYTES = 5_000_000
MAX_TEXT = 100_000

def extract_text(name: str, data: bytes) -> str:
    if not data or len(data) > MAX_BYTES:
        raise ValueError("File size limit")
    ext = Path(name).suffix.lower()
    if ext == ".txt":
        result = data.decode("utf-8-sig")
    elif ext == ".pdf":
        reader = PdfReader(BytesIO(data))
        if reader.is_encrypted or len(reader.pages) > 100:
            raise ValueError("Encrypted or oversized PDF")
        parts = []
        for page in reader.pages:
            parts.append(page.extract_text() or "")
            if sum(map(len, parts)) > MAX_TEXT:
                raise ValueError("Text limit")
        result = "\n".join(parts)
    elif ext == ".docx":
        with ZipFile(BytesIO(data)) as archive:
            if len(archive.infolist()) > 1000 or sum(x.file_size for x in archive.infolist()) > 20_000_000:
                raise ValueError("Archive limit")
        doc = Document(BytesIO(data))
        result = "\n".join(p.text for p in doc.paragraphs)
    else:
        raise ValueError("Unsupported file type")
    if not result.strip() or len(result) > MAX_TEXT:
        raise ValueError("Empty or oversized text")
    return result

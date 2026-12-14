
import os
import uuid
from pathlib import Path

from cough_inference import COUGH_MODEL, MODEL_ERROR, predict_cough
from dotenv import load_dotenv
from fastapi import FastAPI, UploadFile, File, HTTPException, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from sqlalchemy.orm import Session
from google import genai
from google.genai import types

from database.auth_routes import router as auth_router, get_current_user
from database.db import get_db
from database.models import User, AudioRecord, Analysis


# --------------------------------------------------
# ENVIRONMENT AND GEMINI CONFIGURATION
# --------------------------------------------------

BASE_DIR = Path(__file__).resolve().parent
load_dotenv(BASE_DIR / ".env")

API_KEY = os.getenv("GEMINI_API_KEY")

if not API_KEY:
    raise RuntimeError("Gemini API key missing in backend/.env")

client = genai.Client(api_key=API_KEY)
MODEL_NAME = "gemini-3.5-flash-lite"


# --------------------------------------------------
# FASTAPI APPLICATION
# --------------------------------------------------

app = FastAPI(
    title="TB Cough Detection API",
    description="Cough screening, patient records and multilingual AI health assistant",
    version="1.2.0"
)

app.include_router(auth_router)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


# --------------------------------------------------
# AUDIO CONFIGURATION
# --------------------------------------------------

UPLOAD_DIR = BASE_DIR / "uploads"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

MAX_FILE_SIZE = 25 * 1024 * 1024


# --------------------------------------------------
# HOME AND HEALTH
# --------------------------------------------------

@app.get("/")
def home():
    return {
        "message": "TB Cough Detection API is running",
        "status": "success",
        "version": "1.1.0"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy",
        "version": "1.2.0",
        "cough_model_loaded": COUGH_MODEL is not None,
        "chatbot_available": client is not None
    }


# --------------------------------------------------
# AUTHENTICATED COUGH ANALYSIS
# --------------------------------------------------

@app.post("/api/cough/analyze_wav")
async def analyze_cough_wav(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):

    if COUGH_MODEL is None:
        raise HTTPException(
            status_code=503,
            detail=f"Cough model unavailable: {MODEL_ERROR}"
        )

    if Path(file.filename or "").suffix.lower() != ".wav":
        raise HTTPException(
            status_code=400,
            detail="Please upload a WAV audio file."
        )

    audio_bytes = await file.read()
    await file.close()

    if not audio_bytes:
        raise HTTPException(
            status_code=400,
            detail="Uploaded audio file is empty."
        )

    if len(audio_bytes) > MAX_FILE_SIZE:
        raise HTTPException(
            status_code=413,
            detail="Audio file exceeds the 25 MB limit."
        )

    file_path = None

    try:
        result = predict_cough(audio_bytes)

        user_upload_dir = UPLOAD_DIR / f"user_{current_user.id}"
        user_upload_dir.mkdir(parents=True, exist_ok=True)

        saved_filename = f"{uuid.uuid4()}.wav"
        file_path = user_upload_dir / saved_filename

        file_path.write_bytes(audio_bytes)

        audio_record = AudioRecord(
            user_id=current_user.id,
            file_name=file.filename or saved_filename,
            file_path=str(file_path),
            file_size=len(audio_bytes)
        )

        db.add(audio_record)
        db.flush()

        analysis = Analysis(
            user_id=current_user.id,
            audio_id=audio_record.id,
            cough_detected=bool(result.get("cough_detected", False)),
            cough_count=int(result.get("coughs", 0)),
            result_message=result.get("message", "")
        )

        db.add(analysis)
        db.commit()
        db.refresh(analysis)

        return {
            "status": "success",
            **result,
            "audio_record_id": audio_record.id,
            "analysis_id": analysis.id
        }

    except Exception as error:
        db.rollback()

        if file_path and file_path.exists():
            file_path.unlink()

        print("Cough analysis/database error:", str(error))

        raise HTTPException(
            status_code=500,
            detail="Audio analysis or database saving failed."
        )


# --------------------------------------------------
# MULTILINGUAL AI CHATBOT
# --------------------------------------------------

class ChatMessage(BaseModel):
    role: str
    text: str


class ChatRequest(BaseModel):
    messages: list[ChatMessage]
    language: str = "English"


@app.post("/api/chat")
def chat_with_ai(request: ChatRequest):

    if not request.messages:
        raise HTTPException(
            status_code=400,
            detail="No messages received."
        )

    supported_languages = ["English", "Hindi", "Marathi"]

    language = request.language.strip().capitalize()

    if language not in supported_languages:
        language = "English"

    conversation = []

    for message in request.messages[-12:]:

        if message.role not in ["user", "model"]:
            continue

        if not message.text.strip():
            continue

        conversation.append({
            "role": message.role,
            "parts": [{"text": message.text}]
        })

    if not conversation or conversation[-1]["role"] != "user":
        raise HTTPException(
            status_code=400,
            detail="The latest message must be from the user."
        )

    system_instruction = f"""
You are TB Health Assistant, a friendly educational health assistant.

LANGUAGE:
Always answer in {language}.

If English is selected, use simple English.
If Hindi is selected, respond in natural Hindi using Devanagari script.
If Marathi is selected, respond in natural Marathi using Devanagari script.

Your purpose is to provide educational information about:
- Tuberculosis symptoms
- How TB spreads
- TB prevention
- TB testing
- TB treatment
- Drug-resistant TB
- General respiratory health

MEDICAL SAFETY:
- Never diagnose a person with TB.
- Never claim that cough audio analysis confirms TB.
- Never prescribe medicines or dosages.
- Explain that medical tests are required to diagnose TB.
- Encourage users with concerning symptoms to consult a qualified healthcare professional.
- For severe breathing difficulty or significant coughing of blood,
  advise urgent medical attention.

Use simple, friendly and understandable language.
Do not create unnecessary fear.
"""

    try:
        response = client.models.generate_content(
            model=MODEL_NAME,
            contents=conversation,
            config=types.GenerateContentConfig(
                system_instruction=system_instruction,
                temperature=0.4,
                max_output_tokens=700
            )
        )

        answer = response.text

        if not answer:
            raise HTTPException(
                status_code=502,
                detail="AI returned an empty response."
            )

        return {
            "reply": answer,
            "language": language,
            "status": "success"
        }

    except HTTPException:
        raise

    except Exception as error:
        print("Gemini error:", str(error))

        raise HTTPException(
            status_code=502,
            detail="AI service failed. Please try again."
        )

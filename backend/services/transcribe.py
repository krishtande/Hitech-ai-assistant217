import io
import logging
import os
import tempfile
from typing import Optional
from backend.config import get_settings

logger = logging.getLogger("hitech.transcribe")

_whisper_model = None


def get_whisper_model():
    """
    Lazy loader for faster-whisper model.
    Prevents large initial memory allocations and slow server startup times until
    a transcription is explicitly requested.
    """
    global _whisper_model
    if _whisper_model is None:
        settings = get_settings()
        model_size = settings.WHISPER_MODEL or "small"
        logger.info(f"[Whisper] Initializing faster-whisper model '{model_size}' on CPU...")
        try:
            from faster_whisper import WhisperModel
            # Run on CPU with int8 quantization for low RAM usage (~2GB RAM max)
            _whisper_model = WhisperModel(model_size, device="cpu", compute_type="int8")
            logger.info("[Whisper] Model loaded successfully.")
        except ImportError:
            logger.error("[Whisper] 'faster-whisper' package is not installed.")
            raise RuntimeError(
                "faster-whisper is not installed. Install it with: pip install faster-whisper"
            )
        except Exception as e:
            logger.error(f"[Whisper] Failed to load model: {e}")
            raise RuntimeError(f"Whisper initialization failure: {e}")
    return _whisper_model


async def transcribe_audio_bytes(audio_bytes: bytes, filename: str = "audio.wav") -> str:
    """
    Transcribes raw audio bytes into text using self-hosted faster-whisper.
    """
    model = get_whisper_model()

    # Determine file suffix
    suffix = os.path.splitext(filename)[1] or ".wav"
    if not suffix.startswith("."):
        suffix = f".{suffix}"

    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        tmp.write(audio_bytes)
        tmp_path = tmp.name

    try:
        segments, info = model.transcribe(tmp_path, beam_size=5, vad_filter=True)
        text_parts = [segment.text.strip() for segment in segments]
        transcription = " ".join(text_parts).strip()
        logger.info(f"[Whisper] Audio transcribed (detected lang: {info.language}, prob: {info.language_probability:.2f})")
        return transcription
    finally:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass

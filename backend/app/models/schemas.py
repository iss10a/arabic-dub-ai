from datetime import datetime
from enum import StrEnum
from pydantic import BaseModel, Field, HttpUrl


class JobStatus(StrEnum):
    queued = "queued"
    downloading = "downloading"
    transcribing = "transcribing"
    translating = "translating"
    synthesizing = "synthesizing"
    rendering = "rendering"
    completed = "completed"
    failed = "failed"
    cancelled = "cancelled"


class JobCreate(BaseModel):
    video_url: HttpUrl | None = None
    voice: str = "ar-SA-HamedNeural"
    audio_mode: str = Field(default="reduced_original", pattern="^(voice_only|music|reduced_original)$")
    subtitles: bool = True
    quality: str = Field(default="1080p", pattern="^(720p|1080p|original)$")


class JobView(BaseModel):
    id: str
    status: JobStatus
    progress: int = 0
    stage: str = "queued"
    message: str = ""
    created_at: datetime
    detected_language: str | None = None
    speaker_count: int = 0
    result_url: str | None = None
    error: str | None = None

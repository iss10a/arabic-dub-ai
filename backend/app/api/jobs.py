import json
import shutil
import uuid
from datetime import datetime, timezone
from pathlib import Path
from fastapi import APIRouter, BackgroundTasks, File, HTTPException, UploadFile, Request
from fastapi.responses import FileResponse
from app.core.config import settings
from app.models.schemas import JobCreate, JobView, JobStatus
from app.services.pipeline import record_path
from app.services.video_source import validate_direct_mp4_url
from app.workers.tasks import process_job

router = APIRouter(prefix="/jobs", tags=["jobs"])

def read(job_id):
    p = record_path(job_id)
    if not p.exists(): raise HTTPException(404, "Job not found")
    return json.loads(p.read_text(encoding="utf-8"))

def update(job_id, status, progress, message, error=None):
    p = record_path(job_id); obj = json.loads(p.read_text(encoding="utf-8"))
    obj.update(status=status, progress=progress, stage=status, message=message, error=error)
    p.write_text(json.dumps(obj, ensure_ascii=False), encoding="utf-8")

def new_job(input_path, body):
    job_id = uuid.uuid4().hex
    folder = Path(settings.storage_dir) / "jobs" / job_id; folder.mkdir(parents=True, exist_ok=True)
    target = folder / Path(input_path).name
    if Path(input_path) != target: shutil.move(input_path, target)
    obj = {"id": job_id, "status": "queued", "progress": 0, "stage": "queued", "message": "Waiting to process", "created_at": datetime.now(timezone.utc).isoformat(), "input_path": str(target), "voice": body.voice, "audio_mode": body.audio_mode, "subtitles": body.subtitles, "quality": body.quality, "speaker_count": 0}
    record_path(job_id).write_text(json.dumps(obj, ensure_ascii=False), encoding="utf-8")
    return obj

@router.post("", response_model=JobView, status_code=202)
async def create_job(body: JobCreate, background_tasks: BackgroundTasks):
    if not body.video_url: raise HTTPException(422, "Provide a video_url or upload a video file.")
    url = str(body.video_url)
    try: validate_direct_mp4_url(url)
    except ValueError as exc: raise HTTPException(422, str(exc))
    import httpx
    job_id = uuid.uuid4().hex; folder = Path(settings.storage_dir) / "jobs" / job_id; folder.mkdir(parents=True, exist_ok=True)
    try:
        async with httpx.AsyncClient(follow_redirects=False, timeout=120) as client:
            async with client.stream("GET", url) as response:
                response.raise_for_status()
                if int(response.headers.get("content-length", 0)) > settings.max_upload_mb * 1024 * 1024: raise HTTPException(413, "Video exceeds the configured size limit.")
                fp = folder / "original.mp4"
                size = 0
                with fp.open("wb") as f:
                    async for chunk in response.aiter_bytes():
                        size += len(chunk)
                        if size > settings.max_upload_mb * 1024 * 1024: raise HTTPException(413, "Video exceeds the configured size limit.")
                        f.write(chunk)
    except HTTPException: raise
    except Exception as exc: raise HTTPException(400, f"Could not fetch this direct video URL: {exc}")
    obj = new_job(str(fp), body); background_tasks.add_task(process_job.delay, obj["id"])
    return obj

@router.post("/upload", response_model=JobView, status_code=202)
async def upload_job(file: UploadFile = File(...), voice: str = "ar-SA-HamedNeural", audio_mode: str = "reduced_original", subtitles: bool = True, quality: str = "1080p"):
    if not file.filename or Path(file.filename).suffix.lower() not in {".mp4", ".mov", ".m4v"}: raise HTTPException(415, "Upload an MP4 or MOV video.")
    body = JobCreate(voice=voice, audio_mode=audio_mode, subtitles=subtitles, quality=quality)
    folder = Path(settings.storage_dir) / "uploads"; folder.mkdir(parents=True, exist_ok=True)
    temp = folder / f"{uuid.uuid4().hex}{Path(file.filename).suffix.lower()}"; size = 0
    with temp.open("wb") as out:
        while chunk := await file.read(1024 * 1024):
            size += len(chunk)
            if size > settings.max_upload_mb * 1024 * 1024: temp.unlink(missing_ok=True); raise HTTPException(413, "Video exceeds the configured size limit.")
            out.write(chunk)
    obj = new_job(str(temp), body); process_job.delay(obj["id"]); return obj

@router.get("/{job_id}", response_model=JobView)
def get_job(job_id: str): return read(job_id)

@router.get("/{job_id}/progress", response_model=JobView)
def progress(job_id: str): return read(job_id)

@router.get("/{job_id}/result")
def result(job_id: str):
    obj = read(job_id)
    if obj["status"] != "completed": raise HTTPException(409, "The video is not ready yet.")
    return FileResponse(Path(obj["input_path"]).parent / "dubbed.mp4", media_type="video/mp4", filename="arabic-dub.mp4")

@router.post("/{job_id}/cancel")
def cancel(job_id: str):
    update(job_id, "cancelled", 0, "Job cancelled by user"); return read(job_id)

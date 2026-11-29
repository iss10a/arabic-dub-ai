"""Job pipeline. SQLite-free development metadata is stored as JSON under STORAGE_DIR."""
import json
from pathlib import Path
from app.core.config import settings
from app.services.providers import TranscriptionProvider, TranslationProvider, SpeechProvider
from app.services.video import extract_audio, render

def record_path(job_id):
    return Path(settings.storage_dir) / "jobs" / job_id / "job.json"

async def process(job_id: str):
    from app.api.jobs import update
    path = record_path(job_id)
    job = json.loads(path.read_text(encoding="utf-8"))
    folder = path.parent
    try:
        update(job_id, "transcribing", 20, "Extracting audio and transcribing with speaker diarization")
        wav = str(folder / "source.wav")
        await extract_audio(job["input_path"], wav)
        transcript = await TranscriptionProvider().transcribe(wav)
        update(job_id, "translating", 40, "Translating dialogue into Arabic")
        segments = await TranslationProvider().translate(transcript["segments"])
        job["detected_language"] = transcript["language"]
        job["speaker_count"] = len({s["speaker"] for s in segments})
        job["transcript"] = segments
        voices = job.get("speaker_voices", {})
        update(job_id, "synthesizing", 60, "Generating timestamped Arabic speech")
        for seg in segments:
            seg["audio_path"] = str(folder / f"segment-{segments.index(seg)}.mp3")
            await SpeechProvider().synthesize(seg["translation"], voices.get(seg["speaker"], job["voice"]), seg["audio_path"])
        update(job_id, "rendering", 85, "Synchronizing segments and rendering MP4")
        out = str(folder / "dubbed.mp4")
        await render(job["input_path"], segments, out, job["audio_mode"])
        job["result_url"] = f"/v1/jobs/{job_id}/result"
        job["status"] = "completed"
        path.write_text(json.dumps(job, ensure_ascii=False), encoding="utf-8")
        update(job_id, "completed", 100, "Dubbing complete")
    except Exception as exc:
        update(job_id, "failed", 0, "Processing failed", str(exc))
        raise

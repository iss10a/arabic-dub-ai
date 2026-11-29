import asyncio
import os
import subprocess
from pathlib import Path


async def run_ffmpeg(args: list[str]) -> None:
    proc = await asyncio.create_subprocess_exec("ffmpeg", "-y", *args, stdout=asyncio.subprocess.DEVNULL, stderr=asyncio.subprocess.PIPE)
    _, stderr = await proc.communicate()
    if proc.returncode:
        raise RuntimeError("FFmpeg processing failed: " + stderr.decode(errors="replace")[-1200:])


async def extract_audio(video: str, wav: str):
    await run_ffmpeg(["-i", video, "-vn", "-ac", "1", "-ar", "16000", "-c:a", "pcm_s16le", wav])


async def render(video: str, segments: list[dict], output: str, audio_mode: str):
    # Each synthesized segment is placed at its original start time. Silence fills gaps.
    inputs = ["-i", video]
    filters = []
    labels = []
    for i, seg in enumerate(segments):
        if not seg.get("audio_path"):
            continue
        inputs += ["-i", seg["audio_path"]]
        idx = len(labels) + 1
        filters.append(f"[{idx}:a]adelay={int(seg['start'] * 1000)}|{int(seg['start'] * 1000)},aresample=48000[a{idx}]")
        labels.append(f"[a{idx}]")
    if not labels:
        raise RuntimeError("No synthesized speech segments are available.")
    filters.append("".join(labels) + f"amix=inputs={len(labels)}:normalize=0:dropout_transition=0[dub]")
    original_volume = "0" if audio_mode == "voice_only" else "0.18" if audio_mode == "reduced_original" else "0.35"
    filters.append(f"[0:a]volume={original_volume}[orig]")
    filters.append("[orig][dub]amix=inputs=2:duration=first:normalize=0[aout]")
    await run_ffmpeg(inputs + ["-filter_complex", ";".join(filters), "-map", "0:v:0", "-map", "[aout]", "-c:v", "libx264", "-preset", "veryfast", "-crf", "21", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", output])

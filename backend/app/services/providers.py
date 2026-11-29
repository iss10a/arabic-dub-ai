"""Provider adapters. Each adapter is replaceable and secrets stay server-side."""
import base64
import json
import httpx
from app.core.config import settings


class ProviderError(RuntimeError):
    pass


class TranscriptionProvider:
    async def transcribe(self, audio_path: str) -> dict:
        if settings.mock_ai:
            return {"language": "en", "segments": [{"start": 0.0, "end": 2.5, "text": "Set DEEPGRAM_API_KEY and MOCK_AI=false to transcribe real audio.", "speaker": "speaker_0"}]}
        if not settings.deepgram_api_key:
            raise ProviderError("Deepgram is not configured. Add DEEPGRAM_API_KEY or enable MOCK_AI for development.")
        data = open(audio_path, "rb").read()
        async with httpx.AsyncClient(timeout=600) as client:
            response = await client.post("https://api.deepgram.com/v1/listen?model=nova-3&diarize=true&smart_format=true&detect_language=true", headers={"Authorization": f"Token {settings.deepgram_api_key}", "Content-Type": "audio/wav"}, content=data)
        if response.is_error:
            raise ProviderError(f"Transcription provider failed ({response.status_code}).")
        payload = response.json()["results"]
        channel = payload["channels"][0]["alternatives"][0]
        words = channel.get("words", [])
        # Group words into speaker/time segments, preserving timestamps and diarization IDs.
        segments = []
        for word in words:
            speaker = f"speaker_{word.get('speaker', 0)}"
            start, end = float(word["start"]), float(word["end"])
            if segments and segments[-1]["speaker"] == speaker and start - segments[-1]["end"] < 0.8:
                segments[-1]["text"] += " " + word["punctuated_word"]
                segments[-1]["end"] = end
            else:
                segments.append({"start": start, "end": end, "text": word["punctuated_word"], "speaker": speaker})
        return {"language": payload.get("detected_language", "und"), "segments": segments}


class TranslationProvider:
    async def translate(self, segments: list[dict]) -> list[dict]:
        if settings.mock_ai:
            return [{**s, "translation": "[ترجمة تجريبية] " + s["text"]} for s in segments]
        if not settings.openai_api_key:
            raise ProviderError("Translation is not configured. Add OPENAI_API_KEY or enable MOCK_AI.")
        prompt = "Translate each dialogue segment into natural Modern Standard Arabic. Keep IDs and timestamps exactly. Return JSON array with id and translation only. Input: " + json.dumps([{"id": i, "text": x["text"]} for i, x in enumerate(segments)], ensure_ascii=False)
        async with httpx.AsyncClient(timeout=120) as client:
            r = await client.post("https://api.openai.com/v1/chat/completions", headers={"Authorization": f"Bearer {settings.openai_api_key}"}, json={"model": "gpt-4o-mini", "response_format": {"type": "json_object"}, "messages": [{"role": "user", "content": prompt + " Return {\"items\":[...]}."}]})
        if r.is_error:
            raise ProviderError("Translation provider request failed.")
        translated = json.loads(r.json()["choices"][0]["message"]["content"])["items"]
        return [{**s, "translation": translated[i]["translation"]} for i, s in enumerate(segments)]


class SpeechProvider:
    async def synthesize(self, text: str, voice: str, output_path: str) -> None:
        if settings.mock_ai:
            raise ProviderError("Mock mode does not generate audio. Configure Azure Speech and set MOCK_AI=false for real dubbing.")
        if not settings.azure_speech_key or not settings.azure_speech_region:
            raise ProviderError("Arabic voice generation is not configured. Add Azure Speech credentials.")
        # Azure REST SSML endpoint (MP3 output), voice names are selected per speaker.
        import html
        ssml = f'<speak version="1.0" xml:lang="ar-SA"><voice name="{voice}">{html.escape(text)}</voice></speak>'
        async with httpx.AsyncClient(timeout=120) as client:
            r = await client.post(f"https://{settings.azure_speech_region}.tts.speech.microsoft.com/cognitiveservices/v1", headers={"Ocp-Apim-Subscription-Key": settings.azure_speech_key, "Content-Type": "application/ssml+xml", "X-Microsoft-OutputFormat": "audio-24khz-48kbitrate-mono-mp3"}, content=ssml)
        if r.is_error:
            raise ProviderError("Azure Speech request failed.")
        open(output_path, "wb").write(r.content)

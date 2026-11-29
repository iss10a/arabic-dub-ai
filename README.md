# Arabic Dub AI

Flutter iPhone client and Python/FastAPI service for Arabic video dubbing. The initial implementation has an actual upload/API/queue pipeline and provider adapters, but this repository is **not yet a production-complete dubbing service**: real end-to-end processing requires provider keys, FFmpeg, and a deployment with shared persistent storage. Mock mode is clearly labeled by the backend health endpoint and deliberately does not pretend to generate an MP4.

## Current implementation

- Flutter RTL dark home screen, direct HTTPS video URL entry, Photos gallery selection for upload, job polling, progress, and result preview.
- Direct HTTPS video-file download (format detected from response headers) to iPhone Photos where iOS supports it, with a Files share-sheet fallback, followed by selecting a video from Photos to submit for dubbing.
- FastAPI job create/upload/status/progress/result/cancel/voices/health endpoints.
- Celery + Redis queue, PostgreSQL service in Compose, server-side provider credentials, upload size checks.
- Deepgram transcription with language detection and word-level speaker diarization; OpenAI translation adapter; Azure Arabic TTS adapter.
- Timestamped segment composition and H.264/AAC render through FFmpeg.
- URL ingestion accepts direct HTTPS video-file responses and detects formats from response headers or filename. Social platform page extraction is not implemented or claimed.

Known gaps before production: job records currently use JSON files (PostgreSQL is provisioned but not wired into persistence); cancellation, rate limiting, user accounts, signed downloads, retention cleanup, SRT/VTT, subtitle burn-in, music separation, per-speaker UI, robust alignment/atempo, URL SSRF protections, and production deployment hardening remain to be implemented. The selected voice currently applies to all speakers unless internal speaker assignments are supplied. These are not represented as completed features.

## Run backend

Install Python 3.12, FFmpeg, and Docker. Copy `.env.example` to `.env`; keep secrets out of source control. For local mock checks, `MOCK_AI=true` exposes mock transcription/translation, but TTS explicitly stops the job and no completed video is produced. For real processing configure `DEEPGRAM_API_KEY`, `OPENAI_API_KEY`, `AZURE_SPEECH_KEY`, and `AZURE_SPEECH_REGION`, then set `MOCK_AI=false`.

```powershell
docker compose up --build
```

API docs are at `http://localhost:8000/docs`; health at `/health`. Set a strong `API_BEARER_TOKEN`. `DATABASE_URL` is included for the planned PostgreSQL persistence layer; current job metadata is JSON in the shared `/data` volume.

## Run Flutter

Install Flutter stable and Xcode on macOS for iOS builds. Run `flutter pub get`, then `flutter run --dart-define=API_BASE_URL=https://your-api.example --dart-define=API_TOKEN=your-token`. Photo library picker and saving permissions are added by the Codemagic workflow. Flutter is not installed in the current workspace, so compilation has not been verified here.

## Codemagic unsigned IPA for AltCert

The included workflow builds without signing (`--no-codesign`), so no Apple certificate or profile is embedded or validated. In Codemagic, connect this repository and select `arabic-dub-ios-unsigned`. Add `API_BASE_URL` as an environment variable in Codemagic with the deployed HTTPS backend URL. Add `API_TOKEN` as a secure variable if the backend requires bearer authentication. Never commit secrets. Download the generated IPA and submit it to AltCert. AltCert must sign it using a profile for bundle ID `com.issaalshamsi.arabicdubai` (or change `BUNDLE_ID`) and the target device. An unsigned IPA is not directly installable. Installation cannot be claimed until AltCert signs it and the resulting app is tested on the device.

## API

- `POST /v1/jobs` with `{ "video_url": "https://host/path.mp4" }`
- `POST /v1/jobs/upload` multipart field `file`
- `GET /v1/jobs/{job_id}` and `/progress`
- `GET /v1/jobs/{job_id}/result`
- `POST /v1/jobs/{job_id}/cancel`
- `GET /v1/voices`, `GET /health`

All job routes accept bearer auth when `API_BEARER_TOKEN` is set. Never put provider keys in the app or repository.

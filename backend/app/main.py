from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from app.api.jobs import router
from app.core.config import settings

app = FastAPI(title=settings.app_name, version="0.1.0")
app.add_middleware(CORSMiddleware, allow_origins=settings.allowed_origins.split(","), allow_methods=["*"], allow_headers=["*"])
@app.middleware("http")
async def auth(request: Request, call_next):
    if settings.api_bearer_token and request.url.path != "/health":
        if request.headers.get("authorization") != f"Bearer {settings.api_bearer_token}": return JSONResponse(status_code=401, content={"detail": "Authentication required"})
    return await call_next(request)
@app.get("/health")
def health(): return {"status": "ok", "mock_ai": settings.mock_ai}
@app.get("/v1/voices")
def voices(): return {"voices": [{"id":"ar-SA-HamedNeural","label":"عربي — رجل طبيعي","gender":"male"},{"id":"ar-SA-ZariyahNeural","label":"عربي — امرأة طبيعية","gender":"female"},{"id":"ar-AE-HamdanNeural","label":"عربي خليجي — رجل","gender":"male"},{"id":"ar-AE-FatimaNeural","label":"عربي خليجي — امرأة","gender":"female"}]}
app.include_router(router, prefix=settings.api_prefix)

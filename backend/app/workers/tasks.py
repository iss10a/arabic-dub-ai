import asyncio
from celery import Celery
from app.core.config import settings

celery = Celery("arabic_dub", broker=settings.redis_url, backend=settings.redis_url)
celery.conf.update(task_track_started=True, task_serializer="json", accept_content=["json"], result_serializer="json")


@celery.task(bind=True, max_retries=2)
def process_job(self, job_id: str):
    # API and worker coordinate through Redis in deployed mode; implementation is in pipeline.py.
    from app.services.pipeline import process
    return asyncio.run(process(job_id))

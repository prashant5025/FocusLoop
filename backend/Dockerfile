# Production image for the FocusLoop backend. Build context = this `backend/` directory.
FROM python:3.12-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Includes app/prompts/coach_system_prompt.md, so the image is self-contained.
COPY app ./app

EXPOSE 8000

# Honor the platform's $PORT (Render/Railway/Fly set it); default to 8000 locally.
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --workers 2"]

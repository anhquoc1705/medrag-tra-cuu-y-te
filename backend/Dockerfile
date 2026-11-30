# Image backend – máy cá nhân (Intel) và máy chủ Google Cloud (x86-64)
FROM python:3.14-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# 30/11/2026: torch bản CPU cài trước từ kho PyTorch – nếu để pip lấy từ PyPI, trên Linux sẽ kéo bản CUDA (thêm vài GB).
RUN pip install torch==2.14.1 --index-url https://download.pytorch.org/whl/cpu

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY app ./app

EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

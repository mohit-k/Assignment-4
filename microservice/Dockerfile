FROM python:3.12-slim

WORKDIR /app

# Install dependencies
COPY app/requirements.txt requirements.txt
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY app/ app/

# Create writable data directory for SQLite
RUN mkdir -p /data

ENV SQLITE_DB_PATH=/data/sqlite.db
# JWT_SECRET and JWT_EXPIRY_SECONDS are set at runtime via K8s Secrets/env

EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

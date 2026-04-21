#!/bin/bash

# AViiD Unified Portal — Multi-service Entrypoint Script

echo "[*] Starting Data Extraction Backend (Port 8123)..."
cd /app/Data_extraction/backend
PYTHONPATH=/app/Data_extraction/backend uvicorn main:app --host 127.0.0.1 --port 8123 &

echo "[*] Starting Toxicity Prediction Backend (Port 8125)..."
cd /app/Tox_pred/research/app
PYTHONPATH=/app/Tox_pred/research/src:/app/Tox_pred/research uvicorn api_render:app --host 127.0.0.1 --port 8125 &

echo "[*] Starting Knowledge Graph Backend (Port 4001)..."
cd /app/kg
PYTHONPATH=/app/kg python flask_server.py &

echo "[*] Starting Nginx Proxy (Port 7860)..."
# nginx -g "daemon off;" is the conventional way to run nginx in foreground
nginx -g "daemon off;"

#!/bin/bash

# AViiD Unified Portal — Linux/Mac Startup Script
# This script orchestrates the startup of all 4 services.

echo "=========================================="
echo "   AViiD Unified Portal - Linux/Mac   "
echo "=========================================="

# Check if .env exists
if [ ! -f .env ]; then
    echo "[!] Warning: .env file not found. Ensure credentials are set."
fi

# 1. Start Data Extraction Backend
echo "[1/4] Starting Data Extraction Backend on port 8123..."
cd Data_extraction/backend
PYTHONPATH=. uvicorn main:app --host 127.0.0.1 --port 8123 > ../../de_out.txt 2> ../../de_err.txt &
DE_PID=$!
cd ../..

# 2. Start Toxicity Prediction Backend
echo "[2/4] Starting Toxicity Prediction Backend on port 8125..."
cd Tox_pred/research/app
PYTHONPATH=../src:.. uvicorn api_render:app --host 127.0.0.1 --port 8125 > ../../../tox_out.txt 2> ../../../tox_err.txt &
TOX_PID=$!
cd ../../..

# 3. Start Knowledge Graph Backend
echo "[3/4] Starting Knowledge Graph Backend on port 4001..."
cd kg
PYTHONPATH=. python3 flask_server.py > ../kg_out.txt 2> ../kg_err.txt &
KG_PID=$!
cd ..

# 4. Starting Frontend
echo "[4/4] Starting Unified Portal Frontend on port 5170..."
cd frontend
npm run dev -- --port 5170 &
FE_PID=$!
cd ..

echo "------------------------------------------"
echo "  All services initiated!"
echo "  Portal: http://localhost:5170"
echo "  Press Ctrl+C to stop."
echo "------------------------------------------"

# Handle termination
trap "kill $DE_PID $TOX_PID $KG_PID $FE_PID; exit" INT TERM
wait

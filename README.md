# AViiD Unified Portal — Developer Onboarding Guide

Welcome to the AViiD Unified Platform. This document outlines the exact steps to install and run the full stack locally for development.

## 1. Prerequisites

- **Node.js** (v18+) & **npm**
- **Python** (3.10 or 3.11 recommended)
- **PowerShell** (Windows)

## 2. Directory Structure

The repository is modularized into three core pieces:
1. `frontend/` — The unified React application built with Vite and TailwindCSS.
2. `Data_extraction/backend/` — FastAPI pipeline for automated data layout mapping.
3. `Tox_pred/research/app/` — FastAPI engine for Bayesian toxicity and FAERS cross-matching.

---

## 3. Installation Guide

Open your terminal in this root directory (`AViiD_Portal`).

### Step A: Setup the Frontend (React + Vite)
```powershell
cd frontend
npm install
cd ..
```

### Step B: Setup the Backend Python Environment
It is **highly recommended** to isolate dependencies in a virtual environment.

```powershell
# 1. Create a virtual environment
python -m venv venv

# 2. Activate it (PowerShell)
.\venv\Scripts\activate

# 3. Install Data Extraction backend requirements
pip install -r Data_extraction/backend/requirements.txt

# 4. Install Toxicity backend requirements
pip install -r Tox_pred/research/requirements.txt

# Note: The toxicity AI engine strictly requires numpy<2 and scikit-learn<1.5 to maintain pandas compatibility.
```

---

## 4. Running the Platform

Once `npm install` and `pip install` are completed, you **do not** need to start services manually. We use a unified automation script that bootstraps the entire platform.

```powershell
# Make sure you are in the root directory (where this README is)
.\run_portal.ps1
```

**What this script does:**
1. Launches the Data Extraction API on **port 8123**.
2. Launches the Toxicity Prediction API on **port 8125**.
3. Starts the unified Vite frontend server on **port 5170**.
4. Proxies all `/api/extraction/*` and `/api/tox/*` requests seamlessly so you don't face CORS issues.

Access the platform at: 👉 **http://localhost:5170**

---

### Troubleshooting

- **`No module named 'azure'` / `'sklearn'`**: Your Python environment isn't activated. Be sure `(venv)` appears in your terminal prompt, or run `pip install scikit-learn<1.5 numpy<2 azure-ai-documentintelligence` manually to hotfix it.
- **Port already in use**: If a background Python process didn't close cleanly, open Task Manager and terminate `python.exe` processes.

---

## 🚀 Deployment to Hugging Face Spaces

This portal is optimized for Hugging Face Spaces using Docker.

1. **Create a New Space**: Select **Docker** as the SDK.
2. **Secrets Configuration**: Go to **Settings > Variables and secrets** and add:
   - `SPANNER_PROJECT_ID`: Your GCP Project ID.
   - `SPANNER_INSTANCE_ID`: Your Spanner instance ID.
   - `SPANNER_DATABASE_ID`: Your Spanner database ID.
   - `GOOGLE_APPLICATION_CREDENTIALS_JSON`: (Optional) Paste your service account JSON here for Vertex AI access.
3. **Environment**: The `Dockerfile` will automatically build the React frontend and orchestrate the three Python backends via Nginx on port `7860`.

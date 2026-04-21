# AViiD Portal — Deployment & Execution Guide

This guide provides instructions for running the AViiD Unified Portal locally and deploying it to Hugging Face Spaces.

## 1. Local Execution (Recommended for Development)

### Prerequisites
- Python 3.10+
- Node.js 18+
- npm

### Installation
1. **Clone the repository** (if not already done).
2. **Install Frontend Dependencies**:
   ```bash
   cd frontend
   npm install
   ```
3. **Install Backend Dependencies**:
   It is recommended to use a virtual environment.
   ```bash
   pip install -r requirements.txt
   ```

### Configuration
Create a `.env` file in the root directory (referencing `Tox_pred/.env.example`) and add your API keys:
```env
OPENAI_API_KEY=your_key_here
OPENAI_API_BASE=your_azure_endpoint
OPENAI_API_VERSION=2024-02-15-preview
OPENAI_API_TYPE=azure
```

### Starting the Portal
Run the unified startup script:
```powershell
.\run_portal.ps1
```
The portal will be available at `http://localhost:5170`.

---

## 2. Deployment to Hugging Face Spaces

The portal is pre-configured for Hugging Face Spaces using Docker.

### Configuration on Hugging Face
Before deploying, set up the following **Secrets** in your Space's Settings page:
- `OPENAI_API_KEY`
- `OPENAI_API_BASE`
- `OPENAI_API_VERSION`
- `OPENAI_API_TYPE`

### Deployment Steps
1. Create a new **Space** on Hugging Face.
2. Select **Docker** as the SDK.
3. Upload all files (excluding `node_modules`, `.venv`, and `.git`) to the Space repository.
4. Hugging Face will automatically detect the `Dockerfile` and start the build.

### Under the Hood (Hugging Face)
- The container uses **Nginx** on port `7860`.
- Nginx serves the static built frontend and proxies API requests to:
  - `/api/extraction` -> Port 8123 (Data Extraction)
  - `/api/tox`        -> Port 8125 (Toxicity Prediction)
  - `/api/kg`         -> Port 4001 (Knowledge Graph)

---

## 3. Packaging for Sharing
To share this project with a teammate, run the provided export script:
```powershell
.\export_project.ps1
```
This will create `AViiD_Portal_Export.zip` in the root directory, excluding all temporary and large build files.

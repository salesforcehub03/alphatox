# AlphaTox End-to-End Deployment Guide

This guide will walk you through creating the necessary accounts and deploying the **AlphaTox** platform from scratch.

---

## Part 1: Initial Setup (GitHub)

### 1. Create a GitHub Account
*   Go to [GitHub.com](https://github.com/) and sign up for a free account.
*   Once logged in, click the **+** icon in the top-right and select **New repository**.
*   **Repository name**: `alphatox`
*   **Public/Private**: Public (or Private if you prefer).
*   **Do NOT** initialize with a README or .gitignore (I have already created these for you).
*   Click **Create repository**.

### 2. Install Git on your Computer
*   If you don't have Git, download and install it from [git-scm.com](https://git-scm.com/downloads).
*   Follow the installation prompts (using the default settings is fine).

---

## Part 2: Pushing your Code

1.  **Open your Terminal** (PowerShell or Command Prompt) and navigate to your project folder: `c:\Users\gauravvm\Downloads\KG_F`.
2.  Run these commands one by one:

```bash
# Initialize the repository
git init

# Add all the files (including the ones I created)
git add .

# Save the version
git commit -m "Initial commit - AlphaTox Production"

# Link to your new GitHub repository (use the link you provided)
git remote add origin https://github.com/salesforcehub03/alphatox.git

# Rename branch to main
git branch -M main

# Push the code (you may be asked to log in to GitHub in a popup window)
git push -u origin main
```

---

## Part 3: Deploying to Hugging Face Spaces

### 1. Create a Hugging Face Account
*   Go to [huggingface.co](https://huggingface.co/) and sign up.

### 2. Create a New Space
*   Go to your Profile -> **New Space**.
*   **Space Name**: `alphatox`
*   **SDK**: Select **Docker**.
*   **Template**: Select **Blank** (or skip).
*   **Space Hardware**: The free **CPU Basic** is fine for training/testing.

### 3. Connect to GitHub
*   In your new Space, look for the **"Connected to GitHub"** option or select **"Create from GitHub"**.
*   Authorize Hugging Face to access your `salesforcehub03/alphatox` repository.

---

## Part 4: Critical Configuration (Secrets)

The platform requires your API keys to function. **Do not upload your .env file to GitHub.**

1.  In your Hugging Face Space, go to the **Settings** tab.
2.  Scroll down to **Variables and Secrets**.
3.  Click **New Secret** and add these values (get them from your current `.env` file):
    *   `AZURE_OPENAI_API_KEY`: [Your Key]
    *   `AZURE_OPENAI_ENDPOINT`: [Your Endpoint]
    *   `AZURE_OPENAI_DEPLOYMENT`: [Your Deployment Name]
    *   `AZURE_AI_DOC_INTEL_KEY`: [Your Key]
    *   `AZURE_AI_DOC_INTEL_ENDPOINT`: [Your Endpoint]

### 5. Final Launch
*   Once saved, go to the **App** tab.
*   Hugging Face will automatically see your `Dockerfile`, build the application, and start it.
*   You will see a green "Running" status when it's live!

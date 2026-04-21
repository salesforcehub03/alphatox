# Stage 1: Build the React Frontend using Node
FROM node:18-alpine AS frontend-builder
WORKDIR /app

# Install unzip
RUN apk add --no-cache unzip

# Copy the zip and extract
COPY hf_deploy.zip .
RUN unzip hf_deploy.zip

WORKDIR /app/research-frontend
RUN npm install
RUN npm run build

# Stage 2: Build the Python Backend and Serve
FROM python:3.10-slim
WORKDIR /app

# Install system libraries and unzip
RUN apt-get update && apt-get install -y \
    libxrender1 \
    libxext6 \
    build-essential \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Copy zip and extract
COPY hf_deploy.zip .
RUN unzip hf_deploy.zip && rm hf_deploy.zip

# Install requirements
RUN pip install --no-cache-dir -r research/requirements.txt

# Copy the built React app from Stage 1
COPY --from=frontend-builder /app/research-frontend/dist ./research-frontend/dist

# Expose port for Hugging Face
EXPOSE 7860

# Run the app
# Run the app using python -m uvicorn to ensure it's found in the path
CMD ["python", "-m", "uvicorn", "research.app.api:app", "--host", "0.0.0.0", "--port", "7860"]

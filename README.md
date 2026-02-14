# ollama-oci-docker

Docker setup for running Ollama server on Oracle Cloud Infrastructure (OCI) instances.

## Why this repository

This project is designed for OCI `VM.Standard.A1.Flex` (4 OCPU / 24GB RAM), where CPU-only inference is the main constraint.

## Target architecture

- OCI Always Free (Arm64)
- Ubuntu 24.04 LTS or Oracle Linux 9
- Docker + Ollama (`ollama/ollama:latest`)

## Recommended model strategy

- Primary: `deepseek-r1-lite` (MoE, strong reasoning/coding)
- Secondary: `qwen3` MoE variants for Japanese/general tasks

## Quick start

```bash
mkdir -p ~/llm-server/ollama_data
cd ~/llm-server
```

Create `docker-compose.yml`:

```yaml
services:
  ollama:
    image: ollama/ollama:latest
    container_name: ollama-api
    restart: always
    ports:
      - "11434:11434"
    volumes:
      - ./ollama_data:/root/.ollama
    environment:
      - OLLAMA_HOST=0.0.0.0
      - OLLAMA_NUM_PARALLEL=2
      - OLLAMA_KEEP_ALIVE=-1
      - OLLAMA_MAX_LOADED_MODELS=1
    deploy:
      resources:
        limits:
          memory: 20G
    ulimits:
      memlock:
        soft: -1
        hard: -1
```

Start:

```bash
docker compose up -d
docker exec -it ollama-api ollama pull deepseek-r1-lite
```

## API usage

Base URL:

```text
http://<OCI_PUBLIC_IP>:11434/v1
```

Example:

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "deepseek-r1-lite",
    "messages": [
      { "role": "system", "content": "You are a helpful assistant." },
      { "role": "user", "content": "Explain three benefits of Docker." }
    ],
    "stream": false
  }'
```

## Persistence and backup

- Persist models in `ollama_data/`.
- Back up `ollama_data/` regularly to avoid re-downloading models.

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
git clone https://github.com/iimuz/ollama-oci-docker.git
cd ollama-oci-docker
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

## Security note

- Ollama has no built-in authentication; restrict inbound access to port `11434` at OCI firewall/security list level.
- For production exposure, place Ollama behind a reverse proxy with authentication and TLS.

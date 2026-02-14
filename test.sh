#!/usr/bin/env bash

set -euo pipefail

# "model": "qwen3:4b",
# "model": "hf.co/LiquidAI/LFM2.5-1.2B-Instruct-GGUF:Q4_K_M",
# "model": "hf.co/unsloth/Ministral-3-8B-Instruct-2512-GGUF:Q4_K_M",
time curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "model": "hf.co/LiquidAI/LFM2.5-1.2B-Instruct-GGUF:Q4_K_M",
    "messages": [
      { "role": "system", "content": "You are a helpful assistant." },
      { "role": "user", "content": "Explain three benefits of Docker." }
    ],
    "stream": false
  }' |
  jq -r '.choices[0].message.content'

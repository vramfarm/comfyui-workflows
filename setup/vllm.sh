#!/usr/bin/env bash
# vllm: OpenAI-compatible API on vLLM, default model Qwen2.5-7B-Instruct
#
# Min VRAM: 24 GB | Disk: 100 GB
# Qwen2.5-7B in fp16 is ~15 GB of weights plus KV cache: the engine does not start on a 12 GB card.
#
# Usage:   bash setup/vllm.sh
# Options (environment variables):
#   VLLM_MODEL     Hugging Face model id         (default: Qwen/Qwen2.5-7B-Instruct)
#   PORT           API port                      (default: 8000) -> http://<host>:PORT/v1
#   VLLM_API_KEY   if set, clients must send "Authorization: Bearer <key>" (recommended on a public IP)
#   PYTHON         Python interpreter            (default: python3; a venv is recommended)
#
# One-click on https://vramfarm.com
set -euo pipefail

VLLM_MODEL="${VLLM_MODEL:-Qwen/Qwen2.5-7B-Instruct}"
PORT="${PORT:-8000}"
PYTHON="${PYTHON:-python3}"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then SUDO="sudo"; fi

pip_retry() {
  for n in 1 2 3 4 5 6; do
    "$PYTHON" -m pip install --default-timeout=60 "$@" && return 0
    echo "pip: attempt $n failed, retrying in 15 s" >&2
    sleep 15
  done
  return 1
}

# 1. gcc: Triton compiles GPU kernels when the engine starts.
if ! command -v gcc >/dev/null; then
  $SUDO apt-get update -qq
  DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq --no-install-recommends gcc libc6-dev
fi

# 2. vLLM with pinned versions:
#    - vllm 0.11.0 ships torch 2.8 built for CUDA 12.8. A newer vllm pulls torch for CUDA 13, which does not
#      start on machines whose NVIDIA driver only supports CUDA 12.8.
#    - transformers 5 breaks the Qwen tokenizer (all_special_tokens_extended), so stay below 5.
pip_retry -q vllm==0.11.0 "transformers>=4.56,<5"

# 3. Serve. The weights are downloaded from Hugging Face on first start.
args=(serve "$VLLM_MODEL" --host 0.0.0.0 --port "$PORT")
if [ -n "${VLLM_API_KEY:-}" ]; then args+=(--api-key "$VLLM_API_KEY"); fi

echo "Starting vLLM: http://0.0.0.0:$PORT/v1 (model: $VLLM_MODEL)"
exec vllm "${args[@]}"

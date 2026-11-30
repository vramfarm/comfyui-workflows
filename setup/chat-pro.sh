#!/usr/bin/env bash
# chat-pro: Private AI chat: Ollama + Open WebUI + Qwen3 32B
#
# Min VRAM: 24 GB | Disk: 100 GB
# Qwen3 32B is ~20 GB of weights: noticeably smarter than 8B. It fits a 24 GB card ONLY with the
# 8K context and q8_0 KV cache set below (with the default 32K context ~18% of layers spill to the CPU
# and speed drops from ~30 to ~2.5 tokens/s).
#
# Usage:   bash setup/chat-pro.sh
# Options (environment variables):
#   CHAT_MODEL    Ollama model tag                      (default: qwen3:32b)
#   PORT          Open WebUI port                        (default: 3000)
#   DATA_DIR      Open WebUI data (users, chats)         (default: $HOME/open-webui-data)
#   WEBUI_AUTH    True = login required, False = no login (default: True; set False only on a
#                 machine nobody else can reach)
#   PYTHON        Python interpreter for Open WebUI      (default: python3; Open WebUI needs Python 3.11)
#
# Ollama listens on 127.0.0.1:11434 only; the browser talks to Open WebUI on PORT.
#
# One-click on https://vramfarm.com (the model is downloaded and loaded for you).
set -euo pipefail

CHAT_MODEL="${CHAT_MODEL:-qwen3:32b}"
PORT="${PORT:-3000}"
DATA_DIR="${DATA_DIR:-$HOME/open-webui-data}"
WEBUI_AUTH="${WEBUI_AUTH:-True}"
PYTHON="${PYTHON:-python3}"
LOG_DIR="${LOG_DIR:-$HOME/chat-logs}"
mkdir -p "$LOG_DIR" "$DATA_DIR"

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

# 1. Ollama (the official installer needs curl and zstd).
if ! command -v ollama >/dev/null; then
  $SUDO apt-get update -qq
  DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq --no-install-recommends curl zstd ca-certificates
  curl -fsSL https://ollama.com/install.sh | sh
fi

# 2. Start the Ollama server.
#    OLLAMA_CONTEXT_LENGTH=8192 + OLLAMA_KV_CACHE_TYPE=q8_0 (needs flash attention): keeps the KV cache small
#    so the whole model stays on the GPU. Raise the context only if you have VRAM to spare.
#    (If the installer already started Ollama as a systemd service, set these variables in that service instead.)
if ! curl -fsS http://127.0.0.1:11434/ >/dev/null 2>&1; then
  OLLAMA_HOST=127.0.0.1:11434 \
  OLLAMA_CONTEXT_LENGTH=8192 \
  OLLAMA_FLASH_ATTENTION=1 \
  OLLAMA_KV_CACHE_TYPE=q8_0 \
  nohup ollama serve > "$LOG_DIR/ollama.log" 2>&1 &
  for _ in $(seq 1 30); do curl -fsS http://127.0.0.1:11434/ >/dev/null 2>&1 && break; sleep 1; done
fi

# 3. Download the model, then load it into VRAM and keep it there (keep-alive -1 = never unload).
#    Without this the first chat message waits minutes while the model loads.
ollama pull "$CHAT_MODEL"
ollama run "$CHAT_MODEL" --keepalive=-1s "" < /dev/null > /dev/null 2>&1 || true

# 4. Open WebUI. It does not work under a URL path prefix, so give it its own port.
pip_retry -q open-webui

echo "Starting Open WebUI on http://0.0.0.0:$PORT (model: $CHAT_MODEL)"
export DATA_DIR WEBUI_AUTH
export OLLAMA_BASE_URL=http://127.0.0.1:11434
exec open-webui serve --host 0.0.0.0 --port "$PORT"

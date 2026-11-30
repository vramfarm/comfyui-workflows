#!/usr/bin/env bash
# tts-qwen3: Text to speech, Qwen3-TTS 12Hz 1.7B CustomVoice
#
# Min VRAM: 12 GB | Disk: 40 GB
#
# Several built-in voices, many languages.
# flash-attn is usually not installed, and without --no-flash-attn the demo crashes while loading the model.
#
# Usage:   bash setup/tts-qwen3.sh
# Options (environment variables):
#   PORT      Gradio web UI port               (default: 7860)
#   WORK_DIR  where code and logs go           (default: $HOME/tts)
#   PYTHON    Python interpreter               (default: python3; a venv is recommended)
#
# The Gradio demo has no login: open it through an SSH tunnel or a firewall if the machine has a public IP.
# Gradio does not work under a URL path prefix, so give it its own port.
#
# One-click on https://vramfarm.com
set -euo pipefail

PORT="${PORT:-7860}"
WORK_DIR="${WORK_DIR:-$HOME/tts}"
PYTHON="${PYTHON:-python3}"
mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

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

# Download a Hugging Face repo into the local HF cache BEFORE starting the app, otherwise the app fetches it
# on the first "Generate" click and the user waits 15+ minutes. Plain downloads (no hf_transfer / xet:
# both have been seen stuck at 0 MB/s on a healthy link), a 60 s read timeout to kill stalled connections,
# up to 10 minutes per attempt, and retries that resume where the previous attempt stopped.
hf_get() {
  for i in 1 2 3 4 5 6 7 8; do
    HF_HUB_DISABLE_XET=1 HF_HUB_ENABLE_HF_TRANSFER=0 HF_HUB_DOWNLOAD_TIMEOUT=60 \
      timeout 600 "$PYTHON" -c "from huggingface_hub import snapshot_download as s; s('$1')" && return 0
    echo "hf: attempt $i failed, retrying" >&2
  done
  return 1
}

# 1. System packages: git (clone demos), gcc (triton), ffmpeg + sox + libsndfile (read/write audio).
if ! command -v git >/dev/null || ! command -v gcc >/dev/null || ! command -v ffmpeg >/dev/null || ! command -v sox >/dev/null; then
  $SUDO apt-get update -qq
  DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq --no-install-recommends git gcc libc6-dev ffmpeg sox libsndfile1 ca-certificates
fi

# 2. Package and weights.
pip_retry -q -U qwen-tts
pip_retry -q -U huggingface_hub
hf_get Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice

# 3. Start the demo.
echo "Starting Qwen3-TTS on http://0.0.0.0:$PORT"
exec qwen-tts-demo Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice --ip 0.0.0.0 --port "$PORT" --no-flash-attn

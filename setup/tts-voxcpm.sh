#!/usr/bin/env bash
# tts-voxcpm: Text to speech, VoxCPM2
#
# Min VRAM: 12 GB | Disk: 40 GB
#
# 30 languages. app.py and the voxcpm package must be the same version (2.0.3): app.py from the main branch
# expects a newer package. torchcodec 0.5 matches torch 2.7; a newer torchcodec requires a newer torch and fails to load.
# Weights are ~5 GB.
#
# Usage:   bash setup/tts-voxcpm.sh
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

# 2. Code, package and weights (app.py 2.0.3 already listens on 0.0.0.0; its only argument is --port).
if [ ! -d VoxCPM ]; then
  git clone --depth 1 --branch 2.0.3 https://github.com/OpenBMB/VoxCPM
fi
cd VoxCPM
pip_retry -q torchcodec==0.5 voxcpm==2.0.3
hf_get openbmb/VoxCPM2

# 3. Start the demo.
echo "Starting VoxCPM2 on http://0.0.0.0:$PORT"
exec "$PYTHON" app.py --port "$PORT"

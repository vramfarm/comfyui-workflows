#!/usr/bin/env bash
# tts-chatterbox: Text to speech, Chatterbox Multilingual
#
# Min VRAM: 12 GB | Disk: 40 GB
#
# 23 languages, voice cloning from a 5-second sample.
# The chatterbox-tts package pins torch 2.6, which does not support RTX 50-series cards. So the package is
# installed with --no-deps and its dependencies are installed from the same list, minus torch (keep your own torch).
#
# Usage:   bash setup/tts-chatterbox.sh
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

# 2. Package without its torch pin, then its dependencies.
pip_retry -q --no-deps chatterbox-tts
pip_retry -q 'numpy<2' librosa==0.11.0 s3tokenizer transformers==5.2.0 diffusers==0.29.0 resemble-perth \
  conformer==0.3.2 safetensors==0.5.3 spacy-pkuseg pykakasi==2.3.0 gradio==6.8.0 pyloudnorm omegaconf

# 3. The multilingual demo from GitHub, patched for the pip release:
#    - mcp_server=True requires gradio[mcp]: turned off;
#    - the GitHub demo passes t3_model, which the pip release does not know (generation crashes): dropped.
"$PYTHON" -c "import urllib.request as u; u.urlretrieve('https://raw.githubusercontent.com/resemble-ai/chatterbox/master/multilingual_app.py', 'chatterbox_app.py')"
sed -i -e 's/demo.launch(mcp_server=True)/demo.launch()/' \
       -e 's/from_pretrained(DEVICE, t3_model=T3_MODEL)/from_pretrained(DEVICE)/' chatterbox_app.py

# 4. Weights.
hf_get ResembleAI/chatterbox

# 5. Start the demo.
echo "Starting Chatterbox on http://0.0.0.0:$PORT"
export GRADIO_SERVER_NAME=0.0.0.0 GRADIO_SERVER_PORT="$PORT"
exec "$PYTHON" chatterbox_app.py

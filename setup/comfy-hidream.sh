#!/usr/bin/env bash
# comfy-hidream: Images: ComfyUI + HiDream-O1 Image dev (fp8)
#
# Min VRAM: 24 GB | Disk: 60 GB | Model files: ~18 GB
#
# Outputs 2048 px images directly. Uses the built-in image_hidream_o1_dev template.
# noir_portrait.png is the template sample: without it the LoadImage node fails validation, even in text-to-image mode.
# Also installs workflows/hidream-t2i.json from this repo (text-to-image with an example prompt):
# in ComfyUI open Workflows (left panel) -> HiDream-text-to-image.
#
# Usage:   bash setup/comfy-hidream.sh
# Options (environment variables):
#   COMFY_DIR  where ComfyUI is installed       (default: $HOME/ComfyUI)
#   PORT       web UI port                      (default: 8188)
#   LISTEN     bind address                     (default: 0.0.0.0, i.e. reachable from the network;
#              use 127.0.0.1 + an SSH tunnel if the machine has a public IP and no firewall)
#   PYTHON     Python interpreter to use        (default: python3; a venv is recommended)
#
# Requirements: Ubuntu/Debian, NVIDIA driver, Python 3.10+ (a PyTorch + CUDA environment is ideal;
# for RTX 50-series cards use a PyTorch build for CUDA 12.8 or newer).
#
# One-click on https://vramfarm.com (ComfyUI and the models are installed for you).
set -euo pipefail

COMFY_DIR="${COMFY_DIR:-$HOME/ComfyUI}"
PORT="${PORT:-8188}"
LISTEN="${LISTEN:-0.0.0.0}"
PYTHON="${PYTHON:-python3}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"

SUDO=""
if [ "$(id -u)" -ne 0 ]; then SUDO="sudo"; fi

# pip with retries: large wheels sometimes abort mid-download ("incomplete-download") and pip does not retry by itself.
pip_retry() {
  for n in 1 2 3 4 5 6; do
    "$PYTHON" -m pip install --default-timeout=60 "$@" && return 0
    echo "pip: attempt $n failed, retrying in 15 s" >&2
    sleep 15
  done
  return 1
}

# Download one file into ComfyUI. Files are fetched one at a time on purpose: many parallel multi-GB
# downloads saturate the link and make the ComfyUI web UI (and pip) time out. A stalled connection is
# retried (--timeout/--tries) and a partial file is resumed (-c). The final name appears only when complete.
fetch() {
  local dir="$1" file="$2" url="$3"
  local dest="$COMFY_DIR/$dir/$file"
  if [ -f "$dest" ]; then echo "ok: $dir/$file"; return 0; fi
  mkdir -p "$COMFY_DIR/$dir"
  echo "downloading: $dir/$file"
  wget -q --show-progress -c --timeout=60 --tries=10 -O "$dest.part" "$url"
  mv "$dest.part" "$dest"
}

# 1. System packages. git to clone ComfyUI; gcc because recent ComfyUI pulls triton (via comfy_kitchen),
#    which needs a C compiler at startup ("Failed to find C compiler" otherwise).
if ! command -v git >/dev/null || ! command -v gcc >/dev/null || ! command -v wget >/dev/null; then
  $SUDO apt-get update -qq
  DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq --no-install-recommends git gcc libc6-dev wget ca-certificates
fi

# 2. ComfyUI. Check for main.py, not for the folder: the folder may already exist because models were
#    downloaded or restored into it, and then a "folder exists -> skip clone" check would never install ComfyUI.
mkdir -p "$COMFY_DIR"
if [ ! -f "$COMFY_DIR/main.py" ]; then
  tmp="$(mktemp -d)"
  git clone --depth 1 https://github.com/comfyanonymous/ComfyUI "$tmp/ComfyUI"
  cp -a "$tmp/ComfyUI/." "$COMFY_DIR/"
  rm -rf "$tmp"
fi
pip_retry -q -r "$COMFY_DIR/requirements.txt"

# 3. Models (Hugging Face).
fetch models/checkpoints hidream_o1_image_dev_fp8_scaled.safetensors \
  "https://huggingface.co/Comfy-Org/HiDream-O1-Image/resolve/main/checkpoints/hidream_o1_image_dev_fp8_scaled.safetensors"
fetch models/text_encoders gemma4_e4b_it_fp8_scaled.safetensors \
  "https://huggingface.co/Comfy-Org/gemma-4/resolve/main/text_encoders/gemma4_e4b_it_fp8_scaled.safetensors"
fetch input noir_portrait.png \
  "https://raw.githubusercontent.com/Comfy-Org/workflow_templates/main/input/noir_portrait.png"

# 4. Ready-made workflow from this repository (shown under Workflows in the ComfyUI sidebar).
mkdir -p "$COMFY_DIR/user/default/workflows"
if [ -f "$SCRIPT_DIR/../workflows/hidream-t2i.json" ]; then
  cp "$SCRIPT_DIR/../workflows/hidream-t2i.json" "$COMFY_DIR/user/default/workflows/HiDream-text-to-image.json"
else
  wget -q -O "$COMFY_DIR/user/default/workflows/HiDream-text-to-image.json" \
    "https://raw.githubusercontent.com/vramfarm/comfyui-workflows/main/workflows/hidream-t2i.json"
fi

# 5. Start ComfyUI.
echo "Starting ComfyUI on http://$LISTEN:$PORT"
cd "$COMFY_DIR"
exec "$PYTHON" main.py --listen "$LISTEN" --port "$PORT"

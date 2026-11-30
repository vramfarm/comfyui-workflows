#!/usr/bin/env bash
# comfy-hunyuan15: Video: ComfyUI + HunyuanVideo 1.5 (720p text/image-to-video + 1080p upscale)
#
# Min VRAM: 48 GB | Disk: 140 GB | Model files: ~63 GB
#
# LICENSE WARNING: the Tencent Hunyuan Community License does NOT apply in the European Union,
# the United Kingdom and South Korea. Do not run this build there. Read the license before use.
# Three fp16 models of ~16.6 GB each.
#
# Usage:   bash setup/comfy-hunyuan15.sh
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
fetch models/diffusion_models hunyuanvideo1.5_720p_t2v_fp16.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/diffusion_models/hunyuanvideo1.5_720p_t2v_fp16.safetensors"
fetch models/diffusion_models hunyuanvideo1.5_720p_i2v_fp16.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/diffusion_models/hunyuanvideo1.5_720p_i2v_fp16.safetensors"
fetch models/diffusion_models hunyuanvideo1.5_1080p_sr_distilled_fp16.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/diffusion_models/hunyuanvideo1.5_1080p_sr_distilled_fp16.safetensors"
fetch models/latent_upscale_models hunyuanvideo15_latent_upsampler_1080p.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/latent_upscale_models/hunyuanvideo15_latent_upsampler_1080p.safetensors"
fetch models/text_encoders qwen_2.5_vl_7b_fp8_scaled.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/text_encoders/qwen_2.5_vl_7b_fp8_scaled.safetensors"
fetch models/text_encoders byt5_small_glyphxl_fp16.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/text_encoders/byt5_small_glyphxl_fp16.safetensors"
fetch models/vae hunyuanvideo15_vae_fp16.safetensors \
  "https://huggingface.co/Comfy-Org/Hunyuan-Video-1.5/resolve/main/split_files/vae/hunyuanvideo15_vae_fp16.safetensors"
fetch models/clip_vision sigclip_vision_patch14_384.safetensors \
  "https://huggingface.co/Comfy-Org/sigclip_vision_384/resolve/main/sigclip_vision_patch14_384.safetensors"

# 4. No extra workflow: use the built-in templates (Workflow -> Browse Templates).

# 5. Start ComfyUI.
echo "Starting ComfyUI on http://$LISTEN:$PORT"
cd "$COMFY_DIR"
exec "$PYTHON" main.py --listen "$LISTEN" --port "$PORT"

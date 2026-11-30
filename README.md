# ComfyUI workflows and GPU app setup scripts

Ready-to-run setups for ComfyUI image and video models, a private AI chat (Ollama + Open WebUI), an OpenAI-compatible vLLM API and text-to-speech demos. Each build is one plain bash script that works on any Ubuntu machine with an NVIDIA GPU. These are the same builds that start in one click on [VRAMfarm](https://vramfarm.com), a European GPU rental billed per minute.

**One-click on https://vramfarm.com**: pick the app when you rent a GPU and it installs itself. Or run the script below on your own machine.

## Builds

| Build | Min VRAM | Disk | Models inside | Model license (commercial use) | Setup script |
|---|---|---|---|---|---|
| ComfyUI (empty) | 6 GB | 100 GB | Stable Diffusion 1.5 (fp16) | CreativeML OpenRAIL-M: yes, with use-based restrictions¹ | [`setup/comfyui.sh`](setup/comfyui.sh) |
| Images · Flux | 16 GB | 100 GB | FLUX.1 schnell (fp8), ~17 GB | Apache 2.0: **yes** | [`setup/comfy-flux.sh`](setup/comfy-flux.sh) |
| Images · SDXL | 12 GB | 100 GB | Stable Diffusion XL base 1.0, ~7 GB | CreativeML Open RAIL++-M: yes, with use-based restrictions¹ | [`setup/comfy-sdxl.sh`](setup/comfy-sdxl.sh) |
| Images · Qwen-Image | 24 GB | 100 GB | Qwen-Image 2512 (fp8), Qwen2.5-VL 7B encoder, VAE, Lightning 4-step LoRA, ~32 GB | Apache 2.0: **yes** | [`setup/comfy-qwen.sh`](setup/comfy-qwen.sh) |
| Photo editor · Qwen Edit | 24 GB | 100 GB | Qwen-Image-Edit 2511 (fp8), Qwen2.5-VL 7B encoder, VAE, Lightning 4-step LoRA, ~33 GB | Apache 2.0: **yes** | [`setup/comfy-qedit.sh`](setup/comfy-qedit.sh) |
| Images · HiDream-O1 | 24 GB | 60 GB | HiDream-O1 Image dev (fp8), Gemma 4 E4B encoder (fp8), ~18 GB + [`workflows/hidream-t2i.json`](workflows/hidream-t2i.json) | MIT: **yes** | [`setup/comfy-hidream.sh`](setup/comfy-hidream.sh) |
| Video · Wan 2.2 5B | 24 GB | 100 GB | Wan 2.2 TI2V 5B (fp16), UMT5-XXL encoder, Wan 2.2 VAE, ~17 GB | Apache 2.0: **yes** | [`setup/comfy-wan.sh`](setup/comfy-wan.sh) |
| Video · Wan 2.2 14B | 48 GB | 160 GB | Wan 2.2 14B T2V + I2V high/low noise (fp8), LightX2V 4-step LoRAs, UMT5-XXL, VAE, ~70 GB | Apache 2.0: **yes** | [`setup/comfy-wan14.sh`](setup/comfy-wan14.sh) |
| Video · HunyuanVideo 1.5 | 48 GB | 140 GB | HunyuanVideo 1.5 720p T2V + I2V + 1080p SR (fp16), latent upsampler, encoders, VAE, ~63 GB | Tencent Hunyuan Community License: **not valid in the EU, UK and South Korea**² | [`setup/comfy-hunyuan15.sh`](setup/comfy-hunyuan15.sh) |
| Private AI chat · 8B | 12 GB | 80 GB | Qwen3 8B (Ollama, ~5 GB) + Open WebUI | Apache 2.0: **yes** | [`setup/chat.sh`](setup/chat.sh) |
| Private AI chat · 32B | 24 GB | 100 GB | Qwen3 32B (Ollama, ~20 GB) + Open WebUI | Apache 2.0: **yes** | [`setup/chat-pro.sh`](setup/chat-pro.sh) |
| Private AI chat · MiMo 9B | 12 GB | 60 GB | Xiaomi MiMo 9B (Ollama) + Open WebUI | MIT: **yes** | [`setup/chat-mimo.sh`](setup/chat-mimo.sh) |
| vLLM API | 24 GB | 100 GB | Qwen2.5-7B-Instruct (fp16, ~15 GB), any HF model via `VLLM_MODEL` | Apache 2.0: **yes**¹ | [`setup/vllm.sh`](setup/vllm.sh) |
| Text to speech · Qwen3-TTS | 12 GB | 40 GB | Qwen3-TTS 12Hz 1.7B CustomVoice | Apache 2.0: **yes** | [`setup/tts-qwen3.sh`](setup/tts-qwen3.sh) |
| Text to speech · VoxCPM2 | 12 GB | 40 GB | VoxCPM2 (~5 GB) | Apache 2.0: **yes** | [`setup/tts-voxcpm.sh`](setup/tts-voxcpm.sh) |
| Text to speech · Chatterbox | 12 GB | 40 GB | Chatterbox Multilingual | MIT: **yes** | [`setup/tts-chatterbox.sh`](setup/tts-chatterbox.sh) |

¹ From the model card on Hugging Face. Always read the license of the exact model you download.
² HunyuanVideo 1.5 is not offered as a one-click app on VRAMfarm because its license excludes the EU. The script is here for users outside the excluded regions.

"Min VRAM" is the smallest card the build is tested to fit; more VRAM gives headroom for higher resolutions, longer clips or longer context. "Disk" is the recommended free disk space (models, Python packages, outputs).

Ports: ComfyUI `8188`, Open WebUI `3000`, vLLM `8000` (`/v1`), TTS demos `7860`.

## Quick start

```bash
git clone https://github.com/vramfarm/comfyui-workflows
cd comfyui-workflows
python3 -m venv .venv && . .venv/bin/activate   # optional, recommended
bash setup/comfy-flux.sh                          # then open http://<machine-ip>:8188
```

Every script is idempotent: run it again and it skips what is already installed or downloaded, resumes partial downloads, and starts the app. Common options are environment variables documented at the top of each script (`COMFY_DIR`, `PORT`, `LISTEN`, `PYTHON`, `CHAT_MODEL`, `VLLM_MODEL` ...).

Requirements: Ubuntu or Debian, an NVIDIA driver, Python 3.10+ (Open WebUI needs Python 3.11). A PyTorch + CUDA environment is ideal; for RTX 50-series cards use a PyTorch build for CUDA 12.8 or newer.

Security: the scripts bind to `0.0.0.0` so you can open the app from your browser. ComfyUI and the Gradio TTS demos have no login. On a machine with a public IP, use a firewall or an SSH tunnel (`ssh -L 8188:localhost:8188 user@host`), or set `LISTEN=127.0.0.1` for ComfyUI. Open WebUI asks for a login by default (`WEBUI_AUTH=True`); vLLM accepts `VLLM_API_KEY`.

## Workflows

| File | What it does | Used by |
|---|---|---|
| [`workflows/hidream-t2i.json`](workflows/hidream-t2i.json) | HiDream-O1 switched to text-to-image, with an example prompt. Installed by the setup script as *Workflows → HiDream-text-to-image* in the ComfyUI sidebar. | `comfy-hidream` |

The other ComfyUI builds use ComfyUI's built-in templates: *Workflow → Browse Templates* (Image, Video, Qwen-Image, Qwen-Image-Edit, Wan 2.2). The scripts download exactly the files those templates expect, so Run works without "missing model" errors. You can also drag the JSON file onto the ComfyUI canvas.

## Tips

Lessons learned from running these builds on many different GPU machines.

**LLM chat (Ollama)**
- **Qwen3 32B with a 32K context does not fit in 24 GB.** About 18% of the layers spill to the CPU and speed drops from ~30 to ~2.5 tokens/s. Use an 8K context (`OLLAMA_CONTEXT_LENGTH=8192`) and a q8 KV cache (`OLLAMA_KV_CACHE_TYPE=q8_0`, requires `OLLAMA_FLASH_ATTENTION=1`): the whole model stays on the GPU.
- **Keep the model in VRAM with `keep_alive -1`.** Load it once right after the download (`ollama run <model> --keepalive=-1s ""`). Otherwise Ollama unloads it after idle time, and the first message after a pause waits minutes for the model to reload.
- Open WebUI (and Gradio apps) do not work under a URL path prefix behind a reverse proxy. Give each one its own port or subdomain.

**vLLM**
- **Qwen2.5-7B in fp16 needs a 24 GB card in vLLM.** The weights alone are ~15 GB, and vLLM reserves memory for the KV cache on top. On 12 GB the engine does not start; use a quantized model (AWQ/GPTQ) instead.
- **Pin versions.** A fresh `pip install vllm` may pull a PyTorch build for a newer CUDA than your driver supports, and the engine will not start. `vllm==0.11.0` ships torch 2.8 for CUDA 12.8. `transformers` 5 breaks the Qwen tokenizer (`all_special_tokens_extended`): keep `transformers<5`.
- Install `gcc`: Triton compiles GPU kernels when the engine starts.

**ComfyUI**
- **Install `gcc` and `git`.** Slim PyTorch Docker images have neither. Recent ComfyUI pulls Triton, which fails with "Failed to find C compiler" without gcc.
- **Download models one at a time, not in parallel.** Eight parallel 14 GB downloads saturate the link: pip times out, the ComfyUI web UI keeps "reconnecting", and the workflow shows "missing models". Sequential downloads with `wget -c --timeout=60 --tries=10` resume after a stall instead of hanging for hours.
- **Write to `file.part`, rename when complete.** ComfyUI then never lists a half-downloaded model.
- **Check for `ComfyUI/main.py`, not for the `ComfyUI` folder.** Downloading models first creates the folder, and an "if folder exists, skip clone" check would leave you without ComfyUI.
- **Built-in templates need their sample images.** The Qwen-Image-Edit 2511 and HiDream-O1 templates contain `LoadImage` nodes; without `input/leather_sofa.png`, `input/texture_fur.png` or `input/noir_portrait.png` the whole graph fails validation, even in text-to-image mode.
- **Qwen-Image templates reference the 4-step Lightning LoRA.** Without the LoRA file, Run fails with "file not found". It also makes generation several times faster.
- **Wan 2.2: test on 5B, render on 14B.** 5B runs on 24 GB and is fast; 14B (48 GB) gives noticeably better clips and can animate a photo. The LightX2V 4-step LoRAs make 14B several times faster.

**General**
- **Retry pip.** Large wheels sometimes abort mid-download (`incomplete-download`) and pip does not retry. Every script wraps pip in a retry loop.
- **Prefetch Hugging Face weights at install time**, not on the first "Generate" click (otherwise users wait 15+ minutes). Plain downloads with `HF_HUB_DISABLE_XET=1 HF_HUB_ENABLE_HF_TRANSFER=0 HF_HUB_DOWNLOAD_TIMEOUT=60` and a retry loop were the most reliable; the accelerated transports were seen stuck at 0 MB/s on healthy links.
- **RTX 50-series (Blackwell, sm_120) needs CUDA 12.8+ builds of PyTorch.** Packages that pin an older torch (for example `chatterbox-tts` pins torch 2.6) can be installed with `pip install --no-deps` plus their other dependencies.
- **Match demo code to the package version.** VoxCPM's `app.py` from `main` expects a newer package than the release; clone the tag that matches the pip version (2.0.3). Chatterbox's GitHub demo passes `t3_model`, which the pip release does not accept.
- **flash-attn is often not installed.** Qwen3-TTS's demo crashes while loading unless started with `--no-flash-attn`.

## Licenses

- **Scripts** (`setup/*.sh`) and documentation: [MIT](LICENSE).
- **Workflow graphs** (`workflows/*.json`): [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Attribution: "VRAMfarm, https://vramfarm.com". The HiDream-O1 graph is based on ComfyUI's `image_hidream_o1_dev` template.
- **Model weights** are not included in this repository. They are downloaded from Hugging Face and keep their own licenses (see the table). Text encoders, VAEs and LoRAs in a build may have licenses different from the main model: check each model card before commercial use.

---

Rent a GPU by the minute and launch any of these builds in one click: https://vramfarm.com

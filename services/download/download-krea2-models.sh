#!/usr/bin/env bash

set -Eeuo pipefail

DATA_DIR="${DATA_DIR:-/data}"
MODEL_ROOT="${DATA_DIR}/models"

mkdir -p \
  "${MODEL_ROOT}/diffusion_models" \
  "${MODEL_ROOT}/CLIPEncoder" \
  "${MODEL_ROOT}/VAE"

download() {
  local url="$1"
  local destination="$2"
  local temporary="${destination}.part"

  if [ -s "${destination}" ]; then
    echo "Already present: ${destination}"
    return
  fi

  echo "Downloading: ${destination}"
  if command -v aria2c >/dev/null 2>&1; then
    aria_args=()
    proxy="${DOWNLOAD_PROXY:-${HTTPS_PROXY:-${HTTP_PROXY:-}}}"
    if [ -n "${proxy}" ]; then
      aria_args+=(--all-proxy="${proxy}")
    fi
    aria2c \
      --continue=true \
      --allow-overwrite=false \
      --auto-file-renaming=false \
      --max-connection-per-server=8 \
      --split=8 \
      --dir="$(dirname "${temporary}")" \
      --out="$(basename "${temporary}")" \
      "${aria_args[@]}" \
      "${url}"
  elif command -v curl >/dev/null 2>&1; then
    curl --fail --location --retry 5 --retry-delay 3 --continue-at - \
      --output "${temporary}" "${url}"
  elif command -v python3 >/dev/null 2>&1 || command -v python >/dev/null 2>&1; then
    python_bin="$(command -v python3 || command -v python)"
    "${python_bin}" - "${url}" "${temporary}" <<'PY'
import os
import sys
import urllib.request

url, destination = sys.argv[1:3]
existing = os.path.getsize(destination) if os.path.exists(destination) else 0
request = urllib.request.Request(url)
if existing:
    request.add_header("Range", f"bytes={existing}-")
with urllib.request.urlopen(request, timeout=60) as response:
    mode = "ab" if existing and response.status == 206 else "wb"
    with open(destination, mode) as output:
        while True:
            chunk = response.read(1024 * 1024)
            if not chunk:
                break
            output.write(chunk)
PY
  else
    echo "Neither aria2c, curl, nor Python is installed." >&2
    return 1
  fi

  if [ ! -s "${temporary}" ]; then
    echo "Downloaded file is empty: ${temporary}" >&2
    return 1
  fi
  mv -f "${temporary}" "${destination}"
}

download \
  "https://huggingface.co/Comfy-Org/Krea-2/resolve/main/diffusion_models/krea2_turbo_fp8_scaled.safetensors" \
  "${MODEL_ROOT}/diffusion_models/krea2_turbo_fp8_scaled.safetensors"

download \
  "https://huggingface.co/cusiman/Huihui-Qwen3-VL-4B-Instruct-abliterated-comfy/resolve/main/Huihui-Qwen3-VL-4B-Instruct-abliterated-fp8_scaled.safetensors" \
  "${MODEL_ROOT}/CLIPEncoder/Huihui-Qwen3-VL-4B-Instruct-abliterated-fp8_scaled.safetensors"

download \
  "https://huggingface.co/Comfy-Org/Krea-2/resolve/main/vae/qwen_image_vae.safetensors" \
  "${MODEL_ROOT}/VAE/qwen_image_vae.safetensors"

echo "Krea 2 model download complete."

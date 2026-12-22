#!/usr/bin/env bash
# 拉取 deploy/.env 里的 IMAGE 并启动。适配没有 nvidia-container-toolkit 的主机：
# 把 NVIDIA 设备和驱动库直接挂进容器。
set -euo pipefail

DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
ROOT="$(cd "${DIR}/.." && pwd)"

if [[ -f "${DIR}/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${DIR}/.env"
  set +a
fi

IMAGE="${IMAGE:?set IMAGE in deploy/.env}"
NAME="${NAME:-comfy-sd}"
PORT="${WEBUI_PORT:-7860}"
DATA_DIR="${HOST_DATA_DIR:-${ROOT}/data}"
OUTPUT_DIR="${HOST_OUTPUT_DIR:-${ROOT}/output}"

gpu_args() {
  local dev f base
  for dev in /dev/nvidia0 /dev/nvidiactl /dev/nvidia-uvm /dev/nvidia-uvm-tools /dev/nvidia-modeset; do
    [[ -e "$dev" ]] && printf '%s\n' --device "${dev}:${dev}"
  done
  local libdir="/usr/lib/x86_64-linux-gnu"
  local patterns=(
    "libcuda.so"
    "libcuda.so.1"
    "libnvidia-ml.so.1"
    "libnvidia-ptxjitcompiler.so.1"
    "libnvidia-nvvm.so.4"
    "libnvidia-nvvm70.so.4"
    "libnvidia-allocator.so.1"
    "libnvidia-tileiras.so.1"
    "libcudadebugger.so.1"
    "libnvidia-gpucomp.so.*"
    "libnvidia-pkcs11.so.*"
    "libnvidia-pkcs11-openssl3.so.*"
  )
  local pat
  for pat in "${patterns[@]}"; do
    for f in ${libdir}/${pat}; do
      if [[ -e "$f" ]]; then
        base="$(basename "$f")"
        printf '%s\n' -v "${f}:/usr/local/nvidia/lib64/${base}:ro"
      fi
    done
  done
}

mkdir -p "${DATA_DIR}" "${OUTPUT_DIR}" "${DATA_DIR}/config/comfy/user"

if docker inspect "${NAME}" >/dev/null 2>&1; then
  if [[ ! -f "${DATA_DIR}/config/comfy/user/comfyui.db" ]]; then
    docker cp "${NAME}:/stable-diffusion/user/." "${DATA_DIR}/config/comfy/user/" || true
  fi
fi

docker pull "${IMAGE}"
docker rm -f "${NAME}" >/dev/null 2>&1 || true

mapfile -t GPU < <(gpu_args)
docker run -d \
  --name "${NAME}" \
  --restart unless-stopped \
  --shm-size 2g \
  -p "${PORT}:7860" \
  -e CLI_ARGS= \
  -e NVIDIA_VISIBLE_DEVICES=all \
  -e NVIDIA_DRIVER_CAPABILITIES=compute,utility \
  -e LD_LIBRARY_PATH="/usr/local/nvidia/lib64" \
  -v "${DATA_DIR}:/data" \
  -v "${OUTPUT_DIR}:/output" \
  "${GPU[@]}" \
  "${IMAGE}"

if docker network inspect mix-studio-net >/dev/null 2>&1; then
  docker network connect --alias comfyui mix-studio-net "${NAME}"
fi

echo "started ${NAME} from ${IMAGE}"

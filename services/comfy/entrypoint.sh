#!/bin/bash

set -Eeuo pipefail

# /data 为宿主机挂载；若宿主机上尚无子目录，容器内会看不到路径。此处创建与 extra_model_paths.yaml、download 服务一致的目录树（写入挂载盘）。
mkdir -vp /data/.cache \
  /data/embeddings \
  /data/config \
  /data/config/comfy/custom_nodes \
  /data/models/Stable-diffusion \
  /data/models/VAE \
  /data/models/Lora \
  /data/models/RealESRGAN \
  /data/models/ESRGAN \
  /data/models/SwinIR \
  /data/models/GFPGAN \
  /data/models/hypernetworks \
  /data/models/ControlNet \
  /data/models/GLIGEN \
  /data/models/CLIPEncoder \
  /data/models/LDSR \
  /data/models/diffusion_models \
  /data/config/comfy/user

declare -A MOUNTS

MOUNTS["/root/.cache"]="/data/.cache"
MOUNTS["${ROOT}/input"]="/data/config/comfy/input"
MOUNTS["${ROOT}/output"]="/output/comfy"
MOUNTS["${ROOT}/user"]="/data/config/comfy/user"

for to_path in "${!MOUNTS[@]}"; do
  set -Eeuo pipefail
  from_path="${MOUNTS[${to_path}]}"
  rm -rf "${to_path}"
  if [ ! -f "$from_path" ]; then
    mkdir -vp "$from_path"
  fi
  mkdir -vp "$(dirname "${to_path}")"
  ln -sT "${from_path}" "${to_path}"
  echo Mounted $(basename "${from_path}")
done

echo "Installing custom node dependencies (if any)"
for reqfile in /data/config/comfy/custom_nodes/*/requirements.txt; do
  [ -f "$reqfile" ] || continue
  node_dir="$(dirname "$reqfile")"
  echo "  -> $(basename "$node_dir")"
  pip install -q -r "$reqfile" 2>&1 | tail -1 || true
done

if [ -f "/data/config/comfy/startup.sh" ]; then
  pushd ${ROOT}
  . /data/config/comfy/startup.sh
  popd
fi

exec "$@"

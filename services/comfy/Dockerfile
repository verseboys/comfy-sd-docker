FROM pytorch/pytorch:2.14.1-cuda13.0-cudnn9-runtime

ENV DEBIAN_FRONTEND=noninteractive PIP_PREFER_BINARY=1

RUN apt-get update && apt-get install -y --no-install-recommends git \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /usr/lib/python*/EXTERNALLY-MANAGED

# 国内网络可传 build-arg：PIP_INDEX_URL（如清华 PyPI）、COMFYUI_REPO_URL（Git 镜像，需仍指向同一仓库）
ARG COMFYUI_REPO_URL=https://github.com/comfyanonymous/ComfyUI.git
ARG COMFYUI_COMMIT=a75193d3fb7218b5bc53d8be6f2542a6cbcc5def
ARG PIP_INDEX_URL=

ENV ROOT=/stable-diffusion
RUN --mount=type=cache,target=/root/.cache/pip \
  git init "${ROOT}" && \
  cd "${ROOT}" && \
  git remote add origin "${COMFYUI_REPO_URL}" && \
  git fetch --depth 1 origin "${COMFYUI_COMMIT}" && \
  git checkout --detach FETCH_HEAD && \
  if [ -n "${PIP_INDEX_URL}" ]; then \
    pip install -i "${PIP_INDEX_URL}" -r requirements.txt && \
    pip install -i "${PIP_INDEX_URL}" gitpython; \
  else \
    pip install -r requirements.txt && \
    pip install gitpython; \
  fi

WORKDIR ${ROOT}
COPY . /docker/
RUN chmod u+x /docker/entrypoint.sh && cp /docker/extra_model_paths.yaml ${ROOT}

ENV NVIDIA_VISIBLE_DEVICES=all PYTHONPATH="/stable-diffusion" CLI_ARGS=""
EXPOSE 7860

LABEL org.opencontainers.image.source="https://github.com/verseboys/comfy-sd-docker" \
      org.opencontainers.image.title="comfy-sd-docker" \
      org.opencontainers.image.description="ComfyUI 0.49.3"

HEALTHCHECK --interval=30s --timeout=8s --start-period=120s --retries=5 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:7860/system_stats', timeout=5)"

ENTRYPOINT ["/docker/entrypoint.sh"]
CMD python -u main.py --listen --port 7860 ${CLI_ARGS}

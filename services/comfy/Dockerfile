FROM pytorch/pytorch:2.3.0-cuda12.1-cudnn8-runtime

ENV DEBIAN_FRONTEND=noninteractive PIP_PREFER_BINARY=1

RUN apt-get update && apt-get install -y git && apt-get clean

# 国内网络可传 build-arg：PIP_INDEX_URL（如清华 PyPI）、COMFYUI_REPO_URL（Git 镜像，需仍指向同一仓库）
ARG COMFYUI_REPO_URL=https://github.com/comfyanonymous/ComfyUI.git
ARG PIP_INDEX_URL=

ENV ROOT=/stable-diffusion
RUN --mount=type=cache,target=/root/.cache/pip \
  git clone "${COMFYUI_REPO_URL}" "${ROOT}" && \
  cd "${ROOT}" && \
  git checkout master && \
  git reset --hard a75193d3fb7218b5bc53d8be6f2542a6cbcc5def && \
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

ENV NVIDIA_VISIBLE_DEVICES=all PYTHONPATH="${PYTHONPATH}:${PWD}" CLI_ARGS=""
EXPOSE 7860
ENTRYPOINT ["/docker/entrypoint.sh"]
CMD python -u main.py --listen --port 7860 ${CLI_ARGS}

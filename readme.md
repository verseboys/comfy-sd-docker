# ComfyUI Docker

用 Docker Compose 在本机运行 [ComfyUI](https://github.com/comfyanonymous/ComfyUI)，数据与输出与代码分离。

## 文档

- [安装说明（中文）](./doc/install.md)
- [域名访问与登录保护](./doc/domain-install.md)
- [ComfyUI 推荐插件与使用说明](./doc/comfy-plugins.md)
- [ComfyUI REST API 参考](./doc/comfy-api.md)
- [模型下载](./doc/models-download.md)
- [图片与模型对接 MinIO 对象存储](./doc/object-storage.md)
- [故障排查：报错与解决方案](./doc/troubleshooting.md)
- [版本记录](./version.md)
- Windows：将 `data` 联接到 E 盘等 — [`doc/win-junction-data.ps1`](./doc/win-junction-data.ps1)（说明见安装文档）

## 快速开始

```bash
cd comfy-sd-docker

# （可选）下载默认模型到 ./data
docker compose --profile download up --build

# ComfyUI（GPU）
docker compose --profile comfy up --build

# ComfyUI（仅 CPU）
docker compose --profile comfy-cpu up --build
```

浏览器访问 **http://127.0.0.1:7860**（端口可用环境变量 `WEBUI_PORT` 修改）。

推送 `v*` tag 后，GitHub Actions 会构建并推送私有镜像 `ghcr.io/verseboys/comfy-sd-docker:<tag>`。服务器部署见 [`deploy/up.sh`](./deploy/up.sh)，镜像名写在 `deploy/.env`（模板 [`deploy/.env.example`](./deploy/.env.example)）。

## 数据目录

| 变量 | 默认 | 容器内 |
|------|------|--------|
| `HOST_DATA_DIR` | `./data` | `/data`（模型、缓存、custom_nodes 等） |
| `HOST_OUTPUT_DIR` | `./output` | `/output`（生成结果在 `output/comfy`） |

详见 [安装说明](./doc/install.md)。

## 目录结构

```
comfy-sd-docker/
├── docker-compose.yml
├── data/              # 运行时数据（默认挂载，勿提交大文件）
├── output/            # 生成结果
├── doc/               # 中文文档
└── services/
    ├── comfy/         # ComfyUI 镜像
    └── download/      # 默认模型下载
```



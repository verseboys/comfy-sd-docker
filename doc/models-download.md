# 模型下载

模型落在宿主机 `**HOST_DATA_DIR**`（默认项目下 `./data`）下，容器内对应 `**/data**`。模型放在 `**{HOST_DATA_DIR}/models/...**` 目录结构下，详见 [安装说明](./install.md) 中「ComfyUI：checkpoints 与宿主机模型目录」与「自定义数据与输出目录」两节。

---

## 方式一：内置 `download` 服务（推荐首次）

在 `**comfy-sd-docker**` 目录执行：

```bash
docker compose --profile download up --build
```

- 容器内用 `aria2c` 按 `[services/download/links.txt](../services/download/links.txt)` 拉取文件到 `**/data/models/...**`，与脚本创建的子目录一致。
- 若已设置 `**HOST_DATA_DIR**`（如 `D:\sd-data`），文件会写到 `**{HOST_DATA_DIR}/models/...**`，而不是项目内 `./data`。
- 体积大、耗时长，需稳定网络；完成后 `**Ctrl+C**` 停止容器即可。
- 下载结束后会按 `[services/download/checksums.sha256](../services/download/checksums.sha256)` 做校验。

**当前 `links.txt` 大致包含**（以仓库内文件为准，可能随上游更新）：

v1-5-pruned-emaonly.ckpt


| 类型                | 落盘相对 `{HOST_DATA_DIR}`                             |
| ----------------- | -------------------------------------------------- |
| SD 1.5 主模型        | `models/Stable-diffusion/v1-5-pruned-emaonly.ckpt` |
| SD 1.5 Inpainting | `models/Stable-diffusion/sd-v1-5-inpainting.ckpt`  |
| VAE               | `models/VAE/vae-ft-mse-840000-ema-pruned.ckpt`     |
| GFPGAN            | `models/GFPGAN/GFPGANv1.4.pth`                     |
| RealESRGAN        | `models/RealESRGAN/RealESRGAN_x4plus.pth` 等        |
| LDSR              | `models/LDSR/project.yaml`、`model.ckpt`            |


---

## 方式二：手动下载后复制到对应目录

1. 从 **[Hugging Face](https://huggingface.co/models)**、**[Civitai](https://civitai.com/)** 等获取 `.safetensors` / `.ckpt`（遵守各站点与模型许可）。
2. 将 **Checkpoint** 放入 `**{HOST_DATA_DIR}/models/Stable-diffusion/`**。
3. 其他类型对照 `[extra_model_paths.yaml](../services/comfy/extra_model_paths.yaml)` 与 A1111 惯例，例如：


| 类型         | 目录（相对 `HOST_DATA_DIR`）     |
| ---------- | -------------------------- |
| Checkpoint | `models/Stable-diffusion/` |
| VAE        | `models/VAE/`              |
| LoRA       | `models/Lora/`             |
| ControlNet | `models/ControlNet/`       |
| Embeddings | `embeddings/`              |


无需重启 Docker 镜像；文件到位后重启或刷新 WebUI / ComfyUI 即可识别（视界面而定）。

---

## 方式三：下载 Mix Studio 的 Krea 2 基础模型

Mix Studio 的 Krea 2 图像工作流需要以下三个模型：

| 模型 | 容器内目标目录 |
| --- | --- |
| `krea2_turbo_fp8_scaled.safetensors` | `/data/models/diffusion_models/` |
| `Huihui-Qwen3-VL-4B-Instruct-abliterated-fp8_scaled.safetensors` | `/data/models/CLIPEncoder/` |
| `qwen_image_vae.safetensors` | `/data/models/VAE/` |

在 `comfy-sd-docker` 根目录执行：

```bash
docker compose --profile download-krea2 up --build
```

下载服务支持断点续传；已存在且非空的文件会自动跳过。完成后重启或刷新 ComfyUI，使其重新读取模型列表。

此命令使用项目内的 `services/download/download-krea2-models.sh`，下载地址与 Mix Studio 的依赖安装器保持一致。

服务器需要经过代理时，可以这样执行（示例代理为 `192.168.2.198:7897`）：

```bash
DOWNLOAD_PROXY=http://192.168.2.198:7897 \
HTTP_PROXY=http://192.168.2.198:7897 \
HTTPS_PROXY=http://192.168.2.198:7897 \
docker compose --profile download-krea2 up --build
```

---

## 方式四：命令行下载到正确路径（示例）

在宿主机上把 URL 与目标路径换成你的实际地址；以下为 **默认 `HOST_DATA_DIR=./data`** 且已在项目目录时的示例：

```bash
# 示例：用 curl 下载单个主模型到 Stable-diffusion 目录
mkdir -p ./data/models/Stable-diffusion
curl -L "https://huggingface.co/.../resolve/main/model.safetensors" -o ./data/models/Stable-diffusion/model.safetensors
```

PowerShell 可用 `Invoke-WebRequest -Uri ... -OutFile ...`；若使用自定义盘符目录，把 `./data` 换成你的 `**HOST_DATA_DIR**` 路径。

---

## 国内网络与失败处理

- **Hugging Face** 较慢或中断时，可尝试镜像站（如 `hf-mirror.com` 等）或代理；替换下载链接时注意路径仍应对准上表目录。
- **GitHub Releases**（如 GFPGAN、RealESRGAN 权重）失败时，同样可用代理或浏览器本机下载后再复制到对应 `models/...` 文件夹。
- 内置 `download` 任务失败时，查看容器日志定位是哪一个 URL，再改用手动下载。

---

## 相关文档

- [安装说明](./install.md)（`HOST_DATA_DIR`、Compose 命令）
- [故障排查](./troubleshooting.md)（构建与网络类问题）


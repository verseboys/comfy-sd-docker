# 安装说明

基于 Docker Compose 运行 ComfyUI，数据与输出默认挂载到本目录下的 `data/`、`output/`；也可用环境变量把宿主机任意目录映射为容器内的 `/data`、`/output`（见下文「自定义数据与输出目录」）。

## 环境要求

- **Docker** 与 **Docker Compose**（V2，命令为 `docker compose`）
- **NVIDIA GPU（推荐）**：驱动已安装，并配置 [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html)，以便使用 GPU 相关 profile
- **Windows**：建议在 WSL2 中安装 Docker Desktop，并启用 GPU 支持；在 `comfy-sd-docker` 目录下执行下文命令

## 安装步骤

1. 进入本仓库子目录：

   ```bash
   cd comfy-sd-docker
   ```

2. **（可选，首次推荐）** 下载默认模型到数据目录（默认 `./data`，若设置了 `HOST_DATA_DIR` 则写到该目录）：

   ```bash
   docker compose --profile download up --build
   ```

   完成后用 `Ctrl+C` 停止容器。体积较大、耗时较长，请保证磁盘与网络充足。更多下载方式（手动、镜像、路径说明）见 **[模型下载](./models-download.md)**。

3. 启动 ComfyUI：

   | 模式 | 命令 |
   |------|------|
   | GPU | `docker compose --profile comfy up --build` |
   | CPU（无显卡） | `docker compose --profile comfy-cpu up --build` |

4. 浏览器访问 ComfyUI：**http://127.0.0.1:7860**（若未改 `WEBUI_PORT`）。

需要通过域名访问，或要求登录后才能使用时，请先阅读 **[域名访问与登录保护](./domain-install.md)**；默认端口没有密码保护，不应直接暴露到公网。

## 故障排查

构建失败、WSL 下 GPU 启动失败、**模型已放到磁盘但界面不显示**等：**[故障排查（报错与解决方案）](./troubleshooting.md)**（含完整报错摘录与步骤；模型不显示见文中 **§3**）。

## ComfyUI：checkpoints 与宿主机模型目录

Compose 把宿主机目录 **`HOST_DATA_DIR`（默认 `./data`）挂载为容器内的 `/data`**（见 `docker-compose.yml`）。ComfyUI 使用 [`extra_model_paths.yaml`](../services/comfy/extra_model_paths.yaml)，把 **checkpoints（主模型）** 指到 **`/data/models/Stable-diffusion`**，而不是镜像内默认的 `ComfyUI/models/checkpoints/`。

因此（默认 `HOST_DATA_DIR=./data` 时）：

| 说明 | 路径 |
|------|------|
| **宿主机（应放 `.safetensors` / `.ckpt` 等）** | `{HOST_DATA_DIR}/models/Stable-diffusion/`（默认即 `data/models/Stable-diffusion/`） |
| **容器内** | `/data/models/Stable-diffusion/` |
| **ComfyUI 界面里的 Checkpoint** | 由 `extra_model_paths.yaml` 的 `a111.checkpoints` 读上述目录 |

**不要**把模型只放在容器内未挂载的 `.../models/checkpoints/`；应放在**映射到 `/data` 的宿主机目录**下的 `models/Stable-diffusion/`。

同文件中还映射了 VAE、LoRA、ControlNet 等，均在 **`/data/...`** 下，即宿主机 **`{HOST_DATA_DIR}/...`**，例如：

- VAE → `{HOST_DATA_DIR}/models/VAE/`
- LoRA → `{HOST_DATA_DIR}/models/Lora/`
- ControlNet → `{HOST_DATA_DIR}/models/ControlNet/`

若你要把 **`/data` 指到完全不同的目录树**，只需设置 `HOST_DATA_DIR`，且该目录下**仍保持与默认 `./data` 相同的子目录结构**（至少包含 `models/Stable-diffusion` 等）。若只改容器内逻辑路径，才需要改 `extra_model_paths.yaml` 并重建镜像。

**说明**：模型放在 `{HOST_DATA_DIR}/...` 后执行 `up` 即挂载进容器，**无需**单独的「加载模型」命令。

**空数据盘 / 容器里没有 `models/Stable-diffusion`**：可在宿主机手动创建 `{HOST_DATA_DIR}\models\Stable-diffusion\`；或使用本仓库中 Comfy 的 `entrypoint.sh`（启动时会对 `/data` 执行 `mkdir -p` 创建与 `extra_model_paths` 一致的目录）。修改该脚本后需执行 `docker compose build comfy` 再启动，详见 [故障排查](./troubleshooting.md) 中的 **§3.0**。

### ComfyUI 推荐插件（Manager / ControlNet 等）

扩展节点安装在 **`{HOST_DATA_DIR}/config/comfy/custom_nodes/`**，与容器内 ComfyUI 联动。建议优先安装 **ComfyUI-Manager**、**ControlNet Auxiliary Preprocessors**、**ComfyUI-Advanced-ControlNet** 等，详见 **[ComfyUI 插件说明](./comfy-plugins.md)**。

### 自定义数据与输出目录（在命令或 `.env` 中指定）

`docker compose` **没有**「在命令行单独指定卷路径」的专用开关，但 Compose 会读取**环境变量**（及项目目录下的 `.env`），用于展开 `docker-compose.yml` 中的挂载路径：

| 变量 | 默认 | 容器内挂载点 |
|------|------|----------------|
| `HOST_DATA_DIR` | `./data` | `/data`（模型、缓存、配置等均在此树下） |
| `HOST_OUTPUT_DIR` | `./output` | `/output` |

### Windows：`HOST_*` 路径与挂载（必读）

- **请优先使用正斜杠**：`D:/sd-data`，在 **`.env`、PowerShell、`$env:`** 里都这样写。`.env` 里写 `D:\sd-data` 时，反斜杠可能被当成转义，导致路径错误；PowerShell 里虽常写反斜杠，但传给 Docker 时 **`D:/sd-data` 更稳**。
- 本仓库的 `docker-compose.yml` 对数据卷使用 **long bind**（`type: bind` + `source` + `target`），避免旧版短写法 `D:/sd-data:/data` 在 Windows 上出现 **盘符冒号与卷分隔符混淆**，从而**根本没挂到你指定的 D 盘**（容器里仍像空的或只有默认 `./data`）。
- 若你曾用旧 compose 起过容器，**更新本仓库后请执行** `docker compose down` 再带环境变量 `up`，否则仍是旧容器、旧挂载。

**Linux / macOS（当前 shell 一次性指定）：**

```bash
export HOST_DATA_DIR=/path/to/your/sd-data
export HOST_OUTPUT_DIR=/path/to/your/sd-output
docker compose --profile comfy up --build
```

**Windows PowerShell：**

```powershell
$env:HOST_DATA_DIR = "D:/sd-data"
$env:HOST_OUTPUT_DIR = "D:/sd-output"
docker compose --profile comfy up --build
```

**使用项目目录下的 `.env`（与 `docker-compose.yml` 同级）：**

```env
HOST_DATA_DIR=D:/sd-data
HOST_OUTPUT_DIR=D:/sd-output
```

然后照常执行 `docker compose --profile comfy up` 即可。路径请使用 Docker Desktop 已共享的盘符；含空格的路径请加引号。

### Windows：用 Junction 把项目 `data` 联接到 `E:\sd-data`（可选）

若希望 **不写 `HOST_DATA_DIR`**，仍使用 compose 默认的 `./data:/data`，但让仓库里的 **`data` 文件夹实际落在 E 盘**，可在 Windows 上把 `data` 做成**目录联接（Junction）** 到 `E:\sd-data`（与「软链接」类似，本机盘符间通常无需管理员）。

脚本路径：**[`doc/win-junction-data.ps1`](./win-junction-data.ps1)**（默认目标 **`E:\sd-data`**，可用 `-TargetPath` 修改）。脚本内提示为**英文**，避免 Windows PowerShell 默认编码下中文乱码导致解析失败；说明仍以本文为准。

在 **`comfy-sd-docker`** 根目录执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\doc\win-junction-data.ps1
```

自定义目标目录示例：

```powershell
powershell -ExecutionPolicy Bypass -File .\doc\win-junction-data.ps1 -TargetPath "E:\sd-data"
```

- 若现有 **`data` 除 `.gitignore` 外还有文件**，脚本会报错；请先移走或加 **`-Force`**（会先把内容复制到目标盘再建联接）。  
- 若 **`data` 已是联接**，脚本会删掉联接后按当前目标重建。  
- 联接完成后，**不要再**把 `HOST_DATA_DIR` 指到另一路径，避免与 `./data` 语义重复、混淆。  
- Git 可能将 `data` 显示为联接/变更，属正常现象。

### 设置 `HOST_DATA_DIR` / `HOST_OUTPUT_DIR` 后，文件应放在哪里？

`HOST_DATA_DIR` 是**数据根**（对应容器内 `/data`），其下目录结构应与默认 `./data` 相同；**不要**只把模型散放在盘符根目录，须放在 `models\...` 等子目录中。

**示例**（逻辑路径与资源管理器中的 `D:\sd-data` 相同；环境变量里建议写 **`D:/sd-data`**）：

| 用途 | 宿主机路径 |
|------|------------|
| 主模型（Checkpoint，`.safetensors` / `.ckpt`） | `D:\sd-data\models\Stable-diffusion\` |
| VAE | `D:\sd-data\models\VAE\` |
| LoRA | `D:\sd-data\models\Lora\` |
| ControlNet | `D:\sd-data\models\ControlNet\` |
| Embeddings | `D:\sd-data\embeddings\` |
| ComfyUI 生成结果 | `D:\sd-output\comfy\` |

**通式**：把上表中的 `D:\sd-data` 换成你的 `HOST_DATA_DIR`，`D:\sd-output` 换成你的 `HOST_OUTPUT_DIR` 即可。**未设置**这两个变量时，等价于 `HOST_DATA_DIR` 为项目下的 `./data`、`HOST_OUTPUT_DIR` 为 `./output`（即 `.\data\models\Stable-diffusion\` 等）。

若目录尚不存在，可手动新建（例如 `D:\sd-data\models\Stable-diffusion`）；使用 `download` profile 时也会在数据根下创建/写入文件。

**注意**：`download` profile 会把模型下载到 **`HOST_DATA_DIR` 所指的目录**（映射为 `/data`），请保证该路径存在且可写。

### 验证 `HOST_DATA_DIR` / `HOST_OUTPUT_DIR` 是否生效

Compose 只在**当前解析配置时**能看到的变量里替换路径：PowerShell 里设的 `$env:...` **仅对当前窗口有效**；换窗口或未先 `export`/`$env:` 再执行 `docker compose`，会回退到默认值 `./data`、`./output` 或 `.env` 里的值。

**1）确认当前 shell 里变量有值（PowerShell）**

```powershell
$env:HOST_DATA_DIR
$env:HOST_OUTPUT_DIR
```

应分别输出你设置的路径（如 `D:/sd-data`）；若为空，先执行赋值再跑下面的 `docker compose`。

**2）看 Compose 展开后的挂载（推荐）**

在与 `docker-compose.yml` 同级目录、**已设置好环境变量**的同一 PowerShell 中执行：

```powershell
docker compose --profile comfy config
```

在输出里找到 **comfy** 服务下的 `volumes:`，**long bind** 应类似：

```yaml
volumes:
  - type: bind
    source: D:/sd-data
    target: /data
  - type: bind
    source: D:/sd-output
    target: /output
```

若 `source` 仍是 **`./data` 或项目下的相对路径`**，说明本次 **`HOST_*` 未生效**，请检查是否在同一终端赋值、`.env` 是否覆盖、变量名是否拼错。

也可筛 `source` 行：

```powershell
docker compose --profile comfy config | Select-String -Pattern "source:"
```

**3）容器已启动时看实际挂载**

```powershell
docker compose --profile comfy ps -q
```

取到容器 ID 后（或用 Docker Desktop 里容器名），执行：

```powershell
docker inspect <容器名或ID> --format "{{json .Mounts}}" | ConvertFrom-Json | Where-Object { $_.Destination -eq "/data" -or $_.Destination -eq "/output" }
```

`Source` 应对应为宿主机上的 `D:\sd-data`、`D:\sd-output`（或实际路径）。

**4）简单功能校验**

在 `D:\sd-data` 下新建测试文件（如 `models\Stable-diffusion\compose-mount-test.txt`），容器运行后执行：

```powershell
docker compose --profile comfy exec comfy cat /data/models/Stable-diffusion/compose-mount-test.txt
```

能读到内容即说明 **`/data` 已挂到你设的目录**。（GPU 起不来时可改用 `--profile comfy-cpu`。）

**使用 `.env` 时**：把变量写进文件后，同样执行 `docker compose config` 核对；无需在每个新 PowerShell 里重复 `$env:`，但改 `.env` 后需重新 `up` 才会让已存在容器按新配置重建（可先 `docker compose down` 再 `up`）。

## Docker Compose 常用命令

以下均在 **`comfy-sd-docker`** 目录执行（先 `cd` 到该目录）。

```bash
# 拉取/构建镜像并下载默认模型到 ./data（可选，耗时长）
docker compose --profile download up --build

# ComfyUI（GPU）— 前台运行，Ctrl+C 停止
docker compose --profile comfy up --build

# ComfyUI（GPU）— 后台运行
docker compose --profile comfy up --build -d

# ComfyUI（仅 CPU，WSL 无 GPU 等场景）
docker compose --profile comfy-cpu up --build

# 停止并删除本项目容器（不删宿主机数据目录）
docker compose down
```

**使用自定义数据目录时**（与上一节 `HOST_DATA_DIR` / `HOST_OUTPUT_DIR` 相同）：

```bash
# 示例：Linux / macOS
HOST_DATA_DIR=/path/to/sd-data HOST_OUTPUT_DIR=/path/to/sd-out docker compose --profile comfy up --build
```

```powershell
# 示例：PowerShell
$env:HOST_DATA_DIR = "D:/sd-data"; $env:HOST_OUTPUT_DIR = "D:/sd-out"; docker compose --profile comfy up --build
```

**仅重建镜像、不启动**（例如改 Dockerfile 或 build-arg 后）：

```bash
docker compose --profile comfy build --no-cache
```

**查看运行中的容器**：

```bash
docker compose ps
```

## 何时需要 `down` / 重建容器

### 从本仓库拉取了新的 `docker-compose.yml`（例如改为 long bind 挂载）

与改路径一样，需要 **先 `down` 再 `up`**，否则仍在跑旧容器、旧挂载逻辑。

### 改了 `HOST_DATA_DIR` / `HOST_OUTPUT_DIR`（或 `.env` 里的路径）

卷挂载在**创建容器时**确定，只改变量不重建，仍会沿用旧挂载。

建议：

```powershell
docker compose down
docker compose --profile comfy up --build
```

将 `comfy` 换成你实际使用的 profile（如 `comfy-cpu`）。

### 改了 Dockerfile、`entrypoint.sh` 或 Compose 的 `build` 相关配置

需要先**重新构建镜像**，再用新镜像**新建容器**，例如：

```powershell
docker compose down
docker compose build --no-cache comfy
docker compose --profile comfy up
```

也可在一条流程里带构建：`docker compose up --build`（镜像有更新时 Compose 会重建容器；若不确定可加 `--force-recreate`，视本机 Docker Compose 版本而定）。

### 仅在宿主机数据目录里新增 / 替换模型文件

**不必**删容器重建。在 ComfyUI 里点 **Refresh**，或执行 `docker compose restart comfy`（服务名与 profile 保持一致即可）。

### 关于 `docker compose down -v`

本项目数据主要在 **`HOST_DATA_DIR` 绑定的宿主机目录**（如 `D:\sd-data`），一般**不要**随意加 **`-v`** 去删命名卷，除非你明确要清理 Compose 管理的卷。bind mount 下的文件在宿主机磁盘上，`down` 默认**不会**删除它们。

## 常用配置

- **改端口**：启动前设置环境变量，例如 PowerShell：`$env:WEBUI_PORT="8080"`；Linux/macOS：`export WEBUI_PORT=8080`
- **数据与输出根目录**：`HOST_DATA_DIR`、`HOST_OUTPUT_DIR`（见「自定义数据与输出目录」）
- **生成结果**：默认 `{HOST_OUTPUT_DIR}`（ComfyUI 在 `{HOST_OUTPUT_DIR}/comfy`）

## 更多说明

- 上游参考：[AbdBarho/stable-diffusion-webui-docker](https://github.com/AbdBarho/stable-diffusion-webui-docker)
- 使用本软件生成内容须遵守 ComfyUI 及所用模型、插件的许可条款

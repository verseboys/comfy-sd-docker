# 图片与模型对接 MinIO 对象存储

本文是部署方案和操作参考，**不会自动安装 MinIO 或修改本项目服务**。本项目目前使用本地文件，不会自动上传对象，也不会自动把对象存储里的文件显示在 ComfyUI 中。

## 结论与推荐方案

MinIO 提供 S3 兼容的对象存储接口，可以保存生成图片、输入图片和模型。但对象存储不是普通文件系统，不能把 `s3://...` 直接填到 `HOST_DATA_DIR`、`HOST_OUTPUT_DIR` 或 `extra_model_paths.yaml`，也不能仅通过配置 MinIO 地址就让 ComfyUI 读取其中的模型。

推荐先采用 **本地目录运行 + 单向备份到 MinIO**：

```text
浏览器 → HTTPS + 认证 → ComfyUI → 本地模型 / 本地图片
                                      ↓ 定期复制
                                 私有 MinIO 存储桶
```

ComfyUI 仍从本地加载模型、保存和显示图片；MinIO 提供备份和跨服务器迁移。外部用户登录 ComfyUI 后，仍可通过现有界面或 `/view` 查看本地图片，**不需要 MinIO 公网地址**。如果要求浏览器直接从 MinIO 显示图片，需要额外开发服务，见下文。

| 需求 | 建议 | 是否自动生效 |
| --- | --- | --- |
| 外网查看 ComfyUI 生成结果 | 配置 HTTPS、认证和反向代理，使用界面或 `/view` | 配置域名后可用，不依赖 MinIO |
| 备份图片、模型 | 用 rclone 将本地目录复制到私有桶 | 需手动运行或自行配置定时任务 |
| 从 MinIO 恢复模型供 ComfyUI 使用 | 复制回本地对应目录，再刷新模型列表 | 不会自动下载 |
| 自建网站直接显示 MinIO 图片 | 上传完成后保存对象键，由后端鉴权并签发短期访问地址 | 需要额外开发，当前项目未实现 |

## 现有目录

以实际部署的挂载为准；下表为本项目默认配置。根目录 Compose 默认相对于项目根目录，`deploy/docker-compose.yml` 默认的 `../data`、`../output` 也指向项目根目录下的目录；`deploy/up.sh` 可通过其环境变量更改路径。可用 `docker inspect` 检查实际容器的 Mounts。自定义目录见[安装说明](./install.md)。

| 内容 | 默认宿主机目录 | 容器内位置 | 建议的对象前缀 |
| --- | --- | --- | --- |
| 保存的生成结果 | `output/comfy/` | `/output/comfy/` | `output/` |
| 上传的输入图片 | `data/config/comfy/input/` | `/data/config/comfy/input/` | `input/` |
| 模型 | `data/models/` | `/data/models/` | `models/` |
| Embeddings | `data/embeddings/` | `/data/embeddings/` | `embeddings/` |

例如 `data/models/Stable-diffusion/example.safetensors` 对应 `models/Stable-diffusion/example.safetensors` 对象。各模型分类以 [extra_model_paths.yaml](../services/comfy/extra_model_paths.yaml) 为准；下载服务也写入本地 `data/models/`，下载后需另行复制到 MinIO。临时预览、未保存的结果、插件及自定义路径不一定在上述目录中。用户工作流、配置、自定义节点和数据库也不包含在上述备份中，应另行制定备份策略。

## 方案一：备份到 MinIO

下面以 **Linux 服务器**和已有 MinIO 为例；Windows 也可使用 rclone，但路径和定时方式不同。命令在宿主机执行，不是在 ComfyUI 容器内执行。

### 1. 准备

1. 通过可信网络部署 MinIO，创建**私有**桶，例如 `comfy-assets`。准备专用凭据，只授权需要的桶和对象前缀的读写、列举权限；不要使用管理员凭据或将凭据提交到仓库。MinIO 及代理对外提供服务时应启用 HTTPS。
2. 在服务器按 [rclone 安装说明](https://rclone.org/install/)安装 rclone，运行 `rclone config` 新建名为 `minio` 的 remote：类型选 `s3`、provider 选 `Minio`，按提示填写 MinIO **S3 API endpoint**（不是管理控制台地址）、专用凭据及部署所需的 region。界面选项可能随版本变化，参考 [rclone S3 文档](https://rclone.org/s3/#minio)。保护 rclone 配置文件，仅允许运行备份的系统账户读取。
3. 确认该账户能读取本地目录且桶内权限足够。不要在命令行、脚本或日志中写入明文凭据。
4. 等待模型下载完成、工作流输出写入完成，再备份；复制过程中继续写入可能得到不一致或不完整的数据。定时备份要考虑写入完成检测、失败告警、重试和并发控制，不能假设普通定时任务自动处理这些问题。

### 2. 复制并验证

在**项目根目录**执行；以下是默认路径，设置过 `HOST_DATA_DIR` 或 `HOST_OUTPUT_DIR` 时，必须改为实际宿主机路径。先用 `--dry-run` 检查来源、目标与文件列表，确认后去掉该参数执行：

```bash
# 先预览，不会上传
rclone copy ./output/comfy minio:comfy-assets/output --dry-run -P
rclone copy ./data/models minio:comfy-assets/models --dry-run -P

# 确认后上传；目录内的内容直接进入对应前缀
rclone copy ./output/comfy minio:comfy-assets/output -P
rclone copy ./data/models minio:comfy-assets/models -P
```

如需输入图片或 embeddings，分别复制 `./data/config/comfy/input` 到 `minio:comfy-assets/input`、`./data/embeddings` 到 `minio:comfy-assets/embeddings`；目录不存在时先确认是否实际有该类数据。`copy` 跳过判断为相同的文件，**不会删除目标端多余对象，但同名变更文件可能覆盖目标对象**。不要改成 `sync`，它可能删除目标端文件；如需历史版本、误删恢复和保留期限，应在 MinIO 侧配置并验证版本管理、生命周期与备份策略。

检查命令退出状态和错误日志，确认上传完成后可校验：

```bash
rclone check ./output/comfy minio:comfy-assets/output --one-way --download
rclone check ./data/models minio:comfy-assets/models --one-way --download
```

`--one-way` 只检查本地文件在目标端是否一致，不检查桶中多余对象；`--download` 会重新读取远端数据，模型很大时耗时、流量和费用可能较高。检查期间源文件也应保持不变。若需验证输入或 embeddings，应对相应目录分别检查。确认退出码为 0、没有报错；上传中断、权限不足、磁盘或网络问题都不能视为成功。

### 3. 恢复演练

先恢复到**新的空目录**，避免覆盖现有文件；预留足够磁盘空间。以下从项目根目录执行，先确认 `./restore-test` 不存在；如果已存在，换一个未使用的目录并同步修改以下路径：

```bash
mkdir -p ./restore-test/models ./restore-test/output
rclone copy minio:comfy-assets/models ./restore-test/models -P
rclone copy minio:comfy-assets/output ./restore-test/output -P
rclone check minio:comfy-assets/models ./restore-test/models --one-way --download
rclone check minio:comfy-assets/output ./restore-test/output --one-way --download
```

核对文件、校验结果和模型许可后，在停止相关写入、确认目录及覆盖风险后，按实际情况将文件放回 `HOST_DATA_DIR/models/`、`HOST_OUTPUT_DIR/comfy/`；保留模型类型子目录。刷新界面或重启 ComfyUI 后检查模型列表，并用已知文件测试 `/view`。单靠图片文件恢复不保证恢复任务历史；历史和工作流数据需另行备份。建议定期实际演练恢复，而不是只确认桶里有文件。

`rclone copy` 不是双向同步，也不是即时上传：MinIO 中新增加的文件不会自动回到服务器；本地删除也不会自动删除桶中对象。多个服务器同时向同一对象键写入时可能互相覆盖，应明确单一写入方或使用独立前缀。

## 方案二：外网显示图片

### 使用现有 ComfyUI 访问

先按[域名访问与登录保护](./domain-install.md)配置 HTTPS、认证并关闭可绕过认证的直连端口。浏览器登录后可在 ComfyUI 中查看本地结果；API 客户端可从 `/history/{prompt_id}` 的输出中获取图片的 `filename`、`subfolder`、`type`，再请求同域的 `/view`。完整示例见该文档。

这个方案显示的是 **ComfyUI 本地可访问的文件**，不是自动浏览 MinIO。`/history` 不是图片目录列表，历史可能被清理；如果图片只存在 MinIO，需先恢复到对应本地目录，并使用已知文件信息请求 `/view`，或开发独立的资源列表。模型通过本地模型路径被加载，`/models` 返回列表，并不是通用模型下载接口。

### 自建网站直接显示 MinIO 对象

若希望图片不经过 ComfyUI 服务端、或在独立网站中展示，需要另外实现上传、资源记录和授权，建议流程：

1. 上传进程在图片**完整写入后**上传到私有桶，确认成功后将对象键、图片类型、归属用户及任务信息记录到业务数据库；失败需重试并可观测。`rclone copy` 本身不会建立这些业务记录。
2. 浏览器请求业务后端的资源列表；后端先认证用户、检查其对每个对象的访问权限，再使用权限受限的服务端凭据生成短期预签名 GET URL，或由后端鉴权后代理读取。不要让浏览器持有 MinIO 密钥，也不要允许用户指定任意桶和键后直接签名。
3. 前端将返回的 URL 用于图片展示；预签名 URL 到期后需重新向后端申请。URL 在有效期内相当于持有者令牌，不要记录到公开日志或分享给未授权者。
4. 直连时，签名使用的 HTTPS endpoint 必须能从浏览器访问，代理保留签名所需的 Host、路径和查询参数；不要签发内网地址后简单替换域名，否则签名可能失效。只读展示与 JavaScript 跨域读取的要求不同：若使用 `fetch`、Canvas 等跨域读取，按实际域名、方法和请求头配置 MinIO 或代理的 CORS，并在浏览器实测。CORS 不是访问控制。

图片可能包含隐私和工作流元数据，模型也可能受许可约束；不要将整个桶或模型目录设为匿名公开。短期 URL 不提供逐次用户身份校验；更严格的撤销或逐次鉴权需求应使用受保护的后端代理。MinIO 和 ComfyUI 的认证、网络访问、日志及备份均需分别保护。

## 不建议直接挂载对象存储目录

`rclone mount` 等 FUSE 方案可把对象存储呈现为目录，但并不等价于本地文件系统：模型大文件的随机读取、写入完成时机、缓存、重命名、网络中断及多端写入都需要验证。挂载丢失时还可能误写到底层空目录。若要尝试，应先在隔离环境验证文件语义、性能、缓存容量、挂载就绪与故障恢复，确保挂载成功后再启动 ComfyUI；不要直接替换生产中的 `/data` 或 `/output`。

## 参考

- [rclone S3 / MinIO 配置](https://rclone.org/s3/#minio)
- [rclone copy](https://rclone.org/commands/rclone_copy/) 和 [rclone check](https://rclone.org/commands/rclone_check/)
- [rclone mount](https://rclone.org/commands/rclone_mount/)
- [ComfyUI HTTP 与 WebSocket 路由](https://docs.comfy.org/development/comfyui-server/comms_routes)
- [MinIO S3 API 兼容性](https://docs.min.io/aistor/developers/s3-api-compatibility/)

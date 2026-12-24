# 域名访问与登录保护

本文是部署参考，不会自动修改当前服务。示例使用 **Linux 服务器上的 Caddy**，在 ComfyUI 前提供域名、HTTPS 和浏览器用户名密码验证。以下命令在服务器终端执行；Windows 或其他反向代理可参考相同的网络与安全要求。

## 当前项目是否支持登录？

- 本项目的 Compose 和启动脚本没有配置访问密码；默认端口映射会监听宿主机所有地址，能够访问该端口的人可能直接使用服务。
- 镜像 Dockerfile 固定的 ComfyUI 提交为 `a75193d3fb7218b5bc53d8be6f2542a6cbcc5def`。检查该版本的[启动参数](https://github.com/Comfy-Org/ComfyUI/blob/a75193d3fb7218b5bc53d8be6f2542a6cbcc5def/comfy/cli_args.py)和[用户管理代码](https://github.com/Comfy-Org/ComfyUI/blob/a75193d3fb7218b5bc53d8be6f2542a6cbcc5def/app/user_manager.py)，没有发现内置的用户名密码登录配置。`--multi-user` 是用户数据存储选项，不是密码验证或安全隔离，不能用来保护公网服务。
- 可以通过反向代理的认证实现「验证后才能访问」，但这不是 ComfyUI 自身的登录页面。示例使用浏览器弹出的 HTTP Basic Auth 登录框；API 客户端也必须提供认证信息。
- 如果实际使用的已发布镜像来自其他提交、安装了认证插件或改过启动命令，应另行核实，不能直接假定与本文一致。

**安全提示**：域名和 HTTPS 本身不等于登录保护。ComfyUI 及自定义节点可能具备读取文件、执行代码等高权限；只允许可信用户访问，保持镜像和插件更新。Basic Auth 不提供多因素认证、精细权限或可靠的逐用户数据隔离；有这些需求时应另行部署成熟的身份认证网关，或优先使用 VPN、内网访问。

## 方案与前提

```text
浏览器/API → HTTPS 域名 → Caddy 密码验证 → 127.0.0.1:7860 → ComfyUI
```

1. 已按[安装说明](./install.md)准备好服务。以下假设宿主机端口为 `7860`；若修改了 `WEBUI_PORT`，请同步替换下文的宿主机端口。
2. 拥有域名和公网服务器。例如将 `comfy.example.com` 的 DNS A 记录指向服务器公网 IPv4；仅当 IPv6 也能正确到达服务器时才配置相应 AAAA 记录。
3. 服务器及云安全组允许外部访问 TCP 80、443，且端口可供 Caddy 使用。域名需先解析生效。公网证书申请和续期需要 Caddy 可写且持久的证书数据目录；内网域名、CDN 或已有网关需要另外处理证书和转发。具体要求见 [Caddy 自动 HTTPS](https://caddyserver.com/docs/automatic-https)。
4. 按 [Caddy 官方安装指南](https://caddyserver.com/docs/install)在宿主机安装支持 `basic_auth` 的 Caddy 2.8 或更高版本，并使用官方 systemd 服务。不要与已有网站的 80/443 监听冲突；已有代理时应在其现有配置中增加受保护的站点，而不是覆盖其他站点。

## 1. 关闭 ComfyUI 直接对外的端口

**先完成此步，再开放域名入口。** 否则访问者可以绕过 Caddy，直接通过服务器 IP 和 ComfyUI 端口访问。此操作可能中断原先通过服务器 IP 直连的客户端。

使用 Compose 时，在**实际用于启动的那个** Compose 文件中，将 `comfy` 服务的端口映射：

```yaml
ports:
  - "${WEBUI_PORT:-7860}:7860"
```

改为：

```yaml
ports:
  - "127.0.0.1:${WEBUI_PORT:-7860}:7860"
```

仓库根目录 Compose 的端口位于 `x-base_service` 中，GPU 和 CPU profile 共用；服务器镜像部署则修改 `deploy/docker-compose.yml`。在相应 Compose 文件所在目录重建原服务：

```bash
# 根目录，GPU；CPU 模式将 profile 和服务名改为 comfy-cpu
docker compose --profile comfy up -d --force-recreate comfy

# 或者：在 deploy 目录，原本使用 deploy/docker-compose.yml 时
docker compose up -d --force-recreate comfy
```

如果服务器原本使用 `deploy/up.sh`（例如需要脚本中的 GPU 设备直通），不要直接切换为 Compose：应先将该脚本中 `-p "${PORT}:7860"` 改为 `-p "127.0.0.1:${PORT}:7860"`，再按原方式运行脚本重建容器；脚本会拉取镜像并替换同名容器。

只绑定回环地址仍需检查其他访问路径：例如 `deploy/up.sh` 会在网络存在时把容器接入 `mix-studio-net`，该网络的其他容器可能直接访问 ComfyUI，绕过 Caddy。确保仅可信容器可访问该网络及容器地址，并检查其他端口映射、IPv6、Docker 直连路由和防火墙规则。Docker 28.0.0 之前的版本还存在同一二层网络可能访问本机回环发布端口的问题，建议升级并从外部实测，详见 [Docker 端口发布安全说明](https://docs.docker.com/engine/network/port-publishing/)。

在服务器上检查实际映射及后端状态：

```bash
docker ps --format "table {{.Names}}\t{{.Ports}}"
curl -i http://127.0.0.1:7860/system_stats
```

应看到端口仅映射到 `127.0.0.1`，本机请求成功。在**另一台机器**尝试 `http://服务器公网IP:7860/system_stats`，应无法连接；不要仅依靠云防火墙判断 Docker 端口是否关闭。

## 2. 配置域名和密码

在服务器交互式终端生成密码哈希，按提示输入强密码（不显示输入），复制输出的完整哈希：

```bash
caddy hash-password
```

不要把明文密码写到命令行、配置文件或仓库中。使用官方 systemd 服务时，编辑 `/etc/caddy/Caddyfile`，增加以下站点；替换域名、用户名和完整哈希：

```caddyfile
comfy.example.com {
    basic_auth {
        your_username 粘贴上一步生成的完整哈希
    }

    reverse_proxy 127.0.0.1:7860
}
```

这里没有路径匹配器，认证覆盖整个站点，包括页面、REST API 和 WebSocket；`reverse_proxy` 支持 WebSocket。Caddy 默认自动申请和续期证书，并将 HTTP 重定向到 HTTPS。使用 HTTPS 登录，不要在明文 HTTP 上传送密码。Caddy 配置只保存密码哈希，但仍应限制配置文件读取权限，且确保 Caddy 服务用户能读取。

验证并加载配置：

```bash
sudo caddy validate --config /etc/caddy/Caddyfile
sudo systemctl enable --now caddy
sudo systemctl reload caddy
sudo systemctl status caddy --no-pager
```

如果已有 Caddy 服务，保留其现有站点配置，验证后重新加载即可。新增或更换密码时重新生成哈希、更新配置并重新加载；Basic Auth 的凭据可能被浏览器缓存，没有可靠的应用内退出按钮，撤销访问时应删除或更换该用户的凭据。

## 3. 验证

将域名替换为实际值，在外部机器执行：

```bash
curl -i https://comfy.example.com/
curl -i https://comfy.example.com/system_stats
curl -i https://comfy.example.com/ws
```

未提供凭据时三者都应返回 `401 Unauthorized`，而不是返回 ComfyUI 内容。然后用浏览器打开 `https://comfy.example.com`：应出现密码提示；错误密码应被拒绝，正确密码应进入界面。加载工作流并运行一次，确认生成进度、结果及 WebSocket 连接正常。

也可验证 API（curl 会交互式提示输入密码）：

```bash
curl -i -u your_username https://comfy.example.com/system_stats
```

预期认证成功后返回 ComfyUI 的系统信息。已有自动化 API 或 WebSocket 客户端必须配置 Basic Auth；无法携带认证信息的客户端需要调整或另选认证方案。不要将密码写进脚本、URL 或日志。

若出现问题：证书错误先检查 DNS、80/443 和 Caddy 日志 `journalctl -u caddy --no-pager -n 100`；`502` 检查本机 ComfyUI 端口和服务状态；没有登录提示或外部仍可直连 `7860` 时立即关闭公网入口并检查所有旁路。

## 4. 通过域名访问文件

以下示例假设已经按本文配置好域名和登录保护，域名 `comfy.example.com`、用户名 `your_username` 和文件名都需要替换。**域名不会自动变成服务器文件目录**：不能直接用 `https://域名/output/comfy/文件名` 访问宿主机目录，应通过 ComfyUI 界面或它提供的 API 访问。

### 文件存放位置

| 内容 | 默认宿主机位置 | 访问方式 |
|------|---------------|----------|
| 保存的生成结果 | `HOST_OUTPUT_DIR/comfy/`，默认为项目的 `output/comfy/` | 界面查看/保存；也可根据历史记录通过 `/view` 访问 |
| 上传的输入图片 | `HOST_DATA_DIR/config/comfy/input/`，默认为项目的 `data/config/comfy/input/` | 界面上传；也可通过 `/upload/image` 和 `/view` 访问 |
| 用户设置及工作流等数据 | `HOST_DATA_DIR/config/comfy/user/`，默认为项目的 `data/config/comfy/user/` | 使用界面或对应的 `/userdata` API |
| 模型 | `HOST_DATA_DIR/models/` 下的相应子目录 | 在 ComfyUI 中使用；模型列表可用 `/models` API 查看，不代表提供通用文件下载 |

设置过 `HOST_DATA_DIR` 或 `HOST_OUTPUT_DIR` 时，以实际挂载目录为准，详见[安装说明](./install.md)。这是本项目默认挂载和内置节点的常见情况；临时预览、未保存的结果、插件及自定义输出路径不一定存放在上述位置，临时文件也不保证长期保留。

### 在浏览器中使用

外部用户访问 `https://comfy.example.com` 并完成登录后，可以通过界面上传图片、运行工作流、查看生成结果并保存到自己的电脑；具体按钮和菜单随前端版本及节点变化。保存到服务器的结果仍在上表所示输出目录，不会因为在浏览器中显示就自动下载到客户端。

### 通过 API 查看和下载生成图片

先获取已完成任务的 `prompt_id`（提交 `/prompt` 后返回），再查询历史。以下命令使用交互式密码提示，适用于 Linux、macOS 或已安装 curl 的终端：

```bash
curl --fail -u your_username \
  'https://comfy.example.com/history/替换为实际prompt_id'
```

在返回 JSON 的 `outputs` 中找到对应节点的 `images` 列表，使用每项实际返回的 `filename`、`subfolder`、`type` 请求 `/view`。例如，某一项为 `{"filename":"ComfyUI_00001_.png","subfolder":"","type":"output"}` 时：

```bash
curl --fail -u your_username --get \
  --data-urlencode 'filename=ComfyUI_00001_.png' \
  --data-urlencode 'subfolder=' \
  --data-urlencode 'type=output' \
  -o result.png \
  'https://comfy.example.com/view'
```

成功后 `result.png` 保存在**执行 curl 的电脑**上。`subfolder` 非空时必须使用返回的实际值；`--data-urlencode` 可处理文件名中的空格等字符。浏览器中也可打开例如 `https://comfy.example.com/view?filename=ComfyUI_00001_.png&type=output`，认证后查看或保存；实际文件名和子目录需替换并进行 URL 编码。

`/history` 是任务历史，不是磁盘目录浏览器；历史可能被清理，且不同节点的输出结构可能不同。上例针对返回 `images` 信息的节点，不保证适用于所有插件或文件类型。完整调用流程可参考 [ComfyUI 上游 API 示例](https://github.com/Comfy-Org/ComfyUI/blob/a75193d3fb7218b5bc53d8be6f2542a6cbcc5def/script_examples/websockets_api_example.py)。

### 通过 API 上传图片

在客户端准备好 `input.png`，执行：

```bash
curl --fail -u your_username \
  -F 'image=@input.png' \
  'https://comfy.example.com/upload/image'
```

返回 JSON 包含实际保存的 `name`、`subfolder` 和 `type`；文件重名时服务端可能调整名称，应使用返回值。默认上传到 `input`，可在界面的相应图片节点中选择。也可用返回的名称和 `type=input` 请求 `/view`。认证、上传大小及可用格式受当前部署和节点配置限制。

### 直接管理服务器上的文件

管理员如需批量管理模型、备份输出或获取不由上述 API 提供的文件，可通过 SSH/SFTP 等受控方式访问服务器上的实际挂载目录。仅向可信管理员开放，使用独立账户和适当的文件权限；不要为了方便而把整个 `data`、`output` 或模型目录配置成无需认证的公网静态目录。通过域名登录的用户不是隔离的系统账户，持有认证信息的人可能调用相关 API 并访问共享数据。

更多接口见 [ComfyUI REST API 参考](./comfy-api.md)。如果外部请求文件返回 `401`，检查认证信息；返回 `404` 时检查文件是否仍存在、`filename`、`subfolder` 和 `type` 是否与实际输出一致。

## 参考资料

- [Caddy Basic Auth](https://caddyserver.com/docs/caddyfile/directives/basic_auth)
- [Caddy 反向代理](https://caddyserver.com/docs/caddyfile/directives/reverse_proxy)
- [Caddy systemd 服务](https://caddyserver.com/docs/running#linux-service)

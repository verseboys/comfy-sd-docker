# ComfyUI REST API 参考

本文档列出 ComfyUI 内置的所有 HTTP / WebSocket 端点，适用于本仓库 Docker 部署版本。

> **Base URL**：`http://127.0.0.1:7860`（或 `WEBUI_PORT` 映射的宿主机端口），例如 `http://127.0.0.1:7860/system_stats`。

---

## 系统

| Method | Path | 说明 |
|--------|------|------|
| GET | `/system_stats` | 系统信息：ComfyUI 版本、Python 版本、OS、GPU 设备、VRAM |
| GET | `/features` | 服务端能力 / feature flags |
| POST | `/free` | 释放显存（`unload_models`, `free_memory`） |

## 队列 & 执行

| Method | Path | 说明 |
|--------|------|------|
| GET | `/prompt` | 当前队列状态（`queue_remaining`） |
| POST | `/prompt` | 提交 workflow prompt 到执行队列 |
| GET | `/queue` | 获取 running / pending 队列项 |
| POST | `/queue` | 清空队列 `{ clear: true }` 或删除指定项 `{ delete: [ids] }` |
| POST | `/interrupt` | 中断当前正在执行的 workflow |

## 历史

| Method | Path | 说明 |
|--------|------|------|
| GET | `/history` | 执行历史（支持 `?max_items=N`） |
| GET | `/history/{prompt_id}` | 指定 prompt 的执行历史 |
| POST | `/history` | 清除历史 `{ clear: true }` 或删除 `{ delete: [ids] }` |

## 节点 & 模型

| Method | Path | 说明 |
|--------|------|------|
| GET | `/object_info` | 所有已注册节点类型定义（输入、输出、分类） |
| GET | `/object_info/{node_class}` | 单个节点类型定义 |
| GET | `/models` | 可用模型文件夹列表 |
| GET | `/models/{folder}` | 指定文件夹内的模型文件列表 |
| GET | `/embeddings` | 可用 embedding 名称列表 |

## 图片

| Method | Path | 说明 |
|--------|------|------|
| POST | `/upload/image` | 上传图片（multipart: image, subfolder, overwrite） |
| POST | `/upload/mask` | 上传遮罩图 |
| GET | `/view` | 查看/下载图片（`?filename`, `?subfolder`, `?type`） |
| GET | `/view_metadata/{folder}` | 模型文件元数据 |

## 用户数据

| Method | Path | 说明 |
|--------|------|------|
| GET | `/users` | 用户信息 |
| POST | `/users` | 创建用户（多用户模式） |
| GET | `/userdata` | 列出用户数据目录文件 |
| GET | `/userdata/{file}` | 获取用户数据文件 |
| POST | `/userdata/{file}` | 上传/更新用户数据文件 |
| DELETE | `/userdata/{file}` | 删除用户数据文件 |
| POST | `/userdata/{file}/move/{dest}` | 移动/重命名用户数据文件 |

## 其他

| Method | Path | 说明 |
|--------|------|------|
| GET | `/` | ComfyUI 主页面 |
| GET | `/extensions` | 注册了 WEB_DIRECTORY 的扩展列表 |
| GET | `/workflow_templates` | 自定义节点模板 workflow |

## WebSocket

连接地址：`ws://<host>:<port>/ws?clientId=<uuid>`

消息类型：

| Type | 说明 |
|------|------|
| `status` | 系统状态变化 |
| `execution_start` | 开始执行 prompt |
| `execution_cached` | 使用缓存结果 |
| `executing` | 节点执行中（含 node id） |
| `progress` | 步进进度（value / max） |
| `executed` | 节点输出完成 |

---

## 相关文档

- [安装说明](./install.md)
- [域名访问、登录保护与文件访问](./domain-install.md)
- [ComfyUI 插件](./comfy-plugins.md)

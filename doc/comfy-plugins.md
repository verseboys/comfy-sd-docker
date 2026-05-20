# ComfyUI 推荐插件：安装与使用说明

本文面向本仓库 **Docker 部署的 ComfyUI**（`comfy` / `comfy-cpu` profile）。插件以 **自定义节点（custom nodes）** 形式存在，**持久化在宿主机数据目录**，容器重建后仍保留。

## 插件存哪儿（宿主机）

自定义节点目录在容器内为 ComfyUI 下的 `custom_nodes`，本镜像通过 entrypoint 将其指向：

| 说明 | 容器内 | 宿主机（默认 `HOST_DATA_DIR=./data`） |
|------|--------|----------------------------------------|
| 自定义节点 | `…/custom_nodes` | `{HOST_DATA_DIR}/config/comfy/custom_nodes/` |

在资源管理器或终端中，一般对应：

`comfy-sd-docker/data/config/comfy/custom_nodes/`

**手动 git 克隆**插件时，请克隆到上述目录（或子目录，按各插件 README）。

---

## 4. 推荐安装的插件

建议优先通过 **ComfyUI Manager** 安装与更新，避免手改依赖出错。

### 4.1 ComfyUI-Manager（必备）

- **作用**：在 ComfyUI 网页里浏览、安装、更新、禁用其它自定义节点与部分依赖，**建议第一个装**。
- **仓库**：[ltdrdata/ComfyUI-Manager](https://github.com/ltdrdata/ComfyUI-Manager)

**安装方式（二选一）**

1. **Manager 界面（装好 Manager 之后）**：对已存在的节点用 Manager 更新即可；首次需先有一次手动安装。  
2. **手动克隆**（容器运行中或宿主机均可，路径见上节）：

   ```bash
   cd /data/config/comfy/custom_nodes   # 容器内 exec 进入后
   git clone https://github.com/ltdrdata/ComfyUI-Manager.git
   ```

   在 Windows 宿主机则进入 `{HOST_DATA_DIR}\config\comfy\custom_nodes` 执行同等 `git clone`。

3. **安装 Python 依赖**（必须，否则会报 `No module named 'git'` 等错误）：

   ```bash
   docker compose --profile comfy exec comfy bash -lc \
     "cd /data/config/comfy/custom_nodes/ComfyUI-Manager && pip install -r requirements.txt"
   ```

   > **注意**：新版 entrypoint 已自动扫描 `custom_nodes/*/requirements.txt` 并安装，重建镜像后此步可省略。

4. 重启 ComfyUI 容器或刷新/重启 Comfy 进程，左侧或菜单中会出现 **Manager** 相关入口（具体随版本略有差异）。

**使用说明**

- 用 Manager **Install Custom Nodes** 搜索并安装下列插件；安装后按提示 **Restart** 或重启容器。  
- 网络不佳时，可在宿主机 `custom_nodes` 下 `git clone` 对应仓库，再在 Manager 里 **Install pip requirements**（若有）。

---

### 4.2 ControlNet Preprocessors（Auxiliary Preprocessors）

- **作用**：提供 **Canny、Depth、OpenPose、Lineart** 等 **ControlNet 预处理器**节点；把**原图**直接连进 ComfyUI 即可在图内生成线稿/深度等控制信号，**不必**在外部软件里先处理再导入。  
- **常见仓库名**：[Fannovel16/comfyui_controlnet_aux](https://github.com/Fannovel16/comfyui_controlnet_aux)（社区常称 *ControlNet Auxiliary Preprocessors*；Manager 里也可按名称搜索 *controlnet aux* / *preprocessor*）。

**使用说明**

- 工作流中在 **Load Image** 后接 **Aux Preprocessor** 类节点（如 Canny、Depth、OpenPose），输出再接到 **ControlNet Apply** 与对应 **ControlNet 模型**（模型文件放在 `{HOST_DATA_DIR}/models/ControlNet/`，见 [`extra_model_paths.yaml`](../services/comfy/extra_model_paths.yaml)）。  
- 不同预处理器对显存与速度影响不同；可先选 **Canny** 或 **Lineart** 试通流程。  
- 若节点报缺模型，按该插件 README 下载 **annotator 权重**到插件指定目录（多在 `custom_nodes` 下某子目录或首次运行时自动下载）。

---

### 4.3 ComfyUI-Advanced-ControlNet

- **作用**：在标准 ControlNet 之上提供更 **细粒度** 控制（如更灵活的应用时机、多 ControlNet 组合策略等，随版本迭代功能略有增减）。  
- **仓库**：[Kosinkadink/ComfyUI-Advanced-ControlNet](https://github.com/Kosinkadink/ComfyUI-Advanced-ControlNet)

**使用说明**

- 安装后工作流中会出现带 **Advanced** 语义的 ControlNet 相关节点；可与 **4.2** 的预处理器输出配合使用。  
- 建议先掌握基础 **ControlNet** 工作流，再替换或叠加 Advanced 节点，便于对照效果。  
- 与 ComfyUI 版本强相关：若启动报错，用 Manager 更新本插件与 ComfyUI 依赖，或查看该仓库 **Issues** 与发布说明。

---

## Docker 下通用注意

- **改完 `custom_nodes` 后**：通常需要 **重启容器** 才能加载新节点：

  ```bash
  docker compose --profile comfy restart comfy
  ```

- **依赖**：部分插件需在容器内执行 `pip install -r requirements.txt`；用 Manager 的 **Install pip requirements** 较省事，否则可：

  ```bash
  docker compose --profile comfy exec comfy bash -lc "cd /data/config/comfy/custom_nodes/<插件目录> && pip install -r requirements.txt"
  ```

- **权限**：数据目录挂载自宿主机，若在 Windows 上 git 克隆的文件权限异常，可在容器内检查只读挂载或 Docker Desktop 文件共享设置（见 [故障排查](./troubleshooting.md)）。

---

## 相关文档

- [安装说明](./install.md)（ComfyUI 启动、`HOST_DATA_DIR`）  
- [模型下载](./models-download.md)（含 ControlNet 模型目录习惯）  
- 上游 ComfyUI：[ComfyUI](https://github.com/comfyanonymous/ComfyUI)

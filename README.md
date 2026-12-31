# 记忆宫殿 · 城市沙盘（Memory Palace）

> 🌐 **在线体验地址：<https://aizenhi.github.io/memory-palace/>**
> 无需安装，浏览器直接玩；数据保存在本地浏览器 IndexedDB（清除站点数据会重置为示例城市）。

**Memory Palace** is a Godot 4 project-space manager that turns your projects into a small, walkable 3D city. Every project is a building whose shape and decoration reflect its status, every dependency is a glowing road line, and every piece of knowledge can be attached to a spatial memory card for method-of-loci review. It runs as a native desktop app from source and as a single-threaded WebGL2 build on GitHub Pages.

![城市全景](docs/screenshots/01_overview_city.png)

## 玩法一览

- **市长视角**：俯视整座 40×40 的城市，点击建筑查看详情，双击聚焦；左侧按行政区、状态和关键词筛选。建筑外观随状态变化：构想是蓝图木架，推进中有塔吊与脚手架，等待外部有呼吸信号灯，等你拍板会升起橙红信标光柱，已完成挂上彩旗与金色顶饰，已暂停灰化，已归档收进档案箱。
- **新建与安置项目**：点击「新建项目」选择类型、状态、行政区与可选地块，城市会自动为它找一块空地并盖起新楼。Web 演示版还提供「灵感模板」，可一键安置成新楼，体验从想法到落地的过程。
- **详情抽屉**：查看并修改项目简介、下一步行动、状态、进度，管理记忆卡片；绑定了项目主页的项目会显示「打开项目主页」按钮（Web 版在新标签页打开公开链接）。
- **记忆漫游（Method of Loci）**：按 `R` 或点「记忆漫游」进入。镜头沿主街路线依次飞往有记忆卡的地标与建筑，先显示卡片正面提示词，翻面核对答案，再用「记得 / 模糊 / 忘了」三档评级；评级按 7 / 3 / 1 天简化间隔写回 `loci.json`。
- **依赖流线**：项目之间的依赖显示为贴地发光带，光点沿道路流动；新增或移除依赖会实时更新。

![街区低角度视图](docs/screenshots/02_scenic_angle.png)

### 快捷键

| 操作 | 按键 |
| --- | --- |
| 总览视角 / 规划俯视 / 街区近景 | `1` / `2` / `3` |
| 进入 / 退出记忆漫游 | `R` / `Esc` |
| 记忆卡片翻面 | `空格` |
| 下一站 / 上一站 | `→` / `←` |
| 平移 / 旋转 / 缩放视角 | `WASD` / `Q E` 或右键、中键拖动 / 滚轮 |
| 选择建筑 / 聚焦 | 左键 / 双击 |

![记忆漫游卡片](docs/screenshots/09_memory_roam.png)

## 本地运行（桌面版）

1. 安装 [Godot 4.8](https://godotengine.org/)（标准版即可）。
2. 用 Godot 打开本目录，或在命令行运行：

   ```sh
   godot --path . scenes/main.tscn
   ```

3. 桌面源码运行时，首次启动会把 `seed_data/` 里的种子 JSON 复制到工程根目录的 `data/`（该目录已加入 `.gitignore`，不会提交）。导出后的桌面版与 Web 版则使用 `user://data`（Web 上对应浏览器 IndexedDB）。
4. 命令行可用 `-- --data-dir=<目录>` 覆盖数据目录，优先级最高。

![新建项目对话框](docs/screenshots/08_new_project_dialog.png)

![灵感模板面板](docs/screenshots/07_discovery_inbox.png)

### 自测

```sh
godot --headless --path . -- --selftest --data-dir=<临时目录>
```

自测覆盖数据层、UPM 校验、状态映射、建筑装饰节点、字体子集字形覆盖、标签布局、记忆漫游评级写盘、相机预设、城市路网与车辆、UI 交互以及 Web 平台模拟分支。导出的 Web 版使用 `gl_compatibility`（WebGL2）渲染器，桌面版默认保持 Forward+。

## 从源码导出 Web 版

`export_presets.cfg` 已配置好 `Web` 预设：单线程（`variant/thread_support=false`）、`gl_compatibility`（项目设置 `renderer/rendering_method.web="gl_compatibility"`）、`progressive_web_app/enabled=false`，导出路径为 `build/web/index.html`。`seed_data/*.json` 通过 `include_filter` 打进 PCK，确保网页版能读取种子数据。

```sh
python tools/export_web.py --godot <Godot 4.8 可执行文件路径>
# 或手动：
godot --headless --path . --import
godot --headless --path . --export-release "Web" build/web/index.html
```

导出后把 `build/web/` 内容（`index.*`、`.nojekyll`）发布到 `gh-pages` 分支根目录即可（GitHub Pages 传统分支部署，不需要 Actions workflow）。单线程 Web 构建不需要 COOP/COEP 头。

## 数据与配置

| 文件（`seed_data/`） | 说明 |
| --- | --- |
| `projects.json` | 16 个示例项目：3 个地标 + 游戏 / 工具 / 学习 / 内容四区建筑，覆盖 7 种状态、12 条依赖与 6 个公开 GitHub 主页链接 |
| `loci.json` | 7 张通用记忆卡片（桩点法、单词联想、间隔重复、算法要点、三幕节奏等），均可自由增删改 |
| `sources.json` | 外部数据源配置：桌面版本地目录扫描（`local_dir`）与 Orca 事项只读同步（`orca`），公开版默认关闭且不绑定任何本机路径 |
| `shot_discoveries.json` | 通用在线灵感模板（截图与 Web 演示使用） |

**桌面专属能力（可选开启）**：本地目录扫描与 Orca 同步只对桌面版有意义。想使用时，把自己的扫描根填进 `sources.json` 的 `local_dir.roots` 并打开 `enabled` / `scan_on_start`；需要只读同步本地 Orca 事项时把 `orca.enabled` 设为 `true` 并配置 `match_rules` 关键词。Web 版会自动跳过这两项能力，并隐藏「打开文件夹 / 一键启动 / Godot 打开」等本机动作按钮，只保留网页可用的「打开项目主页」。

**存储位置**：Web 版数据存于浏览器 IndexedDB（`user://data`），刷新页面后仍保留；清除浏览器站点数据会恢复为 `seed_data/` 示例数据。桌面源码版写入工程 `data/`；桌面导出包写入系统用户数据目录。所有写盘采用先写 `.tmp` 再改名的原子写，并保留失败回滚。

## 目录结构

```text
assets/fonts/        内嵌 Noto Sans SC 字体子集（Regular / Medium / Bold，覆盖 GB2312 6763 字）
docs/screenshots/    README 使用的界面截图
scenes/              主场景
scripts/core/        数据模型、存取、注册表、状态与城市配置
scripts/adapters/    本地目录扫描与 Orca 只读适配器
scripts/world/       程序化建筑、城市、标签、相机与车辆
scripts/modes/       记忆漫游模式
scripts/ui/          字体入口与主界面
seed_data/           公开种子数据
tests/fixtures/      脱敏 Orca 样例（不进入 Web PCK）
tools/               字体子集构建、Web 导出与公开安全检查脚本
```

## 第三方授权

- 代码：MIT License，见 [LICENSE](LICENSE)。
- 字体：[Noto Sans SC](https://fonts.google.com/noto/specimen/Noto+Sans+SC)（Google / Adobe），SIL Open Font License 1.1，许可证全文见 [`assets/fonts/OFL-NotoSansSC.txt`](assets/fonts/OFL-NotoSansSC.txt)。本仓库内嵌的是用 `tools/build_fonts.py` 生成的静态子集（覆盖 GB2312 全部 6763 个汉字、工程源码与种子数据中出现的全部非 ASCII 字符及常用标点），以确保 Web 版不依赖系统字体也能完整显示中文。

## 公开安全检查

改动种子数据、文案或截图后，可运行隐私门禁脚本确认仓库文本与导出的 Web PCK 均不含敏感词、本机路径或真实内部标识：

```sh
python tools/check_public_safety.py --pck build/web/index.pck --report reports/safety_scan.txt
```

![详情面板](docs/screenshots/05_selected_detail.png)

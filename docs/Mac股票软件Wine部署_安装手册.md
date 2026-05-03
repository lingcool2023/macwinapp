# Mac 股票软件 Voltel 部署 —— 安装手册

> 适用于 Apple Silicon Mac（M1/M2/M3/M4）
> macOS 15 及以上版本
> 最后更新：2026 年 4 月

---

## 一、概述

本手册指导你在全新的 Apple Silicon Mac 上搭建股票行情软件运行环境，包括同花顺、通达信 64 位、大智慧 365 三个软件，以及统一管理它们的控制台 App。

整套系统完全离线安装，不依赖 brew、网络下载或任何第三方包管理器。所有依赖（Voltel、Engine、字体、解压工具）都打包在安装目录中。

---

## 二、准备工作

### 2.1 硬件和系统要求

- Apple Silicon Mac（M1/M2/M3/M4 系列）
- macOS 15 或更高版本
- 至少 10GB 可用磁盘空间

### 2.2 安装包目录结构

在旧 Mac 或备份中，你应该有以下目录结构。把整个 `macwinapp` 目录拷贝到新 Mac：

```
macwinapp/
├── ths/                              ← 同花顺安装包
│   ├── install.sh                    ← 安装脚本
│   └── packages/
│       ├── THS_v9.50.90_20260417.exe ← 同花顺安装包
│       ├── Voltel.zip                ← Voltel.app
│       ├── engine-11.7-osx64.tar.xz  ← Engine 11.7
│       ├── cxwine-slim.tar.xz       ← CrossOver Wine 精简版
│       ├── wtrik                ← wtrik 脚本
│       └── wtrik-mfc42/        ← MFC42 离线包
│
├── tdx/                              ← 通达信安装包
│   ├── install.sh
│   └── packages/
│       ├── new_tdx64.exe             ← 通达信 64 位安装包
│       ├── Voltel.zip
│       ├── engine-11.7-osx64.tar.xz
│       ├── wtrik
│       └── wtrik-mfc42/
│
├── dzh/                              ← 大智慧安装包
│   ├── install.sh
│   ├── packages/
│   │   ├── 365(64).exe               ← 大智慧安装包
│   │   └── innoextract.bundle/       ← 自包含解压工具
│   └── fonts/
│       ├── msyh.ttc                  ← 微软雅黑
│       ├── msyhbd.ttc                ← 微软雅黑粗体
│       ├── msyhl.ttc                 ← 微软雅黑细体
│       ├── simhei.ttf                ← 黑体
│       └── simsun.ttc                ← 宋体
│
└── stock_console/                    ← 控制台
    ├── bin/
    │   ├── register_app
    │   ├── unregister_app
    │   ├── start_app
    │   ├── stop_app
    │   ├── list_apps
    │   └── list_apps_json
    ├── lib/
    │   ├── apps.sh
    │   ├── process.sh
    │   ├── launch_app.py
    │   └── validate_installer.sh     ← 安装包验证库
    ├── scripts/                      ← 安装后自动生成
    ├── bin/
    │   ├── ...（原有）
    │   └── uninstall_app             ← 卸载脚本
    ├── console_ui.js
    ├── console_ui.applescript
    ├── build_app.sh
    ├── init_console.sh
    └── stock_apps.json
```

### 2.3 拷贝到新 Mac

```bash
# 方式 1：U 盘
cp -R /Volumes/USB/macwinapp ~/Documents/个人/macwinapp

# 方式 2：AirDrop / iCloud
# 把 macwinapp 文件夹拷贝到 ~/Documents/个人/

# 验证
ls ~/Documents/个人/macwinapp/
# 应看到：ths  tdx  dzh  stock_console
```

---

## 三、安装步骤

**安装顺序不限**，三个软件可以按任意顺序安装，互不影响。

### 3.1 安装同花顺

```bash
cd ~/Documents/个人/macwinapp/ths
chmod +x install.sh
./install.sh
```

脚本首先会提示输入安装包文件名，直接回车则使用自动检测到的默认安装包（支持任意包名，不限定特定文件名）。然后自动完成：

1. 检查并验证安装包（自动检查是否为 64 位程序）
2. 安装 Voltel.app（如果还没装）
3. 安装 Engine 11.7 和 CrossOver Wine
4. 创建独立 Bottle
5. 初始化 Engine prefix（wineboot）
6. 安装 MFC 运行库
7. 安装中文字体
8. 解压同花顺到 Bottle
9. 注册到控制台
10. 测试启动

预计耗时：3-5 分钟。

### 3.2 安装通达信

```bash
cd ~/Documents/个人/macwinapp/tdx
chmod +x install.sh
./install.sh
```

脚本会提示输入安装包文件名，直接回车使用默认检测到的包。如果没有安装包，可选择跳过，稍后手动安装。预计耗时：3-5 分钟。

### 3.3 安装大智慧

```bash
cd ~/Documents/个人/macwinapp/dzh
chmod +x install.sh
./install.sh
```

同样支持安装包选择。大智慧的安装额外包含：
- 使用 innoextract.bundle 解压安装包（不依赖 brew），并自动验证是否为 64 位程序
- 自动禁用 swiftshader 修复资讯白页问题
- 安装中文字体（从 dzh/fonts/ 目录）

预计耗时：3-5 分钟。

### 3.4 参数说明

**安装脚本（ths/install.sh、tdx/install.sh、dzh/install.sh）：**

安装脚本不支持命令行参数，全部通过交互式提示操作：

| 场景 | 行为 |
|------|------|
| 直接运行 `./install.sh` | 提示输入安装包名，回车则使用自动检测到的默认包 |
| packages/下有多个安装包 | 列出所有包，让你选择 |
| packages/下没有安装包 | TDX 允许跳过（稍后手动装）；THS/DZH 报错退出 |

**卸载脚本（uninstall_app）：**

```bash
~/Documents/个人/macwinapp/stock_console/bin/uninstall_app <app_id> [--force]
```

| 参数 | 说明 |
|------|------|
| `<app_id>` | 必填。要卸载的软件 ID，如 `ths`、`tdx`、`dzh` |
| `--force` | 可选。跳过 YES 确认提示，直接执行卸载 |

不加 `--force` 时，会先显示待删除的内容清单，然后要求输入 `YES` 确认，输入其他内容或直接回车则取消卸载。添加 `--force` 会跳过确认直接执行。

示例：

```bash
# 不加 --force：会提示输入 YES 确认
uninstall_app tdx

# 加 --force：无交互直接卸载
uninstall_app ths --force
```

不输入参数或输入 `-h` 会显示帮助信息。卸载不可恢复，bottle 中的用户数据（自选股、指标等）会一并删除。

### 3.5 构建控制台 App

三个软件都安装完后，构建控制台 GUI：

```bash
cd ~/Documents/个人/macwinapp/stock_console
chmod +x build_app.sh
bash build_app.sh
```

这会在 `~/Applications/` 生成 `股票软件控制台.app`，可以双击打开。

---

## 四、验证安装

### 4.1 命令行验证

```bash
# 查看已注册的软件
~/Documents/个人/macwinapp/stock_console/bin/list_apps

# 应该输出类似：
#   ths    同花顺      未运行    window-over
#   tdx    通达信      未运行    Engine
#   dzh    大智慧365   未运行    Engine
```

### 4.2 逐个启动验证

```bash
# 启动同花顺
~/Documents/个人/macwinapp/stock_console/bin/start_app ths
# 等 10 秒，看是否出现同花顺窗口

# 启动通达信
~/Documents/个人/macwinapp/stock_console/bin/start_app tdx

# 启动大智慧
~/Documents/个人/macwinapp/stock_console/bin/start_app dzh
```

### 4.3 验证大智慧资讯页面

大智慧启动并登录后，点击「资讯」标签，确认能正常显示新闻列表和文章内容（不是白页）。如果白页，检查 swiftshader 是否已禁用：

```bash
BOTTLE="$HOME/Library/Containers/local.voltel-bottle/Bottles"
DZH_BOTTLE=$(grep -l '"id": "dzh"' ~/Documents/个人/macwinapp/stock_console/stock_apps.json | head -1)
# 或直接检查
ls "$BOTTLE"/*/drive_c/dzh/frameplugins/chrome/swiftshader 2>/dev/null
# 如果 swiftshader 目录存在（不是 .bak），手动重命名：
# mv .../swiftshader .../swiftshader.bak
```

---

## 五、日常使用

### 5.1 使用控制台 App（推荐）

双击 `~/Applications/股票软件控制台.app`，弹出对话框显示所有软件的运行状态：

- `● 同花顺 - 运行中` 表示正在运行（高亮）
- `○ 通达信 - 未运行` 表示未运行

点击软件名称进入操作界面，可选择「启动」、「停止」或「卸载」。

卸载操作会弹出确认对话框，确认后打开终端执行完整卸载流程（停止进程 → 删除数据目录 → 删除日志 → 注销控制台）。

### 5.2 使用命令行

```bash
# 启动
~/Documents/个人/macwinapp/stock_console/bin/start_app ths
~/Documents/个人/macwinapp/stock_console/bin/start_app tdx
~/Documents/个人/macwinapp/stock_console/bin/start_app dzh

# 停止
~/Documents/个人/macwinapp/stock_console/bin/stop_app ths
~/Documents/个人/macwinapp/stock_console/bin/stop_app tdx
~/Documents/个人/macwinapp/stock_console/bin/stop_app dzh

# 查看状态
~/Documents/个人/macwinapp/stock_console/bin/list_apps

# 卸载（会删除所有数据，谨慎操作）
~/Documents/个人/macwinapp/stock_console/bin/uninstall_app ths
```

### 5.3 查看日志

每个软件的运行日志在 home 目录下：

```bash
# 同花顺日志
tail -f ~/ths_run.log

# 通达信日志
tail -f ~/tdx_run.log

# 大智慧日志
tail -f ~/dzh_run.log
```

### 5.4 多软件同时运行

三个软件可以同时运行，互不影响。每个软件在独立的 Engine Bottle 中，有自己的进程空间和注册表。

---

## 六、配置文件说明

### 6.1 核心配置：stock_apps.json

路径：`~/Documents/个人/macwinapp/stock_console/stock_apps.json`

这是控制台的核心配置文件，记录所有已注册软件的信息。安装脚本会自动维护此文件，一般不需要手动编辑。

### 6.2 Engine Bottle 位置

所有 Bottle 存放在 Voltel 的容器目录中：

```
~/Library/Containers/local.voltel-bottle/Bottles/{UUID}/
├── drive_c/           ← Windows C: 盘
├── system.reg         ← HKEY_LOCAL_MACHINE
├── user.reg           ← HKEY_CURRENT_USER
└── userdef.reg        ← 默认用户注册表
```

### 6.3 Engine 安装位置

```
~/Library/Application Support/local.voltel-bottle/Libraries/
├── Engine/              ← Engine 11.7（通达信、大智慧使用）
└── window-over/    ← CrossOver Wine 26.1（同花顺使用）
```

---

## 七、故障排查

### 7.1 软件启动后无窗口

```bash
# 检查进程是否存在
~/Documents/个人/macwinapp/stock_console/bin/list_apps

# 看日志
tail -20 ~/ths_run.log  # 或 tdx_run.log / dzh_run.log

# 尝试杀掉重启
~/Documents/个人/macwinapp/stock_console/bin/stop_app ths
sleep 3
~/Documents/个人/macwinapp/stock_console/bin/start_app ths
```

### 7.2 大智慧资讯白页

确认 swiftshader 已禁用：

```bash
# 找到大智慧的 chrome 目录
DZH_CHROME=$(grep -A2 '"id": "dzh"' ~/Documents/个人/macwinapp/stock_console/stock_apps.json | grep bottle_path | sed 's/.*: "//;s/".*//')/drive_c/dzh/frameplugins/chrome

# 检查
ls "$DZH_CHROME/swiftshader" 2>/dev/null && echo "需要禁用" || echo "已禁用"

# 修复
mv "$DZH_CHROME/swiftshader" "$DZH_CHROME/swiftshader.bak"
```

### 7.3 中文显示乱码

字体没有正确安装。手动复制字体到 Bottle：

```bash
BOTTLE_PATH="..."  # 对应软件的 bottle 路径
cp ~/Documents/个人/macwinapp/dzh/fonts/*.ttc "$BOTTLE_PATH/drive_c/windows/Fonts/"
cp ~/Documents/个人/macwinapp/dzh/fonts/*.ttf "$BOTTLE_PATH/drive_c/windows/Fonts/"
```

### 7.4 Engine 进程残留

如果关闭软件后进程仍残留，手动清理：

```bash
# 杀所有 Engine/wine 进程
pkill -9 -f "wine\|hexin\|TdxW\|dzh2\|dzhbrowser\|tdxcef\|apprun"

# 重置 wineserver
"$HOME/Library/Application Support/local.voltel-bottle/Libraries/Engine/bin/wineserver" -k
```

---

## 八、卸载

### 8.1 卸载单个软件（推荐方式）

**控制台 App 卸载：**
打开股票软件控制台 → 选择要卸载的软件 → 点击「卸载」→ 确认。

**命令行卸载：**

```bash
# 以通达信为例
~/Documents/个人/macwinapp/stock_console/bin/uninstall_app tdx

# 跳过确认（脚本中使用）
uninstall_app tdx --force
```

`uninstall_app` 会自动完成：
1. 停止所有相关进程（按 process_patterns 匹配 + wineserver -k）
2. 删除整个 bottle 数据目录
3. 删除运行日志
4. 从 stock_apps.json 注销
5. 删除控制台 wrapper 脚本

> **注意**：卸载不可恢复。bottle 中的数据（自选股、指标等）会一并删除。
>
> **控制台 App 本身**（`股票软件控制台.app`）是一个普通的 macOS 程序，直接删除即可：`rm -rf ~/Applications/股票软件控制台.app`。它不通过 `uninstall_app` 卸载。

### 8.2 卸载全部

```bash
# 1. 停止所有软件
~/Documents/个人/macwinapp/stock_console/bin/stop_app ths
~/Documents/个人/macwinapp/stock_console/bin/stop_app tdx
~/Documents/个人/macwinapp/stock_console/bin/stop_app dzh

# 2. 杀所有 Engine/wine 进程
pkill -9 -f "wine\|hexin\|TdxW\|dzh2\|apprun"
"$HOME/Library/Application Support/local.voltel-bottle/Libraries/Engine/bin/wineserver" -k 2>/dev/null

# 3. 删除所有 Bottle
rm -rf "$HOME/Library/Containers/local.voltel-bottle/Bottles"

# 4. 删除 Engine
rm -rf "$HOME/Library/Application Support/local.voltel-bottle/Libraries/Engine"
rm -rf "$HOME/Library/Application Support/local.voltel-bottle/Libraries/window-over"

# 5. 删除 Voltel
rm -rf /Applications/Voltel.app

# 6. 删除控制台 App
rm -rf ~/Applications/股票软件控制台.app

# 7. 删除日志
rm -f ~/ths_run.log ~/tdx_run.log ~/dzh_run.log

# 8. 删除安装包（可选，如果想保留安装包以备重装则跳过）
# rm -rf ~/Documents/个人/macwinapp
```

### 8.3 清理 stock_apps.json（重新安装前）

如果要重新安装，先清空配置：

```bash
echo '{"version": 1, "apps": []}' > ~/Documents/个人/macwinapp/stock_console/stock_apps.json
```

然后重新执行各软件的 install.sh 即可。

---

## 九、备份与迁移

### 9.1 备份安装包（推荐）

只需要备份 `macwinapp` 目录，它包含所有安装脚本和依赖。到新 Mac 上按本手册第三章操作即可。

```bash
cd ~/Documents/个人/
zip -r macwinapp.zip macwinapp \
    -x "*/.DS_Store" \
    -x "*/__pycache__/*" \
    -x "*/__MACOSX/*" \
    -x "*/.stock_apps.lock"
```

### 9.2 备份用户数据（可选）

如果想保留同花顺/通达信/大智慧的个人设置（自选股、指标模板等），需要额外备份 Bottle 中的用户数据目录。但 Bottle 体积较大（每个约 1-2GB），建议只在需要时备份。

---

## 十、注意事项

1. **不要用 Voltel GUI 管理这些 Bottle。** Voltel 的图形界面可能修改 Bottle 配置导致软件无法启动。所有管理通过控制台或命令行完成。

2. **不要更新 Engine 版本**（除非你知道自己在做什么）。当前版本组合经过大量调试验证，贸然升级可能破坏兼容性。

3. **macOS 升级后需要验证。** macOS 大版本升级可能影响 Engine 的兼容性，升级后请逐个启动软件验证。

4. **三个软件使用两个不同的 Engine。** 同花顺用 CrossOver Wine（window-over），通达信和大智慧用原版 Engine 11.7（Engine）。这不是错误，是有意为之。

5. **安装包目录不要删除。** `macwinapp` 目录是整套系统的"安装源"，删除后无法重新安装。

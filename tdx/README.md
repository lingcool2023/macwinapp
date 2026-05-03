# 通达信 Mac 离线安装指南

适用环境：**Apple M 系列芯片 + macOS 15+**

---

## 目录结构

```
tdx/
├── install.sh
├── README.md
├── packages/
│   ├── Voltel.zip                        # Voltel 2.3.5
│   ├── engine-11.7-osx64.tar.xz      # Engine 11.7
│   ├── cabextract.bundle/                # cabextract arm64 离线 bundle
│   ├── new_tdx64.exe 或任意包名.exe      # 通达信安装包（可选）
│   └── wtrik-mfc42/
│       └── vcrun6/
│           ├── VC6RedistSetup_deu.exe
│           └── vcredist.exe
└── fonts/
    ├── msyh.ttc                          # 微软雅黑
    ├── msyhbd.ttc                        # 微软雅黑 Bold
    ├── msyhl.ttc                         # 微软雅黑 Light
    ├── simhei.ttf                        # 黑体
    └── simsun.ttc                        # 宋体
```

---

## 自动安装

```bash
cd ~/Documents/个人/macwinapp/tdx
chmod +x install.sh
./install.sh
```

脚本会提示输入安装包文件名（可直接回车使用默认检测到的包），然后自动完成：

1. 检查并验证安装包（自动解包检查是否为 64 位程序）
2. 安装 Voltel 到 /Applications（如已装则跳过）
3. 安装 Engine 11.7 到 Engine/（如已装则跳过）
4. 创建 TDX bottle
5. 用 cabextract.bundle 离线解压 VC6RedistSetup_deu.exe 安装 mfc42 运行库
6. 调起通达信安装向导（**需要手动点下一步完成**，如有安装包）
7. 安装并注册中文字体
8. 注册到股票软件控制台

全程无需网络，不依赖 brew、cabextract、wtrik 等外部工具。

如果 packages/ 下没有安装包，脚本会跳过通达信安装步骤。装好 Voltel 和 Engine 后，你可以后续手动安装：

```bash
cp <安装包> "$BOTTLE_PATH/drive_c/"
WINEPREFIX="$BOTTLE_PATH" "$ENGINE_BIN" "C:\\<安装包>"
```

---

## 启动通达信

```bash
~/tdx_start.sh
```

或通过股票软件控制台启动。

启动参数已经配置好（`--disable-gpu --no-sandbox --disable-software-rasterizer --in-process-gpu`），资讯页面应正常显示。

---

## 关闭通达信

```bash
~/tdx_kill.sh
```

或通过股票软件控制台停止。

---

## 卸载通达信

方法一（推荐）：通过股票软件控制台 → 选择通达信 → 卸载 → 确认。

方法二（命令行）：

```bash
cd ~/Documents/个人/macwinapp/stock_console
bin/uninstall_app tdx
```

---

## 常见问题

### 资讯页面白页
启动参数可能被覆盖了，检查 `~/tdx_start.sh` 里的参数完整性：
```
--disable-gpu --no-sandbox --disable-software-rasterizer --in-process-gpu
```

### 中文显示为方块
重新运行 install.sh，或手动注册字体。

### 通达信启动后闪退
确认 mfc42 已正确安装。也可以重新运行 install.sh（脚本会跳过已装部分）。

---

## 与同花顺共存

如果同时安装了同花顺（`ths/install.sh`）：

- 两个软件各自用独立的 bottle（TDX vs THS）
- 两个软件用不同的 Engine：
  - 通达信 → `Engine/` (原装 Engine 11.7)
  - 同花顺 → `window-over/` (CrossOver Wine)
- 无论先装哪个都不会冲突
- 可以**同时运行**

---

## 技术说明

### 为什么替换 WhiskyEngine？
Whisky 内置 Wine 7.7 不支持通达信 V7.73 所需的 WinRT API，导致启动崩溃。替换为 Wine 11.7 后解决。

### 为什么资讯页面需要特殊启动参数？
通达信资讯模块使用 CEF（Chromium）渲染，Wine + Apple Silicon 下 GPU 渲染管道不兼容，需禁用 GPU 改用进程内渲染。

### 为什么需要 mfc42？
通达信部分模块依赖 MFC 4.2 运行库（MFC42.DLL），Wine 默认不包含。

---

## 测试环境

- 硬件：Apple M3 Pro
- 系统：macOS 15.7.5
- Voltel（原 Whisky）：2.3.5
- Wine 11.7（Gcenx 构建）
- 通达信：金融终端 V7.73（64位）

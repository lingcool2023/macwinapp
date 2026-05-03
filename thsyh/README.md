# 同花顺远航版 Mac 离线安装指南

适用环境：**Apple M 系列芯片 + macOS 15+**

> 普通版同花顺装在 `ths/`，通达信装在 `tdx/`，三者互相独立、可以同时安装与运行。
> 远航版调试笔记见 `docs/thsyh_debug.md`。

---

## 远航版与普通版的差异

| | 普通版同花顺 (`ths`) | 远航版 (`thsyh`) |
|---|---|---|
| 主程序 | `hexin.exe` (Win32 / 老版 .NET) | `happ.exe` (.NET 5 + WPF) |
| UI 渲染 | hexin 自带 + CEF webview | WPF + WindowsFormsHost + CefSharp WinForms |
| 浏览器引擎 | CEF 84 | CEF 95 (`CefSharp.HxBrowserSubprocess`) |
| ICU 处理 | `INVARIANT=1` 跳过 ICU | `USENLS=1`（INVARIANT 会让远航版卡死） |
| WINEDLLOVERRIDES | 禁 `mscoree=d;mshtml=d` | 不能禁（远航版需要 .NET） |
| 安装包 | `THS_v9.50.90_*.exe` | `THS_hevo_gc_11.8.1.8.exe` (Hevo 自研框架) |
| Bottle | `Whisky.app` 框架下的 THS 池 | 同框架下独立的 `THS_Yuanhang` 池 |

---

## 目录结构

```
thsyh/
├── install.sh                          # 自动化安装脚本
├── README.md                           # 本文件
├── packages/                           # 安装资源
│   ├── Voltel.zip                      # Voltel (Whisky 衍生 bottle 管理 GUI)
│   ├── engine-11.7-osx64.tar.xz        # Engine 11.7（创建 bottle 用）
│   ├── cxwine-slim.tar.xz              # CrossOver Wine（远航版运行时）
│   ├── wtrik                           # 辅助脚本
│   └── THS_hevo_gc_11.8.1.8.exe        # 同花顺远航版安装包（必选 .exe，自动检测）
├── fonts/
│   ├── msyh.ttc                        # 微软雅黑
│   └── simsun.ttc                      # 宋体
├── windows_diag.ps1                    # Windows 端窗口/进程对照采集脚本
└── windows_diag_enhanced.ps1           # 增强版（含 hwnd 链）
```

---

## 自动安装

```bash
cd ~/Documents/个人/macwinapp/thsyh
chmod +x install.sh
./install.sh
```

脚本流程：

1. 系统检查（要求 Apple Silicon）
2. 选择安装包（`packages/` 下所有 `*.exe`，默认选第一个）
3. 验证安装包（PE 头检查；远航版是 32-bit PE32）
4. 安装 Voltel（`/Applications/Voltel.app`，已有则跳过）
5. 安装 Engine 11.7 + CrossOver Wine（`~/Library/Application Support/local.voltel-bottle/Libraries/`，已有则跳过）
6. 创建 `THS_Yuanhang` bottle
7. 初始化 wineprefix（禁 Gecko/Mono 自动安装弹窗）
8. 安装中文字体（msyh, simsun）
9. **调起远航版 GUI 安装向导**（需要你手动点"下一步"完成；不要勾"立即运行"）
10. 自动定位 `happ.exe` 路径
11. 禁用 ICU DLL（避免 .NET 5 ICU 数据加载失败崩溃）
12. 修改 wine-mono 注册表为 10.4.1
13. **应用渲染兼容修复**（关闭 WPF 硬件加速、强制 OpenGL renderer、Wine 版本设 win10）
14. 注册到 stock_console，生成 `ths_yuanhang_start.sh` / `ths_yuanhang_stop.sh`

---

## 手动步骤说明

### 安装向导

脚本会调起 Hevo Setup 向导。在向导里：

- 按默认路径安装即可（默认 `C:\同花顺远航版\bin\happ.exe`）
- 安装完成后**不要勾选"立即运行"**
- 点"完成"关闭向导

### 启动

```bash
~/Documents/个人/macwinapp/stock_console/scripts/ths_yuanhang_start.sh
```

或通过股票软件控制台启动。

首次启动需要 5-15 秒：登录窗口出现 → 输账号密码 → 主界面 → 切到任意子页（资讯/个股/沪深京/...）。

### 关闭

```bash
~/Documents/个人/macwinapp/stock_console/scripts/ths_yuanhang_stop.sh
```

### 卸载

通过股票软件控制台 → 选择"同花顺远航版" → 卸载，或者：

```bash
~/Documents/个人/macwinapp/stock_console/bin/uninstall_app ths_yuanhang
# 完全移除 bottle (~3 GB)、日志、wrapper、注册项
```

---

## 常见问题

### 启动卡在登录后，进度条到头但不进主界面

如果你 macOS 开了系统级 HTTP/HTTPS/SOCKS 代理（`scutil --proxy` 显示有 `HTTPProxy: 127.0.0.1`），但代理服务（ClashX/Surge 等）没在跑或拦截 SSL 时坏了同花顺的认证 → **启动代理服务**或**先把系统代理关掉**再启动远航版。

错误码 `0xFFFFFF9C` 的"认证网络连接失败"常见就是这个原因。

### 资讯页 / 委托管理页白屏

理论上 `install.sh` 已经把所有修复做了。如果还白：

```bash
# 1. 确认 stock_apps.json 中 ths_yuanhang 的 args 包含 --in-process-gpu 和 --use-gl=swiftshader
# 2. 确认 Wine 注册表三项
WINEPREFIX="$(plutil -p ~/Library/Containers/com.isaacmarovitz.Whisky/Bottles/*/Metadata.plist 2>/dev/null | awk '/THS_Yuanhang/{found=1} found && /^"path"/{print; exit}')"
# 3. 重新跑 apply_render_fixes 函数（在 install.sh 里）
```

详细诊断与修复机理见 `docs/thsyh_debug.md`。

### 启动时报 ICU 加载错误

`install.sh` 的 `disable_icu_dlls` 没成功。手动执行：

```bash
BOT="$HOME/Library/Containers/com.isaacmarovitz.Whisky/Bottles/<your-uuid>"
for sysdir in system32 syswow64; do
  for dll in icu.dll icuin.dll icuuc.dll; do
    [ -f "$BOT/drive_c/windows/$sysdir/$dll" ] && mv "$BOT/drive_c/windows/$sysdir/$dll" "$BOT/drive_c/windows/$sysdir/$dll.disabled"
  done
done
```

### 弹出 Wine Gecko 安装窗

进入"交易"菜单时常见。直接点"取消"，不要安装。

- 远航版的"委托管理"对话框用 htmlayout（`transaction/htmlayout.dll`）渲染，不依赖 IE
- 安装 Gecko 是 ~100 MB 下载并且会引入新的渲染问题

### 真正下单功能 (xiadan) 不可用

**已知不可修。** `transaction/xiadan.exe` 是单独的 32 位 PE，依赖 `hexin → CreateProcess → xiadan` 的父子进程 IPC 认证，再加上 xiadan 自己的 CEF GPU 在 Apple Silicon + CrossOver Wine 下无法初始化。

替代：券商 App / 网页交易 / 同花顺手机 App。远航版的行情/资讯/自选/选股/查询都正常使用。

---

## 与普通版同花顺、通达信共存

三者各自用独立 bottle、独立 .NET runtime、独立 CEF 进程：

```bash
~/Documents/个人/macwinapp/stock_console/scripts/ths_start.sh           # 普通版同花顺
~/Documents/个人/macwinapp/stock_console/scripts/ths_yuanhang_start.sh  # 远航版
~/Documents/个人/macwinapp/stock_console/scripts/tdx_start.sh           # 通达信
```

可以同时运行。`stop_app` 只杀对应 app 的 bottle 内进程，不影响其他 app。

---

## 技术说明

详见 `docs/thsyh_debug.md`。要点：

- **资讯页白屏的根因**：CEF 95 的 GPU process 与 browser process 之间的 frame IPC transfer 在 Wine winemac.drv 下损坏，frame 没合成到 `Chrome_RenderWidgetHostHWND` 的 surface。修复方式：`--in-process-gpu` 让 GPU 跑在 browser 进程内，绕开 IPC。
- **登录页白屏的根因**：WPF 在 .NET 5 + Wine 下硬件加速渲染挂掉。修复：注册表 `HKCU\Software\Microsoft\Avalon.Graphics\DisableHWAcceleration=1`。
- **ICU 加载崩溃**：.NET 5 检测到 system32 里有 ICU dll 时会尝试加载其数据文件，Wine 下加载失败 → abort。修复：把 dll 改名 `.disabled` + 设 `DOTNET_SYSTEM_GLOBALIZATION_USENLS=1`。

---

## 测试环境

- 硬件：Apple M3 Pro
- 系统：macOS 15.x
- Voltel：2.3.5
- Engine 11.7 (Gcenx 构建) + CrossOver Wine 26.x
- 同花顺远航版：11.8.1.8 (Hevo 自研框架)
- .NET 5 self-contained (`bin/SystemCore5.0/`)

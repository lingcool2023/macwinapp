# 同花顺 Mac 离线安装指南

适用环境：**Apple M 系列芯片 + macOS 15+**

---

## 目录结构

安装前请确保目录结构如下：

```
ths/
├── install.sh
├── README.md
├── packages/
│   ├── Voltel.zip                     # Voltel 2.3.5
│   ├── engine-11.7-osx64.tar.xz   # Engine 11.7（创建 bottle 用）
│   ├── cxwine-slim.tar.xz             # CrossOver Wine（同花顺运行时）
│   ├── wtrik                     # wtrik 脚本
│   └── THS_v9.50.90_20260417.exe 或任意包名.exe  # 同花顺安装包
└── fonts/
    ├── msyh.ttc                       # 微软雅黑
    └── simsun.ttc                     # 宋体
```

---

## 自动安装

```bash
cd ~/Documents/个人/macwinapp/ths
chmod +x install.sh
./install.sh
```

脚本会提示输入安装包文件名（可直接回车使用默认检测到的包），然后自动完成：
1. 检查并验证安装包（自动检查是否为 64 位程序）
2. 安装 Voltel 到 /Applications（如已装则跳过）
3. 安装 Engine 11.7 到 Engine/（如已装则跳过）
4. 解压 CrossOver Wine 到 window-over/
5. 创建 THS bottle
6. 调起同花顺安装向导（**需要手动点下一步完成**）
7. 禁用 ICU DLL（避免 .NET Core 崩溃）
8. 修改 wine-mono 注册表为 10.4.1
9. 安装并注册中文字体
10. 注册到股票软件控制台

---

## 手动步骤

### 安装同花顺

脚本会自动启动同花顺安装向导。在向导里：
- 按默认路径安装（默认 `C:\thsnewbottle\同花顺`）
- **安装完成后不要勾选"立即运行"**
- 关闭向导

### 启动同花顺

```bash
~/ths_start.sh
```

或通过股票软件控制台启动。

首次启动等待 10-15 秒，登录窗口会出现。

### 关闭同花顺

```bash
~/ths_kill.sh
```

或通过股票软件控制台停止。

关闭时会询问是否同时关闭 wineserver：
- **选 y**：彻底清理所有 wine 相关进程（如果有僵尸窗口残留）
- **选 n**：只关同花顺，通达信不受影响

### 卸载同花顺

方法一（推荐）：通过股票软件控制台 → 选择同花顺 → 卸载 → 确认。

方法二（命令行）：

```bash
cd ~/Documents/个人/macwinapp/stock_console
bin/uninstall_app ths
```

---

## 常见问题

### 启动后无反应或窗口不显示
```bash
tail ~/ths_run.log
```
检查日志里有无错误。如果看到 `Could not load ICU` 错误，说明 ICU DLL 禁用失败，重新运行 install.sh。

### 登录后主界面空白
CEF 缓存坏了，清理一下：
```bash
~/ths_kill.sh  # 选 y 彻底关闭
rm -rf "$HOME/Library/Containers/com.isaacmarovitz.Voltel/Bottles/<bottle>/drive_c/thsnewbottle/同花顺/cef84/Cache"
rm -rf "$HOME/Library/Containers/com.isaacmarovitz.Voltel/Bottles/<bottle>/drive_c/thsnewbottle/同花顺/cef84/GPUCache"
~/ths_start.sh
```

### 中文显示为方块
字体未正确注册。重新运行 install.sh 即可（脚本会 skip 已装的步骤，只补字体）。

### 下单功能无法使用
同花顺的 xiadan.exe（下单程序）在 Engine 下有 C++ 异常无法运行，这是已知限制。建议使用券商独立客户端或网页版下单。

### 同花顺关了但还有残留窗口
```bash
~/ths_kill.sh
# 选 y 彻底清理
```
如果还有，打开"活动监视器"搜索 `hexin` 或 `wine`，手动强制退出。

---

## 与通达信共存

如果同时安装了通达信（`tdx/install.sh`）：

- 两个软件各自用独立的 bottle（THS vs TDX）
- 两个软件用不同的 Engine：
  - 同花顺 → `window-over/` (CrossOver Wine)
  - 通达信 → `Engine/` (原装 Engine 11.7)
- 无论先装哪个都不会冲突
- 可以**同时运行**

启动顺序：
```bash
~/ths_start.sh    # 启动同花顺
~/tdx_start.sh    # 启动通达信（不影响同花顺）
```

---

## 技术说明

### 为什么要两个 Engine？
同花顺主进程 hexin.exe 使用 .NET Core，在原装 Engine 11.7 下有 CriticalSection 同步 bug 导致启动死锁。CrossOver 的 Engine 11.0+ 修复了这个。

通达信反而需要原装 Engine 11.7，因为 CrossOver Wine 启动通达信的 CEF 子进程有问题（资讯页白页）。

### 为什么要禁用 ICU DLL？
.NET Core 5.0 检测到 Windows system32 里的 ICU DLL 时会尝试加载其数据文件，Engine 下加载失败导致 abort。禁用后 .NET Core 走 Invariant 模式不依赖 ICU。

### 为什么要改 wine-mono 注册表？
CrossOver Wine 自带 wine-mono-10.4.1，如果注册表里指向其他版本会找不到 mono 库。

### CEF 启动参数的作用
同花顺的 webview（行情资讯）用 CEF（Chromium Embedded Framework）渲染，Engine + Apple Silicon 下 GPU 渲染管道不兼容，需要禁用 GPU 并强制进程内渲染。

---

## 测试环境

- 硬件：Apple M3 Pro
- 系统：macOS 15.7.5
- Voltel：2.3.5
- Engine 11.7（Gcenx 构建） + CrossOver Wine 26.1
- 同花顺：v9.50.90（2026-04-17）

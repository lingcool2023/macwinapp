# 同花顺期货通 Mac 离线安装指南

适用环境：**Apple M 系列芯片 + macOS 15+**

本目录用于安装和运行 **同花顺期货通**，与普通同花顺、同花顺远航版、通达信使用独立 bottle，互不覆盖。

## 目录结构

安装前请确保目录结构如下：

```text
ths_qht/
├── install.sh
├── README.md
├── packages/
│   ├── Voltel.zip
│   ├── engine-11.7-osx64.tar.xz
│   ├── cxwine-slim.tar.xz
│   ├── wtrik
│   └── Newhsetup_gwxz4.39.1.2.exe
└── fonts/
    ├── msyh.ttc
    └── simsun.ttc
```

## 安装

```bash
cd /Users/a0002918/Documents/个人/macwinapp/ths_qht
chmod +x install.sh
./install.sh
```

脚本会自动完成：

1. 检查期货通安装包。
2. 安装或复用 Voltel、Engine 11.7、CrossOver Wine。
3. 创建独立 bottle：`THS_QHT`。
4. 启动期货通安装向导，需要在 GUI 中手动完成安装。
5. 注册中文字体。
6. 自动发现主程序并注册到股票软件控制台。

安装向导中建议使用默认路径：`C:\同花顺期货通`。安装完成页如果有“立即运行”，建议不要勾选，先让脚本完成注册。

## 启动和停止

通过股票软件控制台启动，或直接运行：

```bash
/Users/a0002918/Documents/个人/macwinapp/stock_console/scripts/ths_qht_start.sh
```

停止：

```bash
/Users/a0002918/Documents/个人/macwinapp/stock_console/scripts/ths_qht_stop.sh
```

当前验证可用的主程序是：

```text
C:\同花顺期货通\bin\happ.exe
```

登录、主界面、资讯页面已验证正常。

## 卸载

推荐通过股票软件控制台选择“同花顺期货通”卸载。

命令行卸载：

```bash
cd /Users/a0002918/Documents/个人/macwinapp/stock_console
bin/uninstall_app ths_qht
```

卸载脚本会按 `ths_qht` 的独立 bottle 和 exe 安装目录精确停止进程，然后删除整个 bottle、运行日志、控制台注册项和启动/停止 wrapper。

## 常见问题

### 启动后无反应

查看日志：

```bash
tail -160 /Users/a0002918/ths_qht_run.log
```

### 登录页或资讯页白屏

期货通使用 .NET 6 + CefSharp。当前可用配置沿用远航版的 CEF CPU/SwiftShader 参数，并使用：

```text
DOTNET_EnableWriteXorExecute=0
DOTNET_SYSTEM_GLOBALIZATION_USENLS=1
```

不要把普通同花顺的 `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` 用到期货通安装器或运行时，否则 Hevo/.NET 6 安装向导可能因 culture 初始化失败退出。

### 控制台状态串到普通同花顺

`ths_qht` 已注册为独立 app id，并通过完整 Windows exe 路径和安装目录判断进程。正常情况下启动期货通只会显示 `ths_qht` 运行中，不会把普通 `ths` 或远航版标为运行中。

## 技术记录

- 安装包：`Newhsetup_gwxz4.39.1.2.exe`
- ProductId：`HevoFuturePro`
- 默认安装路径：`C:\同花顺期货通`
- bottle 名称：`THS_QHT`
- app id：`ths_qht`
- 主程序：`C:\同花顺期货通\bin\happ.exe`
- 辅助程序：`hexinlauncher.exe`、`StockTradeApp.exe`、`CefSharp.BrowserSubprocess.exe`
- Wine：`window-over/` CrossOver Wine
- 实测：登录、主界面、资讯页面正常

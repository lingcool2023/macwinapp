# 大智慧 365 Mac 离线安装指南

适用环境：**Apple M 系列芯片 + macOS 15+**

---

## 目录结构

```
dzh/
├── install.sh
├── README.md
├── packages/
│   ├── Voltel.zip                     # Voltel 2.3.5
│   ├── engine-11.7-osx64.tar.xz   # Engine 11.7
│   ├── innoextract.bundle/            # innoextract arm64 离线 bundle
│   └── 365(64).exe 或任意包名.exe     # 大智慧 365 安装包
└── fonts/
    ├── msyh.ttc                       # 微软雅黑
    ├── msyhbd.ttc                     # 微软雅黑 Bold
    ├── msyhl.ttc                      # 微软雅黑 Light
    ├── simhei.ttf                     # 黑体
    └── simsun.ttc                     # 宋体
```

---

## 自动安装

```bash
cd ~/Documents/个人/macwinapp/dzh
chmod +x install.sh
./install.sh
```

脚本会提示输入安装包文件名（可直接回车使用默认检测到的包），然后自动完成：

1. 检查并验证安装包（自动解包检查是否为 64 位程序）
2. 安装 Voltel 到 /Applications（如已装则跳过）
3. 安装 Engine 11.7（如已装则跳过）
4. 用 innoextract.bundle 离线解压安装包
5. 创建 DZH bottle
6. 初始化 Engine prefix
7. 部署大智慧到 bottle
8. 修复 chromium 白页问题（禁用 swiftshader）
9. 安装并注册中文字体
10. 注册到股票软件控制台
11. 测试启动

全程无需网络，不依赖 brew 等外部工具。

---

## 启动大智慧

```bash
~/Documents/个人/macwinapp/stock_console/bin/start_app dzh
```

或通过股票软件控制台启动。

---

## 关闭大智慧

```bash
~/Documents/个人/macwinapp/stock_console/bin/stop_app dzh
```

或通过股票软件控制台停止。

---

## 卸载大智慧

方法一（推荐）：通过股票软件控制台 → 选择大智慧365 → 卸载 → 确认。

方法二（命令行）：

```bash
cd ~/Documents/个人/macwinapp/stock_console
bin/uninstall_app dzh
```

---

## 常见问题

### 资讯页面白页
swiftshader 未正确禁用。重新运行 install.sh 即可修复。

### 中文显示为方块
重新运行 install.sh（脚本会跳过已装部分，只补字体）。

### 安装后启动闪退
检查日志：
```bash
tail -20 ~/dzh_run.log
```
如果日志显示缺少依赖，重新运行 install.sh。

---

## 与同花顺/通达信共存

大智慧使用独立的 Engine/ 和独立的 DZH bottle，与其他软件互不冲突，可以同时运行。

---

## 技术说明

### 为什么用 innoextract 而不是 Wine 运行安装程序？
大智慧的安装包是 InnoSetup 格式，innoextract 可以直接解压提取文件，无需启动 Wine GUI 安装向导，实现全自动静默安装。

### 为什么禁用 swiftshader？
swiftshader 是 Chromium 的软件渲染后端，在 Wine + Apple Silicon 下渲染异常导致资讯页面白页。禁用后 Chromium 改用 ANGLE 库走 D3D→Wine→Metal 路径。

---

## 测试环境

- 硬件：Apple M3 Pro
- 系统：macOS 15.7.5
- Voltel：2.3.5
- Engine 11.7（Gcenx 构建）
- 大智慧 365：64位

# 同花顺远航版 (thsyh) Wine 调试记录

最近更新：2026-05-03

## 结论速览

| 问题 | 状态 | 修复 |
|---|---|---|
| 登录窗口白屏 | ✅ 已修 | `Avalon.Graphics\DisableHWAcceleration=1` |
| 登录后 .NET ICU 崩溃 | ✅ 已修 | `DOTNET_SYSTEM_GLOBALIZATION_USENLS=1` |
| 资讯页 / 委托管理白屏（CEF child HWND 无内容） | ✅ 已修 | `--in-process-gpu` + `--use-gl=swiftshader` 全套软件渲染 |
| `transaction/xiadan.exe` 真实下单功能 | ❌ 已知不可修 | 见 memory `ths_xiadan_cef_gpu` |

## 当前稳定运行配置

`stock_console/stock_apps.json` 里 `ths_yuanhang` 的最终配置：

```json
"args": [
  "--no-sandbox",
  "--in-process-gpu",
  "--disable-gpu",
  "--disable-gpu-compositing",
  "--disable-software-rasterizer",
  "--disable-accelerated-2d-canvas",
  "--use-gl=swiftshader"
],
"env": {
  "DOTNET_EnableWriteXorExecute": "0",
  "DOTNET_SYSTEM_GLOBALIZATION_USENLS": "1"
}
```

Wine 注册表（`install.sh` 的 `apply_render_fixes` 自动写入）：

```
HKCU\Software\Wine                       Version          = "win10"
HKCU\Software\Microsoft\Avalon.Graphics  DisableHWAcceleration = 1
HKCU\Software\Wine\Direct3D              renderer         = "gl"
```

ICU DLL 必须改名（`install.sh` 的 `disable_icu_dlls` 处理）：`system32` 与 `syswow64` 下的 `icu*.dll` 改成 `*.disabled`，否则 .NET 5 启动崩溃。

## 资讯页白屏的根因

经过完整诊断（`enum_windows`、`printwin_test`、`strip_transparent`、CEF DevTools Protocol），结论是：

1. **CEF 内部渲染完全正常** — DevTools `Page.captureScreenshot` 截到的是正常资讯页，`document.readyState=complete`，body 有 19 个 children、3013 字符；`Page.startScreencast` 也能拿到 frame。
2. **Wine winemac.drv 的子窗口合成是好的** — `test_noredir.exe` 的双子窗口（一个带 `WS_EX_NOREDIRECTIONBITMAP`，一个对照）都能正常显示蓝色 + 白字。
3. **hwnd 树完整且和 Windows 上一致** — `HwndWrapper[happ] → WindowsForms10.Window.8 → CefBrowserWindow → Chrome_WidgetWin_0 → Chrome_RenderWidgetHostHWND ("Chrome Legacy Window", `WS_EX_TRANSPARENT`)`。
4. 但 `Chrome_RenderWidgetHostHWND` 的 surface 是空的：移除 `WS_EX_TRANSPARENT` 后，资讯区从"白色（露父背景）"变成"黑色（hwnd 自身空）"，证明 **CEF 没把 frame 推到这个 hwnd**。
5. 加 `--disable-direct-composition --disable-gpu-compositing` 也没修复 → 不是 DComp 问题。

最终是**复制普通版同花顺（id=ths）已知 work 的全套参数**——`--in-process-gpu` + 全套软件渲染——直接修好了。

机理：Wine 下 GPU process（即使走 ANGLE → wined3d → OpenGL，能跑 WebGL）和 browser process 之间的 IPC frame transfer 出问题，frame 没合成到 hwnd surface。`--in-process-gpu` 让 GPU 跑在 browser 进程内，避开 IPC，问题消失。

## 当前 bottle 与运行时

```
bottle:    /Users/a0002918/Library/Containers/com.isaacmarovitz.Whisky/Bottles/2D71E071-A7A6-416F-81F0-6BDD2F4642DB
wineloader: /Users/a0002918/Library/Application Support/local.voltel-bottle/Libraries/window-over/bin/wineloader
exe:       C:\同花顺远航版\bin\happ.exe          (.NET 5 + WPF + CefSharp WinForms)
```

主进程：`happ.exe`（32 位 .NET 5 PE32）。CEF 子进程类型：`gpu-process`、`renderer`（多个）、`utility (storage / network)`。

## 已尝试但无效的方案（避免重复踩坑）

详细列表见 git 历史里的 `thsyh/DEBUG_NOTES.md`（已删除）；要点：

- **不要**只加 `--disable-gpu`、`--disable-gpu-compositing`、`--use-gl=swiftshader` 子集——必须配合 `--in-process-gpu`，否则 IPC frame transfer 仍然挂掉。
- **不要**只 patch `CefSharp.WinForms.dll` 把 `SetAsChild` → `SetAsWindowless`——会立即崩溃（minidump 一堆），因为 `ChromiumWebBrowser` 的 OSR 路径不只是一行 IL 改动。
- **不要**用 `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`（普通版同花顺用）——会让远航版 happ.exe CPU 100%、点击/输入卡死。用 `USENLS=1` 替代。
- **不要**在 `WINEDLLOVERRIDES` 里禁 `mscoree=d`（普通版同花顺禁了）——远航版需要 .NET，禁 mscoree 直接破坏启动。
- **不要**禁用 ICU 用 `INVARIANT=1`——配合 `disable_icu_dlls()`（改名 .disabled）+ `USENLS=1` 比较温和。
- **不要**用 `vulkan` 作为 wined3d renderer——资讯区会变黑且 CPU 高，比 `gl` 更差。
- **不要**用虚拟桌面 (`explorer /desktop=...`)——主体黑屏，比直接窗口更差。
- **不要**用原装 Engine 11.7 (`/Engine/bin/wine`) 跑远航版——Engine 11.7 的 .NET CriticalSection 同步 bug 会死锁；CrossOver Wine 的 `window-over/bin/wineloader` 修了。

## 已知限制

- **下单功能 (`transaction/xiadan.exe`)**：`xiadan` 是单独的 32 位 PE，启动后期望 hexin 通过 `CreateProcess` 直接 spawn 并通过 IPC 父子关系传 token；任何 launcher 包装都会破坏 IPC 认证。Apple Silicon + CrossOver Wine 下 `xiadan` 自己的 CEF GPU 上下文也会创建失败（`eglCreateContext` 链 ANGLE → D3D11 → Vulkan → MoltenVK → Metal 太长）。**结论：在这台机器上不能下单**，建议改用券商手机 App / 网页版。`enum_windows` 看到的若干 `WineConsoleClass [C:\同花顺远航版\transaction\xiadan.exe]` 残留就是这个失败的副作用，可以忽略。
- **首次进入交易菜单**会弹一个 Wine Gecko 安装弹窗（IE/mshtml 缺失），点"取消"即可。"委托管理"对话框本身（用 htmlayout 渲染）是正常的；继续用其他证券客户端下单不影响远航版的行情/资讯/选股。

## 调试时常用命令

```bash
# 启动 / 停止
~/Documents/个人/macwinapp/stock_console/scripts/ths_yuanhang_start.sh
~/Documents/个人/macwinapp/stock_console/scripts/ths_yuanhang_stop.sh

# 看进程
ps -axww -o pid,%cpu,command | grep -E 'happ|CefSharp|HxBrowser|wineloader|wineserver' | grep -v grep

# 看运行日志
tail -200 ~/ths_yuanhang_run.log | grep -vE 'fixme:font:opentype|fixme:thread:NtQueryInformationThread|fixme:process:NtQueryInformationProcess|cxcompatdb:compatdb_init|GetFileVersionInfoExW|EtwEventSetInformation|opentype_decode_namerecord'

# 加 DevTools 时的额外参数（仅诊断时用）
# args 里追加: "--remote-debugging-port=9222", "--enable-logging", "--v=1"
# 然后:
curl -s http://127.0.0.1:9222/json | python3 -m json.tool

# 关键 Wine 注册表自查
WINEPREFIX="/Users/.../Bottles/2D71E071-.../user.reg"
grep -nE 'Avalon.Graphics|DisableHWAcceleration|Wine\\\\Direct3D|"renderer"|"Version"' "$WINEPREFIX"
```

## 历史备注

旧 bottle（`6EAADECC-028F-4527-BFBA-579D46FF29C3` 是普通版 `ths`，`C9A5B99E-0DCD-47D0-BD8B-5647BD9C3CE0` 是远航版的旧实例）已不存在；当前远航版 bottle 为 `2D71E071-A7A6-416F-81F0-6BDD2F4642DB`，是 2026-05-03 干净重装的。

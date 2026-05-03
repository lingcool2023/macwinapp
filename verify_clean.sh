#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== 检查 Voltel 相关 ==="
for path in \
    "/Applications/Voltel.app" \
    "/Applications/Whisky.app" \
    "$HOME/Library/Containers/local.voltel-bottle" \
    "$HOME/Library/Containers/com.isaacmarovitz.Whisky" \
    "$HOME/Library/Application Support/local.voltel-bottle" \
    "$HOME/Library/Application Support/com.isaacmarovitz.Whisky" \
    "$HOME/ths_start.sh" \
    "$HOME/ths_kill.sh" \
    "$HOME/ths_yuanhang_run.log" \
    "$HOME/ths_qht_run.log" \
    "$HOME/tdx_start.sh" \
    "$HOME/tdx_kill.sh" \
    "$HOME/dzh_run.log" \
    "$SCRIPT_DIR/stock_console/stock_apps.json"; do
    if [ -e "$path" ]; then
        echo "  ⚠ 残留: $path"
    else
        echo "  ✓ 干净: $(basename "$path")"
    fi
done

echo ""
echo "=== 检查进程 ==="
PROC_RE="wine|hexin|HxExternal|happ|CefSharp|StockTradeApp|hxperformance|hxdaemonprocess|HevoInstall|TdxW|tdxcef|dzh2|dzhbrowser|DZHLogin"
if ! PS_OUT=$(ps aux 2>/dev/null); then
    echo "  ⚠ 无法读取进程列表（ps 被系统权限限制）"
elif echo "$PS_OUT" | grep -iE "$PROC_RE" | grep -v grep | awk '{print $2, $11}' | grep -q .; then
    echo "$PS_OUT" | grep -iE "$PROC_RE" | grep -v grep | awk '{print "  ⚠", $2, $11}'
else
    echo "  ✓ 无 wine 相关进程"
fi

echo ""
echo "=== 检查 ths 包完整性 ==="
THS_DIR="$SCRIPT_DIR/ths"
for f in "install.sh" "README.md" "packages/Voltel.zip" "packages/engine-11.7-osx64.tar.xz" \
         "packages/cxwine-slim.tar.xz" "packages/wtrik" "packages/THS_v9.50.90_20260417.exe" \
         "fonts/msyh.ttc" "fonts/msyhbd.ttc" "fonts/msyhl.ttc" "fonts/simhei.ttf" "fonts/simsun.ttc"; do
    if [ -f "$THS_DIR/$f" ]; then
        SIZE=$(ls -lh "$THS_DIR/$f" | awk '{print $5}')
        echo "  ✓ $f ($SIZE)"
    else
        echo "  ⚠ 缺失: $f"
    fi
done

echo ""
echo "=== 检查 thsyh 包完整性 ==="
THSYH_DIR="$SCRIPT_DIR/thsyh"
for f in "install.sh" "README.md" "packages/Voltel.zip" "packages/engine-11.7-osx64.tar.xz" \
         "packages/cxwine-slim.tar.xz" "packages/wtrik" "packages/THS_hevo_gc_11.8.1.8.exe" \
         "fonts/msyh.ttc" "fonts/msyhbd.ttc" "fonts/msyhl.ttc" "fonts/simhei.ttf" "fonts/simsun.ttc"; do
    if [ -f "$THSYH_DIR/$f" ]; then
        SIZE=$(ls -lh "$THSYH_DIR/$f" | awk '{print $5}')
        echo "  ✓ $f ($SIZE)"
    else
        echo "  ⚠ 缺失: $f"
    fi
done

echo ""
echo "=== 检查 ths_qht 包完整性 ==="
THS_QHT_DIR="$SCRIPT_DIR/ths_qht"
for f in "install.sh" "README.md" "packages/Voltel.zip" "packages/engine-11.7-osx64.tar.xz" \
         "packages/cxwine-slim.tar.xz" "packages/wtrik" "packages/Newhsetup_gwxz4.39.1.2.exe" \
         "fonts/msyh.ttc" "fonts/msyhbd.ttc" "fonts/msyhl.ttc" "fonts/simhei.ttf" "fonts/simsun.ttc"; do
    if [ -f "$THS_QHT_DIR/$f" ]; then
        SIZE=$(ls -lh "$THS_QHT_DIR/$f" | awk '{print $5}')
        echo "  ✓ $f ($SIZE)"
    else
        echo "  ⚠ 缺失: $f"
    fi
done

echo ""
echo "=== 检查 tdx 包完整性 ==="
TDX_DIR="$SCRIPT_DIR/tdx"
for f in "install.sh" "README.md" "packages/Voltel.zip" "packages/engine-11.7-osx64.tar.xz" \
         "packages/wtrik" "packages/wtrik-mfc42/vcrun6/VC6RedistSetup_deu.exe" \
         "packages/wtrik-mfc42/vcrun6/vcredist.exe" "packages/new_tdx64.exe" \
         "fonts/msyh.ttc" "fonts/msyhbd.ttc" "fonts/msyhl.ttc" "fonts/simhei.ttf" "fonts/simsun.ttc"; do
    if [ -f "$TDX_DIR/$f" ]; then
        SIZE=$(ls -lh "$TDX_DIR/$f" | awk '{print $5}')
        echo "  ✓ $f ($SIZE)"
    else
        echo "  ⚠ 缺失: $f"
    fi
done

echo ""
echo "=== 检查 dzh 包完整性 ==="
DZH_DIR="$SCRIPT_DIR/dzh"
for f in "install.sh" "packages/Voltel.zip" "packages/engine-11.7-osx64.tar.xz" \
         "packages/365(64).exe" "packages/innoextract.bundle/innoextract" \
         "packages/innoextract.bundle/bin/innoextract" \
         "fonts/msyh.ttc" "fonts/msyhbd.ttc" "fonts/msyhl.ttc" "fonts/simhei.ttf" "fonts/simsun.ttc"; do
    if [ -f "$DZH_DIR/$f" ]; then
        SIZE=$(ls -lh "$DZH_DIR/$f" | awk '{print $5}')
        echo "  ✓ $f ($SIZE)"
    else
        echo "  ⚠ 缺失: $f"
    fi
done

echo ""
echo "=== 检查 stock_console 完整性 ==="
SC_DIR="$SCRIPT_DIR/stock_console"
for f in "console_ui.js" "build_app.sh" "init_console.sh" \
         "bin/register_app" "bin/unregister_app" "bin/start_app" "bin/stop_app" \
         "bin/list_apps" "bin/list_apps_json" \
         "bin/uninstall_app" "lib/apps.sh" "lib/process.sh" "lib/launch_app.py" \
         "lib/validate_installer.sh"; do
    if [ -f "$SC_DIR/$f" ]; then
        echo "  ✓ $f"
    else
        echo "  ⚠ 缺失: $f"
    fi
done

echo ""
echo "=== 总结 ==="
echo "  ths: $(du -sh "$SCRIPT_DIR/ths" 2>/dev/null | cut -f1)"
echo "  thsyh: $(du -sh "$SCRIPT_DIR/thsyh" 2>/dev/null | cut -f1)"
echo "  ths_qht: $(du -sh "$SCRIPT_DIR/ths_qht" 2>/dev/null | cut -f1)"
echo "  tdx: $(du -sh "$SCRIPT_DIR/tdx" 2>/dev/null | cut -f1)"
echo "  dzh: $(du -sh "$SCRIPT_DIR/dzh" 2>/dev/null | cut -f1)"
echo "  stock_console: $(du -sh "$SCRIPT_DIR/stock_console" 2>/dev/null | cut -f1)"
echo "  总计: $(du -sh "$SCRIPT_DIR" 2>/dev/null | cut -f1)"

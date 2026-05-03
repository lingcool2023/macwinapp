#!/bin/bash
# ========================================================
# 股票软件环境完全清理脚本
# 功能：
#   - 杀所有 Engine 进程
#   - 可选备份 Bottles 用户数据
#   - 删除所有 Voltel bottles / Wine / Voltel.app
#   - 清理 ~/ 下调试脚本和日志
#   - 清理 stock_console 运行态配置
#   - 清理控制台 App 和 wtrik 缓存
# ========================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ""
echo "============================================"
echo "  ⚠️  此脚本会删除："
echo "     - 所有 Voltel bottles（THS/THS_Yuanhang/THS_QHT/TDX/DZH/DWZQ 等）"
echo "     - Voltel 应用本身和所有数据（包括 window-over）"
echo "     - ~/ 下所有 {ths,ths_yuanhang,ths_qht,tdx,dzh,dwzq,stock}_*.sh / *.log"
echo "     - ~/ 下调试期间产生的脚本和报告（quick_install_*, debug_*, test_*, diagnose_*, *.txt 等）"
echo "     - stock_console/stock_apps.json 和 scripts/ wrapper"
echo "     - ~/.cache/winetricks (可选)"
echo ""
echo "  ⚠️  不会删除："
echo "     - /Applications/CrossOver.app（独立的 CrossOver）"
echo "     - $SCRIPT_DIR/ 下的安装包"
echo "     - 个人用户文档/桌面上的非脚本文件"
echo "============================================"
echo ""
read -p "确认继续？(yes/no): " ans
if [ "$ans" != "yes" ]; then
    echo "已取消"
    exit 0
fi

# ============================================================
# Step 1: 杀所有 Wine 相关进程
# ============================================================
echo ""
echo "=== 1. 杀所有 wine 相关进程 ==="
for pattern in "hexin" "HxExternal" "hxdaemon" "hxperf" "hexinhelper" \
               "hexinlauncher" "xiadan" "UserGuide" "docookie" "updater\.exe" \
               "happ" "CefSharp" "StockTradeApp" "hxperformance" "hxdaemonprocess" "HevoInstall" \
               "TdxW" "tdxcef" "AutoUpEx" "NodeTool" "QsAssist" "TdxSP" "TdxNonSP" \
               "dzh" "DZH" "dwzq" "wineserver" "wineloader" "winedevice" "start\.exe" "conhost" "winedbg"; do
    pkill -9 -f "$pattern" 2>/dev/null
done
sleep 2
echo "  ✓ 进程清理完成"

# ============================================================
# Step 2: 备份 Bottles 数据到桌面（可选）
# ============================================================
echo ""
echo "=== 2. 备份 Bottles 数据（可选）==="
BACKUP_BOTTLE_DIRS=()
for candidate in \
    "$HOME/Library/Containers/local.voltel-bottle/Bottles" \
    "$HOME/Library/Containers/com.isaacmarovitz.Whisky/Bottles"; do
    [ -d "$candidate" ] && BACKUP_BOTTLE_DIRS+=("$candidate")
done

if [ ${#BACKUP_BOTTLE_DIRS[@]} -gt 0 ]; then
    BOTTLE_COUNT=0
    for bottles_dir in "${BACKUP_BOTTLE_DIRS[@]}"; do
        count=$(ls -d "$bottles_dir"/*/ 2>/dev/null | wc -l | tr -d ' ')
        BOTTLE_COUNT=$((BOTTLE_COUNT + count))
    done
    echo "  发现 $BOTTLE_COUNT 个 bottle"
    if [ "$BOTTLE_COUNT" -gt 0 ]; then
        # 列一下所有 bottle
        echo "  列表:"
        for bottles_dir in "${BACKUP_BOTTLE_DIRS[@]}"; do
            echo "    [$bottles_dir]"
            for b in "$bottles_dir"/*/; do
                [ -d "$b" ] || continue
                BNAME=$(plutil -extract info.name raw "$b/Metadata.plist" 2>/dev/null)
                [ -z "$BNAME" ] && BNAME="(未知)"
                echo "      - $BNAME : $(basename "$b")"
            done
        done
        
        BACKUP_NAME="voltel_bottles_backup_$(date +%Y%m%d_%H%M%S)"
        BACKUP_DIR="$HOME/Desktop/$BACKUP_NAME"
        echo ""
        read -p "  是否备份 Bottles 的用户数据到桌面？(y/n): " do_backup
        if [ "$do_backup" = "y" ]; then
            mkdir -p "$BACKUP_DIR"
            for bottles_dir in "${BACKUP_BOTTLE_DIRS[@]}"; do
                BASE_LABEL=$(basename "$(dirname "$bottles_dir")")
                for b in "$bottles_dir"/*/; do
                    [ -d "$b" ] || continue
                    BNAME=$(plutil -extract info.name raw "$b/Metadata.plist" 2>/dev/null)
                    if [ -z "$BNAME" ]; then
                        BNAME=$(basename "$b")
                    fi
                    DEST="$BACKUP_DIR/${BASE_LABEL}_${BNAME}"
                    echo "    备份: $BASE_LABEL/$BNAME"
                    mkdir -p "$DEST"
                    # 备份各软件可能的安装目录（用户数据）
                    for appdir in "thsnewbottle" "同花顺软件" "同花顺远航版" "同花顺期货通" \
                                  "new_tdx64" "new_tdx" "通达信" "ths" "thsyh" "ths_qht" "tdx" \
                                  "dzh" "DZH" "大智慧" "dzh365" \
                                  "dwzq" "东吴证券" "Program Files" "Program Files (x86)"; do
                        if [ -d "$b/drive_c/$appdir" ]; then
                            cp -R "$b/drive_c/$appdir" "$DEST/" 2>/dev/null
                        fi
                    done
                done
            done
            echo "  ✓ 备份完成: $BACKUP_DIR"
        else
            echo "  跳过备份"
        fi
    fi
fi

# ============================================================
# Step 3: 删除 Voltel 容器目录（包括所有 Bottles）
# ============================================================
echo ""
echo "=== 3. 删除 Voltel 容器（所有 bottles）==="
# 兼容新旧路径
for c_base in "local.voltel-bottle" "com.isaacmarovitz.Whisky"; do
    c_path="$HOME/Library/Containers/$c_base"
    if [ -d "$c_path" ]; then
        rm -rf "$c_path"
        echo "  ✓ 删除 ~/Library/Containers/$c_base/"
    fi
done

# ============================================================
# Step 4: 删除 Voltel 应用数据（Wine 目录都在这里）
# ============================================================
echo ""
echo "=== 4. 删除 Voltel 应用数据（Engine/ 和 window-over/ 等）==="
# 兼容新旧路径
for a_base in "local.voltel-bottle" "com.isaacmarovitz.Whisky"; do
    a_path="$HOME/Library/Application Support/$a_base"
    if [ -d "$a_path" ]; then
        rm -rf "$a_path"
        echo "  ✓ 删除 ~/Library/Application Support/$a_base/"
    fi
done

# ============================================================
# Step 5: 删除 Voltel.app
# ============================================================
echo ""
echo "=== 5. 删除 Voltel.app ==="
# 兼容新旧路径
for app_name in "Voltel.app" "Whisky.app"; do
    if [ -d "/Applications/$app_name" ]; then
        rm -rf "/Applications/$app_name"
        echo "  ✓ 删除 /Applications/$app_name"
    fi
done

# ============================================================
# Step 6: 删除 ~/ 下的启动脚本和运行日志（兼容所有 app）
# ============================================================
echo ""
echo "=== 6. 删除 ~/ 下的启动/关闭脚本和日志 ==="
for app in ths ths_yuanhang ths_qht tdx dzh dwzq stock; do
    rm -f "$HOME/${app}_start.sh"
    rm -f "$HOME/${app}_kill.sh"
    rm -f "$HOME/${app}_stop.sh"
    rm -f "$HOME/${app}_run.log"
    rm -f "$HOME/${app}_install.log"
    rm -f "$HOME/${app}_test_run.log"
done
echo "  ✓ 清理 *_start/kill/stop.sh 和 *_run.log"

# ============================================================
# Step 7: 删除调试期间在 ~/ 下产生的脚本和报告（按 pattern）
# ============================================================
echo ""
echo "=== 7. 删除调试期间产生的脚本和报告 ==="

# 列出会被删的（让用户看清楚）
DEBUG_PATTERNS=(
    "$HOME/quick_install_*.sh"
    "$HOME/debug_*.sh"
    "$HOME/test_*.sh"
    "$HOME/diagnose_*.sh"
    "$HOME/check_*.sh"
    "$HOME/setup_*.sh"
    "$HOME/install_*.sh"
    "$HOME/dzh_diag_*.sh"
    "$HOME/dzh_diag_*.txt"
    "$HOME/dzh_fix_*.sh"
    "$HOME/dzh_fix_*.txt"
    "$HOME/scan_macwinapp.sh"
    "$HOME/macwinapp_scan.txt"
    "$HOME/macwinapp_cleanup.txt"
    "$HOME/tdx32_*.txt"
    "$HOME/tdx32_*.log"
    "$HOME/tdx_*.log"
    "$HOME/ths_*.log"
    "$HOME/thsyh_*.log"
    "$HOME/dzh_*.log"
    "$HOME/dwzq_*.log"
    "$HOME/kernel32_*.txt"
    "$HOME/backtrace.txt"
)

found_debug=0
for pat in "${DEBUG_PATTERNS[@]}"; do
    for f in $pat; do
        if [ -f "$f" ]; then
            found_debug=1
            break 2
        fi
    done
done

if [ $found_debug -eq 1 ]; then
    echo "  发现以下调试文件:"
    for pat in "${DEBUG_PATTERNS[@]}"; do
        for f in $pat; do
            [ -f "$f" ] && echo "    - $f"
        done
    done
    echo ""
    read -p "  全部清理？(y/n): " do_debug
    if [ "$do_debug" = "y" ]; then
        for pat in "${DEBUG_PATTERNS[@]}"; do
            for f in $pat; do
                [ -f "$f" ] && rm -f "$f"
            done
        done
        echo "  ✓ 清理完成"
    else
        echo "  保留"
    fi
else
    echo "  无调试文件需要清理"
fi

# ============================================================
# Step 8: 清理 stock_console 运行态配置
# ============================================================
echo ""
echo "=== 8. 清理 stock_console 运行态配置 ==="
rm -f "$SCRIPT_DIR/stock_console/stock_apps.json"
rm -f "$SCRIPT_DIR/stock_console/.stock_apps.lock"
rm -rf "$SCRIPT_DIR/stock_console/scripts"
mkdir -p "$SCRIPT_DIR/stock_console/scripts"
echo "  ✓ 清理 stock_console/stock_apps.json 和 scripts/"

# ============================================================
# Step 9: 清理临时文件
# ============================================================
echo ""
echo "=== 9. 清理安装残留的临时文件 ==="
rm -rf "/tmp/Wine Devel.app" 2>/dev/null
rm -rf "/tmp/voltel_install" 2>/dev/null
rm -rf "/private/tmp/Wine Devel.app" 2>/dev/null
echo "  ✓ 清理 /tmp 临时文件"

# ============================================================
# Step 10: 清理用户产生的内置控制台 App
# ============================================================
echo ""
echo "=== 10. 清理已安装的控制台 App ==="
if [ -d "$HOME/Applications/股票软件控制台.app" ]; then
    read -p "  删除 ~/Applications/股票软件控制台.app？(y/n): " do_app
    if [ "$do_app" = "y" ]; then
        rm -rf "$HOME/Applications/股票软件控制台.app"
        echo "  ✓ 已删除"
    else
        echo "  保留"
    fi
else
    echo "  跳过（不存在）"
fi

# ============================================================
# Step 11: 清理 wtrik 缓存（可选）
# ============================================================
echo ""
echo "=== 11. 清理 wtrik 缓存（可选）==="
if [ -d "$HOME/.cache/winetricks" ]; then
    read -p "  清理 ~/.cache/winetricks？（保留可加速下次安装 mfc42）(y/n): " do_wt
    if [ "$do_wt" = "y" ]; then
        rm -rf "$HOME/.cache/winetricks"
        echo "  ✓ 清理完成"
    else
        echo "  保留缓存"
    fi
else
    echo "  跳过（不存在）"
fi

# ============================================================
# 验证清理结果
# ============================================================
echo ""
echo "============================================"
echo "  清理结果验证"
echo "============================================"

check_gone() {
    local path="$1"
    local label="$2"
    if [ -e "$path" ]; then
        echo "  ⚠ $label 还在: $path"
    else
        echo "  ✓ $label 已清理"
    fi
}

check_gone "/Applications/Voltel.app" "Voltel.app"
check_gone "/Applications/Whisky.app" "Whisky.app (旧)"
check_gone "$HOME/Library/Containers/local.voltel-bottle" "Voltel 容器"
check_gone "$HOME/Library/Containers/com.isaacmarovitz.Whisky" "Whisky 容器 (旧)"
check_gone "$HOME/Library/Application Support/local.voltel-bottle" "Voltel 应用数据"
check_gone "$HOME/Library/Application Support/com.isaacmarovitz.Whisky" "Whisky 应用数据 (旧)"
check_gone "$HOME/ths_start.sh" "ths_start.sh"
check_gone "$HOME/ths_yuanhang_run.log" "ths_yuanhang_run.log"
check_gone "$HOME/ths_qht_run.log" "ths_qht_run.log"
check_gone "$HOME/tdx_start.sh" "tdx_start.sh"
check_gone "$SCRIPT_DIR/stock_console/stock_apps.json" "stock_console/stock_apps.json"

echo ""
echo "============================================"
echo "  ✓ 环境清理完成"
echo "============================================"
echo ""
echo "下一步：从 0 开始安装测试"
echo ""
echo "  # 周期 1: 先装 THS"
echo "  cd \"$SCRIPT_DIR/ths\" && ./install.sh"
echo ""
echo "  # 周期 2: 再装同花顺远航版"
echo "  cd \"$SCRIPT_DIR/thsyh\" && ./install.sh"
echo ""
echo "  # 周期 3: 再装同花顺期货通"
echo "  cd \"$SCRIPT_DIR/ths_qht\" && ./install.sh"
echo ""
echo "  # 周期 4: 再装 TDX"
echo "  cd \"$SCRIPT_DIR/tdx\" && ./install.sh"
echo ""
echo "  # 周期 5: 再装 DZH（大智慧）"
echo "  cd \"$SCRIPT_DIR/dzh\" && ./install.sh"
echo ""
echo "  # 周期 6: 构建控制台 App"
echo "  cd \"$SCRIPT_DIR/stock_console\" && bash build_app.sh"
echo ""

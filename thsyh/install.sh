#!/bin/bash
# =============================================================================
# 同花顺远航版 Mac 离线安装脚本
# 适用：Apple M 系列 + macOS 15+
#
# 部署策略：
#   - window-over/: CrossOver Wine (远航版运行时 + 安装时用)
#   - 独立 bottle "THS_Yuanhang"，与普通版同花顺互不干扰
# =============================================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# =============================================================================
# 选择安装包
# =============================================================================
select_installer() {
    local installers=()
    while IFS= read -r f; do
        [ -n "$f" ] && installers+=("$f")
    done < <(find "$PACKAGES_DIR" -maxdepth 1 \( -name "*.exe" -o -name "*.EXE" \) -type f 2>/dev/null | sort)

    echo ""
    if [ ${#installers[@]} -eq 0 ]; then
        printf "  输入安装包文件名（放在 packages/ 下，直接回车则退出）: "
        read custom_name
        if [ -n "$custom_name" ]; then
            if [ -f "$PACKAGES_DIR/$custom_name" ]; then
                THS_INSTALLER="$PACKAGES_DIR/$custom_name"
                log_info "  选择: $custom_name"
            else
                log_error "未找到: $PACKAGES_DIR/$custom_name"
            fi
        else
            log_error "未指定安装包"
        fi
        return
    fi

    echo "  发现以下安装包:"
    for i in "${!installers[@]}"; do
        local name=$(basename "${installers[$i]}")
        echo "    $((i+1))) $name"
    done
    echo ""
    local default_name=$(basename "${installers[0]}")
    printf "  输入安装包文件名（直接回车用默认: %s）: " "$default_name"
    read choice

    if [ -z "$choice" ]; then
        THS_INSTALLER="${installers[0]}"
    else
        if [ -f "$PACKAGES_DIR/$choice" ]; then
            THS_INSTALLER="$PACKAGES_DIR/$choice"
        else
            log_error "未找到: $PACKAGES_DIR/$choice"
        fi
    fi
    log_info "  选择: $(basename "$THS_INSTALLER")"
}

# =============================================================================
# 验证安装包
# =============================================================================
validate_installer_package() {
    local inno_tool="$PROJECT_DIR/dzh/packages/innoextract.bundle/innoextract"
    [ -x "$inno_tool" ] || inno_tool=""

    source "$PROJECT_DIR/stock_console/lib/validate_installer.sh"
    # 临时关闭 set -e，防止验证函数返回非零时脚本退出
    set +e
    validate_installer "$THS_INSTALLER" \
        ${inno_tool:+--innoextract "$inno_tool"} \
        --main-exe "happ.exe" \
        --allow-32bit
    local result=$?
    set -e

    if [ $result -eq 1 ]; then
        log_error "安装包验证不通过：内部仅包含 32 位程序。请更换 64 位安装包"
    fi
}

# =============================================================================
# 路径配置
# =============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONSOLE_DIR="$PROJECT_DIR/stock_console"
PACKAGES_DIR="$SCRIPT_DIR/packages"
FONTS_DIR="$SCRIPT_DIR/fonts"

VOLTEL_ZIP="$PACKAGES_DIR/Voltel.zip"
ENGINE_TARBALL="$PACKAGES_DIR/engine-11.7-osx64.tar.xz"
CXENGINE_TARBALL="$PACKAGES_DIR/cxwine-slim.tar.xz"

VOLTEL_APP="/Applications/Voltel.app"
VOLTEL_CMD="$VOLTEL_APP/Contents/Resources/VoltelCmd"
VOLTEL_DIR="$HOME/Library/Application Support/local.voltel-bottle/Libraries"
ENGINE_DIR="$VOLTEL_DIR/Engine"
CXENGINE_DIR="$VOLTEL_DIR/window-over"
ENGINE_BIN="$ENGINE_DIR/bin/apprun"
CXWINE_LOADER="$CXENGINE_DIR/bin/wineloader"
CXWINE_SERVER="$CXENGINE_DIR/bin/wineserver"

BOTTLE_NAME="THS_Yuanhang"

# =============================================================================
# 检查系统环境
# =============================================================================
check_system() {
    log_info "Checking system environment..."
    [ "$(uname -m)" = "arm64" ] || log_error "This script only supports Apple Silicon (M-series) Mac"
    log_success "System check passed: Apple Silicon"
}

# =============================================================================
# 检查必要文件
# =============================================================================
check_files() {
    log_info "Checking required files..."
    [ -x "$CONSOLE_DIR/bin/register_app" ] || log_error "stock_console not found at $CONSOLE_DIR/. Please ensure stock_console/ is alongside ths/ and tdx/."
    [ -f "$VOLTEL_ZIP" ]     || log_error "Voltel.zip not found, please place it in packages/"
    [ -f "$ENGINE_TARBALL" ]   || log_error "engine-11.7-osx64.tar.xz not found, please place it in packages/"
    [ -f "$CXENGINE_TARBALL" ] || log_error "cxwine-slim.tar.xz not found, please place it in packages/"
    
    # 安装包已由 select_installer 选择
    [ -f "$THS_INSTALLER" ] || log_error "同花顺 installer not found"
    log_info "  Installer: $(basename "$THS_INSTALLER") ($(du -h "$THS_INSTALLER" | cut -f1))"
    [ -f "$FONTS_DIR/msyh.ttc" ]   || log_error "msyh.ttc not found, please place it in fonts/"
    [ -f "$FONTS_DIR/simsun.ttc" ] || log_error "simsun.ttc not found, please place it in fonts/"
    log_success "All required files found"
}

# =============================================================================
# 安装 Voltel
# =============================================================================
install_voltel() {
    log_info "Installing Voltel..."
    if [ -d "$VOLTEL_APP" ]; then
        log_warn "Voltel already installed, skipping"
        return
    fi
    log_info "Extracting Voltel.zip..."
    unzip -q "$VOLTEL_ZIP" -d /tmp/voltel_install
    log_info "Removing quarantine before modifying..."
    xattr -rc /tmp/voltel_install/Whisky.app 2>/dev/null || true
    log_info "Configuring Voltel.app..."
    # 修改 CFBundleIdentifier 和 CFBundleName
    info_plist="/tmp/voltel_install/Whisky.app/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string "local.voltel-bottle" "$info_plist"
    plutil -replace CFBundleName -string "Voltel" "$info_plist"
    plutil -replace CFBundleDisplayName -string "Voltel" "$info_plist" 2>/dev/null || true
    # 重命名内部可执行文件
    mv /tmp/voltel_install/Whisky.app/Contents/Resources/WhiskyCmd \
       /tmp/voltel_install/Whisky.app/Contents/Resources/VoltelCmd
    mv /tmp/voltel_install/Whisky.app "$VOLTEL_APP"
    rm -rf /tmp/voltel_install
    log_info "Re-signing app bundle..."
    codesign --force --deep -s - "$VOLTEL_APP" 2>/dev/null || true
    log_info "Removing quarantine attribute..."
    xattr -cr "$VOLTEL_APP"
    spctl --add "$VOLTEL_APP" 2>/dev/null || true
    log_success "Voltel installed successfully"
}

# =============================================================================
# 安装引擎 Engine 11.7（用于创建 bottle）
# =============================================================================
install_engine_11_7() {
    log_info "Installing Engine 11.7 (for bottle creation)..."
    if [ -f "$ENGINE_BIN" ]; then
        log_warn "Engine already installed at $ENGINE_DIR, skipping"
        return
    fi
    mkdir -p "$VOLTEL_DIR"
    log_info "Extracting Engine 11.7 (this may take a few minutes)..."
    rm -rf "/tmp/Wine Devel.app"
    tar -xJf "$ENGINE_TARBALL" -C /tmp/
    local engine_app="/private/tmp/Wine Devel.app"
    [ -d "$engine_app" ] || log_error "Engine extraction failed, Wine Devel.app not found"
    log_info "Copying Engine to Libraries..."
    cp -r "$engine_app/Contents/Resources/wine" "$ENGINE_DIR"
    log_info "Removing quarantine attribute from Engine binaries..."
    xattr -cr "$ENGINE_DIR" 2>/dev/null || true
    rm -rf "$engine_app" 2>/dev/null || true
    log_info "Creating engine64 symlink..."
    ln -sf "$ENGINE_DIR/bin/wine" "$ENGINE_DIR/bin/wine64"
    # 创建 apprun（不包含 "win" 的进程名）
    cp "$ENGINE_DIR/bin/wine" "$ENGINE_DIR/bin/apprun"
    log_info "Writing version file..."
    cat > "$VOLTEL_DIR/VoltelEngineVersion.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
<key>version</key>
<dict>
<key>build</key><string>0</string>
<key>major</key><integer>11</integer>
<key>minor</key><integer>7</integer>
<key>patch</key><integer>0</integer>
<key>preRelease</key><string></string>
</dict>
</dict>
</plist>
EOF
    log_success "Engine 11.7 installed successfully"
}

# =============================================================================
# 解压 CrossOver Wine 到 window-over/
# =============================================================================
install_cxwine() {
    log_info "Installing CrossOver Wine (for THS runtime + install)..."
    if [ -f "$CXWINE_LOADER" ]; then
        log_warn "CrossOver Wine already installed at $CXENGINE_DIR, skipping"
        return
    fi
    log_info "Extracting cxwine-slim.tar.xz (this may take several minutes)..."
    tar -xJf "$CXENGINE_TARBALL" -C "$VOLTEL_DIR"
    # tar 解压后顶级目录是 cxwine，rename 为 window-over
    if [ -d "$VOLTEL_DIR/cxwine" ]; then
        mv "$VOLTEL_DIR/cxwine" "$CXENGINE_DIR"
    fi
    log_info "Removing quarantine attribute from CrossOver Wine binaries..."
    xattr -cr "$CXENGINE_DIR" 2>/dev/null || true
    [ -f "$CXWINE_LOADER" ] || log_error "CrossOver Wine extraction failed"
    log_success "CrossOver Wine installed"
}

# =============================================================================
# 创建 THS bottle
# =============================================================================
create_bottle() {
    log_info "Creating Voltel Bottle ($BOTTLE_NAME)..."
    if "$VOLTEL_CMD" list 2>/dev/null | grep -q "\b$BOTTLE_NAME\b"; then
        log_warn "Bottle '$BOTTLE_NAME' already exists, skipping"
        return
    fi
    "$VOLTEL_CMD" create "$BOTTLE_NAME"
    log_success "Bottle '$BOTTLE_NAME' created successfully"
}

# =============================================================================
# 获取 THS bottle 路径
# =============================================================================
# 兼容新旧 bundle ID：新安装用 local.voltel-bottle，旧版用 com.isaacmarovitz.Whisky
BOTTLE_BASE_DIRS=(
    "$HOME/Library/Containers/local.voltel-bottle/Bottles"
    "$HOME/Library/Containers/com.isaacmarovitz.Whisky/Bottles"
)

get_bottle_path() {
    BOTTLE_PATH=""
    for bottles_dir in "${BOTTLE_BASE_DIRS[@]}"; do
        for b in "$bottles_dir"/*/; do
            [ -d "$b" ] || continue
            if [ -f "$b/Metadata.plist" ]; then
                local name=$(plutil -extract info.name raw "$b/Metadata.plist" 2>/dev/null)
                if [ "$name" = "$BOTTLE_NAME" ]; then
                    BOTTLE_PATH="${b%/}"
                    break
                fi
            fi
        done
        [ -n "$BOTTLE_PATH" ] && break
    done
    
    if [ -z "$BOTTLE_PATH" ]; then
        # Fallback: 找最新的 bottle
        for bottles_dir in "${BOTTLE_BASE_DIRS[@]}"; do BOTTLE_PATH=$(ls -dt "$bottles_dir"/*/ 2>/dev/null | head -1); [ -n "$BOTTLE_PATH" ] && break; done
        BOTTLE_PATH="${BOTTLE_PATH%/}"
    fi
    
    [ -z "$BOTTLE_PATH" ] || [ ! -d "$BOTTLE_PATH" ] && log_error "THS bottle path not found"
    export WINEPREFIX="$BOTTLE_PATH"
    log_info "THS bottle path: $BOTTLE_PATH"
}

# =============================================================================
# 禁用 Gecko 和 Mono 自动安装弹窗（必须在 wineboot 前做）
# =============================================================================
disable_gecko_mono_dialogs() {
    log_info "Disabling Wine Gecko/Mono auto-install dialogs..."
    # 在 wineboot 之前就把注册表写入，避免弹窗
    # Wine 会在 wineboot 初始化时检查这些注册表键
    # 用 mkdir + echo 直接创建 reg 片段文件更可靠
    
    # 方法：先调用 wine --version 触发 server 启动但不 boot，然后写注册表
    # 但更简单的方法：用 WINEDLLOVERRIDES 跳过 mscoree 和 mshtml 加载
    export WINEDLLOVERRIDES="mscoree=d;mshtml=d"
    log_success "Gecko/Mono dialogs suppressed via WINEDLLOVERRIDES"
}

# =============================================================================
# 初始化 wineprefix（创建 drive_c 等）
# =============================================================================
init_wineprefix() {
    log_info "Initializing wineprefix (wineboot --init)..."
    if [ -d "$BOTTLE_PATH/drive_c/windows/system32" ]; then
        log_warn "wineprefix already initialized, skipping"
        return
    fi
    
    export WINEPREFIX="$BOTTLE_PATH"
    # 用原装 Wine 11.7 初始化（Whisky 默认）
    # WINEDLLOVERRIDES 阻止 Gecko/Mono 弹窗
    WINEDLLOVERRIDES="mscoree=d;mshtml=d" "$ENGINE_BIN" wineboot --init 2>&1 | tail -5 || true
    
    # 等 wineboot 完成
    sleep 3
    "$ENGINE_DIR/bin/wineserver" -w 2>/dev/null || true
    sleep 2
    
    if [ ! -d "$BOTTLE_PATH/drive_c/windows/system32" ]; then
        log_error "wineboot failed, drive_c/windows/system32 not created"
    fi
    log_success "wineprefix initialized"
}

# =============================================================================
# 安装同花顺（使用 CrossOver Wine）
# =============================================================================
install_ths() {
    log_info "Installing 同花顺远航版..."
    
    # 检查是否已装（查找 happ.exe 或 hexin.exe）
    if find "$BOTTLE_PATH/drive_c" -maxdepth 5 \( -name "happ.exe" -o -name "hexin.exe" \) -type f 2>/dev/null | grep -q .; then
        log_warn "同花顺远航版 already installed, skipping installer"
        return
    fi
    
    cp "$THS_INSTALLER" "$BOTTLE_PATH/drive_c/ths_installer.exe"
    
    log_info ""
    log_info "===================================================="
    log_info "  📢 安装向导即将启动"
    log_info "===================================================="
    log_info "  1. 按默认设置/任意路径完成安装均可"
    log_info "  2. 安装完成后 **不要勾选** '立即运行'"
    log_info "  3. 点击 '完成' 关闭向导"
    log_info "===================================================="
    log_info ""
    
    # 用 CrossOver Wine 跑安装程序（和运行时一致，避免 Wine 11.7 闪退）
    export CX_ROOT="$CXENGINE_DIR"
    export WINEPREFIX="$BOTTLE_PATH"
    export WINESERVER="$CXWINE_SERVER"
    export WINELOADER="$CXWINE_LOADER"
    export DOTNET_EnableWriteXorExecute=0
    export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1
    export WINEDLLOVERRIDES="mscoree=d;mshtml=d"
    
    # 后台启动安装程序，用户在 GUI 里点下一步完成安装
    "$CXWINE_LOADER" "C:\\ths_installer.exe" &
    local installer_pid=$!
    
    log_info "等待用户在 GUI 完成安装..."
    log_info "  (脚本会持续检测主程序；安装向导未完成时请保持此终端打开)"
    
    # 每 5 秒查一次 happ.exe/hexin.exe；不设固定上限
    local wait_count=0
    while true; do
        sleep 5
        if find "$BOTTLE_PATH/drive_c" -maxdepth 6 \( -name "happ.exe" -o -name "hexin.exe" \) -type f 2>/dev/null | grep -q .; then
            log_info "  检测到主程序"
            break
        fi
        wait_count=$((wait_count+1))
        if [ $((wait_count % 120)) -eq 0 ]; then
            log_warn "仍未检测到主程序；请在安装向导中继续完成安装，或按 Ctrl+C 取消"
        fi
    done
    
    log_info "等待安装向导自然退出..."
    log_info "  请确认已点击安装向导的“完成”，且没有勾选“立即运行”"
    for i in $(seq 1 120); do
        if ! pgrep -if "ths_installer" >/dev/null 2>&1; then
            log_success "同花顺远航版安装向导已退出"
            break
        fi
        if [ "$i" -eq 60 ]; then
            log_warn "安装向导仍在运行，请在 GUI 中点击“完成”关闭安装器"
        fi
        sleep 5
    done
    
    if pgrep -if "ths_installer" >/dev/null 2>&1; then
        log_warn "安装向导超时未退出，将强制关闭残留安装器并继续后续配置"
        pkill -9 -f "ths_installer" 2>/dev/null || true
        sleep 2
    fi
    
    pkill -9 -f "winedbg" 2>/dev/null || true
    sleep 2
    
    log_success "同花顺远航版 installer finished"
}

# =============================================================================
# 自动发现 hexin.exe 并转成 Windows 路径
# =============================================================================
find_hexin_path() {
    log_info "Detecting hexin.exe location..."
    
    local hexin_unix=$(find "$BOTTLE_PATH/drive_c" -maxdepth 5 \( -name "happ.exe" -o -name "hexin.exe" \) -type f 2>/dev/null | head -1)
    
    if [ -z "$hexin_unix" ]; then
        log_error "主程序 not found. Installation may have failed. Check: $BOTTLE_PATH/drive_c/"
    fi
    
    # 转 Windows 路径
    local rel_path="${hexin_unix#$BOTTLE_PATH/drive_c/}"
    HEXIN_PATH_WIN="C:\\${rel_path//\//\\}"
    HEXIN_PATH_UNIX="$hexin_unix"
    
    log_success "Found hexin.exe:"
    log_info "    Unix:    $HEXIN_PATH_UNIX"
    log_info "    Windows: $HEXIN_PATH_WIN"
}

# =============================================================================
# 禁用 ICU DLL（避免 .NET Core 启动崩溃）
# =============================================================================
disable_icu_dlls() {
    log_info "Disabling ICU DLLs (required for THS to run)..."
    local count=0
    for sysdir in system32 syswow64; do
        for dll in icu.dll icuin.dll icuuc.dll; do
            local file="$BOTTLE_PATH/drive_c/windows/$sysdir/$dll"
            if [ -f "$file" ]; then
                mv "$file" "$file.disabled"
                count=$((count+1))
            fi
        done
    done
    log_success "Disabled $count ICU DLL files"
}

# =============================================================================
# 修改 wine-mono 注册表为 10.4.1 (CrossOver 版本)
# =============================================================================
fix_wine_mono_registry() {
    log_info "Configuring wine-mono registry (10.4.1 required for CrossOver Wine)..."
    for regfile in "$BOTTLE_PATH/system.reg" "$BOTTLE_PATH/user.reg" "$BOTTLE_PATH/userdef.reg"; do
        if [ -f "$regfile" ]; then
            sed -i '' -E 's/wine-mono-[0-9]+\.[0-9]+\.[0-9]+/wine-mono-10.4.1/g' "$regfile"
        fi
    done
    log_success "wine-mono registry updated to 10.4.1"
}

# =============================================================================
# 应用远航版渲染兼容修复（解决登录页/资讯页白屏）
# =============================================================================
apply_render_fixes() {
    log_info "Applying THS Yuanhang render-compat registry fixes..."
    export CX_ROOT="$CXENGINE_DIR"
    export WINEPREFIX="$BOTTLE_PATH"
    export WINESERVER="$CXWINE_SERVER"

    # 1) Wine version: win10（远航版 .NET 5 / WPF 期望的环境）
    "$CXWINE_LOADER" reg add "HKCU\\Software\\Wine" /v Version /t REG_SZ /d win10 /f >/dev/null 2>&1 || true
    # 2) WPF 关闭硬件加速（修复 .NET 登录窗口白屏）
    "$CXWINE_LOADER" reg add "HKCU\\Software\\Microsoft\\Avalon.Graphics" /v DisableHWAcceleration /t REG_DWORD /d 1 /f >/dev/null 2>&1 || true
    # 3) WineD3D renderer 强制 OpenGL（vulkan 路径在远航版 CEF 下表现更差）
    "$CXWINE_LOADER" reg add "HKCU\\Software\\Wine\\Direct3D" /v renderer /t REG_SZ /d gl /f >/dev/null 2>&1 || true

    "$CXWINE_SERVER" -w 2>/dev/null || true
    log_success "Render-compat registry applied (Avalon.HWAccel=off, D3D=gl, WinVer=win10)"
}

# =============================================================================
# 安装中文字体
# =============================================================================
install_fonts() {
    log_info "Installing Chinese fonts..."
    local wine_fonts="$BOTTLE_PATH/drive_c/windows/Fonts"
    mkdir -p "$wine_fonts"
    cp "$FONTS_DIR/msyh.ttc"   "$wine_fonts/"
    cp "$FONTS_DIR/simsun.ttc" "$wine_fonts/"
    
    # 用 CrossOver Wine 注册（和运行时一致）
    export CX_ROOT="$CXENGINE_DIR"
    export WINEPREFIX="$BOTTLE_PATH"
    export WINESERVER="$CXWINE_SERVER"
    
    "$CXWINE_LOADER" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" \
        /v "Microsoft YaHei (TrueType)" /t REG_SZ /d "msyh.ttc" /f 2>/dev/null || true
    "$CXWINE_LOADER" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" \
        /v "SimSun & NSimSun (TrueType)" /t REG_SZ /d "simsun.ttc" /f 2>/dev/null || true
    
    log_success "Chinese fonts installed"
}

# =============================================================================
# 注册到 stock_console 并生成快捷 wrapper
# =============================================================================
deploy_runtime_scripts() {
    log_info "Registering 同花顺远航版 to stock_console..."
    local register_app="$CONSOLE_DIR/bin/register_app"
    [ -x "$register_app" ] || log_error "register_app not found: $register_app"
    
    "$register_app" \
        --preset ths_yuanhang \
        --id ths_yuanhang \
        --name "同花顺远航版" \
        --yes \
        --bottle "$BOTTLE_PATH" \
        --exe "$HEXIN_PATH_WIN"
    
    log_success "同花顺远航版 registered to stock_console"
}

# =============================================================================
# 主流程
# =============================================================================
main() {
    echo ""
    echo "================================================="
    echo "   同花顺远航版 Mac 离线安装脚本"
    echo "   适用: Apple Silicon (M-series) + macOS 15+"
    echo "================================================="
    echo ""
    
    check_system
    select_installer
    validate_installer_package
    check_files
    install_voltel
    install_engine_11_7
    install_cxwine
    create_bottle
    get_bottle_path
    init_wineprefix
    install_fonts
    install_ths
    find_hexin_path
    disable_icu_dlls
    fix_wine_mono_registry
    apply_render_fixes
    deploy_runtime_scripts
    
    echo ""
    echo "================================================="
    log_success "同花顺远航版安装完成！"
    echo "================================================="
    echo ""
    echo "  主程序路径: $HEXIN_PATH_WIN"
    echo ""
    echo "  启动: $CONSOLE_DIR/scripts/ths_yuanhang_start.sh"
    echo "  关闭: $CONSOLE_DIR/scripts/ths_yuanhang_stop.sh"
    echo ""
    echo "  第一次启动建议："
    echo "    $CONSOLE_DIR/scripts/ths_yuanhang_start.sh"
    echo "    (等 10-15 秒，登录窗口会出现)"
    echo ""
}

main "$@"

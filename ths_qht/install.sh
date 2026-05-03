#!/bin/bash
# =============================================================================
# 同花顺期货通 Mac 离线安装脚本
# 适用：Apple M 系列 + macOS 15+
# 
# 部署策略：
#   - Wine/          : 原装 Wine 11.7 (Whisky 默认，TDX 运行时用)
#   - window-over/: CrossOver Wine (期货通运行时 + 安装时用)
#   - 两个 bottle 共存，互不干扰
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

APP_ID="ths_qht"
APP_NAME="同花顺期货通"
APP_LOG_PATH="~/ths_qht_run.log"
BOTTLE_NAME="THS_QHT"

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
    [ -f "$THS_INSTALLER" ] || log_error "$APP_NAME installer not found"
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
    log_info "Installing CrossOver Wine (for $APP_NAME runtime + install)..."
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
# 创建期货通 bottle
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
# 获取期货通 bottle 路径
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
    
    [ -z "$BOTTLE_PATH" ] || [ ! -d "$BOTTLE_PATH" ] && log_error "$APP_NAME bottle path not found"
    export WINEPREFIX="$BOTTLE_PATH"
    log_info "$APP_NAME bottle path: $BOTTLE_PATH"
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
# 安装同花顺期货通（使用 CrossOver Wine）
# =============================================================================
install_qht() {
    log_info "Installing $APP_NAME..."
    
    # 检查是否已装（排除 Windows 系统组件和安装器）
    if find_app_exe_path quiet 2>/dev/null; then
        log_warn "$APP_NAME already installed (found $APP_EXE_PATH_WIN), skipping installer"
        return
    fi
    
    cp "$THS_INSTALLER" "$BOTTLE_PATH/drive_c/ths_qht_installer.exe"
    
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
    export DOTNET_SYSTEM_GLOBALIZATION_USENLS=1
    unset DOTNET_SYSTEM_GLOBALIZATION_INVARIANT
    export WINEDLLOVERRIDES="mshtml=d"
    
    # 后台启动安装程序，用户在 GUI 里点下一步完成安装
    "$CXWINE_LOADER" "C:\\ths_qht_installer.exe" &
    local installer_pid=$!
    
    log_info "等待用户在 GUI 完成安装..."
    log_info "  (脚本会等待安装器退出，然后自动扫描期货通主程序)"
    
    # 每 5 秒检查一次安装器是否退出；不设固定上限，避免用户离开时安装流程被脚本中断
    local wait_count=0
    while kill -0 "$installer_pid" >/dev/null 2>&1; do
        sleep 5
        wait_count=$((wait_count+1))
        if [ $((wait_count % 120)) -eq 0 ]; then
            log_warn "安装向导仍在运行；请在 GUI 中继续完成安装，或按 Ctrl+C 取消"
        fi
    done

    log_info "等待安装向导残留进程自然退出..."
    for i in $(seq 1 120); do
        if ! pgrep -if "ths_qht_installer" >/dev/null 2>&1; then
            log_success "$APP_NAME 安装向导已退出"
            break
        fi
        if [ "$i" -eq 60 ]; then
            log_warn "安装向导仍在运行，请在 GUI 中点击“完成”关闭安装器"
        fi
        sleep 5
    done
    
    if pgrep -if "ths_qht_installer" >/dev/null 2>&1; then
        log_warn "安装向导超时未退出，将强制关闭残留安装器并继续后续配置"
        pkill -9 -f "ths_qht_installer" 2>/dev/null || true
        sleep 2
    fi
    
    pkill -9 -f "winedbg" 2>/dev/null || true
    sleep 2
    
    log_success "$APP_NAME installer finished"
}

# =============================================================================
# 自动发现主程序并转成 Windows 路径
# =============================================================================
find_app_exe_path() {
    local mode="${1:-verbose}"
    [ "$mode" = "quiet" ] || log_info "Detecting $APP_NAME main executable..."

    local candidates=()
    while IFS= read -r f; do
        [ -n "$f" ] && candidates+=("$f")
    done < <(
        find "$BOTTLE_PATH/drive_c" -maxdepth 7 -iname "*.exe" -type f 2>/dev/null |
            grep -vF "$BOTTLE_PATH/drive_c/windows/" |
            grep -vF "$BOTTLE_PATH/drive_c/users/" |
            grep -vF "$BOTTLE_PATH/drive_c/Program Files/Internet Explorer/" |
            grep -vF "$BOTTLE_PATH/drive_c/Program Files/Windows Media Player/" |
            grep -vF "$BOTTLE_PATH/drive_c/Program Files/Windows NT/" |
            grep -vF "$BOTTLE_PATH/drive_c/Program Files (x86)/Internet Explorer/" |
            grep -vF "$BOTTLE_PATH/drive_c/Program Files (x86)/Windows Media Player/" |
            grep -vF "$BOTTLE_PATH/drive_c/Program Files (x86)/Windows NT/" |
            grep -viE '/(ths_qht_installer|unins[0-9]*|hevouninst|createdump|updater|winedbg|cefsharp|browsersubprocess|hxperformance|hxdaemonprocess)\.exe$' |
            sort
    )

    local app_unix=""
    local preferred_names=(
        "happ.exe"
        "stocktradeapp.exe"
        "hexinlauncher.exe"
        "hexin.exe"
        "newh.exe"
        "newhsetup.exe"
        "qht.exe"
        "hq.exe"
    )
    local preferred
    for preferred in "${preferred_names[@]}"; do
        local candidate
        for candidate in "${candidates[@]}"; do
            if [ "$(basename "$candidate" | tr '[:upper:]' '[:lower:]')" = "$preferred" ]; then
                app_unix="$candidate"
                break 2
            fi
        done
    done

    if [ -z "$app_unix" ] && [ ${#candidates[@]} -gt 0 ]; then
        app_unix="${candidates[0]}"
    fi

    if [ -z "$app_unix" ]; then
        [ "$mode" = "quiet" ] && return 1
        log_error "$APP_NAME main executable not found. Installation may have failed. Check: $BOTTLE_PATH/drive_c/"
    fi

    local rel_path="${app_unix#$BOTTLE_PATH/drive_c/}"
    APP_EXE_PATH_WIN="C:\\${rel_path//\//\\}"
    APP_EXE_PATH_UNIX="$app_unix"

    if [ "$mode" != "quiet" ]; then
        log_success "Found $APP_NAME executable:"
        log_info "    Unix:    $APP_EXE_PATH_UNIX"
        log_info "    Windows: $APP_EXE_PATH_WIN"
        if [ ${#candidates[@]} -gt 1 ]; then
            log_info "    Other candidates:"
            printf '      %s\n' "${candidates[@]}" | sed "s|$BOTTLE_PATH/drive_c/||"
        fi
    fi
}

# =============================================================================
# 禁用 ICU DLL（避免 .NET Core 启动崩溃）
# =============================================================================
disable_icu_dlls() {
    log_info "Disabling ICU DLLs (required for $APP_NAME to run when .NET is involved)..."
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
    log_info "Registering $APP_NAME to stock_console..."
    local register_app="$CONSOLE_DIR/bin/register_app"
    [ -x "$register_app" ] || log_error "register_app not found: $register_app"
    
    "$register_app" \
        --preset "$APP_ID" \
        --id "$APP_ID" \
        --name "$APP_NAME" \
        --yes \
        --bottle "$BOTTLE_PATH" \
        --exe "$APP_EXE_PATH_WIN" \
        --log-path "$APP_LOG_PATH"
    
    log_success "$APP_NAME registered to stock_console"
}

# =============================================================================
# 主流程
# =============================================================================
main() {
    echo ""
    echo "================================================="
    echo "   同花顺期货通 Mac 离线安装脚本"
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
    install_qht
    find_app_exe_path
    disable_icu_dlls
    fix_wine_mono_registry
    deploy_runtime_scripts
    
    echo ""
    echo "================================================="
    log_success "$APP_NAME 安装完成！"
    echo "================================================="
    echo ""
    echo "  主程序路径: $APP_EXE_PATH_WIN"
    echo ""
    echo "  启动: $CONSOLE_DIR/scripts/${APP_ID}_start.sh"
    echo "  关闭: $CONSOLE_DIR/scripts/${APP_ID}_stop.sh"
    echo ""
    echo "  第一次启动建议："
    echo "    $CONSOLE_DIR/scripts/${APP_ID}_start.sh"
    echo "    (等 10-15 秒，登录窗口会出现)"
    echo ""
}

main "$@"

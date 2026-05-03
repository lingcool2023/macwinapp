#!/bin/bash
# =============================================================================
# 通达信 Mac 离线安装脚本
# 适用：Apple M 系列 + macOS 15+
#
# 部署策略：
#   - Engine/ : 运行引擎（TDX 运行时使用）
#   - 如果 window-over/ 已存在（THS 已装），不动它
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
# 路径配置
# =============================================================================
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONSOLE_DIR="$PROJECT_DIR/stock_console"
PACKAGES_DIR="$SCRIPT_DIR/packages"
FONTS_DIR="$SCRIPT_DIR/fonts"

VOLTEL_ZIP="$PACKAGES_DIR/Voltel.zip"
ENGINE_TARBALL="$PACKAGES_DIR/engine-11.7-osx64.tar.xz"
CABEXTRACT_BUNDLE="$PACKAGES_DIR/cabextract.bundle/cabextract"
VCRUN6_SRC="$PACKAGES_DIR/wtrik-mfc42/vcrun6"

VOLTEL_APP="/Applications/Voltel.app"
VOLTEL_CMD="$VOLTEL_APP/Contents/Resources/VoltelCmd"
VOLTEL_DIR="$HOME/Library/Application Support/local.voltel-bottle/Libraries"
ENGINE_DIR="$VOLTEL_DIR/Engine"
ENGINE_BIN="$ENGINE_DIR/bin/apprun"
ENGINE_SERVER="$ENGINE_DIR/bin/wineserver"

BOTTLE_NAME="TDX"

# =============================================================================
# 选择安装包：允许用户输入自定义包名，回车则自动检测
# =============================================================================
select_installer() {
    local installers=()
    while IFS= read -r f; do
        [ -n "$f" ] && installers+=("$f")
    done < <(find "$PACKAGES_DIR" -maxdepth 1 \( -name "*.exe" -o -name "*.EXE" \) -type f 2>/dev/null | sort)

    echo ""
    if [ ${#installers[@]} -eq 0 ]; then
        printf "  输入安装包文件名（放在 packages/ 下，直接回车则跳过安装）: "
        read custom_name
        if [ -n "$custom_name" ]; then
            if [ -f "$PACKAGES_DIR/$custom_name" ]; then
                TDX_INSTALLER="$PACKAGES_DIR/$custom_name"
                log_info "  选择: $custom_name"
            else
                log_error "未找到: $PACKAGES_DIR/$custom_name"
            fi
        else
            log_warn "未指定安装包，跳过通达信自动安装"
            TDX_INSTALLER=""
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
        TDX_INSTALLER="${installers[0]}"
    else
        if [ -f "$PACKAGES_DIR/$choice" ]; then
            TDX_INSTALLER="$PACKAGES_DIR/$choice"
        else
            log_error "未找到: $PACKAGES_DIR/$choice"
        fi
    fi
    log_info "  选择: $(basename "$TDX_INSTALLER")"
}

# =============================================================================
# 验证安装包：解包检查内部 exe 是否为 64 位
# =============================================================================
validate_installer_package() {
    [ -z "$TDX_INSTALLER" ] && return 0

    local inno_tool="$PROJECT_DIR/dzh/packages/innoextract.bundle/innoextract"
    [ -x "$inno_tool" ] || inno_tool=""

    source "$PROJECT_DIR/stock_console/lib/validate_installer.sh"
    # 临时关闭 set -e，防止验证函数返回非零时脚本退出
    set +e
    validate_installer "$TDX_INSTALLER" \
        ${inno_tool:+--innoextract "$inno_tool"} \
        --main-exe "TdxW.exe"
    local result=$?
    set -e

    if [ $result -eq 1 ]; then
        log_error "安装包验证不通过：内部仅包含 32 位程序。请更换 64 位安装包"
    fi
    # result 0（通过）或 2（无法确定）都继续
}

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
    [ -f "$VOLTEL_ZIP" ]          || log_error "Voltel.zip not found, please place it in packages/"
    [ -f "$ENGINE_TARBALL" ]        || log_error "engine-11.7-osx64.tar.xz not found, please place it in packages/"
    [ -d "$PACKAGES_DIR/cabextract.bundle" ]  || log_error "cabextract.bundle not found, please place it in packages/"
    [ -x "$CABEXTRACT_BUNDLE" ]               || log_error "cabextract not executable in bundle"
    [ -f "$VCRUN6_SRC/VC6RedistSetup_deu.exe" ] || log_error "VC6RedistSetup_deu.exe not found, please place it in packages/wtrik-mfc42/vcrun6/"
    [ -f "$VCRUN6_SRC/vcredist.exe" ]           || log_error "vcredist.exe not found, please place it in packages/wtrik-mfc42/vcrun6/"
    
    [ -f "$FONTS_DIR/msyh.ttc" ]  || log_error "msyh.ttc not found, please place it in fonts/"
    [ -f "$FONTS_DIR/msyhbd.ttc" ]|| log_error "msyhbd.ttc not found, please place it in fonts/"
    [ -f "$FONTS_DIR/msyhl.ttc" ] || log_error "msyhl.ttc not found, please place it in fonts/"
    [ -f "$FONTS_DIR/simhei.ttf" ]|| log_error "simhei.ttf not found, please place it in fonts/"
    [ -f "$FONTS_DIR/simsun.ttc" ]|| log_error "simsun.ttc not found, please place it in fonts/"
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
    log_info "Extracting Voltel..."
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
    xattr -cr "$VOLTEL_APP" 2>/dev/null || true
    spctl --add "$VOLTEL_APP" 2>/dev/null || true
    log_success "Voltel installed successfully"
}

# =============================================================================
# 安装运行引擎 Engine 11.7
# =============================================================================
install_engine() {
    log_info "Installing Engine 11.7..."
    if [ -f "$ENGINE_BIN" ]; then
        log_warn "Engine already installed, skipping"
        return
    fi
    mkdir -p "$VOLTEL_DIR"
    log_info "Extracting Engine 11.7 (this may take a few minutes)..."
    rm -rf "/tmp/Wine Devel.app"
    tar -xJf "$ENGINE_TARBALL" -C /tmp/
    local engine_app_bundle="/private/tmp/Wine Devel.app"
    [ -d "$engine_app_bundle" ] || log_error "Engine extraction failed (expected Wine Devel.app in tarball)"
    log_info "Copying Engine to Libraries..."
    cp -r "$engine_app_bundle/Contents/Resources/wine" "$ENGINE_DIR"
    log_info "Removing quarantine attribute from Engine binaries..."
    xattr -cr "$ENGINE_DIR" 2>/dev/null || true
    rm -rf "$engine_app_bundle" 2>/dev/null || true
    log_info "Creating engine launcher..."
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
# 创建 TDX bottle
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
# 获取 TDX bottle 路径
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
        for bottles_dir in "${BOTTLE_BASE_DIRS[@]}"; do
            BOTTLE_PATH=$(ls -dt "$bottles_dir"/*/ 2>/dev/null | head -1)
            [ -n "$BOTTLE_PATH" ] && break
        done
        BOTTLE_PATH="${BOTTLE_PATH%/}"
    fi
    
    [ -z "$BOTTLE_PATH" ] || [ ! -d "$BOTTLE_PATH" ] && log_error "TDX bottle path not found"
    export WINEPREFIX="$BOTTLE_PATH"
    log_info "TDX bottle path: $BOTTLE_PATH"
}

# =============================================================================
# 初始化 wineprefix（创建 drive_c 等），禁用 Gecko/Mono 弹窗
# =============================================================================
init_wineprefix() {
    log_info "Initializing wineprefix (wineboot --init)..."
    if [ -d "$BOTTLE_PATH/drive_c/windows/system32" ]; then
        log_warn "wineprefix already initialized, skipping"
        return
    fi
    
    export WINEPREFIX="$BOTTLE_PATH"
    # WINEDLLOVERRIDES 阻止 Gecko/Mono 弹窗
    WINEDLLOVERRIDES="mscoree=d;mshtml=d" "$ENGINE_BIN" wineboot --init 2>&1 | tail -5 || true
    
    sleep 3
    "$ENGINE_SERVER" -w 2>/dev/null || true
    sleep 2
    
    if [ ! -d "$BOTTLE_PATH/drive_c/windows/system32" ]; then
        log_error "wineboot failed, drive_c/windows/system32 not created"
    fi
    log_success "wineprefix initialized"
}

# =============================================================================
# 安装 mfc42（通达信需要）
# =============================================================================
install_mfc42() {
    log_info "Installing mfc42..."

    # 检查是否已装
    if find "$BOTTLE_PATH/drive_c/windows" -iname "mfc42.dll" 2>/dev/null | grep -q .; then
        log_warn "mfc42 already installed, skipping"
        return
    fi

    local tmpdir="/tmp/tdx_mfc42_install"
    rm -rf "$tmpdir"
    mkdir -p "$tmpdir"

    log_info "  Step 1/2: Extracting vcredist.exe from VC6RedistSetup_deu.exe..."
    "$CABEXTRACT_BUNDLE" -q "$VCRUN6_SRC/VC6RedistSetup_deu.exe" -d "$tmpdir" -L -F vcredist.exe 2>&1 | tail -2
    if [ ! -f "$tmpdir/vcredist.exe" ]; then
        log_error "Failed to extract vcredist.exe"
    fi
    log_success "  vcredist.exe extracted"

    log_info "  Step 2/2: Extracting mfc42.dll/mfc42u.dll from vcredist.exe..."
    "$CABEXTRACT_BUNDLE" -q "$tmpdir/vcredist.exe" -d "$BOTTLE_PATH/drive_c/windows/system32" -L -F "mfc42*.dll" 2>&1 | tail -2
    if [ ! -f "$BOTTLE_PATH/drive_c/windows/system32/mfc42.dll" ]; then
        log_error "Failed to extract mfc42.dll"
    fi
    log_success "  mfc42.dll + mfc42u.dll installed"

    rm -rf "$tmpdir"
    log_success "mfc42 installed successfully"
}

# =============================================================================
# 安装通达信（如果有安装包）
# =============================================================================
install_tdx() {
    if [ -z "$TDX_INSTALLER" ]; then
        log_warn "No TDX installer, skipping automatic install"
        log_info "  You can install manually later:"
        log_info "  cp <安装包> \"$BOTTLE_PATH/drive_c/\" && WINEPREFIX=\"$BOTTLE_PATH\" \"$ENGINE_BIN\" \"C:\\<安装包>\""
        return
    fi
    
    log_info "Installing 通达信..."
    
    # 检查是否已装（通过查找 TdxW.exe）
    if find "$BOTTLE_PATH/drive_c" -maxdepth 4 -name "TdxW.exe" -type f 2>/dev/null | grep -q .; then
        log_warn "通达信 already installed (found TdxW.exe), skipping installer"
        return
    fi
    
    cp "$TDX_INSTALLER" "$BOTTLE_PATH/drive_c/tdx_installer.exe"
    
    log_info ""
    log_info "===================================================="
    log_info "  📢 安装向导即将启动"
    log_info "===================================================="
    log_info "  1. 按默认设置/任意路径完成安装均可"
    log_info "  2. 安装完成后 **不要勾选** '立即运行'"
    log_info "  3. 点击 '完成' 关闭向导"
    log_info "===================================================="
    log_info ""
    
    export WINEPREFIX="$BOTTLE_PATH"
    
    # 后台启动安装程序，用户在 GUI 里点下一步完成安装
    WINEDLLOVERRIDES="mscoree=d;mshtml=d" "$ENGINE_BIN" "C:\\tdx_installer.exe" &
    local installer_pid=$!
    
    log_info "等待用户在 GUI 完成安装..."
    log_info "  (脚本会持续检测 TdxW.exe；安装向导未完成时请保持此终端打开)"
    
    # 每 5 秒查一次 TdxW.exe；不设固定上限，避免用户离开时安装流程被脚本中断
    local found=0
    local wait_count=0
    while true; do
        sleep 5
        if find "$BOTTLE_PATH/drive_c" -maxdepth 5 -name "TdxW.exe" -type f 2>/dev/null | grep -q .; then
            log_info "  检测到 TdxW.exe"
            found=1
            break
        fi
        wait_count=$((wait_count+1))
        if [ $((wait_count % 120)) -eq 0 ]; then
            log_warn "仍未检测到 TdxW.exe；请在安装向导中继续完成安装，或按 Ctrl+C 取消"
        fi
    done
    
    if [ $found -eq 1 ]; then
        log_info "等待安装向导自然退出..."
        log_info "  请确认已点击安装向导的“完成”，且没有勾选“立即运行”"
        for i in $(seq 1 120); do
            if ! pgrep -if "tdx_installer" >/dev/null 2>&1; then
                log_success "通达信安装向导已退出"
                break
            fi
            if [ "$i" -eq 60 ]; then
                log_warn "安装向导仍在运行，请在 GUI 中点击“完成”关闭安装器"
            fi
            sleep 5
        done
        
        if pgrep -if "tdx_installer" >/dev/null 2>&1; then
            log_warn "安装向导超时未退出，将强制关闭残留安装器并继续后续配置"
            pkill -9 -f "tdx_installer" 2>/dev/null || true
            sleep 2
        fi
    fi
    
    pkill -9 -f "winedbg" 2>/dev/null || true
    sleep 2
    
    log_success "通达信 installer finished"
}

# =============================================================================
# 自动发现 TdxW.exe 并转成 Windows 路径
# =============================================================================
find_tdxw_path() {
    log_info "Detecting TdxW.exe location..."
    
    local tdxw_unix=$(find "$BOTTLE_PATH/drive_c" -maxdepth 4 -name "TdxW.exe" -type f 2>/dev/null | head -1)
    
    if [ -z "$tdxw_unix" ]; then
        log_warn "TdxW.exe not found. 通达信 may not be installed."
        log_warn "将注册默认路径: C:\\new_tdx64\\TdxW.exe"
        log_warn "手动安装后如路径不同，请重新运行 register_app 更新 exe 路径"
        # 使用默认路径占位
        TDXW_PATH_WIN="C:\\new_tdx64\\TdxW.exe"
        TDXW_PATH_UNIX=""
        return
    fi
    
    local rel_path="${tdxw_unix#$BOTTLE_PATH/drive_c/}"
    TDXW_PATH_WIN="C:\\${rel_path//\//\\}"
    TDXW_PATH_UNIX="$tdxw_unix"
    
    log_success "Found TdxW.exe:"
    log_info "    Unix:    $TDXW_PATH_UNIX"
    log_info "    Windows: $TDXW_PATH_WIN"
}

# =============================================================================
# 安装中文字体
# =============================================================================
install_fonts() {
    log_info "Installing Chinese fonts..."
    local wine_fonts="$BOTTLE_PATH/drive_c/windows/Fonts"
    mkdir -p "$wine_fonts"
    cp "$FONTS_DIR/msyh.ttc"   "$wine_fonts/"
    cp "$FONTS_DIR/msyhbd.ttc" "$wine_fonts/"
    cp "$FONTS_DIR/msyhl.ttc"  "$wine_fonts/"
    cp "$FONTS_DIR/simhei.ttf" "$wine_fonts/"
    cp "$FONTS_DIR/simsun.ttc" "$wine_fonts/"
    
    "$ENGINE_BIN" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" /v "Microsoft YaHei (TrueType)"       /t REG_SZ /d "msyh.ttc"   /f 2>/dev/null || true
    "$ENGINE_BIN" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" /v "Microsoft YaHei Bold (TrueType)"  /t REG_SZ /d "msyhbd.ttc" /f 2>/dev/null || true
    "$ENGINE_BIN" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" /v "Microsoft YaHei Light (TrueType)" /t REG_SZ /d "msyhl.ttc"  /f 2>/dev/null || true
    "$ENGINE_BIN" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" /v "SimHei (TrueType)"               /t REG_SZ /d "simhei.ttf" /f 2>/dev/null || true
    "$ENGINE_BIN" reg add "HKEY_LOCAL_MACHINE\\Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts" /v "SimSun & NSimSun (TrueType)"     /t REG_SZ /d "simsun.ttc" /f 2>/dev/null || true
    log_success "Chinese fonts installed"
}

# =============================================================================
# 注册到 stock_console 并生成快捷 wrapper
# =============================================================================
deploy_runtime_scripts() {
    log_info "Registering 通达信 to stock_console..."
    local register_app="$CONSOLE_DIR/bin/register_app"
    [ -x "$register_app" ] || log_error "register_app not found: $register_app"
    
    "$register_app" \
        --preset tdx \
        --yes \
        --bottle "$BOTTLE_PATH" \
        --exe "$TDXW_PATH_WIN"
    
    log_success "通达信 registered to stock_console"
}

# =============================================================================
# 主流程
# =============================================================================
main() {
    echo ""
    echo "================================================="
    echo "   通达信 Mac 离线安装脚本"
    echo "   适用: Apple Silicon (M-series) + macOS 15+"
    echo "================================================="
    echo ""
    check_system
    select_installer
    validate_installer_package
    check_files
    install_voltel
    install_engine
    create_bottle
    get_bottle_path
    init_wineprefix
    install_fonts
    install_mfc42
    install_tdx
    find_tdxw_path
    deploy_runtime_scripts
    echo ""
    echo "================================================="
    log_success "通达信安装完成！"
    echo "================================================="
    echo ""
    printf "  TdxW.exe 路径: %s\n" "$TDXW_PATH_WIN"
    echo ""
    echo "  启动: $CONSOLE_DIR/scripts/tdx_start.sh"
    echo "  关闭: $CONSOLE_DIR/scripts/tdx_stop.sh"
    if [ -z "$TDXW_PATH_UNIX" ]; then
        echo ""
        echo "  注意: 未检测到 TdxW.exe，已注册默认路径 C:\\new_tdx64\\TdxW.exe"
        echo "  手动安装后如路径不同，请重新运行 register_app 更新 exe 路径"
    fi
    echo ""
}

main "$@"

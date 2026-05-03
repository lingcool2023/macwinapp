#!/bin/bash
# ============================================================
# 大智慧 365 自包含安装脚本 v4
# ============================================================
# v4 修复：register_app 必须有 --preset custom
# ============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC}   $1"; }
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
                DZH_INSTALLER="$PACKAGES_DIR/$custom_name"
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
        DZH_INSTALLER="${installers[0]}"
    else
        if [ -f "$PACKAGES_DIR/$choice" ]; then
            DZH_INSTALLER="$PACKAGES_DIR/$choice"
        else
            log_error "未找到: $PACKAGES_DIR/$choice"
        fi
    fi
    log_info "  选择: $(basename "$DZH_INSTALLER")"
}

# =============================================================================
# 验证安装包：解包检查内部 exe 是否为 64 位
# =============================================================================
validate_installer_package() {
    local inno_tool="$PACKAGES_DIR/innoextract.bundle/innoextract"
    [ -x "$inno_tool" ] || inno_tool=""

    source "$PROJECT_DIR/stock_console/lib/validate_installer.sh"
    # 临时关闭 set -e，防止验证函数返回非零时脚本退出
    set +e
    validate_installer "$DZH_INSTALLER" \
        ${inno_tool:+--innoextract "$inno_tool"} \
        --main-exe "dzh2.exe"
    local result=$?
    set -e

    if [ $result -eq 1 ]; then
        log_error "安装包验证不通过：内部仅包含 32 位程序。请更换 64 位安装包"
    fi
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DZH_DIR="$SCRIPT_DIR"
PACKAGES_DIR="$DZH_DIR/packages"
FONTS_DIR="$DZH_DIR/fonts"

VOLTEL_ZIP="$PACKAGES_DIR/Voltel.zip"
ENGINE_TARBALL="$PACKAGES_DIR/engine-11.7-osx64.tar.xz"
INNO_BUNDLE="$PACKAGES_DIR/innoextract.bundle"
INNO_BIN="$INNO_BUNDLE/innoextract"

VOLTEL_APP="/Applications/Voltel.app"
VOLTEL_CMD="$VOLTEL_APP/Contents/Resources/VoltelCmd"
VOLTEL_LIBS="$HOME/Library/Application Support/local.voltel-bottle/Libraries"
ENGINE_DIR="$VOLTEL_LIBS/Engine"
ENGINE_BIN="$ENGINE_DIR/bin/apprun"

BOTTLE_NAME="DZH"
DZH_INSTALL_REL="dzh"

EXTRACT_DIR="/tmp/dzh_extracted_$$"

STOCK_CONSOLE_DIR="$PROJECT_DIR/stock_console"
REGISTER_APP="$STOCK_CONSOLE_DIR/bin/register_app"

# Step 0: 选择安装包
log_info "==============================================="
log_info "  大智慧 365 安装脚本（自包含 v4）"
log_info "==============================================="
log_info ""
select_installer
validate_installer_package

# Step 1: 检查资源
log_info ""
log_info "Step 1: 检查资源..."

[ -f "$DZH_INSTALLER" ]   || log_error "找不到大智慧安装包: $DZH_INSTALLER"
[ -f "$VOLTEL_ZIP" ]      || log_error "找不到 Voltel.zip: $VOLTEL_ZIP"
[ -f "$ENGINE_TARBALL" ]    || log_error "找不到 Engine: $ENGINE_TARBALL"
[ -d "$INNO_BUNDLE" ]     || log_error "找不到 innoextract.bundle"
[ -x "$INNO_BIN" ]        || log_error "innoextract 不可执行"

log_success "  ✓ 365(64).exe ($(du -h "$DZH_INSTALLER" | cut -f1))"
log_success "  ✓ Voltel.zip ($(du -h "$VOLTEL_ZIP" | cut -f1))"
log_success "  ✓ engine-11.7 ($(du -h "$ENGINE_TARBALL" | cut -f1))"
log_success "  ✓ innoextract.bundle ($(du -sh "$INNO_BUNDLE" | cut -f1))"

if [ -d "$FONTS_DIR" ]; then
    font_count=$(ls "$FONTS_DIR"/*.tt[cf] 2>/dev/null | wc -l | tr -d ' ')
    [ "$font_count" -gt 0 ] && log_success "  ✓ 中文字体 ($font_count 个)"
fi
log_info ""

# Step 2: 装 Voltel
log_info "Step 2: 装 Voltel..."
if [ -d "$VOLTEL_APP" ]; then
    log_success "  Voltel 已装"
else
    INSTALL_TMP="/tmp/voltel_install_$$"
    rm -rf "$INSTALL_TMP"; mkdir -p "$INSTALL_TMP"
    unzip -q "$VOLTEL_ZIP" -d "$INSTALL_TMP"
    [ -d "$INSTALL_TMP/Whisky.app" ] || log_error "解压后没找到 Whisky.app"

    # 先清除隔离属性再修改（避免破坏代码签名导致 macOS 杀进程）
    xattr -rc "$INSTALL_TMP/Whisky.app" 2>/dev/null || true

    # 修改 CFBundleIdentifier 和 CFBundleName
    info_plist="$INSTALL_TMP/Whisky.app/Contents/Info.plist"
    plutil -replace CFBundleIdentifier -string "local.voltel-bottle" "$info_plist" 2>/dev/null || true
    plutil -replace CFBundleName -string "Voltel" "$info_plist" 2>/dev/null || true
    # 重命名内部可执行文件
    mv "$INSTALL_TMP/Whisky.app/Contents/Resources/WhiskyCmd" \
       "$INSTALL_TMP/Whisky.app/Contents/Resources/VoltelCmd" 2>/dev/null || true

    if [ ! -w "/Applications" ]; then
        sudo mv "$INSTALL_TMP/Whisky.app" "$VOLTEL_APP"
    else
        mv "$INSTALL_TMP/Whisky.app" "$VOLTEL_APP"
    fi
    rm -rf "$INSTALL_TMP"
    # 重签名 + 清除隔离
    codesign --force --deep -s - "$VOLTEL_APP" 2>/dev/null || true
    sudo xattr -dr com.apple.quarantine "$VOLTEL_APP" 2>/dev/null || true
    spctl --add "$VOLTEL_APP" 2>/dev/null || true
    log_success "  ✓ Voltel 装好"
fi
[ -f "$VOLTEL_CMD" ] || log_error "VoltelCmd 不存在"
log_info ""

# Step 3: 装 Wine
log_info "Step 3: 装 Engine 11.7..."
if [ -f "$ENGINE_BIN" ]; then
    log_success "  Engine 已装"
else
    log_info "  解压 engine-11.7-osx64.tar.xz..."
    mkdir -p "$VOLTEL_LIBS"
    
    # 解压到 /tmp，tarball 内部是 Wine Devel.app/
    tar -xJf "$ENGINE_TARBALL" -C /tmp/
    wine_app="/private/tmp/Wine Devel.app"
    [ -d "$wine_app" ] || log_error "Engine 解压失败，Wine Devel.app 未找到"
    
    # 从 .app bundle 中提取实际的 wine 目录
    log_info "  复制 Engine 到 Libraries..."
    cp -r "$wine_app/Contents/Resources/wine" "$ENGINE_DIR"
    log_info "  清除 Engine 二进制隔离属性..."
    xattr -cr "$ENGINE_DIR" 2>/dev/null || true
    rm -rf "$wine_app" 2>/dev/null || true
    
    # 创建 engine64 符号链接
    ln -sf "$ENGINE_DIR/bin/wine" "$ENGINE_DIR/bin/wine64"
    # 创建 apprun（不包含 "win" 的进程名）
    cp "$ENGINE_DIR/bin/wine" "$ENGINE_DIR/bin/apprun"
    
    [ -f "$ENGINE_BIN" ] || log_error "Engine 安装失败"
    log_success "  ✓ Engine 装好"
fi
log_info ""

# Step 4: 解压大智慧
log_info "Step 4: 解压大智慧（30秒-1分钟）..."
mkdir -p "$EXTRACT_DIR"
trap "rm -rf '$EXTRACT_DIR'" EXIT

cd "$EXTRACT_DIR"
"$INNO_BIN" --silent "$DZH_INSTALLER" 2>&1 | tail -3 || log_error "innoextract 解压失败"

[ -d "$EXTRACT_DIR/app" ] || log_error "没找到 app/ 目录"
DZH_MAIN_TMP="$EXTRACT_DIR/app/dzh2.exe"
[ -f "$DZH_MAIN_TMP" ] || log_error "没找到 dzh2.exe"

if ! file "$DZH_MAIN_TMP" | grep -q "x86-64"; then
    log_error "dzh2.exe 不是 64 位"
fi
log_success "  ✓ 解压完成"
log_info ""

# Step 5: 创建 bottle
log_info "Step 5: 创建 DZH bottle..."
EXISTING=$("$VOLTEL_CMD" list 2>/dev/null | grep -E "^$BOTTLE_NAME$|^$BOTTLE_NAME " | head -1)
if [ -n "$EXISTING" ]; then
    log_warn "  bottle 已存在"
else
    "$VOLTEL_CMD" create "$BOTTLE_NAME"
    sleep 3
fi

# 兼容新旧 bundle ID：新安装用 local.voltel-bottle，旧版用 com.isaacmarovitz.Whisky
BOTTLE_BASE_DIRS=(
    "$HOME/Library/Containers/local.voltel-bottle/Bottles"
    "$HOME/Library/Containers/com.isaacmarovitz.Whisky/Bottles"
)

BOTTLE_PATH=""
for bottles_dir in "${BOTTLE_BASE_DIRS[@]}"; do
    for b in "$bottles_dir"/*/; do
        [ -d "$b" ] || continue
        [ -f "$b/Metadata.plist" ] || continue
        name=$(plutil -extract info.name raw "$b/Metadata.plist" 2>/dev/null) || continue
        if [ "$name" = "$BOTTLE_NAME" ]; then
            BOTTLE_PATH="${b%/}"
            break
        fi
    done
    [ -n "$BOTTLE_PATH" ] && break
done
[ -z "$BOTTLE_PATH" ] && log_error "找不到 DZH bottle"
log_success "  ✓ Bottle: $BOTTLE_PATH"
log_info ""

# Step 6: 初始化 prefix
log_info "Step 6: 初始化 wineprefix..."
export WINEPREFIX="$BOTTLE_PATH"
if [ -d "$BOTTLE_PATH/drive_c/windows/system32" ]; then
    log_success "  已初始化"
else
    WINEDLLOVERRIDES="mscoree=d;mshtml=d" "$ENGINE_BIN" wineboot --init 2>&1 | tail -3
    sleep 3
    "$ENGINE_DIR/bin/wineserver" -w 2>/dev/null || true
    sleep 2
    [ ! -d "$BOTTLE_PATH/drive_c/windows/system32" ] && log_error "wineboot 失败"
    log_success "  ✓ 初始化完成"
fi
log_info ""

# Step 7: 装字体
log_info "Step 7: 装中文字体..."
WINE_FONTS_DIR="$BOTTLE_PATH/drive_c/windows/Fonts"
mkdir -p "$WINE_FONTS_DIR"

copied=0
if [ -d "$FONTS_DIR" ]; then
    for f in "$FONTS_DIR"/*.ttc "$FONTS_DIR"/*.ttf; do
        [ -f "$f" ] || continue
        name=$(basename "$f")
        if [ ! -f "$WINE_FONTS_DIR/$name" ]; then
            cp "$f" "$WINE_FONTS_DIR/"
            copied=$((copied+1))
        fi
    done
fi
log_success "  ✓ 复制了 $copied 个新字体"
log_info ""

# Step 8: 部署大智慧
log_info "Step 8: 部署大智慧到 bottle..."
DZH_INSTALL_PATH="$BOTTLE_PATH/drive_c/$DZH_INSTALL_REL"

if [ -d "$DZH_INSTALL_PATH" ]; then
    log_warn "  $DZH_INSTALL_PATH 已存在"
    read -p "  覆盖？(y/n): " do_replace
    if [ "$do_replace" = "y" ]; then
        rm -rf "$DZH_INSTALL_PATH"
    fi
fi

if [ ! -d "$DZH_INSTALL_PATH" ]; then
    log_info "  复制文件（约 1-3 分钟）..."
    mkdir -p "$DZH_INSTALL_PATH"
    cp -R "$EXTRACT_DIR/app/"* "$DZH_INSTALL_PATH/"
    
    for extra in "{commondocs}" "{userdocs}" "{commonappdata}" "{userappdata}"; do
        if [ -d "$EXTRACT_DIR/$extra" ]; then
            cp -R "$EXTRACT_DIR/$extra" "$DZH_INSTALL_PATH/" 2>/dev/null || true
        fi
    done
fi

[ -f "$DZH_INSTALL_PATH/dzh2.exe" ] || log_error "复制后找不到 dzh2.exe"
log_success "  ✓ 大智慧部署到 C:\\$DZH_INSTALL_REL\\"
log_info ""

# Step 8b: 修复 chromium 白页问题（禁用 swiftshader）
log_info "Step 8b: 修复 chromium 白页问题..."
SWIFT_DIR="$DZH_INSTALL_PATH/frameplugins/chrome/swiftshader"
if [ -d "$SWIFT_DIR" ]; then
    mv "$SWIFT_DIR" "${SWIFT_DIR}.bak"
    log_success "  ✓ 禁用 swiftshader（重命名为 swiftshader.bak）"
    log_info "    原理: swiftshader 在 wine ARM Mac 上渲染异常，"
    log_info "    禁用后 chromium 改用 ANGLE 库走 D3D→wine→Metal 路径"
elif [ -d "${SWIFT_DIR}.bak" ]; then
    log_info "  swiftshader 已禁用，跳过"
else
    log_warn "  swiftshader 目录不存在，跳过"
fi
log_info ""

# Step 9: 注册到控制台
log_info "Step 9: 注册到控制台..."
if [ -x "$REGISTER_APP" ]; then
    set +e
    "$REGISTER_APP" \
        --preset custom \
        --id dzh \
        --name "大智慧365" \
        --bottle "$BOTTLE_PATH" \
        --wine-dir "Engine" \
        --exe "C:\\$DZH_INSTALL_REL\\dzh2.exe" \
        --env "WINEDLLOVERRIDES=mscoree=d;mshtml=d" \
        --process dzh2 \
        --process DZHLogin \
        --process DZHdump \
        --process DZHWeb \
        --process dzhbrowser \
        --process SLDesktopAgent \
        --log-path "~/dzh_run.log" \
        --yes
    REG_EXIT=$?
    set -e
    
    if [ $REG_EXIT -eq 0 ]; then
        log_success "  ✓ 已注册"
    else
        log_warn "  注册失败 (exit $REG_EXIT)，但安装已完成"
    fi
else
    log_warn "  控制台未部署，跳过注册"
fi
log_info ""

# Step 10: 测试启动
log_info "Step 10: 测试启动..."
log_info "==============================================="

pkill -9 -f "dzh2\|DZHLogin\|dzhbrowser" 2>/dev/null || true
"$ENGINE_DIR/bin/wineserver" -k 2>/dev/null || true
sleep 2

WINEDLLOVERRIDES="mscoree=d;mshtml=d" "$ENGINE_BIN" "C:\\$DZH_INSTALL_REL\\dzh2.exe" > ~/dzh_run.log 2>&1 &
LAUNCH_PID=$!
log_info "  PID: $LAUNCH_PID, 等 30 秒看是否稳定..."

DEAD_AT=0
for i in $(seq 1 30); do
    sleep 1
    if ! pgrep -f "dzh2\.exe" > /dev/null 2>&1; then
        DEAD_AT=$i
        break
    fi
done

if [ $DEAD_AT -gt 0 ]; then
    log_warn "  ✗ 主程序在第 $DEAD_AT 秒后退出"
    tail -20 ~/dzh_run.log | grep -v "VK_\|^	\|mvk-info" | tail -15
else
    COUNT=$(pgrep -f "dzh" | wc -l | tr -d ' ')
    log_success "  ✓ 30 秒后仍存活，相关进程: $COUNT"
fi

log_info ""
log_success "==============================================="
log_success "  ✓ 大智慧 365 安装完成"
log_success "==============================================="
log_info ""
log_info "  Bottle:    $BOTTLE_PATH"
log_info "  主程序:    C:\\$DZH_INSTALL_REL\\dzh2.exe"
log_info "  日志:      ~/dzh_run.log"
log_info ""
if [ -x "$REGISTER_APP" ]; then
    log_info "  控制台命令:"
    log_info "    list:   $STOCK_CONSOLE_DIR/bin/list_apps"
    log_info "    start:  $STOCK_CONSOLE_DIR/bin/start_app dzh"
    log_info "    stop:   $STOCK_CONSOLE_DIR/bin/stop_app dzh"
fi

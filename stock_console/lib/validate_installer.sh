#!/bin/bash
# =============================================================================
# validate_installer.sh - 验证 Windows 安装包是否包含 64 位程序
#
# 用法:
#   validate_installer <installer_path> [选项]
#
# 选项:
#   --innoextract <path>   innoextract 工具路径（解包 InnoSetup 安装包）
#   --main-exe <name>      指定要检查的主程序文件名（如 TdxW.exe）
#   --allow-32bit          32 位程序不阻断，降级为警告（用于 CrossOver Wine 等支持 WoW64 的环境）
#
# 返回:
#   0 - ✅ 通过（包含 64 位程序）
#   1 - ❌ 不通过（内部仅有 32 位程序，不符合要求）
#   2 - ⚠️ 无法确定或 32 位但允许（格式不支持解包，或 --allow-32bit 时 32 位降级）
#
# 核心逻辑：
#   1. 优先用 innoextract 解包，检查内部主程序的 PE 格式
#   2. 回退检查安装包自身的 PE 头
#
# 注意：此脚本提供内部函数 _log_error（不 exit），与外部 log_error（exit）区分。
#       返回码通过 return 传递，不在内部函数中直接 exit。
# =============================================================================

# 彩色输出（调用方已定义则复用）
if ! type log_info &>/dev/null 2>&1; then
    RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
    log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
    log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
    log_warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }
    log_error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
fi

validate_installer() {
    local installer="$1"
    local innoextract_path=""
    local main_exe=""
    local allow_32bit=0
    local tmpdir="/tmp/validate_$$"

    # 解析参数
    shift
    while [ $# -gt 0 ]; do
        case "$1" in
            --innoextract) innoextract_path="$2"; shift 2 ;;
            --main-exe)    main_exe="$2"; shift 2 ;;
            --allow-32bit) allow_32bit=1; shift ;;
            *) shift ;;
        esac
    done

    [ -f "$installer" ] || { echo "[ERROR] 安装包不存在: $installer"; return 1; }

    local installer_name=$(basename "$installer")
    log_info "验证安装包: $installer_name"

    rm -rf "$tmpdir"
    mkdir -p "$tmpdir"

    # ----- 策略 1: 用 innoextract 解包检查 -----
    if [ -n "$innoextract_path" ] && [ -x "$innoextract_path" ]; then
        log_info "  使用 innoextract 解包检查..."
        if "$innoextract_path" --silent "$installer" -d "$tmpdir" 2>/dev/null; then
            local result=2
            if [ -n "$main_exe" ]; then
                # 查找指定的主程序
                local target
                target=$(find "$tmpdir" -name "$main_exe" -type f 2>/dev/null | head -1)
                if [ -n "$target" ]; then
                    _check_pe_format "$target" "$main_exe" || true
                    result=$?
                else
                    log_warn "  解包后未找到 $main_exe，检查所有 exe..."
                    _check_all_exe "$tmpdir" || true
                    result=$?
                fi
            else
                _check_all_exe "$tmpdir" || true
                result=$?
            fi
            rm -rf "$tmpdir"
            # --allow-32bit 时将 1（32位阻断）降级为 0（放行）
            if [ $allow_32bit -eq 1 ] && [ $result -eq 1 ]; then
                log_info "  32 位程序，--allow-32bit 已放行，继续安装"
                result=0
            fi
            return $result
        else
            log_info "  innoextract 无法解包（非 InnoSetup 格式），改用 PE 头检查..."
        fi
    fi

    # ----- 策略 2: 检查安装包自身的 PE 头 -----
    rm -rf "$tmpdir"
    local file_type
    file_type=$(file "$installer" 2>/dev/null)

    if echo "$file_type" | grep -q "PE32+"; then
        log_success "  安装包本身为 PE32+ (64-bit) ✅"
        return 0
    elif echo "$file_type" | grep -q "PE32"; then
        log_warn "  安装包本身为 PE32 (32-bit)，内部可能包含 64 位程序"
        log_warn "  无法自动解包验证，需用户判断"
        return 2
    else
        log_warn "  无法识别该文件格式: $file_type"
        return 2
    fi
}

# 检查单个 exe 的 PE 格式（内部函数，不 exit）
_check_pe_format() {
    local exe_path="$1"
    local exe_name="${2:-$(basename "$exe_path")}"
    local ftype
    ftype=$(file "$exe_path" 2>/dev/null)

    if echo "$ftype" | grep -q "PE32+"; then
        log_success "  $exe_name = PE32+ (64-bit) ✅"
        return 0
    elif echo "$ftype" | grep -q "PE32"; then
        log_warn "  $exe_name = PE32 (32-bit)"
        return 1
    else
        log_warn "  $exe_name 不是标准 PE 文件: $ftype"
        return 2
    fi
}

# 检查解包目录中的所有 exe（内部函数，不 exit）
_check_all_exe() {
    local dir="$1"
    local found_64=0
    local found_32=0

    while IFS= read -r exe; do
        [ -z "$exe" ] && continue
        local name=$(basename "$exe")
        local ftype
        ftype=$(file "$exe" 2>/dev/null)

        if echo "$ftype" | grep -q "PE32+"; then
            log_success "  $name = PE32+ (64-bit) ✅"
            found_64=1
        elif echo "$ftype" | grep -q "PE32"; then
            log_info "  $name = PE32 (32-bit)"
            found_32=1
        fi
    done < <(find "$dir" -name "*.exe" -type f 2>/dev/null)

    if [ $found_64 -eq 1 ]; then
        return 0
    elif [ $found_32 -eq 1 ]; then
        log_warn "  解包后仅发现 32 位程序，未发现 64 位程序"
        return 1
    else
        log_warn "  解包后未找到任何 exe 文件"
        return 2
    fi
}

# 如果直接执行此脚本，则运行验证（供测试用）
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    if [ $# -lt 1 ]; then
        echo "用法: $0 <installer_path> [--innoextract <path>] [--main-exe <name>]"
        exit 1
    fi
    validate_installer "$@"
    exit $?
fi

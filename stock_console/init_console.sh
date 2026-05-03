#!/bin/bash
# =============================================================================
# init_console - 初始化控制台
# 
# 从 ~/ths_start.sh 和 ~/tdx_start.sh 提取配置，生成 stock_apps.json
# 
# 核心逻辑全部委托给 Python，避免 bash 对反斜杠的处理问题
# =============================================================================

set -e

CONSOLE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="$CONSOLE_DIR/stock_apps.json"
export CONSOLE_DIR CONFIG_FILE

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

if [ ! -x "/usr/bin/python3" ]; then
    log_error "需要 /usr/bin/python3（macOS 自带）"
fi

mkdir -p "$CONSOLE_DIR/bin"
mkdir -p "$CONSOLE_DIR/lib"
mkdir -p "$CONSOLE_DIR/scripts"

log_info "检测已安装的股票软件..."

# =============================================================================
# 所有 JSON 生成工作委托给 Python，避免 bash 的反斜杠陷阱
# =============================================================================
/usr/bin/python3 << 'PYEOF'
import os
import re
import json
from pathlib import Path

HOME = Path.home()
CONFIG_FILE = Path(os.environ["CONFIG_FILE"])


def parse_start_sh(path):
    """
    解析一个 start.sh 文件，提取 bottle_path 和 exe_path_win
    返回 (bottle_path, exe_path_win) 或 None
    """
    if not path.exists():
        return None
    
    with open(path, encoding='utf-8') as f:
        content = f.read()
    
    # 提取 WHISKY_BOTTLE="..."
    bottle_match = re.search(r'^WHISKY_BOTTLE="([^"]+)"', content, re.MULTILINE)
    if not bottle_match:
        return None
    bottle = bottle_match.group(1)
    
    # 提取 exe 路径：在 "$WINELOADER" 或 "$WHISKY_WINE/bin/wine" 之后
    # 原 shell 脚本里写的是 "C:\\thsnewbottle\\同花顺\\hexin.exe"
    # 读文件时 Python 看到的原文本是 C:\\thsnewbottle\\... （双反斜杠字符串）
    exe_match = re.search(
        r'(?:\$WINELOADER|\$WHISKY_WINE/bin/wine)"\s+"([^"]+)"',
        content
    )
    if not exe_match:
        return None
    
    # 这里匹配到的字符串里，\\ 是文件原始的"两个字符"：反斜杠+反斜杠
    # bash 里 "\\" 表示字面量 \ 
    # 所以我们要把文件文本里的 \\ 替换成 \
    exe_raw = exe_match.group(1)
    exe_path = exe_raw.replace('\\\\', '\\')
    
    return (bottle, exe_path)


def build_ths_app(bottle, exe):
    return {
        "id": "ths",
        "name": "同花顺",
        "bottle_path": bottle,
        "wine_dir": "window-over",
        "exe_path_win": exe,
        "args": [
            "launcher=1",
            "--disable-gpu",
            "--disable-gpu-compositing",
            "--disable-software-rasterizer",
            "--disable-accelerated-2d-canvas",
            "--use-gl=swiftshader",
            "--no-sandbox",
            "--in-process-gpu"
        ],
        "env": {
            "DOTNET_EnableWriteXorExecute": "0",
            "DOTNET_SYSTEM_GLOBALIZATION_INVARIANT": "1",
            "WINEDLLOVERRIDES": "mscoree=d;mshtml=d"
        },
        "process_patterns": [
            "hexin", "HxExternal", "hxdaemon", "hxperfor",
            "xiadan", "hexinhelper", "hexinlauncher",
            "docookie", "UserGuide", "hevo"
        ],
        "log_path": "~/ths_run.log"
    }


def build_tdx_app(bottle, exe):
    return {
        "id": "tdx",
        "name": "通达信",
        "bottle_path": bottle,
        "wine_dir": "Wine",
        "exe_path_win": exe,
        "args": [
            "--disable-gpu",
            "--no-sandbox",
            "--disable-software-rasterizer",
            "--in-process-gpu"
        ],
        "env": {
            "WINEDEBUG": "-all",
            "WINEDLLOVERRIDES": "mscoree=d;mshtml=d"
        },
        "process_patterns": [
            "TdxW", "tdxcef", "AutoUpEx", "NodeTool",
            "QsAssist", "TdxNonSP", "TdxSP"
        ],
        "log_path": "~/tdx_run.log"
    }


# === 开始干活 ===
apps = []

# THS
ths_result = parse_start_sh(HOME / "ths_start.sh")
if ths_result:
    bottle, exe = ths_result
    print(f"  找到同花顺:")
    print(f"    bottle: {bottle}")
    print(f"    exe:    {exe}")
    apps.append(build_ths_app(bottle, exe))
    print(f"  已注册: 同花顺")
else:
    print(f"  未找到 ~/ths_start.sh，跳过 THS 迁移")

# TDX
tdx_result = parse_start_sh(HOME / "tdx_start.sh")
if tdx_result:
    bottle, exe = tdx_result
    print(f"  找到通达信:")
    print(f"    bottle: {bottle}")
    print(f"    exe:    {exe}")
    apps.append(build_tdx_app(bottle, exe))
    print(f"  已注册: 通达信")
else:
    print(f"  未找到 ~/tdx_start.sh，跳过 TDX 迁移")

# 写 JSON
data = {"version": 1, "apps": apps}

CONFIG_FILE.parent.mkdir(parents=True, exist_ok=True)
with open(CONFIG_FILE, 'w', encoding='utf-8') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)

print("")
print(f"配置写入: {CONFIG_FILE}")
PYEOF

chmod +x "$CONSOLE_DIR/bin"/* 2>/dev/null || true

echo ""
echo "================================================"
log_success "控制台初始化完成"
echo "================================================"
echo ""
echo "当前配置预览："
cat "$CONFIG_FILE"
echo ""

log_info "生成 scripts/ 快捷 wrapper..."
/usr/bin/python3 << 'PYEOF'
import json
from pathlib import Path

console_dir = Path(os.environ["CONSOLE_DIR"])
config_file = console_dir / "stock_apps.json"
scripts_dir = console_dir / "scripts"
scripts_dir.mkdir(parents=True, exist_ok=True)

with open(config_file, encoding="utf-8") as f:
    data = json.load(f)

for app in data.get("apps", []):
    app_id = app["id"]
    for action, target in (("start", "start_app"), ("stop", "stop_app")):
        path = scripts_dir / f"{app_id}_{action}.sh"
        path.write_text(
            f'''#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${{BASH_SOURCE[0]}}")" && pwd)"
exec "$SCRIPT_DIR/../bin/{target}" "{app_id}"
''',
            encoding="utf-8",
        )
        path.chmod(0o755)
        print(f"  {path}")
PYEOF

echo ""
echo "下一步：测试 CLI"
echo ""
echo "  $CONSOLE_DIR/bin/list_apps"
echo "  $CONSOLE_DIR/bin/start_app ths"
echo "  $CONSOLE_DIR/bin/stop_app ths"
echo ""
echo "如从旧环境迁移了 ~/ths_start.sh / ~/ths_kill.sh / ~/tdx_start.sh / ~/tdx_kill.sh，确认新 wrapper 可用后可手动删除。"
echo ""

#!/bin/bash
# =============================================================================
# apps.sh - 股票软件控制台核心库
# 负责：JSON 解析、app 的增删改查
#
# 依赖 macOS 自带的 python3（/usr/bin/python3）解析 JSON
# =============================================================================

# 所有脚本的共享路径
LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONSOLE_DIR="$(cd "$LIB_DIR/.." && pwd)"
CONFIG_FILE="$CONSOLE_DIR/stock_apps.json"

# 颜色
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1" >&2; }
log_success() { echo -e "${GREEN}[OK]${NC} $1" >&2; }
log_warn()    { echo -e "${YELLOW}[WARN]${NC} $1" >&2; }
log_error()   { echo -e "${RED}[ERROR]${NC} $1" >&2; exit 1; }

# =============================================================================
# 确保配置文件存在
# =============================================================================
ensure_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        mkdir -p "$CONSOLE_DIR"
        cat > "$CONFIG_FILE" << 'EOF'
{
  "version": 1,
  "apps": []
}
EOF
    fi
}

# =============================================================================
# 读取所有 app 的 ID 列表
# 输出：每行一个 id
# =============================================================================
apps_list_ids() {
    ensure_config
    /usr/bin/python3 -c "
import json, sys
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    print(app['id'])
"
}

# =============================================================================
# 读取所有 app 的简要信息（id 和 name）
# 输出：每行 'id|name'
# =============================================================================
apps_list_names() {
    ensure_config
    /usr/bin/python3 -c "
import json, sys
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    print(f\"{app['id']}|{app['name']}\")
"
}

# =============================================================================
# 获取 app 的某个字段值
# 用法: app_get <id> <field>
# field: name / bottle_path / wine_dir / exe_path_win / log_path
# =============================================================================
app_get() {
    local app_id="$1"
    local field="$2"
    ensure_config
    /usr/bin/python3 -c "
import json, sys
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    if app['id'] == '$app_id':
        val = app.get('$field', '')
        if isinstance(val, str):
            print(val)
        break
"
}

# =============================================================================
# 获取 app 的 args（数组，以空格拼接）
# =============================================================================
app_get_args() {
    local app_id="$1"
    ensure_config
    /usr/bin/python3 -c "
import json
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    if app['id'] == '$app_id':
        args = app.get('args', [])
        print(' '.join(args))
        break
"
}

# =============================================================================
# 获取 app 的 env（每行一个 KEY=VALUE）
# =============================================================================
app_get_env() {
    local app_id="$1"
    ensure_config
    /usr/bin/python3 -c "
import json
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    if app['id'] == '$app_id':
        for k, v in app.get('env', {}).items():
            print(f'{k}={v}')
        break
"
}

# =============================================================================
# 获取 app 的 process_patterns（每行一个）
# =============================================================================
app_get_process_patterns() {
    local app_id="$1"
    ensure_config
    /usr/bin/python3 -c "
import json
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    if app['id'] == '$app_id':
        for p in app.get('process_patterns', []):
            print(p)
        break
"
}

# =============================================================================
# 获取 app 的 Windows 进程匹配范围（exe 完整路径 + 所在目录）
# 输出：每行一个固定字符串，用于从 ps command 中精确匹配
# =============================================================================
app_get_process_scopes() {
    local app_id="$1"
    ensure_config
    /usr/bin/python3 -c "
import json, ntpath
with open('$CONFIG_FILE') as f:
    data = json.load(f)
for app in data.get('apps', []):
    if app['id'] == '$app_id':
        exe = app.get('exe_path_win', '')
        if exe:
            print(exe)
            dirname = ntpath.dirname(exe)
            if dirname and dirname != exe:
                print(dirname)
        break
"
}

# =============================================================================
# 检查 app 是否存在
# =============================================================================
app_exists() {
    local app_id="$1"
    apps_list_ids | grep -q "^$app_id\$"
}

# =============================================================================
# 添加或更新 app（传入完整 JSON 对象）
# 用法: app_upsert <id> <json_object_string>
# =============================================================================
app_upsert() {
    local app_id="$1"
    local json_obj="$2"
    ensure_config
    
    /usr/bin/python3 -c "
import json, sys
with open('$CONFIG_FILE') as f:
    data = json.load(f)

new_app = json.loads('''$json_obj''')
# 强制 id 字段一致
new_app['id'] = '$app_id'

# 找到已存在的 update，否则 append
found = False
for i, app in enumerate(data['apps']):
    if app['id'] == '$app_id':
        data['apps'][i] = new_app
        found = True
        break
if not found:
    data['apps'].append(new_app)

with open('$CONFIG_FILE', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
"
}

# =============================================================================
# 删除 app
# 用法: app_remove <id>
# =============================================================================
app_remove() {
    local app_id="$1"
    ensure_config
    
    /usr/bin/python3 -c "
import json
with open('$CONFIG_FILE') as f:
    data = json.load(f)

data['apps'] = [a for a in data['apps'] if a['id'] != '$app_id']

with open('$CONFIG_FILE', 'w') as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
"
}

# =============================================================================
# 展开路径中的 ~
# =============================================================================
expand_path() {
    local path="$1"
    echo "${path/#\~/$HOME}"
}

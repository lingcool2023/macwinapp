#!/bin/bash
# =============================================================================
# process.sh - 进程管理库
# 负责：判断 app 是否运行、清理 app 进程
# 
# 注意：app_start 委托给 launch_app.py 执行，避免 bash 反斜杠转义问题
# =============================================================================

# =============================================================================
# 检查 app 是否在运行
# 优先按 Windows exe/安装目录匹配，避免同系列软件的 helper 进程名互相误判。
# 如果没有 exe_path_win，才回退到 process_patterns。
# =============================================================================
app_is_running() {
    local app_id="$1"

    while IFS= read -r scope; do
        [ -z "$scope" ] && continue
        if ps -axo command= | grep -F "$scope" | grep -v grep > /dev/null 2>&1; then
            return 0
        fi
    done <<< "$(app_get_process_scopes "$app_id")"

    if [ -n "$(app_get "$app_id" "exe_path_win")" ]; then
        return 1
    fi

    while IFS= read -r pattern; do
        [ -z "$pattern" ] && continue
        if pgrep -if "$pattern" > /dev/null 2>&1; then
            return 0
        fi
    done <<< "$(app_get_process_patterns "$app_id")"
    
    return 1
}

# =============================================================================
# 获取 app 的主进程 PID
# =============================================================================
app_get_main_pid() {
    local app_id="$1"

    while IFS= read -r scope; do
        [ -z "$scope" ] && continue
        local pid=$(ps -axo pid=,command= | grep -F "$scope" | grep -v grep | awk '{print $1}' | head -1)
        if [ -n "$pid" ]; then
            echo "$pid"
            return 0
        fi
    done <<< "$(app_get_process_scopes "$app_id")"

    if [ -n "$(app_get "$app_id" "exe_path_win")" ]; then
        return 1
    fi

    while IFS= read -r pattern; do
        [ -z "$pattern" ] && continue
        local pid=$(pgrep -if "$pattern" 2>/dev/null | head -1)
        if [ -n "$pid" ]; then
            echo "$pid"
            return 0
        fi
    done <<< "$(app_get_process_patterns "$app_id")"
    
    return 1
}

# =============================================================================
# 兜底清理 app 进程
# 优先只杀命令行包含该 app Windows exe/安装目录的进程，避免同系列 app 误杀。
# =============================================================================
app_kill_scoped_processes() {
    local app_id="$1"

    if [ -n "$(app_get "$app_id" "exe_path_win")" ]; then
        while IFS= read -r scope; do
            [ -z "$scope" ] && continue
            ps -axo pid=,command= \
                | grep -F "$scope" \
                | grep -v grep \
                | awk '{print $1}' \
                | while read -r pid; do
                    [ -z "$pid" ] && continue
                    kill -9 "$pid" 2>/dev/null || true
                done
        done <<< "$(app_get_process_scopes "$app_id")"
        return 0
    fi

    while IFS= read -r pattern; do
        [ -z "$pattern" ] && continue
        pkill -9 -if "$pattern" 2>/dev/null || true
    done <<< "$(app_get_process_patterns "$app_id")"
}

# =============================================================================
# 启动前清理残留进程（不要求 app 当前处于“运行中”）
# =============================================================================
app_cleanup_before_start() {
    local app_id="$1"
    local bottle_path=$(app_get "$app_id" "bottle_path")
    local wine_dir=$(app_get "$app_id" "wine_dir")
    # 兼容新旧路径
    local voltel_base="$HOME/Library/Application Support"
    if [ -d "$voltel_base/local.voltel-bottle/Libraries/$wine_dir" ]; then
        local engine_dir="$voltel_base/local.voltel-bottle/Libraries/$wine_dir"
    else
        local engine_dir="$voltel_base/com.isaacmarovitz.Whisky/Libraries/$wine_dir"
    fi

    if [ -x "$engine_dir/bin/wineserver" ]; then
        WINEPREFIX="$bottle_path" "$engine_dir/bin/wineserver" -k 2>/dev/null || true
    fi
    
    app_kill_scoped_processes "$app_id"
    
    sleep 2
}

# =============================================================================
# 启动 app（委托给 launch_app.py）
# =============================================================================
app_start() {
    local app_id="$1"
    
    if ! app_exists "$app_id"; then
        log_error "App '$app_id' not found in config"
    fi
    
    local name=$(app_get "$app_id" "name")
    
    if app_is_running "$app_id"; then
        log_warn "$name: detected running or residual processes, cleaning up before restart"
        app_cleanup_before_start "$app_id"
        if app_is_running "$app_id"; then
            log_warn "App '$app_id' already running"
            return 0
        fi
    fi
    
    log_info "Starting $name..."
    
    # 调用 Python 启动脚本（避免 bash 反斜杠问题）
    local launch_py="$LIB_DIR/launch_app.py"
    /usr/bin/python3 "$launch_py" "$app_id"
    
    # 等 3 秒让进程启动
    sleep 3
    
    if app_is_running "$app_id"; then
        log_success "$name started"
    else
        local log_path=$(expand_path "$(app_get "$app_id" "log_path")")
        log_warn "$name may not have started correctly. Check log: $log_path"
    fi
}

# =============================================================================
# 关闭 app（wineserver -k + process_patterns 兜底）
# =============================================================================
app_stop() {
    local app_id="$1"
    
    if ! app_exists "$app_id"; then
        log_error "App '$app_id' not found in config"
    fi
    
    local name=$(app_get "$app_id" "name")
    local bottle_path=$(app_get "$app_id" "bottle_path")
    local wine_dir=$(app_get "$app_id" "wine_dir")
    
    if ! app_is_running "$app_id"; then
        log_info "$name is not running"
        return 0
    fi
    
    log_info "Stopping $name..."
    
    # 兼容新旧路径
    local voltel_base="$HOME/Library/Application Support"
    if [ -d "$voltel_base/local.voltel-bottle/Libraries/$wine_dir" ]; then
        local engine_dir="$voltel_base/local.voltel-bottle/Libraries/$wine_dir"
    else
        local engine_dir="$voltel_base/com.isaacmarovitz.Whisky/Libraries/$wine_dir"
    fi

    # Step 1: wineserver -k 精准关闭这个 bottle
    WINEPREFIX="$bottle_path" "$engine_dir/bin/wineserver" -k 2>/dev/null || true
    sleep 2
    
    # Step 2: 按 process_patterns 强杀残留
    app_kill_scoped_processes "$app_id"
    sleep 1
    
    if app_is_running "$app_id"; then
        log_warn "$name: some processes may still be running"
    else
        log_success "$name stopped"
    fi
}

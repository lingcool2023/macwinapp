#!/usr/bin/env python3
"""
launch_app.py - 用 Python 启动 app

用法: launch_app.py <app_id>

设计要点：
1. 直接运行 Windows exe，保持和旧 ths_start.sh / tdx_start.sh 一致
2. 反斜杠通过 argv 传递，完全不经过 shell，保证完整性
"""

import json
import os
import subprocess
import sys
from pathlib import Path

def discover_display():
    display = os.environ.get('DISPLAY')
    if display:
        return display
    try:
        result = subprocess.run(
            ['/bin/launchctl', 'getenv', 'DISPLAY'],
            check=False,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        display = result.stdout.strip()
        if display:
            return display
    except OSError:
        pass
    for socket_path in Path('/private/tmp').glob('com.apple.launchd.*/org.xquartz:0'):
        return str(socket_path)
    return None

def windows_c_path_to_unix(bottle_path, win_path):
    normalized = win_path.replace('/', '\\')
    if len(normalized) < 3 or normalized[1:3] != ':\\':
        return None
    drive = normalized[0].lower()
    if drive != 'c':
        return None
    rel_parts = [part for part in normalized[3:].split('\\') if part]
    return Path(bottle_path) / 'drive_c' / Path(*rel_parts)

def main():
    if len(sys.argv) != 2:
        print("Usage: launch_app.py <app_id>", file=sys.stderr)
        sys.exit(1)
    
    app_id = sys.argv[1]
    
    home = Path.home()
    console_dir = Path(__file__).resolve().parent.parent
    config_file = console_dir / "stock_apps.json"
    
    with open(config_file) as f:
        data = json.load(f)
    
    app = None
    for a in data.get('apps', []):
        if a['id'] == app_id:
            app = a
            break
    
    if not app:
        print(f"App '{app_id}' not found", file=sys.stderr)
        sys.exit(1)
    
    bottle_path = app['bottle_path']
    wine_dir = app['wine_dir']
    exe_path_win = app['exe_path_win']
    args = app.get('args', [])
    env_config = app.get('env', {})
    log_path_raw = app.get('log_path', '~/app_run.log')
    log_path = str(home) + log_path_raw[1:] if log_path_raw.startswith('~') else log_path_raw
    
    # 兼容新旧路径：新安装用 local.voltel-bottle，旧版用 com.isaacmarovitz.Whisky
    for base_id in ["local.voltel-bottle", "com.isaacmarovitz.Whisky"]:
        candidate = home / "Library" / "Application Support" / base_id / "Libraries" / wine_dir
        if (candidate / "bin" / ("apprun" if wine_dir != "window-over" else "wineloader")).exists():
            engine_full = candidate
            break
    else:
        engine_full = home / "Library" / "Application Support" / "local.voltel-bottle" / "Libraries" / wine_dir

    # 确定 launcher
    if wine_dir == "window-over":
        launcher = str(engine_full / "bin" / "wineloader")
    else:
        launcher = str(engine_full / "bin" / "apprun")
    
    if not os.path.exists(launcher):
        print(f"Launcher not found: {launcher}", file=sys.stderr)
        sys.exit(1)
    
    # 环境变量
    env = os.environ.copy()
    env['HOME'] = str(home)
    env['USER'] = os.environ.get('USER') or os.environ.get('LOGNAME') or home.name
    env['LOGNAME'] = env['USER']
    env['SHELL'] = os.environ.get('SHELL', '/bin/bash')
    env['LANG'] = os.environ.get('LANG', 'C.UTF-8')
    env.setdefault('LC_CTYPE', env['LANG'])
    env.setdefault('COMMAND_MODE', 'unix2003')
    env.setdefault('__CF_USER_TEXT_ENCODING', f"0x{os.getuid():X}:0x19:0x34")
    display = discover_display()
    if display:
        env['DISPLAY'] = display
    env['WINEPREFIX'] = bottle_path
    env['WINESERVER'] = str(engine_full / "bin" / "wineserver")
    env['WINELOADER'] = str(engine_full / "bin" / "wineloader")

    if wine_dir == "window-over":
        env['CX_ROOT'] = str(engine_full)
        env['WINEDLLPATH'] = f"{engine_full}/lib/wine/x86_64-windows:{engine_full}/lib/wine/i386-windows:{engine_full}/lib/wine"
    
    for k, v in env_config.items():
        env[k] = v
    
    # 直接运行 Windows exe。THS 在 CrossOver Wine 下用 start.exe /exec
    # 可能触发安装路径/工作目录相关异常，旧版脚本的直启方式更稳定。
    cmd = [launcher, exe_path_win] + args
    work_dir = windows_c_path_to_unix(bottle_path, exe_path_win)
    if work_dir:
        work_dir = str(work_dir.parent)
        env['PWD'] = work_dir
    
    # 打印调试信息到 stderr（给 process.sh 看到）
    print(f"Launching: {' '.join(repr(x) for x in cmd[:2])}...", file=sys.stderr)
    print(f"Working directory: {work_dir or '(default)'}", file=sys.stderr)
    print(f"Environment: DISPLAY={env.get('DISPLAY')} LANG={env.get('LANG')} LC_CTYPE={env.get('LC_CTYPE')} PWD={env.get('PWD')} __CF_USER_TEXT_ENCODING={env.get('__CF_USER_TEXT_ENCODING')}", file=sys.stderr)
    
    # 输出到日志
    log_f = open(log_path, 'w')
    
    # 启动（detach 让它后台跑）
    proc = subprocess.Popen(
        cmd,
        stdout=log_f,
        stderr=subprocess.STDOUT,
        stdin=subprocess.DEVNULL,
        env=env,
        cwd=work_dir or None,
        start_new_session=True,
    )
    
    print(f"Started with PID {proc.pid}")
    print(f"Log: {log_path}")

if __name__ == '__main__':
    main()

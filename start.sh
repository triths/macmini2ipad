#!/bin/bash
# 启动 ipad_sidecar web 服务
# 用法: ./start.sh [--bg]
#   --bg  后台启动（日志写入 debug.log）
# 可通过环境变量覆盖: SIDECAR_PORT(默认80) SIDECAR_HOST(默认0.0.0.0)

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# 端口与监听地址
PORT="${SIDECAR_PORT:-80}"
HOST="${SIDECAR_HOST:-0.0.0.0}"

# 优先使用项目内 .venv 的 python
if [ -x "$SCRIPT_DIR/.venv/bin/python" ]; then
    PYTHON="$SCRIPT_DIR/.venv/bin/python"
else
    PYTHON="${SIDECAR_PYTHON:-$(command -v python3 || echo /usr/bin/python3)}"
fi

# 80 等特权端口需要 root 权限
#if [ "$PORT" -lt 1024 ] && [ "$(id -u)" -ne 0 ]; then
#    echo "端口 $PORT 需要 root 权限，请使用 sudo 运行本脚本" >&2
#    exit 1
#fi

# 打印局域网访问地址（非 0.0.0.0 时直接用该地址）
get_lan_ip() {
    if [ "$HOST" != "0.0.0.0" ]; then
        echo "$HOST"
        return
    fi
    # 优先 en0，其次任意活动的 IPv4
    local ip
    ip=$(ipconfig getifaddr en0 2>/dev/null || true)
    [ -z "$ip" ] && ip=$(ipconfig getifaddr en1 2>/dev/null || true)
    [ -z "$ip" ] && ip=$(ifconfig 2>/dev/null | awk '/inet / && $2 != "127.0.0.1" {print $2; exit}')
    echo "${ip:-127.0.0.1}"
}

LAN_IP="$(get_lan_ip)"
echo "启动 ipad_sidecar 服务..."
echo "监听: ${HOST}:${PORT}"
echo "访问: http://${LAN_IP}:${PORT}"

# 触发一次连接 iPad：设置期望状态为连接、失败计数清零，并确保随航循环进程在运行
trigger_connect() {
    echo 1 > "$SCRIPT_DIR/sidecar/connect_flag"
    echo 0 > "$SCRIPT_DIR/sidecar/num"
    sh "$SCRIPT_DIR/sidecar/run.sh" health_check
    echo "已触发连接 iPad"
}

# 在新终端窗口中执行 nanobot gateway
start_nanobot() {
    local cmd="nanobot gateway"
    osascript <<EOF
tell application "Terminal"
    activate
    do script "$cmd"
end tell
EOF
    echo "已在新终端窗口中执行: $cmd"
}

# 前台启动会 exec 替换当前进程，因此在启动服务前先在新终端启动 nanobot gateway
start_nanobot

# 服务已在运行时跳过启动，避免端口冲突
if pgrep -f "$SCRIPT_DIR/main.py" > /dev/null 2>&1; then
    echo "服务已在运行，跳过启动"
    trigger_connect
elif [ "$1" = "--bg" ]; then
    nohup "$PYTHON" "$SCRIPT_DIR/main.py" >> "$SCRIPT_DIR/debug.log" 2>&1 &
    echo "已后台启动，PID=$!，日志: $SCRIPT_DIR/debug.log"
    trigger_connect
else
    # 前台启动会 exec 替换当前进程，先触发连接
    trigger_connect
    exec "$PYTHON" "$SCRIPT_DIR/main.py"
fi

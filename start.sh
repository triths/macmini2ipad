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

if [ "$1" = "--bg" ]; then
    nohup "$PYTHON" "$SCRIPT_DIR/main.py" >> "$SCRIPT_DIR/debug.log" 2>&1 &
    echo "已后台启动，PID=$!，日志: $SCRIPT_DIR/debug.log"
else
    exec "$PYTHON" "$SCRIPT_DIR/main.py"
fi

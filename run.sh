#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_FILE="$SCRIPT_DIR/debug.log"
PYTHON="${SIDECAR_PYTHON:-$(command -v python3 || echo /usr/bin/python3)}"

# check: 单纯检查进程是否存在
check() {
    pid=`pgrep -f "${process_name}"`
    if [ -z "$pid" ]; then
        echo "not running"
    else
        echo "running"
    fi
}

# stop: 停止进程
stop() {
    pid=`pgrep -f "${process_name}"`
    if [ -n "$pid" ]; then
        kill $pid
    fi
}


# start: 启动进程
start() {
    nohup "$PYTHON" "$SCRIPT_DIR/main.py" >> "$LOG_FILE" 2>&1 &
}

# health_check: 健康检查，但进程不存在时自动拉起
health_check() {
    pid=`pgrep -f "${process_name}"`
    if [ -z "$pid" ]; then
        start
    fi
}

# restart：重启进程
restart() {
    stop
    sleep 3
    start
}

# 进程名字，用于识别进程
process_name="main.py"
action=$1
case $action in
    start)
        start
        ;;
    stop)
        stop
        ;;
    check)
        check
        ;;
    restart)
        restart
        ;;
    health_check)
        health_check
        ;;
    *)
        echo "Invalid input"
        ;;
esac

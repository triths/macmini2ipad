SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NUM_FILE="$SCRIPT_DIR/num"
CONNECT_FLAG_FILE="$SCRIPT_DIR/connect_flag"
SIDECAR_DEVICE="${SIDECAR_DEVICE:-Trikpad}"
# 优先使用编译好的 app；不存在时直接执行仓库内的 applescript 源码
if [[ -z "$SIDECAR_APP" ]]; then
    if [[ -d /Applications/sidecar.app ]]; then
        SIDECAR_APP=/Applications/sidecar.app
    else
        SIDECAR_APP="$SCRIPT_DIR/sidecar.applescript"
    fi
fi

# 读取失败计数器，文件缺失或内容非法时按 0 处理
read_num() {
    local n
    n=$(grep -o '[0-9]\+' "$NUM_FILE" 2>/dev/null | head -1)
    echo "${n:-0}"
}

# 原子写入，避免主进程读到写了一半的内容
write_num() {
    local tmp="$NUM_FILE.tmp.$$"
    echo "$1" > "$tmp" && mv -f "$tmp" "$NUM_FILE"
}

function connect_ipad(){
    echo "===== connect_ipad ======"
    num=$(read_num)

    # 连续失败超过5次，则不再尝试
    if [[ $num -gt 5 ]]; then
        echo "连续失败超过5次，则不再尝试"
        return 0
    fi

    flag=$(/usr/sbin/system_profiler SPDisplaysDataType | grep "Sidecar Display" | wc -l | tr -d ' ')
    if [[ $flag -eq 0 ]]; then
        echo "未连接 ipad"
        osascript "$SIDECAR_APP" "$SIDECAR_DEVICE"
        sleep 5
    fi
    # 检查连接是否成功
    flag=$(/usr/sbin/system_profiler SPDisplaysDataType | grep "Sidecar Display" | wc -l | tr -d ' ')
    if [[ $flag -eq 1 ]]; then
        # 连接成功，失败计数器清零
        echo "连接成功，失败计数器清零"
        write_num 0
    else
        # 连接失败，失败计数器加一
        echo "连接失败，失败计数器加一"
        num=$((num + 1))
        write_num "$num"
    fi
    echo "===== end connect_ipad ======"
}

function disconnect_ipad(){
    echo "===== disconnect_ipad ======"
    num=$(read_num)

    # 连续失败超过5次，则不再尝试
    if [[ $num -gt 5 ]]; then
        echo "连续失败超过5次，则不再尝试"
        return 0
    fi

    # 尝试断开 ipad 连接
    flag=$(/usr/sbin/system_profiler SPDisplaysDataType | grep "Sidecar Display" | wc -l | tr -d ' ')
    if [[ $flag -eq 1 ]]; then
        echo "已连接 ipad"
        osascript "$SIDECAR_APP" "$SIDECAR_DEVICE"
        sleep 5
    fi
    # 检查断开是否成功
    flag=$(/usr/sbin/system_profiler SPDisplaysDataType | grep "Sidecar Display" | wc -l | tr -d ' ')
    if [[ $flag -eq 1 ]]; then
        # 断开失败，失败计数器+1
        echo "断开失败，失败计数器+1"
        num=$((num + 1))
        write_num "$num"
    else
        # 断开成功，失败计数器清零
        echo "断开成功，失败计数器清零"
        write_num 0
    fi
    echo "===== end disconnect_ipad ======"
}


while true
do
    exp_flag=$(cat "$CONNECT_FLAG_FILE" 2>/dev/null | tr -d '[:space:]')
    exp_flag="${exp_flag:-0}"
    echo "exp_flag $exp_flag"
    if [[ "$exp_flag" -eq 1 ]]; then
        connect_ipad
    else
        disconnect_ipad
    fi
    sleep 5
done

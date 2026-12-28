import os
import subprocess
import tempfile

from baselib import system

# 状态文件所在目录，默认使用仓库内的 sidecar/ 目录；可用环境变量 SIDECAR_DIR 覆盖
BASE_DIR = os.environ.get(
    "SIDECAR_DIR",
    os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sidecar"),
)


class SidecarTask(object):
    task_status_path = os.path.join(BASE_DIR, "num")
    connect_flag_path = os.path.join(BASE_DIR, "connect_flag")
    run_script_path = os.path.join(BASE_DIR, "run.sh")

    @classmethod
    def run_sidecar(cls, action="health_check"):
        if action not in ("start", "stop", "check", "restart", "health_check"):
            raise ValueError(f"invalid sidecar action: {action}")
        # 使用参数列表调用，避免 shell 拼接带来的注入风险
        subprocess.run(["sh", cls.run_script_path, action], check=False)

    @classmethod
    def read_num(cls, filename):
        try:
            with open(filename, "r") as fid:
                data = fid.read().strip()
            return int(data)
        except (OSError, ValueError):
            return 0

    @classmethod
    def write_num(cls, filename, num):
        # 原子写入：先写临时文件再 rename，避免循环脚本读到半截内容
        directory = os.path.dirname(filename) or "."
        fd, tmp_path = tempfile.mkstemp(dir=directory, prefix=".tmp_")
        try:
            with os.fdopen(fd, "w") as fid:
                fid.write(str(int(num)))
            os.replace(tmp_path, filename)
        except BaseException:
            try:
                os.unlink(tmp_path)
            except OSError:
                pass
            raise

    @classmethod
    def get_connect_flag(cls):
        connect_flag = cls.read_num(cls.connect_flag_path)
        if connect_flag == 1:
            return "连接 iPad"
        else:
            return "断开 iPad"

    @classmethod
    def set_connect_flag(cls, connect_flag=True):
        cls.write_num(cls.connect_flag_path, int(bool(connect_flag)))

    @classmethod
    def enable_task(cls):
        cls.write_num(cls.task_status_path, 0)
        cls.run_sidecar()

    @classmethod
    def disable_task(cls):
        cls.write_num(cls.task_status_path, 9)
        cls.run_sidecar()

    @classmethod
    def get_task_status(cls):
        num = cls.read_num(cls.task_status_path)
        if num <= 5:
            return "启用"
        else:
            return "禁用"

    @classmethod
    def connect_ipad(cls):
        cls.set_connect_flag(True)
        cls.enable_task()

    @classmethod
    def disconnect_ipad(cls):
        cls.set_connect_flag(False)
        cls.enable_task()

    @classmethod
    def get_current_status(cls):
        out = system.run_cmd(
            '/usr/sbin/system_profiler SPDisplaysDataType | grep "Sidecar Display" | wc -l'
        )
        if out and out[0].strip() == "1":
            return "已连接"
        return "未连接"

import functools
import hmac
import os
import secrets

import pywebio
from pywebio.input import *
from pywebio.output import *
from pywebio.session import *
from tornado.web import create_signed_value, decode_signed_value

from lib.sidecar import SidecarTask

BASE_DIR = os.path.dirname(os.path.abspath(__file__))

# 登录账号密码，可通过环境变量覆盖；默认 admin/admin，生产环境建议设置 SIDECAR_PASSWORD
LOGIN_USER = os.environ.get("SIDECAR_USER", "admin")
LOGIN_PASSWORD = os.environ.get("SIDECAR_PASSWORD", "mima695734")


def _load_secret():
    """加载签名盐值：优先环境变量，其次本地 .secret 文件，不存在则随机生成并持久化。"""
    env_secret = os.environ.get("SIDECAR_SECRET")
    if env_secret:
        return env_secret

    secret_path = os.path.join(BASE_DIR, ".secret")
    try:
        with open(secret_path, "r") as fid:
            saved = fid.read().strip()
        if saved:
            return saved
    except OSError:
        pass

    new_secret = secrets.token_urlsafe(32)
    try:
        fd = os.open(secret_path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        try:
            os.write(fd, new_secret.encode("utf-8"))
        finally:
            os.close(fd)
        return new_secret
    except FileExistsError:
        with open(secret_path, "r") as fid:
            return fid.read().strip()
    except OSError:
        # 无法写入文件时退回随机值（重启后 token 失效）
        return new_secret


SECRET = _load_secret()


class LocalStorage():
    @staticmethod
    def set(key, value):
        run_js("localStorage.setItem(key, value)", key=key, value=value)

    @staticmethod
    def get(key):
        return eval_js("localStorage.getItem(key)", key=key)

    @staticmethod
    def remove(key):
        run_js("localStorage.removeItem(key)", key=key)


# 定义一个装饰，用于检查用户是否已登录
def login_required(func):
    # 使用 functools.wraps，保持函数名称不变
    @functools.wraps(func)
    def warpper(*args, **kwargs):
        token = LocalStorage().get('token')
        username = decode_signed_value(SECRET, 'token', token, max_age_days=7) if token else None
        if not username or username.decode("utf-8") != LOGIN_USER:
            return login()
        return func(*args, **kwargs)
    return warpper


def check_user(username, password):
    # 检查用户名密码是否正确
    return (
        hmac.compare_digest(str(username), LOGIN_USER)
        and hmac.compare_digest(str(password), LOGIN_PASSWORD)
    )


def login():
    """Persistence auth

    Use a to signed token mechanism to generate a token store in user's web browser
    """
    while True:
        clear()
        put_markdown("## 请登录")
        data = input_group('Login', [
            input("Username", name='username'),
            input("Password", type=PASSWORD, name='password'),
        ])
        username = data['username']
        if check_user(username, data['password']):
            signed = create_signed_value(
                SECRET, 'token', username).decode("utf-8")
            LocalStorage().set('token', signed)
            LocalStorage().set('username', username)
            return index()
        toast('Wrong password!', color='error')


@login_required
def connect_ipad():
    """ 连接ipad

    触发随航连接ipad
    """
    try:
        SidecarTask.connect_ipad()
    except Exception as exc:
        toast(f"触发连接失败: {exc}", color="error")
        return index()
    toast("已触发连接 iPad", color="success")
    return index()


@login_required
def disconnect_ipad():
    """ 断开 ipad

    触发随航断开 ipad
    """
    try:
        SidecarTask.disconnect_ipad()
    except Exception as exc:
        toast(f"触发断开失败: {exc}", color="error")
        return index()
    toast("已触发断开 iPad", color="success")
    return index()


@login_required
def stop_ipad_task():
    """ 暂停 ipad 连接/断开 任务

    暂停 ipad 连接/断开 任务
    """
    try:
        SidecarTask.disable_task()
    except Exception as exc:
        toast(f"停止自动重连失败: {exc}", color="error")
        return index()
    toast("已停止自动重连", color="success")
    return index()


@login_required
def logout():
    """ 退出

    退出当前登录状态
    """
    LocalStorage().remove('token')
    toast("Logout Success !!", color='success')
    clear()
    return index()


@login_required
def index():
    """ 首页
    """
    clear()
    put_markdown("# Welcome to visit MacMini server")
    put_markdown("---")
    connect_status = SidecarTask.get_connect_flag()
    task_status = SidecarTask.get_task_status()
    cur_status = SidecarTask.get_current_status()
    put_markdown(f"当前连接状态：{cur_status}")
    put_markdown(f"当前任务配置：{connect_status}")
    put_markdown(f"任务开关: {task_status}")

    options = {
        "请选择功能": index,
        "连接 iPad": connect_ipad,
        "断开 iPad": disconnect_ipad,
        "关闭自动随航": stop_ipad_task
    }
    selected_option = select("Mac2ipad 自动随航功能", options=options)
    options[selected_option]()


if __name__ == '__main__':
    if LOGIN_PASSWORD == "admin":
        print("警告: 正在使用默认密码 admin，请通过环境变量 SIDECAR_PASSWORD 修改")
    apps = [index, connect_ipad, disconnect_ipad, stop_ipad_task, logout]
    host = os.environ.get("SIDECAR_HOST", "0.0.0.0")
    port = int(os.environ.get("SIDECAR_PORT", "80"))
    pywebio.start_server(apps, host=host, port=port)

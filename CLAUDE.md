# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Auto Sidecar (随航) between a Mac mini and an iPad, controlled from a browser in the same LAN. The Mac mini drives macOS System Settings via AppleScript to connect/disconnect the iPad as an extended display, and a `pywebio` web server exposes connect / disconnect / disable-auto-reconnect buttons.

## Commands

```shell
# Run the web server (must be root to bind port 80; see main.py)
sudo python main.py

# Run via the process-supervision script (edit paths first, see below)
sh run.sh health_check   # start if not running
sh run.sh check|stop|restart

# Recurring watchdog (crontab, per readme)
* * * * * sh /path/to/run.sh health_check
```

There are no tests, no lint config, and no build step. `requirements.txt` lists `pywebio` and `baselib`; a `.venv` (Python 3.12) is checked in locally.

## Architecture

Three layers, each supervised by the one above:

1. **`main.py`** — `pywebio` server (`start_server(apps, port=80)`). Exposes `index`, `connect_ipad`, `disconnect_ipad`, `stop_ipad_task`, `logout`. Auth is a signed token stored in browser `localStorage` (`login_required` decorator; `check_user` is a stub that always accepts — hardcoded `admin/admin`). All actions delegate to `lib.sidecar.SidecarTask`.
2. **`lib/sidecar.py`** — `SidecarTask` static/class methods. Reads/writes two state files and shells out to `sidecar/run.sh`:
   - `sidecar/connect_flag` — desired state: `1` = connect iPad, `0` = disconnect.
   - `sidecar/num` — consecutive-failure counter. `<= 5` means auto-reconnect task enabled; `> 5` means the sidecar loop gives up (shown as "禁用").
   - `get_current_status()` detects the live connection with `system_profiler SPDisplaysDataType | grep "Sidecar Display" | wc -l`.
   - `enable_task()`/`disable_task()` write `0`/`9` to `num`, then `health_check` the loop.
3. **`sidecar/run.sh`** — supervisor with `start|stop|check|restart|health_check` actions. `start` launches `run_sidecar.sh` in the background writing to `sidecar/debug.log`; `health_check` starts it if `pgrep -f run_sidecar.sh` finds nothing. This is what makes the whole thing re-entrant/crash-resilient.
4. **`sidecar/run_sidecar.sh`** — infinite loop (sleep 5s). Reads `connect_flag`; calls `connect_ipad` or `disconnect_ipad`. Each checks whether a "Sidecar Display" exists, runs `osascript /Applications/sidecar.app` to toggle it (System Settings → Displays → "添加"), re-checks, and resets/increments `num`. Gives up when `num > 5`.
5. **`sidecar/sidecar*.applescript`** — the UI automation. `sidecar.applescript` is the current (Sonoma+) version: opens System Settings → 显示器 → "添加" popup, searches the menu by iPad device name (`findLastTargetIndex` — last match wins because a Magic Keyboard can create duplicate entries), clicks it. The device name `XXX‘s iPad` must be replaced with the user's iPad name. `sidecar_13_6.applescript` (Ventura) and `sidecar_14_4.applescript` (Sonoma 14.4.1, hardcoded menu indices) are kept for reference but are marked deprecated in the readme. `run_sidecar.sh` runs `/Applications/sidecar.app` (a compiled bundle from these scripts) — the `.applescript` sources are not invoked directly.

## Hardcoded paths and environment assumptions

- `lib/sidecar.py`, `run.sh`, and `sidecar/run_sidecar.sh` all hardcode `/Users/coreylin/Desktop/topic/...` (and `run.sh` hardcodes a conda python at `/Users/coreylin/anaconda3/envs/py3/bin/python`). Moving the repo to another user/machine requires updating every one of these paths.
- `run.sh`'s `process_name="topic/local_svr/main.py"` is a leftover from an earlier layout (`local_svr/` no longer exists in the repo); `pgrep` matching for `main.py` should be verified on the target machine.
- macOS requires granting the controlling process Accessibility (System Events) and Screen Recording permissions for the AppleScript automation to click System Settings.
- The web server binds privileged port 80, so it is normally started as root (or via the crontab watchdog).

## Notes

- `SidecarTask.write_num` uses `echo ... > file` via `system.run_cmd`; `read_num` opens the file directly and casts to `int` — the state files must exist and contain a bare integer.
- The `check_user` stub, `SECRET` salt, and hardcoded `admin/admin` are intentional for a LAN-only tool; don't "fix" them unless asked.
- `readme.md` is in Chinese; keep user-facing docs/messages consistent with that.

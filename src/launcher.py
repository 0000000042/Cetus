# -*- coding: utf-8 -*-
"""打包入口：PyInstaller 用。原生性分析用 spawn 进程池，打包后必须先 freeze_support()。"""
import multiprocessing, os, sys, runpy
if __name__ == "__main__":
    multiprocessing.freeze_support()
    for _s in (sys.stdout, sys.stderr):          # 控制台不是 UTF-8 时，输出中文不能让程序崩溃
        try: _s.reconfigure(encoding="utf-8", errors="replace")
        except Exception: pass
    if getattr(sys, "frozen", False):
        os.environ.setdefault("DFY_HUD_HOME", os.path.dirname(sys.executable))
    runpy.run_module("hud_app", run_name="__main__")

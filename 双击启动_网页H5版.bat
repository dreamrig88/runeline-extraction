@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo 正在启动本地 H5 服务并打开浏览器：http://127.0.0.1:8766/index.html
echo 游玩期间请勿关闭此黑色窗口；关闭窗口即停止本地服务。
python tools\serve_web.py --open
pause

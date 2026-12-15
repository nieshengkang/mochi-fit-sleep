@echo off
chcp 65001 >nul
cd /d "%~dp0\.."
echo ==================================================
echo   煤球运动睡眠助手 · 9 页高保真交互原型预览服务
echo   预览地址: http://127.0.0.1:8765/prototype/index.html
echo   按 Ctrl+C 可关闭预览服务
echo ==================================================
start "" "http://127.0.0.1:8765/prototype/index.html"
python -m http.server 8765

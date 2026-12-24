@echo off
setlocal
cd /d "%~dp0"
set "ROOT=%~1"
if not defined ROOT set /p "ROOT=ComfyUI portable root (contains python_embeded): "
set "ROOT=%ROOT:"=%"
if not exist "%ROOT%\python_embeded\python.exe" goto fail
cd /d "%ROOT%" || goto fail
python_embeded\python.exe -s ComfyUI\main.py --windows-standalone-build --listen 127.0.0.1 --port 8188 --lowvram --cpu-vae --reserve-vram 0.7 --preview-method none --disable-all-custom-nodes --disable-auto-launch
if errorlevel 1 goto fail
exit /b 0
:fail
echo Check the portable path or start your existing ComfyUI on 127.0.0.1:8188.
pause
exit /b 1

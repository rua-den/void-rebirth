@echo off
setlocal enableextensions
set "PYTHONUTF8=1"
pushd "%~dp0" || goto fail
set "PUSHED=1"
if not exist ".venv\Scripts\python.exe" (
  py -3.12 -m venv .venv || goto fail
)
if not exist ".venv\studio-v1.ok" (
  .venv\Scripts\python.exe -m pip install --only-binary=:all: -r requirements.txt || goto fail
  echo ready>.venv\studio-v1.ok
)
.venv\Scripts\python.exe studio.py
if errorlevel 1 goto fail
popd
exit /b 0
:fail
if defined PUSHED popd
echo Check Python 3.12 x64 and the error above. See README.md.
pause
exit /b 1

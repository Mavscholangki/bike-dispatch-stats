@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

where Rscript >nul 2>nul
if errorlevel 1 (
  echo [错误] 在 PATH 中找不到 Rscript。
  echo 请先把 R 的 bin 目录加入 PATH，例如：D:\ProgrammeFiles\R\R-4.6.1\bin
  echo 加入后重新打开窗口，再双击 start.bat。
  echo.
  pause
  exit /b 1
)

Rscript code\env\launch.R %*
if errorlevel 1 (
  echo.
  echo 启动失败，请查看上面的提示。
  pause
  exit /b 1
)

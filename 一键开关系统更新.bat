@echo off
chcp 65001 >nul
:: 检查管理员权限
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo ===================================================
    echo   正在请求管理员权限...
    echo   请在弹出的系统账户控制 [UAC] 窗口中点击“是”。
    echo ===================================================
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "system_update_config.ps1"
pause

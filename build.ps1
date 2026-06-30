# 确保安装并加载 PS2EXE 模块
Write-Host "正在准备打包环境..." -ForegroundColor Cyan

# 检查并安装 PS2EXE
if (!(Get-Module -ListAvailable -Name PS2EXE)) {
    Write-Host "未检测到 PS2EXE 模块，正在安装..." -ForegroundColor Yellow
    Install-Module -Name PS2EXE -Force -Scope CurrentUser
    Write-Host "PS2EXE 模块安装成功！" -ForegroundColor Green
}

Write-Host "开始编译 system_update_config.ps1 为可执行文件..." -ForegroundColor Cyan

# 开始编译成 EXE（设置管理员运行权限）
ps2exe -inputFile .\system_update_config.ps1 `
       -outputFile .\SystemUpdateSettings.exe `
       -requireAdmin `
       -title "Windows 自动更新管理工具" `
       -description "一键禁用或启用 Windows 自动更新" `
       -company "weilimao" `
       -version "1.0.0"

if (Test-Path .\SystemUpdateSettings.exe) {
    Write-Host "`n打包完成！成功生成: SystemUpdateSettings.exe" -ForegroundColor Green
} else {
    Write-Error "打包失败，请检查报错信息。"
}

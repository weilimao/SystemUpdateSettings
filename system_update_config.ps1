# 设置控制台编码为 UTF-8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Ensure-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host "==========================================" -ForegroundColor Yellow
        Write-Host " [提示] 检测到当前未经管理员权限运行。" -ForegroundColor Yellow
        Write-Host " 正在尝试申请管理员权限，请在 UAC 弹窗中选择“是”..." -ForegroundColor Yellow
        Write-Host "==========================================" -ForegroundColor Yellow
        try {
            Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File '$PSCommandPath'" -Verb RunAs
        } catch {
            Write-Host "`n[错误] 申请管理员权限失败，请手动右键以管理员身份运行！" -ForegroundColor Red
            Read-Host "按回车键退出..."
        }
        exit
    }
}

Ensure-Admin


function Show-Menu {
    Clear-Host
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "        Windows 自动更新管理工具" -ForegroundColor Cyan
    Write-Host "==========================================" -ForegroundColor Cyan
    Write-Host "  [1] 永久禁用 Windows 自动更新" -ForegroundColor White
    Write-Host "  [2] 恢复启用 Windows 自动更新" -ForegroundColor White
    Write-Host "  [3] 退出" -ForegroundColor White
    Write-Host "==========================================" -ForegroundColor Cyan
}

function Disable-Update {
    Clear-Host
    Write-Host "正在禁用 Windows 自动更新，请稍候..." -ForegroundColor Yellow
    
    # 1. 禁用 wuauserv
    $svc = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue
    if ($svc) {
        Stop-Service -Name "wuauserv" -Force -ErrorAction SilentlyContinue
        Set-Service -Name "wuauserv" -StartupType Disabled
        Write-Host "  - Windows Update 服务已禁用" -ForegroundColor Green
    }
    
    # 2. 禁用 UsoSvc
    $svc = Get-Service -Name "UsoSvc" -ErrorAction SilentlyContinue
    if ($svc) {
        Stop-Service -Name "UsoSvc" -Force -ErrorAction SilentlyContinue
    }
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\UsoSvc" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
    Write-Host "  - Update Orchestrator 服务已禁用" -ForegroundColor Green
    
    # 3. 禁用 WaaSMedicSvc
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
    Write-Host "  - Windows Update Medic Service 已在注册表中设为禁用" -ForegroundColor Green
    
    # 4. 配置组策略注册表项
    $PolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    if (!(Test-Path $PolicyPath)) {
        New-Item -Path $PolicyPath -Force | Out-Null
    }
    Set-ItemProperty -Path $PolicyPath -Name "NoAutoUpdate" -Value 1 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $PolicyPath -Name "AUOptions" -Value 2 -Type DWord -ErrorAction SilentlyContinue
    Write-Host "  - 注册表策略已写入 (NoAutoUpdate = 1)" -ForegroundColor Green
    
    # 5. 禁用计划任务
    $Tasks = @(
        "\Microsoft\Windows\WindowsUpdate\Scheduled Start",
        "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan",
        "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static",
        "\Microsoft\Windows\UpdateOrchestrator\UpdateModelTask",
        "\Microsoft\Windows\UpdateOrchestrator\USO_UxBroker"
    )
    foreach ($Task in $Tasks) {
        $taskPath = Split-Path $Task
        $taskName = Split-Path $Task -Leaf
        Disable-ScheduledTask -TaskName $taskName -TaskPath $taskPath -ErrorAction SilentlyContinue | Out-Null
        Write-Host "  - 计划任务已禁用: $Task" -ForegroundColor Green
    }
    
    Write-Host "`n禁用操作已完成！Windows 自动更新已被彻底锁死。" -ForegroundColor Cyan
    Read-Host "按回车键返回菜单"
}

function Enable-Update {
    Clear-Host
    Write-Host "正在恢复启用 Windows 自动更新，请稍候..." -ForegroundColor Yellow
    
    # 1. 恢复 wuauserv
    Set-Service -Name "wuauserv" -StartupType Manual -ErrorAction SilentlyContinue
    Write-Host "  - Windows Update 服务已恢复为手动" -ForegroundColor Green
    
    # 2. 恢复 UsoSvc
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\UsoSvc" -Name "Start" -Value 2 -ErrorAction SilentlyContinue
    Start-Service -Name "UsoSvc" -ErrorAction SilentlyContinue
    Write-Host "  - Update Orchestrator 服务已恢复为自动" -ForegroundColor Green
    
    # 3. 恢复 WaaSMedicSvc
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc" -Name "Start" -Value 3 -ErrorAction SilentlyContinue
    Write-Host "  - Windows Update Medic Service 已恢复为手动" -ForegroundColor Green
    
    # 4. 恢复注册表策略
    $PolicyPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    if (Test-Path $PolicyPath) {
        Set-ItemProperty -Path $PolicyPath -Name "NoAutoUpdate" -Value 0 -Type DWord -ErrorAction SilentlyContinue
        Write-Host "  - 注册表策略已重置 (NoAutoUpdate = 0)" -ForegroundColor Green
    }
    
    # 5. 启用计划任务
    $Tasks = @(
        "\Microsoft\Windows\WindowsUpdate\Scheduled Start",
        "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan",
        "\Microsoft\Windows\UpdateOrchestrator\Schedule Scan Static",
        "\Microsoft\Windows\UpdateOrchestrator\UpdateModelTask",
        "\Microsoft\Windows\UpdateOrchestrator\USO_UxBroker"
    )
    foreach ($Task in $Tasks) {
        $taskPath = Split-Path $Task
        $taskName = Split-Path $Task -Leaf
        Enable-ScheduledTask -TaskName $taskName -TaskPath $taskPath -ErrorAction SilentlyContinue | Out-Null
        Write-Host "  - 计划任务已启用: $Task" -ForegroundColor Green
    }
    
    Write-Host "`n恢复操作已完成！系统已恢复默认更新设置。" -ForegroundColor Cyan
    Read-Host "按回车键返回菜单"
}

# 主循环
do {
    Show-Menu
    $choice = Read-Host "请输入数字选择操作(1-3)"
    switch ($choice) {
        "1" { Disable-Update }
        "2" { Enable-Update }
        "3" { exit }
    }
} while ($true)

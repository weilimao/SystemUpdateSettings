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
    
    # 1. 禁用核心更新服务
    $svc = Get-Service -Name "wuauserv" -ErrorAction SilentlyContinue
    if ($svc) {
        Stop-Service -Name "wuauserv" -Force -ErrorAction SilentlyContinue
        Set-Service -Name "wuauserv" -StartupType Disabled
        Write-Host "  - Windows Update 服务 (wuauserv) 已禁用" -ForegroundColor Green
    }
    
    # 2. 禁用 UsoSvc
    $svc = Get-Service -Name "UsoSvc" -ErrorAction SilentlyContinue
    if ($svc) {
        Stop-Service -Name "UsoSvc" -Force -ErrorAction SilentlyContinue
    }
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\UsoSvc" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
    Write-Host "  - Update Orchestrator 服务 (UsoSvc) 已禁用" -ForegroundColor Green
    
    # 3. 禁用 WaaSMedicSvc 与 DoSvc
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
    Write-Host "  - Windows Update Medic Service 已在注册表中设为禁用" -ForegroundColor Green

    $dosvc = Get-Service -Name "DoSvc" -ErrorAction SilentlyContinue
    if ($dosvc) {
        Stop-Service -Name "DoSvc" -Force -ErrorAction SilentlyContinue
    }
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\DoSvc" -Name "Start" -Value 4 -ErrorAction SilentlyContinue
    Write-Host "  - 传递优化服务 (DoSvc) 已禁用" -ForegroundColor Green
    
    # 4. 配置组策略注册表项、WSUS 环回重定向及 2099 年超长暂停更新策略
    $PolicyAUPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    if (!(Test-Path $PolicyAUPath)) {
        New-Item -Path $PolicyAUPath -Force | Out-Null
    }
    Set-ItemProperty -Path $PolicyAUPath -Name "NoAutoUpdate" -Value 1 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $PolicyAUPath -Name "AUOptions" -Value 2 -Type DWord -ErrorAction SilentlyContinue

    $PolicyWUPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
    Set-ItemProperty -Path $PolicyWUPath -Name "UseWUServer" -Value 1 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $PolicyWUPath -Name "WUServer" -Value "http://127.0.0.1:63342" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $PolicyWUPath -Name "WUStatusServer" -Value "http://127.0.0.1:63342" -Type String -ErrorAction SilentlyContinue

    $UXSettingsPath = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
    if (!(Test-Path $UXSettingsPath)) {
        New-Item -Path $UXSettingsPath -Force | Out-Null
    }
    Set-ItemProperty -Path $UXSettingsPath -Name "PauseFeatureUpdatesStartTime" -Value "2026-01-01T00:00:00Z" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $UXSettingsPath -Name "PauseQualityUpdatesStartTime" -Value "2026-01-01T00:00:00Z" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $UXSettingsPath -Name "PauseUpdatesExpiryTime" -Value "2099-12-31T23:59:59Z" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $UXSettingsPath -Name "PauseFeatureUpdatesExpiryTime" -Value "2099-12-31T23:59:59Z" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path $UXSettingsPath -Name "PauseQualityUpdatesExpiryTime" -Value "2099-12-31T23:59:59Z" -Type String -ErrorAction SilentlyContinue
    Write-Host "  - 注册表策略已写入 (WSUS 重定向至 127.0.0.1，系统更新已暂停至 2099 年)" -ForegroundColor Green
    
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

    # 6. 释放文件句柄并清空 SoftwareDistribution 全量本地缓存
    Write-Host "  - 正在释放缓存句柄并清空更新列表..." -ForegroundColor Yellow
    Stop-Service -Name "bits" -Force -ErrorAction SilentlyContinue
    Stop-Service -Name "cryptsvc" -Force -ErrorAction SilentlyContinue
    Stop-Process -Name "SystemSettings" -Force -ErrorAction SilentlyContinue

    $SDPath = "$env:SystemRoot\SoftwareDistribution"
    if (Test-Path $SDPath) {
        cmd /c "rd /s /q `"$SDPath\DataStore`" 2>nul"
        cmd /c "rd /s /q `"$SDPath\Download`" 2>nul"
    }
    Write-Host "  - Windows Update 本地缓存及历史待安装列表已彻底清除" -ForegroundColor Green
    
    Write-Host "`n禁用操作已完成！Windows 自动更新已被彻底锁死，且历史缓存已清空。" -ForegroundColor Cyan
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
    
    # 3. 恢复 WaaSMedicSvc、DoSvc、BITS 与 cryptsvc
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc" -Name "Start" -Value 3 -ErrorAction SilentlyContinue
    Write-Host "  - Windows Update Medic Service 已恢复为手动" -ForegroundColor Green

    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\DoSvc" -Name "Start" -Value 2 -ErrorAction SilentlyContinue
    Write-Host "  - 传递优化服务 (DoSvc) 已恢复为自动" -ForegroundColor Green

    Start-Service -Name "cryptsvc" -ErrorAction SilentlyContinue
    Start-Service -Name "bits" -ErrorAction SilentlyContinue
    
    # 4. 恢复注册表策略与暂停设置
    $PolicyAUPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    if (Test-Path $PolicyAUPath) {
        Set-ItemProperty -Path $PolicyAUPath -Name "NoAutoUpdate" -Value 0 -Type DWord -ErrorAction SilentlyContinue
        Write-Host "  - 注册表策略已重置 (NoAutoUpdate = 0)" -ForegroundColor Green
    }
    $PolicyWUPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
    if (Test-Path $PolicyWUPath) {
        Remove-ItemProperty -Path $PolicyWUPath -Name "UseWUServer" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $PolicyWUPath -Name "WUServer" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $PolicyWUPath -Name "WUStatusServer" -ErrorAction SilentlyContinue
        Write-Host "  - WSUS 重定向策略已清除" -ForegroundColor Green
    }
    $UXSettingsPath = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"
    if (Test-Path $UXSettingsPath) {
        Remove-ItemProperty -Path $UXSettingsPath -Name "PauseFeatureUpdatesStartTime" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $UXSettingsPath -Name "PauseQualityUpdatesStartTime" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $UXSettingsPath -Name "PauseUpdatesExpiryTime" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $UXSettingsPath -Name "PauseFeatureUpdatesExpiryTime" -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $UXSettingsPath -Name "PauseQualityUpdatesExpiryTime" -ErrorAction SilentlyContinue
        Write-Host "  - 暂停更新策略已重置" -ForegroundColor Green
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

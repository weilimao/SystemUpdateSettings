# Windows 自动更新管理工具 (SystemUpdateSettings)

这是一个用于一键禁用或启用 Windows 自动更新的工具。通过修改注册表、系统服务和计划任务，可以彻底锁死 Windows 自动更新，防止系统在后台后台偷偷下载和安装更新，从而提升系统运行的稳定性。

## 🛠️ 功能特性
- **永久禁用自动更新**：
  - 停止并禁用 Windows Update 服务 (`wuauserv`)。
  - 停止并禁用 Update Orchestrator 服务 (`UsoSvc`)。
  - 在注册表中禁用 Windows Update Medic Service (`WaaSMedicSvc`)。
  - 写入组策略注册表项，配置自动更新为禁用模式 (`NoAutoUpdate = 1`)。
  - 禁用系统自带的更新计划任务（如 `Scheduled Start`、`Schedule Scan` 等）。
- **恢复启用自动更新**：
  - 还原所有被禁用的服务、注册表项及计划任务至系统默认设置。

## 📂 文件说明
- [system_update_config.ps1](system_update_config.ps1)：核心的 PowerShell 执行脚本，包含禁用和恢复的具体逻辑。
- [一键开关系统更新.bat](一键开关系统更新.bat)：便捷的批处理入口。双击即可自动申请管理员权限并运行 PowerShell 脚本。

## 🚀 使用方法

### 方法一：通过批处理运行（推荐）
1. 双击运行 [一键开关系统更新.bat](一键开关系统更新.bat)。
2. 系统会弹出 UAC 提权提示，请点击 **“是”** 允许运行。
3. 在弹出的窗口中，根据菜单提示输入数字：
   - 输入 `1` 并回车：永久禁用 Windows 自动更新。
   - 输入 `2` 并回车：恢复启用 Windows 自动更新。
   - 输入 `3` 并回车：退出工具。

### 方法二：直接通过 PowerShell 运行
如果您不想使用批处理，可以以**管理员身份**打开 PowerShell 并切换到此目录，执行以下命令：
```powershell
Set-ExecutionPolicy Bypass -Scope Process
& ".\system_update_config.ps1"
```

## ⚠️ 常见问题说明
### 运行 `.bat` 提示“Windows 找不到文件...”
如果在双击运行批处理时弹出该错误，是因为您电脑中的**杀毒软件（如火绒安全、360、Windows Defender 等）的实时防护拦截了脚本提权行为**。
* **解决方法**：打开您的杀毒软件，查看“拦截记录”或“隔离区”，将该 `.bat` 文件恢复并**添加信任**；或者在运行前临时关闭杀毒软件的实时防护。

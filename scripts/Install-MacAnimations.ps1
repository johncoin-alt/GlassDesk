<#
.SYNOPSIS
  Install official open-source Windhawk and apply recommended macOS smooth window animation settings.

.DESCRIPTION
  Installs RamenSoftware.Windhawk via winget (verified official GitHub release).
  If the popular open-source "macos-minimize-animation" mod (115k+ users) is already installed,
  automatically configures its optimal Direct2D "modern" engine, dual-monitor support,
  and downward Dock-directed close animations.
#>

[CmdletBinding()]
param(
  [int]$DurationMs = 420,
  [ValidateSet('modern','classic')]
  [string]$Engine = 'modern'
)

$ErrorActionPreference = 'Stop'

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   WinGlass-Desktop - macOS 丝滑窗口动画配置 (Windhawk)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

$windhawkExe = "C:\Program Files\Windhawk\windhawk.exe"
if (-not (Test-Path -LiteralPath $windhawkExe)) {
  Write-Host "[1/2] 正在通过 winget 安装官方开源 Windhawk..." -ForegroundColor Green
  winget install --id RamenSoftware.Windhawk --accept-package-agreements --accept-source-agreements --silent
} else {
  Write-Host "[1/2] 检测到已安装 Windhawk。" -ForegroundColor Green
}

$modKey = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\macos-minimize-animation"
$setKey = "$modKey\Settings"

if (Test-Path $modKey) {
  Write-Host "[2/2] 检测到已安装 MacOS Minimize Animation 插件，正在写入最优流畅参数..." -ForegroundColor Green
  try {
    if (-not (Test-Path $setKey)) { New-Item -Path $setKey -Force | Out-Null }
    Set-ItemProperty -Path $setKey -Name "engine" -Value $Engine -Type String
    Set-ItemProperty -Path $setKey -Name "multi_monitor" -Value 1 -Type DWord
    Set-ItemProperty -Path $setKey -Name "hide_as_close" -Value 1 -Type DWord
    Set-ItemProperty -Path $setKey -Name "close_direction" -Value "down" -Type String
    Set-ItemProperty -Path $setKey -Name "duration_ms" -Value $DurationMs -Type DWord
    Set-ItemProperty -Path $setKey -Name "open_animation" -Value 1 -Type DWord
    Set-ItemProperty -Path $setKey -Name "launch_animation" -Value 1 -Type DWord
    Set-ItemProperty -Path $setKey -Name "close_animation" -Value 1 -Type DWord
    $nowUnix = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    Set-ItemProperty -Path $modKey -Name "SettingsChangeTime" -Value $nowUnix -Type QWord
    Write-Host "配置已热重载生效 (Engine=$Engine, Duration=${DurationMs}ms, MultiMonitor=On)。" -ForegroundColor Cyan
  } catch {
    Write-Warning "写入 HKLM 插件参数需要管理员权限，请以管理员身份运行本脚本，或在 Windhawk UI 内手动调整。"
  }
} else {
  Write-Host "[2/2] 尚未安装动画 Mod，正在打开 Windhawk 界面..." -ForegroundColor Yellow
  Write-Host "请在 Windhawk 顶部点击「搜索」-> 输入: MacOS Minimize Animation -> 点击「详情」->「安装」。" -ForegroundColor Yellow
  Write-Host "安装完成后，再次以管理员运行本脚本即可一键写入最优 Direct2D 丝滑参数！" -ForegroundColor Yellow
  if (Test-Path -LiteralPath $windhawkExe) {
    Start-Process -FilePath $windhawkExe -WorkingDirectory "C:\Program Files\Windhawk"
  }
}

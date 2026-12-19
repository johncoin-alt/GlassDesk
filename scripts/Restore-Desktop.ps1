<#
.SYNOPSIS
  1-click full rollback for WinGlass-Desktop.

.DESCRIPTION
  Reads manifest.json from the archive directory, moves all archived user files/folders
  back to Desktop safely, restores original BitDock configs, re-enables Windows desktop
  system icons, and optionally removes the Startup shortcut.
#>

[CmdletBinding()]
param(
  [string]$ArchiveRoot = $(if (Test-Path "D:\DesktopArchive") { "D:\DesktopArchive" } else { Join-Path $env:USERPROFILE "DesktopArchive" }),
  [switch]$RemoveAutoStart
)

$ErrorActionPreference = 'Stop'

Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "   WinGlass-Desktop - 一键还原桌面与配置" -ForegroundColor Yellow
Write-Host "============================================================" -ForegroundColor Yellow

# 1. Restore moved files from manifest.json
$manifestPath = Join-Path $ArchiveRoot "manifest.json"
if (Test-Path -LiteralPath $manifestPath) {
  $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
  $restored = 0
  foreach ($item in $manifest.Items) {
    if ($item.Action -eq 'Move' -and (Test-Path -LiteralPath $item.Destination) -and -not (Test-Path -LiteralPath $item.Source)) {
      Move-Item -LiteralPath $item.Destination -Destination $item.Source
      $restored++
    }
  }
  Write-Host "[1/3] 已从归档恢复 $restored 个文件/文件夹到原桌面。" -ForegroundColor Green

  # Restore original Windows taskbar auto-hide state if it was originally OFF
  if ($null -ne $manifest.OrigTaskbarAutoHide -and (-not $manifest.OrigTaskbarAutoHide)) {
    try {
      $srKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3"
      $srVal = (Get-ItemProperty -Path $srKey -Name "Settings" -ErrorAction SilentlyContinue).Settings
      if ($srVal -and $srVal.Length -gt 8) {
        $srVal[8] = 0x02
        Set-ItemProperty -Path $srKey -Name "Settings" -Value $srVal -Type Binary
      }
      $abmCode = @"
using System;
using System.Runtime.InteropServices;
public static class TaskbarRestoreHelper {
    [StructLayout(LayoutKind.Sequential)]
    private struct APPBARDATA {
        public int cbSize; public IntPtr hWnd; public uint uCallbackMessage; public uint uEdge;
        public int left, top, right, bottom; public IntPtr lParam;
    }
    [DllImport("shell32.dll")] private static extern uint SHAppBarMessage(uint dwMessage, ref APPBARDATA pData);
    public static void SetAutoHide(bool enable) {
        APPBARDATA d = new APPBARDATA();
        d.cbSize = Marshal.SizeOf(typeof(APPBARDATA));
        d.lParam = (IntPtr)(enable ? 1 : 0);
        SHAppBarMessage(0x0000000A, ref d);
    }
}
"@
      if (-not ([System.Management.Automation.PSTypeName]'TaskbarRestoreHelper').Type) {
        Add-Type -TypeDefinition $abmCode
      }
      [TaskbarRestoreHelper]::SetAutoHide($false)
      Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarFlashing" -Value 1 -Type DWord -ErrorAction SilentlyContinue
      Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "ForegroundFlashCount" -Value 7 -Type DWord -ErrorAction SilentlyContinue
      Write-Host "      已恢复 Windows 底部任务栏常驻显示与消息闪烁。" -ForegroundColor Green
    } catch {}
  }
} else {
  Write-Warning "未找到回滚清单: $manifestPath（如果你指定了自定义归档目录，请传 -ArchiveRoot 参数）。"
}

# 2. Restore original BitDock configs if backups exist
Get-Process -Name "BitDock","BitDesk","BitLaunchPad","BitCenter","WindowTool","PluginTask","BitSetting" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 500

$bitDockData = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "BitSoft Files\BitDock\Data"
if (Test-Path "$bitDockData\BitDock.orig.xml") {
  Copy-Item "$bitDockData\BitDock.orig.xml" "$bitDockData\BitDock.xml" -Force
  Write-Host "[2/3] 已恢复 BitDock 原始图标列表 (BitDock.orig.xml)。" -ForegroundColor Green
}
if (Test-Path "$bitDockData\config.orig.ini") {
  Copy-Item "$bitDockData\config.orig.ini" "$bitDockData\config.ini" -Force
  Write-Host "      已恢复 BitDock 原始配置文件 (config.orig.ini)。" -ForegroundColor Green
}

# 3. Re-enable desktop icons & system icons
$sysReg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel"
if (Test-Path $sysReg) {
  foreach ($g in @('{20D04FE0-3AEA-1069-A2D8-08002B30309D}','{645FF040-5081-101B-9F08-00AA002F954E}','{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}')) {
    Set-ItemProperty -Path $sysReg -Name $g -Value 0 -Type DWord -ErrorAction SilentlyContinue
  }
}
Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "HideIcons" -Value 0 -Type DWord -ErrorAction SilentlyContinue

if ($RemoveAutoStart) {
  $startupLnk = Join-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup" "BitDock.lnk"
  if (Test-Path -LiteralPath $startupLnk) { Remove-Item -LiteralPath $startupLnk -Force }
  Write-Host "[3/3] 已移除 BitDock 开机自启快捷方式。" -ForegroundColor Green
} else {
  Write-Host "[3/3] 已恢复桌面系统图标显示。" -ForegroundColor Green
}

Write-Host "`n还原完成！如桌面未立即刷新，在桌面空白处右键 -> 刷新即可。" -ForegroundColor Cyan

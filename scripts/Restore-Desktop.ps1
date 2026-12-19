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
  [string]$ArchiveRoot = "",
  [switch]$RemoveAutoStart
)

$ErrorActionPreference = 'Continue'
$userDesktop = [Environment]::GetFolderPath('Desktop')
$publicDesktop = [Environment]::GetFolderPath('CommonDesktopDirectory')

Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "   GlassDesk - 一键还原桌面与配置" -ForegroundColor Yellow
Write-Host "============================================================" -ForegroundColor Yellow

# Auto-discover archive root if not specified (check D:\DesktopArchive, %USERPROFILE%\DesktopArchive, D:\桌面归档)
if ([string]::IsNullOrWhiteSpace($ArchiveRoot)) {
  $candidates = @(
    "D:\DesktopArchive",
    (Join-Path $env:USERPROFILE "DesktopArchive"),
    "D:\桌面归档"
  )
  $ArchiveRoot = $candidates | Where-Object { Test-Path -LiteralPath (Join-Path $_ "manifest.json") } | Select-Object -First 1
  if (-not $ArchiveRoot) {
    $ArchiveRoot = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  }
}

# 1. Restore moved files from manifest.json (with fallback scan of the 5 archive folders if manifest is missing!)
$restored = 0
$manifestPath = if ($ArchiveRoot) { Join-Path $ArchiveRoot "manifest.json" } else { "" }
if ($manifestPath -and (Test-Path -LiteralPath $manifestPath)) {
  $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
  foreach ($item in @($manifest.Items)) {
    if ($item.Action -eq 'Move' -and (Test-Path -LiteralPath $item.Destination) -and -not (Test-Path -LiteralPath $item.Source)) {
      try {
        Move-Item -LiteralPath $item.Destination -Destination $item.Source -ErrorAction Stop
        $restored++
      } catch {
        Write-Warning "恢复失败（可能正被占用）: $($item.Destination)"
      }
    }
  }
  Write-Host "[1/3] 已根据回滚清单恢复 $restored 个文件/文件夹到原桌面。" -ForegroundColor Green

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
} elseif ($ArchiveRoot -and (Test-Path -LiteralPath $ArchiveRoot)) {
  Write-Warning "未找到 manifest.json，启用兜底模式：扫描 $ArchiveRoot 下的 5 个分类目录并搬回桌面..."
  $cats = @('1_AI与开发','2_学习与文档','3_创作与日常工具','4_游戏与娱乐','5_待整理归档')
  foreach ($c in $cats) {
    $dir = Join-Path $ArchiveRoot $c
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    foreach ($it in (Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue)) {
      # Skip duplicates that already exist on Public Desktop
      if (Test-Path -LiteralPath (Join-Path $publicDesktop $it.Name)) { continue }
      $dst = Join-Path $userDesktop $it.Name
      if (-not (Test-Path -LiteralPath $dst)) {
        try {
          Move-Item -LiteralPath $it.FullName -Destination $dst -ErrorAction Stop
          $restored++
        } catch {
          Write-Warning "跳过被占用项目: $($it.Name)"
        }
      }
    }
  }
  Write-Host "[1/3] 兜底模式已恢复 $restored 个文件/文件夹到原桌面。" -ForegroundColor Green
} else {
  Write-Warning "未找到归档目录（请检查 D:\DesktopArchive 或 %USERPROFILE%\DesktopArchive）。"
}

# 2. Restore original BitDock configs if backups exist
Get-Process -Name "BitDock","BitDesk","BitLaunchPad","BitCenter","WindowTool","PluginTask","BitSetting" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 500

$localCfgIni = Join-Path $env:LOCALAPPDATA "BitDock\config.ini"
$bitDockRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "BitSoft Files\BitDock"
if (Test-Path -LiteralPath $localCfgIni) {
  $line = Get-Content -LiteralPath $localCfgIni -Encoding UTF8 | Where-Object { $_ -match '^AppDataLocal=(.+)$' } | Select-Object -First 1
  if ($line -and $line -match '^AppDataLocal=(.+)$') { $bitDockRoot = $Matches[1].Trim() -replace '/', '\' }
}
$bitDockData = Join-Path $bitDockRoot "Data"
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

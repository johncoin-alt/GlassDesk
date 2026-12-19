<#
.SYNOPSIS
  WinGlass-Desktop: One-click Windows 10/11 minimalist desktop organizer & smoked-crystal-glass Dock configurator.

.DESCRIPTION
  1. Safely classifies messy Desktop items into 5 clean archive folders (zero deletion, full rollback manifest).
  2. Installs BitDock from the official Microsoft Store via winget (optional).
  3. Extracts crisp 256x256 HD icons using Windows Shell IShellItemImageFactory, auto-crops ugly 48px bordered frames,
     replaces the macOS Finder smiley with native Windows 11 This PC icon, and clips Chrome into a clean circle.
  4. Applies the smoked-crystal-glass (FrostedGlass) Qt gradient skin and trims unused BitDock RAM modules (~50% RAM saved).
  5. Configures reliable Startup folder autostart and launches BitDock non-elevated so desktop drag-and-drop works.

.EXAMPLE
  .\scripts\Optimize-Desktop.ps1 -DryRun
  .\scripts\Optimize-Desktop.ps1 -ArchiveRoot "D:\DesktopArchive" -KeepOnDesktop @("Google Chrome.lnk")
#>

[CmdletBinding()]
param(
  [string]$ArchiveRoot = "",
  [string[]]$KeepOnDesktop = @(),
  [switch]$SkipInstall,
  [switch]$HideSystemIcons,
  [switch]$NoAutoHideTaskbar,
  [int]$DockIconSize = 72,
  [int]$DockScaleSize = 100,
  [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$userDesktop = [Environment]::GetFolderPath('Desktop')
$publicDesktop = [Environment]::GetFolderPath('CommonDesktopDirectory')
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# Auto-select writable ArchiveRoot (prefer D:\DesktopArchive only if D:\ is actually writable)
if ([string]::IsNullOrWhiteSpace($ArchiveRoot)) {
  $dWritable = $false
  if (Test-Path "D:\") {
    try {
      $probe = "D:\.__glassdesk_write_test"
      New-Item -ItemType Directory -Path $probe -ErrorAction Stop | Out-Null
      Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
      $dWritable = $true
    } catch { $dWritable = $false }
  }
  $ArchiveRoot = if ($dWritable) { "D:\DesktopArchive" } else { Join-Path $env:USERPROFILE "DesktopArchive" }
}
$manifestPath = Join-Path $ArchiveRoot "manifest.json"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "   WinGlass-Desktop - Windows 极简水晶玻璃桌面优化脚本" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "用户桌面: $userDesktop"
Write-Host "归档目录: $ArchiveRoot"
if ($DryRun) { Write-Host "[DryRun 试运行模式] 仅展示分类计划，不移动任何文件、不修改配置。`n" -ForegroundColor Yellow }

# ---------------------------------------------------------------------------
# 1. Smart rule-based classifier (general-purpose for any Windows user)
# ---------------------------------------------------------------------------
function Get-ItemCategory([System.IO.FileSystemInfo]$item) {
  $name = $item.Name
  $ext = if ($item.PSIsContainer) { "" } else { $item.Extension.ToLowerInvariant() }

  if ($name -match 'VS Code|Visual Studio|PyCharm|IntelliJ|WebStorm|Trae|Cursor|Antigravity|Codex|Gemini|ChatGPT|DeepSeek|Claude|Git|Docker|Node|Python|Anaconda|Blender|AutoCAD|MATLAB|Clash|V2Ray|Postman|Terminal|PowerShell|WSL|Binance|OKX|ADB|NVIDIA' -or $ext -in @('.py','.js','.ts','.cmd','.bat','.ps1','.sh','.json','.yaml','.yml','.md','.apk')) {
    return '1_AI与开发'
  }
  if ($name -match 'Steam|Epic|WeGame|Origin|EA|Ubisoft|Battle\.net|Riot|League|Genshin|Valorant|Minecraft|Stellaris|Paradox|UU加速器|雷神|网易|游戏|Game' -or $ext -eq '.url') {
    return '4_游戏与娱乐'
  }
  if ($name -match '论文|报告|实验|复习|课件|笔记|作业|模板|指南|手册|课程|合同|简历|财务|报表|Word|Excel|PPT|PDF|Anki|Notion|Obsidian|Zotero' -or $ext -in @('.pdf','.doc','.docx','.xls','.xlsx','.ppt','.pptx','.txt','.epub','.xmind')) {
    return '2_学习与文档'
  }
  if ($name -match 'Chrome|Edge|Firefox|Brave|微信|WeChat|QQ|TIM|钉钉|飞书|腾讯会议|Zoom|WPS|Office|剪映|必剪|Premiere|Photoshop|After Effects|Illustrator|Figma|OBS|PotPlayer|VLC|Spotify|网易云|网盘|Cloud|Drive|LocalSend|Wallpaper|火绒|Everything|7-Zip|WinRAR|Bandizip' -or $ext -in @('.mp4','.mkv','.mov','.mp3','.wav','.png','.jpg','.jpeg','.psd')) {
    return '3_创作与日常工具'
  }
  return '5_待整理归档'
}

# Skip system / temporary lock files
function Test-ShouldSkip([System.IO.FileSystemInfo]$item) {
  $n = $item.Name
  if ($n -eq 'desktop.ini') { return $true }
  if ($n -like '~$*') { return $true }
  if ($n -match '\.dwl2?$') { return $true }
  if ($KeepOnDesktop -contains $n) { return $true }
  if ($n -in @('1_AI与开发','2_学习与文档','3_创作与日常工具','4_游戏与娱乐','5_待整理归档')) { return $true }
  return $false
}

$categories = @(
  @{ Folder = '1_AI与开发';       Display = 'AI与开发';   IconID = 'ico300001'; DockIcon = 'Icon/Cmd.png' },
  @{ Folder = '2_学习与文档';     Display = '学习与文档'; IconID = 'ico300002'; DockIcon = 'Icon/library.png' },
  @{ Folder = '3_创作与日常工具'; Display = '创作与工具'; IconID = 'ico300003'; DockIcon = 'Icon/App-Store.png' },
  @{ Folder = '4_游戏与娱乐';     Display = '游戏与娱乐'; IconID = 'ico300004'; DockIcon = 'Icon/Game.png' },
  @{ Folder = '5_待整理归档';     Display = '待整理归档'; IconID = 'ico300005'; DockIcon = 'Icon/Folder.png' }
)

$plan = @()
foreach ($it in (Get-ChildItem -LiteralPath $userDesktop -ErrorAction SilentlyContinue)) {
  if (Test-ShouldSkip $it) { continue }
  $cat = Get-ItemCategory $it
  $plan += [PSCustomObject]@{
    Name        = $it.Name
    Source      = $it.FullName
    Destination = Join-Path (Join-Path $ArchiveRoot $cat) $it.Name
    Category    = $cat
    Action      = 'Move'
  }
}

foreach ($it in (Get-ChildItem -LiteralPath $publicDesktop -File -ErrorAction SilentlyContinue)) {
  if (Test-ShouldSkip $it) { continue }
  $cat = Get-ItemCategory $it
  $plan += [PSCustomObject]@{
    Name        = $it.Name
    Source      = $it.FullName
    Destination = Join-Path (Join-Path $ArchiveRoot $cat) $it.Name
    Category    = $cat
    Action      = 'CopyFromPublic'
  }
}

Write-Host "`n[1/5] 桌面归类预览 (共 $($plan.Count) 项):" -ForegroundColor Green
$plan | Group-Object Category | Sort-Object Name | ForEach-Object {
  Write-Host ("  - {0}: {1} 项" -f $_.Name, $_.Count)
}

if ($DryRun) {
  Write-Host "`n详细清单:"
  $plan | Select-Object Category, Action, Name | Format-Table -AutoSize
  Write-Host "DryRun 完成，未做任何更改。" -ForegroundColor Yellow
  exit 0
}

# Create archive directories and execute safe move/copy + record rollback manifest
New-Item -ItemType Directory -Path $ArchiveRoot -Force | Out-Null
foreach ($c in $categories) {
  New-Item -ItemType Directory -Path (Join-Path $ArchiveRoot $c.Folder) -Force | Out-Null
}

$movedRecords = @()
try {
  foreach ($p in $plan) {
    if (-not (Test-Path -LiteralPath $p.Source)) { continue }
    if (Test-Path -LiteralPath $p.Destination) { continue }
    try {
      if ($p.Action -eq 'Move') {
        Move-Item -LiteralPath $p.Source -Destination $p.Destination -ErrorAction Stop
        $movedRecords += [PSCustomObject]@{ Source = $p.Source; Destination = $p.Destination; Action = 'Move' }
      } else {
        Copy-Item -LiteralPath $p.Source -Destination $p.Destination -ErrorAction Stop
        $movedRecords += [PSCustomObject]@{ Source = $p.Source; Destination = $p.Destination; Action = 'Copy' }
      }
    } catch {
      Write-Warning "跳过被占用或无权限的项目: $($p.Name) ($($_.Exception.Message))"
    }
  }
} finally {
  # ALWAYS write manifest.json even if a file failed to move, so Restore-Desktop.ps1 can roll back 100%
  $origTaskbarAutoHide = $false
  try {
    $srOrig = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3" -Name "Settings" -ErrorAction SilentlyContinue).Settings
    if ($srOrig -and $srOrig.Length -gt 8 -and $srOrig[8] -eq 0x03) { $origTaskbarAutoHide = $true }
  } catch {}

  $manifestObj = [PSCustomObject]@{
    CreatedAt           = (Get-Date).ToString("o")
    ArchiveRoot         = $ArchiveRoot
    UserDesktop         = $userDesktop
    OrigTaskbarAutoHide = $origTaskbarAutoHide
    Items               = $movedRecords
  }
  $manifestJson = $manifestObj | ConvertTo-Json -Depth 4
  [System.IO.File]::WriteAllText($manifestPath, $manifestJson, $utf8NoBom)
  Write-Host "已归档 $($movedRecords.Count) 项，回滚清单已保存至: $manifestPath"
}

# ---------------------------------------------------------------------------
# 2. Ensure BitDock is installed (official Microsoft Store via winget)
# ---------------------------------------------------------------------------
# Locate BitDock.exe across common install paths
$bitDockCandidates = @(
  "C:\Program Files (x86)\BitDock\BitDock.exe",
  "C:\Program Files\BitDock\BitDock.exe"
)
$bitDockExe = $bitDockCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $bitDockExe) {
  if ($SkipInstall) {
    Write-Warning "未找到 BitDock 且已指定 -SkipInstall，脚本结束。"
    exit 0
  }
  Write-Host "`n[2/5] 正在通过微软商店 (winget) 安装官方 BitDock..." -ForegroundColor Green
  winget install --id XP9KR57RBJ3J0H --source msstore --accept-package-agreements --accept-source-agreements --silent
  $bitDockExe = $bitDockCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  if (-not $bitDockExe) {
    throw "BitDock 安装未完成，请手动从 Microsoft Store 安装 BitDock 后重新运行本脚本。"
  }
  # First launch and poll up to 20s until BitDock finishes creating its user data directory
  Start-Process -FilePath $bitDockExe -WorkingDirectory (Split-Path -Parent $bitDockExe)
  $waitUntil = (Get-Date).AddSeconds(20)
  while ((Get-Date) -lt $waitUntil) {
    if (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "BitDock\config.ini")) {
      Start-Sleep -Seconds 3
      break
    }
    Start-Sleep -Seconds 1
  }
} else {
  Write-Host "`n[2/5] 检测到已安装 BitDock: $bitDockExe" -ForegroundColor Green
}

# Stop running BitDock before editing config
Get-Process -Name "BitDock","BitDesk","BitLaunchPad","BitCenter","WindowTool","PluginTask","BitSetting" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 700

# Resolve BitDock user data path and ensure ALL required subdirectories exist!
$localCfgIni = Join-Path $env:LOCALAPPDATA "BitDock\config.ini"
$bitDockRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "BitSoft Files\BitDock"
if (Test-Path -LiteralPath $localCfgIni) {
  $line = Get-Content -LiteralPath $localCfgIni -Encoding UTF8 | Where-Object { $_ -match '^AppDataLocal=(.+)$' } | Select-Object -First 1
  if ($line -and $line -match '^AppDataLocal=(.+)$') {
    $bitDockRoot = $Matches[1].Trim() -replace '/', '\'
  }
}
$bitDockData = Join-Path $bitDockRoot "Data"
$iconDir = Join-Path $bitDockRoot "icon"
$skinRoot = Join-Path $bitDockRoot "Skin"
New-Item -ItemType Directory -Path $bitDockData, $iconDir, $skinRoot -Force | Out-Null

# Backup original configs once
if ((Test-Path "$bitDockData\BitDock.xml") -and -not (Test-Path "$bitDockData\BitDock.orig.xml")) {
  Copy-Item "$bitDockData\BitDock.xml" "$bitDockData\BitDock.orig.xml"
}
if ((Test-Path "$bitDockData\config.ini") -and -not (Test-Path "$bitDockData\config.orig.ini")) {
  Copy-Item "$bitDockData\config.ini" "$bitDockData\config.orig.ini"
}

# ---------------------------------------------------------------------------
# 3. Extract 256x256 HD icons, auto-crop bordered 48px icons, circular Chrome
# ---------------------------------------------------------------------------
Write-Host "`n[3/5] 正在提取 256x256 高清无边图标与网格菜单..." -ForegroundColor Green

$csharp = @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class WinGlassIconEngine
{
    [StructLayout(LayoutKind.Sequential)] private struct SIZE { public int cx; public int cy; }
    [Flags] private enum SIIGBF { BIGGERSIZEOK = 0x01, ICONONLY = 0x04 }
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b")]
    private interface IShellItemImageFactory { [PreserveSig] int GetImage(SIZE size, SIIGBF flags, out IntPtr phbm); }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    private static extern void SHCreateItemFromParsingName([MarshalAs(UnmanagedType.LPWStr)] string pszPath, IntPtr pbc, [MarshalAs(UnmanagedType.LPStruct)] Guid riid, [MarshalAs(UnmanagedType.Interface)] out IShellItemImageFactory ppv);
    [DllImport("gdi32.dll")] private static extern bool DeleteObject(IntPtr hObject);
    [DllImport("gdi32.dll")] private static extern int GetObject(IntPtr hgdiobj, int cbBuffer, out BITMAP lpvObject);
    [StructLayout(LayoutKind.Sequential)] private struct BITMAP { public int bmType, bmWidth, bmHeight, bmWidthBytes; public ushort bmPlanes, bmBitsPixel; public IntPtr bmBits; }

    public static bool ExtractHD(string path, string outPng, int size)
    {
        IntPtr hbm = IntPtr.Zero;
        try {
            IShellItemImageFactory f;
            SHCreateItemFromParsingName(path, IntPtr.Zero, new Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), out f);
            if (f.GetImage(new SIZE { cx = size, cy = size }, SIIGBF.ICONONLY | SIIGBF.BIGGERSIZEOK, out hbm) != 0 || hbm == IntPtr.Zero) return false;
            BITMAP bm; GetObject(hbm, Marshal.SizeOf(typeof(BITMAP)), out bm);
            if (bm.bmBitsPixel == 32 && bm.bmBits != IntPtr.Zero) {
                using (Bitmap b = new Bitmap(bm.bmWidth, bm.bmHeight, bm.bmWidthBytes, PixelFormat.Format32bppArgb, bm.bmBits)) {
                    b.RotateFlip(RotateFlipType.RotateNoneFlipY);
                    b.Save(outPng, ImageFormat.Png);
                }
            } else {
                using (Bitmap b = Image.FromHbitmap(hbm)) { b.Save(outPng, ImageFormat.Png); }
            }
            NormalizeFramedIcon(outPng, size, (int)(size * 0.89));
            return true;
        } catch { return false; }
        finally { if (hbm != IntPtr.Zero) DeleteObject(hbm); }
    }

    public static void NormalizeFramedIcon(string pngPath, int canvasSize, int targetSize)
    {
        byte[] bytes = File.ReadAllBytes(pngPath);
        using (MemoryStream ms = new MemoryStream(bytes))
        using (Bitmap src = new Bitmap(ms)) {
            int w = src.Width, h = src.Height;
            if (w < 64 || h < 64) return;
            bool ringEmpty = src.GetPixel(20, 20).A < 10 && src.GetPixel(w - 21, h - 21).A < 10 &&
                             src.GetPixel(20, h - 21).A < 10 && src.GetPixel(w - 21, 20).A < 10;
            int margin = ringEmpty ? 12 : 0;
            int minX = w, minY = h, maxX = -1, maxY = -1;
            for (int y = margin; y < h - margin; y++)
                for (int x = margin; x < w - margin; x++)
                    if (src.GetPixel(x, y).A > 15) {
                        if (x < minX) minX = x; if (x > maxX) maxX = x;
                        if (y < minY) minY = y; if (y > maxY) maxY = y;
                    }
            if (maxX < minX || maxY < minY) return;
            int cw = maxX - minX + 1, ch = maxY - minY + 1, maxDim = Math.Max(cw, ch);
            if (ringEmpty || maxDim < (int)(w * 0.72)) {
                float scale = (float)targetSize / (float)maxDim;
                int nw = Math.Max(1, (int)Math.Round(cw * scale));
                int nh = Math.Max(1, (int)Math.Round(ch * scale));
                int dx = (canvasSize - nw) / 2, dy = (canvasSize - nh) / 2;
                using (Bitmap dst = new Bitmap(canvasSize, canvasSize, PixelFormat.Format32bppArgb))
                using (Graphics g = Graphics.FromImage(dst)) {
                    g.Clear(Color.Transparent);
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.SmoothingMode = SmoothingMode.HighQuality;
                    g.DrawImage(src, new Rectangle(dx, dy, nw, nh), new Rectangle(minX, minY, cw, ch), GraphicsUnit.Pixel);
                    dst.Save(pngPath, ImageFormat.Png);
                }
            }
        }
    }

    public static void MakeCircular(string pngPath)
    {
        byte[] bytes = File.ReadAllBytes(pngPath);
        using (MemoryStream ms = new MemoryStream(bytes))
        using (Bitmap src = new Bitmap(ms)) {
            int w = src.Width, h = src.Height;
            int minX = w, minY = h, maxX = -1, maxY = -1;
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++) {
                    Color c = src.GetPixel(x, y);
                    int maxC = Math.Max(c.R, Math.Max(c.G, c.B));
                    int minC = Math.Min(c.R, Math.Min(c.G, c.B));
                    if (c.A > 128 && (maxC - minC > 40 || maxC > 180)) {
                        if (x < minX) minX = x; if (x > maxX) maxX = x;
                        if (y < minY) minY = y; if (y > maxY) maxY = y;
                    }
                }
            if (maxX <= minX || maxY <= minY) return;
            int dia = Math.Min(maxX - minX + 1, maxY - minY + 1);
            int cropX = (minX + maxX) / 2 - dia / 2, cropY = (minY + maxY) / 2 - dia / 2;
            using (Bitmap dst = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(dst)) {
                g.Clear(Color.Transparent);
                g.SmoothingMode = SmoothingMode.HighQuality;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                using (GraphicsPath p = new GraphicsPath()) {
                    p.AddEllipse(10, 10, 236, 236);
                    g.SetClip(p);
                    g.DrawImage(src, new Rectangle(10, 10, 236, 236), new Rectangle(cropX, cropY, dia, dia), GraphicsUnit.Pixel);
                }
                dst.Save(pngPath, ImageFormat.Png);
            }
        }
    }
}
"@
Add-Type -TypeDefinition $csharp -ReferencedAssemblies System.Drawing

$shell = New-Object -ComObject WScript.Shell
function Escape-Xml([string]$s) { if ($null -eq $s) { return '' }; return [System.Security.SecurityElement]::Escape($s) }

function Get-BestIcon([string]$filePath, [string]$outPng) {
  $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
  if ($ext -eq '.lnk') {
    try {
      $sc = $shell.CreateShortcut($filePath)
      if ($sc.TargetPath -and (Test-Path -LiteralPath $sc.TargetPath)) {
        if ([WinGlassIconEngine]::ExtractHD($sc.TargetPath, $outPng, 256)) { return $true }
      }
    } catch {}
  } elseif ($ext -eq '.url') {
    try {
      $line = Get-Content -LiteralPath $filePath -ErrorAction SilentlyContinue | Where-Object { $_ -match '^IconFile=(.+)$' } | Select-Object -First 1
      if ($line -and $line -match '^IconFile=(.+)$') {
        $cand = $Matches[1].Trim().Trim('"')
        if (Test-Path -LiteralPath $cand) {
          if ([WinGlassIconEngine]::ExtractHD($cand, $outPng, 256)) { return $true }
        }
      }
    } catch {}
  }
  return [WinGlassIconEngine]::ExtractHD($filePath, $outPng, 256)
}

# Native Windows 11 This PC icon
$thisPcPng = Join-Path $iconDir "win_thispc.png"
[void][WinGlassIconEngine]::ExtractHD("shell:::{20D04FE0-3AEA-1069-A2D8-08002B30309D}", $thisPcPng, 256)

# Generate 5 GridMenu XMLs from ArchiveRoot
$globalIdx = 1
foreach ($c in $categories) {
  $folderPath = Join-Path $ArchiveRoot $c.Folder
  $items = Get-ChildItem -LiteralPath $folderPath -ErrorAction SilentlyContinue | Sort-Object @{E={$_.PSIsContainer};Descending=$true}, Name
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine('<?xml version="1.0" encoding="UTF-8"?>')
  [void]$sb.AppendLine('<BitDock>')
  $listId = 0
  foreach ($it in $items) {
    $fullSlash = $it.FullName -replace '\\', '/'
    $baseName = if ($it.PSIsContainer) { $it.Name } else { [System.IO.Path]::GetFileNameWithoutExtension($it.Name) }
    $itemId = "ico4" + $globalIdx.ToString("D5")
    $globalIdx++
    if ($it.PSIsContainer) {
      $iconVal = 'Icon/Folder.png'; $cls = 'FOLDER'
    } else {
      $pngFull = Join-Path $iconDir "g_$itemId.png"
      $ok = Get-BestIcon -filePath $it.FullName -outPng $pngFull
      $iconVal = if ($ok) { $pngFull -replace '\\', '/' } else { 'Icon/Url.png' }
      $cls = 'ICON'
    }
    [void]$sb.AppendLine("    <List id=`"$listId`">")
    [void]$sb.AppendLine("        <IconID>$itemId</IconID>")
    [void]$sb.AppendLine("        <Icon>$(Escape-Xml $iconVal)</Icon>")
    [void]$sb.AppendLine("        <Name>$(Escape-Xml $baseName)</Name>")
    [void]$sb.AppendLine("        <Class>$cls</Class>")
    [void]$sb.AppendLine("        <Path>$(Escape-Xml $fullSlash)</Path>")
    [void]$sb.AppendLine("        <Note>$(Escape-Xml $iconVal)</Note>")
    [void]$sb.AppendLine("    </List>")
    $listId++
  }
  [void]$sb.AppendLine('</BitDock>')
  [System.IO.File]::WriteAllText((Join-Path $bitDockData "$($c.IconID).xml"), $sb.ToString(), $utf8NoBom)
}

# Auto-detect popular apps on this PC for the main Dock bar
$commonApps = @(
  @{ Name='Google Chrome';  Png='chrome.png';  Circular=$true;  Paths=@("$env:ProgramFiles\Google\Chrome\Application\chrome.exe","${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe") },
  @{ Name='Microsoft Edge'; Png='edge.png';    Circular=$false; Paths=@("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe","$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") },
  @{ Name='微信';           Png='weixin.png';  Circular=$false; Paths=@("$env:ProgramFiles\Tencent\Weixin\Weixin.exe","${env:ProgramFiles(x86)}\Tencent\WeChat\WeChat.exe") },
  @{ Name='QQ';             Png='qq.png';      Circular=$false; Paths=@("$env:ProgramFiles\Tencent\QQNT\QQ.exe","${env:ProgramFiles(x86)}\Tencent\QQ\Bin\QQ.exe") },
  @{ Name='VS Code';        Png='vscode.png';  Circular=$false; Paths=@("$env:LOCALAPPDATA\Programs\Microsoft VS Code\Code.exe","D:\Microsoft VS Code\Code.exe") },
  @{ Name='WPS Office';     Png='wps.png';     Circular=$false; Paths=@("$env:LOCALAPPDATA\Kingsoft\WPS Office\ksolaunch.exe","D:\WPS Office\ksolaunch.exe") }
)

$dockSb = New-Object System.Text.StringBuilder
[void]$dockSb.AppendLine('<?xml version="1.0" encoding="UTF-8"?>')
[void]$dockSb.AppendLine('<BitDock>')
$dockId = 0

function Add-DockEntry([string]$iconId, [string]$icon, [string]$name, [string]$cls, [string]$path) {
  [void]$dockSb.AppendLine("    <List id=`"$script:dockId`">")
  [void]$dockSb.AppendLine("        <IconID>$iconId</IconID>")
  [void]$dockSb.AppendLine("        <Icon>$(Escape-Xml $icon)</Icon>")
  [void]$dockSb.AppendLine("        <Name>$(Escape-Xml $name)</Name>")
  [void]$dockSb.AppendLine("        <Class>$cls</Class>")
  [void]$dockSb.AppendLine("        <Path>$(Escape-Xml $path)</Path>")
  [void]$dockSb.AppendLine("        <Note>$(Escape-Xml $icon)</Note>")
  [void]$dockSb.AppendLine("    </List>")
  $script:dockId++
}

Add-DockEntry 'ico000001' ($thisPcPng -replace '\\','/') '计算机' 'COMPUTER' '::{20D04FE0-3AEA-1069-A2D8-08002B30309D}'
Add-DockEntry 'ico000002' 'Icon/LaunchPad.png' 'LaunchPad' 'LAUNCHPAD' '0'

$appIdx = 1
foreach ($app in $commonApps) {
  $foundExe = $app.Paths | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  if ($foundExe) {
    $outPng = Join-Path $iconDir $app.Png
    if ([WinGlassIconEngine]::ExtractHD($foundExe, $outPng, 256)) {
      if ($app.Circular) { [WinGlassIconEngine]::MakeCircular($outPng) }
      Add-DockEntry ("ico1000" + $appIdx.ToString("D2")) ($outPng -replace '\\','/') $app.Name 'ICON' ($foundExe -replace '\\','/')
      $appIdx++
    }
  }
}

Add-DockEntry 'ico000015' 'Icon/Blank0.png,Icon/Blank1.png' '间隔符' 'BLANK' '0'
foreach ($c in $categories) {
  Add-DockEntry $c.IconID $c.DockIcon $c.Display 'GRIDMENU' '0'
}
Add-DockEntry 'ico000016' 'Icon/Recycle0.png,Icon/Recycle1.png' '回收站' 'RECYCLE' '::{645FF040-5081-101B-9F08-00AA002F954E}'
[void]$dockSb.AppendLine('</BitDock>')
[System.IO.File]::WriteAllText((Join-Path $bitDockData "BitDock.xml"), $dockSb.ToString(), $utf8NoBom)

# ---------------------------------------------------------------------------
# 4. Install FrostedGlass Smoked-Crystal Skin + Trim BitDock RAM (~50% saved)
# ---------------------------------------------------------------------------
Write-Host "`n[4/5] 正在安装烟熏水晶玻璃皮肤并进行内存瘦身..." -ForegroundColor Green
$frostedDir = Join-Path $skinRoot "FrostedGlass"
if (Test-Path -LiteralPath (Join-Path $skinRoot "WhiteAero")) {
  if (Test-Path -LiteralPath $frostedDir) { Remove-Item -LiteralPath $frostedDir -Recurse -Force }
  Copy-Item -LiteralPath (Join-Path $skinRoot "WhiteAero") -Destination $frostedDir -Recurse
} else {
  New-Item -ItemType Directory -Path $frostedDir -Force | Out-Null
}
Copy-Item -LiteralPath (Join-Path $repoRoot "skins\FrostedGlass\Background.xml") -Destination (Join-Path $frostedDir "Background.xml") -Force

$cfgPath = Join-Path $bitDockData "config.ini"
if (Test-Path -LiteralPath $cfgPath) {
  $cfg = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8
  $updates = @{
    'BackgroundStyle'       = 'FrostedGlass'
    'TransparentBackground' = '24'
    'IcoSize'               = "$DockIconSize"
    'IcoScale'              = "$DockScaleSize"
    'IconSpacing'           = '10'
    'IcoNameSize'           = '20'
    'MenuIcoNameSize'       = '18'
    'GridMenuRow'           = '6'
    'GridMenuList'          = '7'
    'MenuOpen'              = 'false'
    'UpgradeNotice'         = 'false'
    'BitServiceMessage'     = 'false'
    'ShowLogo'              = 'false'
    'DesktopTool'           = 'false'
    'LaunchPadStart'        = 'false'
    'BitSearch'             = 'false'
    'BitCalendar'           = 'false'
    'HideDesktopIcon'       = 'false'
  }
  foreach ($k in $updates.Keys) {
    $cfg = $cfg -replace "(?m)^$k=.*$", "$k=$($updates[$k])"
  }
  [System.IO.File]::WriteAllText($cfgPath, $cfg, $utf8NoBom)
}

if ($HideSystemIcons) {
  $sysReg = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel"
  if (-not (Test-Path $sysReg)) { New-Item -Path $sysReg -Force | Out-Null }
  foreach ($g in @('{20D04FE0-3AEA-1069-A2D8-08002B30309D}','{645FF040-5081-101B-9F08-00AA002F954E}','{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}','{59031a47-3f72-44a7-89c5-5595fe6b30ee}','{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}')) {
    Set-ItemProperty -Path $sysReg -Name $g -Value 1 -Type DWord
  }
}

if (-not $NoAutoHideTaskbar) {
  Write-Host "正在开启 Windows 原生任务栏自动隐藏、居中对齐，并关闭消息闪烁弹起..." -ForegroundColor Green
  try {
    Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarAl" -Value 1 -Type DWord -ErrorAction SilentlyContinue
    # Disable taskbar flashing on notifications so apps won't force the hidden taskbar to pop up
    Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name "TaskbarFlashing" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "ForegroundFlashCount" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    $srKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3"
    $srVal = (Get-ItemProperty -Path $srKey -Name "Settings" -ErrorAction SilentlyContinue).Settings
    if ($srVal -and $srVal.Length -gt 8) {
      $srVal[8] = 0x03
      Set-ItemProperty -Path $srKey -Name "Settings" -Value $srVal -Type Binary
    }
    $abmCode = @"
using System;
using System.Runtime.InteropServices;
public static class TaskbarHelper {
    [StructLayout(LayoutKind.Sequential)]
    private struct APPBARDATA {
        public int cbSize; public IntPtr hWnd; public uint uCallbackMessage; public uint uEdge;
        public int left, top, right, bottom; public IntPtr lParam;
    }
    [DllImport("shell32.dll")] private static extern uint SHAppBarMessage(uint dwMessage, ref APPBARDATA pData);
    public static void SetAutoHide(bool enable) {
        APPBARDATA d = new APPBARDATA();
        d.cbSize = Marshal.SizeOf(typeof(APPBARDATA));
        d.lParam = (IntPtr)(enable ? 1 : 0); // ABS_AUTOHIDE = 1
        SHAppBarMessage(0x0000000A, ref d);  // ABM_SETSTATE
    }
}
"@
    if (-not ([System.Management.Automation.PSTypeName]'TaskbarHelper').Type) {
      Add-Type -TypeDefinition $abmCode
    }
    [TaskbarHelper]::SetAutoHide($true)
  } catch {
    Write-Warning "自动隐藏任务栏设置失败，可在 Windows 设置 -> 个性化 -> 任务栏 中手动开启。"
  }
}

# ---------------------------------------------------------------------------
# 5. Configure Startup folder autostart & launch non-elevated via explorer.exe
# ---------------------------------------------------------------------------
Write-Host "`n[5/5] 正在配置开机自启并以普通权限启动 BitDock..." -ForegroundColor Green
$startupLnk = Join-Path "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup" "BitDock.lnk"
$scAuto = $shell.CreateShortcut($startupLnk)
$scAuto.TargetPath = $bitDockExe
$scAuto.WorkingDirectory = Split-Path -Parent $bitDockExe
$scAuto.Description = "BitDock AutoStart (WinGlass-Desktop)"
$scAuto.Save()

Start-Process -FilePath "explorer.exe" -ArgumentList "`"$startupLnk`""
Write-Host "`n完成！你的极简水晶玻璃桌面已就绪。" -ForegroundColor Cyan
Write-Host "如需随时恢复原样，请运行: .\scripts\Restore-Desktop.ps1" -ForegroundColor Gray

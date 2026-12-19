@echo off
chcp 65001 >nul
title WinGlass-Desktop - Windows 极简水晶玻璃桌面一键美化工具

:MENU
cls
echo ============================================================
echo        WinGlass-Desktop  Windows 极简桌面一键优化工具
echo ============================================================
echo.
echo   [1] 一键整理桌面 + 配置烟熏水晶玻璃 Dock + 256px 高清图标
echo   [2] 试运行预览 (DryRun - 只看分类计划，不移动任何文件)
echo   [3] 安装 Windhawk + 配置 macOS 丝滑窗口动画 (免费开源)
echo   [4] 一键完整还原 (恢复桌面所有文件与 BitDock 原始配置)
echo   [0] 退出
echo.
set /p choice=请输入选项编号 [0-4]: 

if "%choice%"=="1" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Optimize-Desktop.ps1"
  pause
  goto MENU
)
if "%choice%"=="2" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Optimize-Desktop.ps1" -DryRun
  pause
  goto MENU
)
if "%choice%"=="3" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Install-MacAnimations.ps1"
  pause
  goto MENU
)
if "%choice%"=="4" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Restore-Desktop.ps1"
  pause
  goto MENU
)
if "%choice%"=="0" exit /b 0

echo 无效输入，请重新选择...
timeout /t 2 >nul
goto MENU

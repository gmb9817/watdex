@echo off
chcp 65001 > nul
cd /d "%~dp0"
node.exe native\launch.cjs start
if errorlevel 1 pause

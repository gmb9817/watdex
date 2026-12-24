@echo off
chcp 65001 > nul
cd /d "%~dp0"
node.exe pc\connect.cjs --pair
if errorlevel 1 pause

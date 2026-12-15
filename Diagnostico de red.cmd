@echo off
rem Diagnostico de red - doble clic para ejecutar. Solo lectura: no cambia nada en la PC.
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0app\diagnostico.ps1" %*

@echo off
rem Double-click to record real "Help!" cries with Windows text-to-speech.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0record_help_voices.ps1"
pause

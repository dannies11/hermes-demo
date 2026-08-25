@echo off
rem ---------------------------------------------------------------
rem Start ngrok UDP tunnel for Wake-on-LAN (port 9)
rem ---------------------------------------------------------------
rem Adjust NGROK_PATH if you placed ngrok.exe elsewhere
set NGROK_PATH=%~dp0ngrok.exe
if not exist "%NGROK_PATH%" (
    echo ngrok.exe not found in %~dp0. Please place ngrok.exe there.
    exit /b 1
)
rem Run ngrok in the background, log output to ngrok.log
start "ngrok" "%NGROK_PATH%" udp 9 > "%~dp0ngrok.log" 2>&1

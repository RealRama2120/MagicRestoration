@echo off
rem ===========================================================================
rem  Magic: The Gathering (1997) Restoration - MARATHON PLAY BOT
rem  Double-click this, press Enter once, walk away for up to TWO HOURS.
rem
rem  The bot resumes the Shandalar campaign in the test copy and plays
rem  it: world travel, town tours (photographs only - it buys nothing),
rem  encounters paid or duelled by a real basic duel policy, saves every
rem  ~10 minutes verified on disk, snapshots every 5 minutes, and a
rem  graded incident list for anything a real player would trip over.
rem
rem  Close anything private first (screenshots can show a whole monitor),
rem  keep hands off the mouse and keyboard, do not disconnect the remote
rem  session, and do not let the PC lock - for the WHOLE session.
rem  Ctrl+Alt+Q stops it early and still cleans up and writes the report.
rem
rem  Session length: default 120 minutes. To change it, edit the line
rem  below (up to 240):  set MARATHON_MINUTES=120
rem
rem  Test copy only. Saves are backed up outside the report first. The
rem  game's own files stay byte-identical. No admin, no network.
rem ===========================================================================
setlocal
title MTG Restoration - Marathon Play Bot
set MARATHON_MINUTES=120

if not exist "%~dp0playthrough.ps1" (
  echo.
  echo   playthrough.ps1 is not next to this file.
  echo   Keep the harness folder together and try again.
  echo.
  pause
  exit /b 1
)

where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo.
  echo   Windows PowerShell was not found, which is very strange on Windows 11.
  echo.
  pause
  exit /b 1
)

powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0playthrough.ps1" -MaxMinutes %MARATHON_MINUTES% %*
set RC=%ERRORLEVEL%

if not "%RC%"=="0" (
  echo.
  echo   The marathon bot ended with code %RC%.
  echo   If that was not expected, photograph this window and send it back.
  echo.
  pause
)
exit /b %RC%

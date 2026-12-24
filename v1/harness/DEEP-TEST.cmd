@echo off
rem ===========================================================================
rem  Magic: The Gathering (1997) Restoration - AUTOMATED DEEP TEST
rem  Double-click this, press Enter once, walk away. That is the whole job.
rem
rem  Nobody plays anything: the script drives the deck builder, a new
rem  Shandalar campaign through FaceMaker to the world and a save, a
rem  relaunch and load, a passive duel against the AI, and one fullscreen
rem  crash test, photographing everything. About 15 minutes at the very
rem  most, usually much less, then one zip on the Desktop.
rem
rem  Close anything private first (screenshots can show a whole monitor),
rem  keep hands off the mouse and keyboard, do not disconnect the remote
rem  session, and do not let the PC lock. Ctrl+Alt+Q stops it early and
rem  still cleans up. The screen switches to 1024x768 once near the end.
rem
rem  Test copy only. It restores the pristine FaceMaker.exe into the test
rem  copy from Clean (fixture backed up, Clean only ever read), backs up
rem  saves first, and puts the displays back no matter what. No admin, no
rem  network, nothing installed.
rem
rem  Why the flags:
rem    -ExecutionPolicy Bypass  exception for THIS process only; changes
rem                             no setting on the PC.
rem    -NoProfile               ignore any personal PowerShell profile.
rem    -STA                     the threading model WinForms expects.
rem
rem  Optional, from a terminal:
rem    DEEP-TEST.cmd -GamePath "C:\path\to\Program"
rem    DEEP-TEST.cmd -SelfTest
rem ===========================================================================
setlocal
title MTG Restoration - Automated Deep Test

if not exist "%~dp0deep-test.ps1" (
  echo.
  echo   deep-test.ps1 is not next to this file.
  echo   Keep the harness folder together and try again.
  echo.
  pause
  exit /b 1
)

where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo.
  echo   Windows PowerShell was not found, which is very strange on Windows 11.
  echo   It normally lives at:
  echo     C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe
  echo.
  pause
  exit /b 1
)

powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0deep-test.ps1" %*
set RC=%ERRORLEVEL%

rem The script already waits for Enter at the end. This only fires if
rem PowerShell itself could not get going, so the window cannot vanish
rem before you have read why.
if not "%RC%"=="0" (
  echo.
  echo   The deep test ended with code %RC%.
  echo   If that was not expected, photograph this window and send it back.
  echo.
  pause
)
exit /b %RC%

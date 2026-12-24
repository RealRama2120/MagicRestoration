@echo off
rem ===========================================================================
rem  Magic: The Gathering (1997) Restoration - TEST EVERYTHING
rem  Double-click this. That is the whole instruction.
rem
rem  No admin rights and no software installed. The code fixes are in memory;
rem  saves, logs and settings do get written, and the harness hashes the whole
rem  game folder before and after so the report shows what changed rather than
rem  asking you to trust it. Four automatic tests, two optional short play
rem  sessions, and one zip on your Desktop if zipping works. Screenshots show a
rem  whole monitor, so close anything private first and look inside the zip
rem  before sending it.
rem
rem  Why the flags:
rem    -ExecutionPolicy Bypass  Default Windows settings will not run an
rem                             unsigned .ps1. This asks for an exception for
rem                             THIS process only and changes no setting on the
rem                             PC - though a managed PC's group policy can
rem                             still overrule it, in which case PowerShell will
rem                             say so and this window stays open to read.
rem    -NoProfile               ignore any personal PowerShell profile, so the
rem                             profile cannot change how the test behaves.
rem    -STA                     needed for the "pick a folder" window.
rem
rem  Optional, if you ever want them (from a terminal):
rem    TEST-EVERYTHING.cmd -AutoOnly
rem    TEST-EVERYTHING.cmd -GamePath "C:\Magic\Program"
rem ===========================================================================
setlocal
title MTG Restoration - Test Everything

if not exist "%~dp0test-everything.ps1" (
  echo.
  echo   test-everything.ps1 is not next to this file.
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

powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0test-everything.ps1" %*
set RC=%ERRORLEVEL%

rem The script already waits for Enter at the end. This only fires if
rem PowerShell itself could not get going, so the window cannot vanish
rem before you have read why.
if not "%RC%"=="0" (
  echo.
  echo   The test script ended with code %RC%.
  echo   If that was not expected, photograph this window and send it back.
  echo.
  pause
)
exit /b %RC%

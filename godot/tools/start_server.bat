@echo off
rem Dedicated server for Zlomiarz (no window, nobody plays on it). Usage: start_server.bat [port]
rem Players join with "Gra ze znajomymi" and this computer's address. Open the UDP port on the router, or use Radmin VPN.
set PORT=%1
if "%PORT%"=="" set PORT=24680
set EXE=%~dp0zlomiarz.exe
if not exist "%EXE%" set EXE=%~dp0..\build\zlomiarz.exe
if not exist "%EXE%" (
  echo Nie znaleziono zlomiarz.exe obok tego pliku ani w ..\build\. Skopiuj ten plik do folderu z gra.
  pause
  exit /b 1
)
"%EXE%" --headless -- --server --port %PORT%
pause

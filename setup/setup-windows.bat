@echo off
color 0a
cd /d "%~dp0\.."
echo Installing dependencies.
haxe -cp ./setup -D analyzer-optimize -main Main --interp
if errorlevel 1 goto :failed
echo Finished!
pause
exit /b 0

:failed
echo Dependency installation failed. See the command output above.
pause
exit /b 1

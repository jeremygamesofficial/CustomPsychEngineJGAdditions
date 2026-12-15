@echo off
color 0a
cd ..
@echo on
echo Installing dependencies.
haxelib install lime 8.1.2
if errorlevel 1 goto :failed
haxelib install openfl 9.2.2
if errorlevel 1 goto :failed
haxelib install flixel 5.6.2
if errorlevel 1 goto :failed
haxelib install flixel-addons 3.2.1
if errorlevel 1 goto :failed
haxelib install flixel-ui 2.5.0
if errorlevel 1 goto :failed
haxelib install flixel-tools
if errorlevel 1 goto :failed
haxelib install SScript 25.0.0
if errorlevel 1 goto :failed
haxelib install hxCodec
if errorlevel 1 goto :failed
haxelib install tjson 1.4.0
if errorlevel 1 goto :failed
haxelib git flxanimate https://github.com/ShadowMario/flxanimate dev
if errorlevel 1 goto :failed
haxelib git linc_luajit https://github.com/superpowers04/linc_luajit
if errorlevel 1 goto :failed
haxelib git hxdiscord_rpc https://github.com/MAJigsaw77/hxdiscord_rpc 19518713cbd59fc5705f899144fffdbf9ae6695c
if errorlevel 1 goto :failed
echo Finished!
pause
exit /b 0

:failed
echo Dependency installation failed. See the command output above.
pause
exit /b 1

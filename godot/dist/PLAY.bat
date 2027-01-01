@echo off
setlocal
title 솔바람 언덕
cd /d "%~dp0"
if not exist "solbaram.exe" goto nozip
set N=1
if exist play_mode.txt set /p N=<play_mode.txt
if "%1"=="light" set N=7
if "%N%"=="" set N=1
if exist codes.txt del codes.txt
if exist ok.txt del ok.txt
echo 솔바람 언덕을 켜는 중입니다. 이 검은 창은 그대로 두세요.
echo 게임 창이 꺼지면 의심되는 기능을 끄고 저절로 다시 켭니다.
:try
set ARGS=
set EASY=
set WHAT=
if "%N%"=="1" set WHAT=기본
if "%N%"=="1" set ARGS=--rendering-method forward_plus --rendering-driver vulkan
if "%N%"=="2" set WHAT=게임패드 기능 끄기
if "%N%"=="2" set ARGS=--rendering-method forward_plus --rendering-driver vulkan
if "%N%"=="2" call :nopad
if "%N%"=="3" set WHAT=화면 읽기 기능 끄기
if "%N%"=="3" set ARGS=--rendering-method forward_plus --rendering-driver vulkan --accessibility disabled --accessibility-driver dummy
if "%N%"=="4" set WHAT=다른 프로그램의 겹침 화면 끄기
if "%N%"=="4" set ARGS=--rendering-method forward_plus --rendering-driver vulkan
if "%N%"=="4" call :nolayer
if "%N%"=="5" set WHAT=소리 끄기
if "%N%"=="5" set ARGS=--rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy
if "%N%"=="6" set WHAT=모두 끄고 d3d12
if "%N%"=="6" set ARGS=--rendering-method mobile --rendering-driver d3d12 --accessibility disabled --accessibility-driver dummy --audio-driver Dummy
if "%N%"=="6" call :nopad
if "%N%"=="6" call :nolayer
if "%N%"=="7" set WHAT=가벼운 그래픽
if "%N%"=="7" set ARGS=--rendering-method mobile --rendering-driver vulkan
if "%N%"=="8" set WHAT=모두 끄고 opengl3
if "%N%"=="8" set ARGS=--rendering-method gl_compatibility --rendering-driver opengl3 --accessibility disabled --accessibility-driver dummy --audio-driver Dummy
if "%N%"=="8" call :nopad
if "%N%"=="8" call :nolayer
if "%ARGS%"=="" goto fail
if %N% GEQ 6 set EASY=--light
if exist ok.txt del ok.txt
echo   %N%. %WHAT%
start "" /wait "solbaram.exe" %ARGS% --verbose --log-file "%~dp0log_%N%.txt" -- %EASY% --ok
set CODE=%ERRORLEVEL%
set DREW=no
if exist ok.txt set DREW=yes
>>codes.txt echo try %N% exit=%CODE% drew=%DREW% args=%ARGS%
if "%DREW%"=="yes" if "%CODE%"=="0" goto good
call :reset
set /a N=N+1
goto try
:good
del ok.txt
del codes.txt
>play_mode.txt echo %N%
exit /b 0
:fail
if exist play_mode.txt del play_mode.txt
if exist ok.txt del ok.txt
echo.
echo 모두 꺼졌습니다. 원인을 모으는 중입니다. 잠깐 빈 창이 보일 수 있습니다.
start "" /wait "solbaram.exe" --headless --quit-after 120 --verbose --log-file "%~dp0log_A.txt" --
>>codes.txt echo test A no window exit=%ERRORLEVEL%
start "" /wait "solbaram.exe" --verbose --log-file "%~dp0log_B.txt" -- --blank
>>codes.txt echo test B blank window exit=%ERRORLEVEL%
>REPORT.txt echo ==== exit codes
type codes.txt >>REPORT.txt
powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; '==== system'; (Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,FreePhysicalMemory,FreeVirtualMemory | Format-List | Out-String).Trim(); (Get-CimInstance Win32_Processor).Name; Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name + ' / ' + $_.DriverVersion }; '==== windows error log'; Get-WinEvent -FilterHashtable @{LogName='Application'; StartTime=(Get-Date).AddHours(-3)} | Where-Object { $_.Message -like '*solbaram*' } | Select-Object -First 12 | ForEach-Object { '--- ' + $_.TimeCreated + ' ' + $_.ProviderName; $_.Message }" >>REPORT.txt 2>nul
for %%L in (1 2 3 4 5 6 7 8 A B) do call :add %%L
echo.
echo 이 폴더에 생긴 REPORT.txt 파일 하나만 보내 주세요.
pause
exit /b 1
:add
>>REPORT.txt echo.
>>REPORT.txt echo ==== log_%1
if exist log_%1.txt type log_%1.txt >>REPORT.txt
exit /b 0
:nopad
set SDL_JOYSTICK_DIRECTINPUT=0
set SDL_JOYSTICK_HIDAPI=0
set SDL_JOYSTICK_RAWINPUT=0
set SDL_XINPUT_ENABLED=0
exit /b 0
:nolayer
set VK_LOADER_LAYERS_DISABLE=~implicit~
exit /b 0
:reset
set SDL_JOYSTICK_DIRECTINPUT=
set SDL_JOYSTICK_HIDAPI=
set SDL_JOYSTICK_RAWINPUT=
set SDL_XINPUT_ENABLED=
set VK_LOADER_LAYERS_DISABLE=
exit /b 0
:nozip
echo solbaram.exe 를 찾을 수 없습니다.
echo zip 파일의 압축을 먼저 푼 다음, 푼 폴더에서 다시 실행해 주세요.
pause
exit /b 1

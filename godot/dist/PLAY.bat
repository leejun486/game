@echo off
setlocal
title 솔바람 언덕
cd /d "%~dp0"
if not exist "solbaram.exe" goto nozip
set N=1
if exist mode.txt set /p N=<mode.txt
if "%1"=="light" set N=3
if "%N%"=="" set N=1
set FIRST=%N%
echo 솔바람 언덕을 켜는 중입니다. 이 검은 창은 그대로 두세요.
echo 화면이 꺼지면 다른 그래픽 방식으로 저절로 다시 켭니다.
:try
set ARGS=
if "%N%"=="1" set ARGS=--rendering-method forward_plus --rendering-driver vulkan
if "%N%"=="2" set ARGS=--rendering-method forward_plus --rendering-driver d3d12
if "%N%"=="3" set ARGS=--rendering-method mobile --rendering-driver d3d12
if "%N%"=="4" set ARGS=--rendering-method mobile --rendering-driver vulkan
if "%N%"=="5" set ARGS=--rendering-method gl_compatibility --rendering-driver opengl3
if "%N%"=="6" set ARGS=--rendering-method gl_compatibility --rendering-driver opengl3_angle
if "%ARGS%"=="" goto fail
set EASY=
if %N% GEQ 3 set EASY=--light
if exist ok.txt del ok.txt
echo   방식 %N% 시도 중...
"solbaram.exe" %ARGS% --log-file "%~dp0log_%N%.txt" -- %EASY% --ok
if exist ok.txt goto good
set /a N=N+1
goto try
:good
del ok.txt
>mode.txt echo %N%
exit /b 0
:fail
if exist mode.txt del mode.txt
echo.
echo 여섯 가지 방식이 모두 실패했습니다.
echo 이 폴더의 log_1.txt 부터 log_6.txt 파일을 보내 주세요.
pause
exit /b 1
:nozip
echo solbaram.exe 를 찾을 수 없습니다.
echo zip 파일의 압축을 먼저 푼 다음, 푼 폴더에서 다시 실행해 주세요.
pause
exit /b 1

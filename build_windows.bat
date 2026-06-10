@echo off
setlocal
if "%~1"=="" (
  set FASM=fasm.exe
) else (
  set FASM=%~1
)
%FASM% KGUIDE.ASM KGUIDE
if errorlevel 1 (
  echo Build failed.
  exit /b 1
)
echo Built KGUIDE for KolibriOS.

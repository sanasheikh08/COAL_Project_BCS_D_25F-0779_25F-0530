@echo off
if exist MARIO.COM del MARIO.COM
nasm MARIO.ASM -o MARIO.COM
if errorlevel 1 goto fail
MARIO.COM
goto end
:fail
echo Build failed.
:end
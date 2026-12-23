@echo off
setlocal
echo ==========================================================
echo    Iniciando Deploy Automatizado - Projeto: wearcover
echo    Conta: carloswelliton7@gmail.com
echo ==========================================================

set FLUTTER_EXE=flutter
where flutter >nul 2>nul
if %ERRORLEVEL% neq 0 (
    if exist "%USERPROFILE%\.puro\envs\stable\flutter\bin\flutter.bat" (
        set FLUTTER_EXE="%USERPROFILE%\.puro\envs\stable\flutter\bin\flutter.bat"
    )
)

if defined FLUTTER_EXE (
    echo [1/3] Compilando Flutter Web em modo release...
    call %FLUTTER_EXE% build web --release --pwa-strategy=none
    if %ERRORLEVEL% neq 0 (
        echo Erro na compilacao do Flutter Web.
        pause
        exit /b %ERRORLEVEL%
    )
) else (
    echo [1/3] Flutter nao encontrado no PATH. Usando build/web existente...
)

echo [2/3] Definindo projeto wearcover no Firebase...
call firebase use wearcover

echo [3/3] Realizando deploy no Firebase Hosting...
call firebase deploy --only hosting --project wearcover

if %ERRORLEVEL% equ 0 (
    echo.
    echo ==========================================================
    echo    DEPLOY CONCLUIDO COM SUCESSO!
    echo    Acesse: https://wearcover.web.app
    echo ==========================================================
) else (
    echo Erro ao realizar o deploy.
)

pause

# ==============================================================================
# Script de Deploy Automatizado para Firebase Hosting (wearcover)
# Conta: carloswelliton7@gmail.com | Projeto: wearcover
# ==============================================================================

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "   Iniciando Deploy Automatizado - Projeto: wearcover   " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Verificar se Flutter está instalado para compilar o Web
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
$flutterPath = $null
if ($flutterCmd) {
    $flutterPath = "flutter"
} elseif (Test-Path "$env:USERPROFILE\.puro\envs\stable\flutter\bin\flutter.bat") {
    $flutterPath = "$env:USERPROFILE\.puro\envs\stable\flutter\bin\flutter.bat"
}

if ($flutterPath) {
    Write-Host "[1/3] Compilando versao de producao Web do Flutter..." -ForegroundColor Yellow
    & $flutterPath build web --release --pwa-strategy=none
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Erro ao compilar o Flutter Web. Abortando deploy." -ForegroundColor Red
        exit $LASTEXITCODE
    }
} else {
    Write-Host "[1/3] Flutter nao encontrado no PATH do sistema. Utilizando pasta 'build/web' existente..." -ForegroundColor Yellow
    if (-not (Test-Path "build\web\index.html")) {
        Write-Host "ERRO: O diretorio 'build/web' nao contem index.html." -ForegroundColor Red
        exit 1
    }
}

# 2. Verificar o projeto ativo no Firebase
Write-Host "[2/3] Validando projeto ativo no Firebase..." -ForegroundColor Yellow
firebase use wearcover

# 3. Executar o deploy no Firebase Hosting
Write-Host "[3/3] Enviando arquivos para o Firebase Hosting..." -ForegroundColor Yellow
firebase deploy --only hosting --project wearcover

if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "==========================================================" -ForegroundColor Green
    Write-Host "   DEPLOY CONCLUIDO COM SUCESSO!                         " -ForegroundColor Green
    Write-Host "   URL do App: https://wearcover.web.app                 " -ForegroundColor Green
    Write-Host "   Console:    https://console.firebase.google.com/project/wearcover" -ForegroundColor Green
    Write-Host "==========================================================" -ForegroundColor Green
} else {
    Write-Host "Falha durante o deploy do Firebase Hosting." -ForegroundColor Red
}

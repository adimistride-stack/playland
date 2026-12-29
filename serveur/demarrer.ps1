# Developpement : demarre le serveur et le site apres un allumage du PC.
$distribution = "Ubuntu-26.04"
$racine = Split-Path $PSScriptRoot -Parent

# Sans un programme ouvert, WSL s'arrete tout seul et le serveur avec lui.
Start-Process wsl.exe -WindowStyle Hidden -ArgumentList "-d $distribution -- sleep infinity"

# Docker met quelques secondes a etre pret apres un allumage.
wsl.exe -d $distribution -- timeout 60 sh -c 'until docker info >/dev/null 2>&1; do sleep 1; done'
wsl.exe -d $distribution --cd "$racine\serveur" -- docker compose up -d --wait
if ($LASTEXITCODE -ne 0) { Write-Host "Le serveur n'a pas demarre." -ForegroundColor Red; exit 1 }
wsl.exe -d $distribution --cd $racine -- sh serveur/migrer.sh
if ($LASTEXITCODE -ne 0) { exit 1 }

$reponse = curl.exe -s -o NUL -w "%{http_code}" -m 10 http://127.0.0.1:8421/auth/v1/health
if ($reponse -ne "200") { Write-Host "Le serveur ne repond pas sur le port 8421." -ForegroundColor Red; exit 1 }
Write-Host "Serveur pret." -ForegroundColor Green

if (Get-NetTCPConnection -State Listen -LocalPort 3100 -ErrorAction SilentlyContinue) {
    Write-Host "Le site tourne deja : http://localhost:3100" -ForegroundColor Green
    exit 0
}
Write-Host "Site sur http://localhost:3100. Laissez cette fenetre ouverte." -ForegroundColor Green
Set-Location "$racine\admin"
npm run dev

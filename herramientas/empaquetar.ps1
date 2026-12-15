# Arma el ZIP para enviar a la familia, más SHA256SUMS.txt para verificarlo.
# Uso local:  powershell -ExecutionPolicy Bypass -File herramientas\empaquetar.ps1
#             -> dist\DiagnosticoRed-v<versión>.zip
# En GitHub:  ... -Nombre DiagnosticoRed.zip   (nombre fijo: el enlace "latest" no cambia nunca)
param([string]$Nombre = '')
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$ps1 = Join-Path $raiz 'app\diagnostico.ps1'
$version = ([regex]::Match([IO.File]::ReadAllText($ps1), "\`$Version = '([\d.]+)'")).Groups[1].Value
if (-not $version) { throw 'No se encontró $Version en diagnostico.ps1' }
if (-not $Nombre) { $Nombre = "DiagnosticoRed-v$version.zip" }

# Comprobaciones antes de empaquetar
$bytes = [IO.File]::ReadAllBytes($ps1)
if (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) { throw 'diagnostico.ps1 debe guardarse en UTF-8 con BOM (si no, PowerShell 5.1 muestra mal las tildes).' }
$err = $null; [void][Management.Automation.Language.Parser]::ParseFile($ps1, [ref]$null, [ref]$err)
if ($err) { throw "Error de sintaxis en diagnostico.ps1: $($err[0].Message)" }
if (-not ([IO.File]::ReadAllText((Join-Path $raiz 'app\plantilla.html')).Contains('/*__DATOS__*/null'))) { throw 'plantilla.html perdió el marcador /*__DATOS__*/null' }

$tmp = Join-Path ([IO.Path]::GetTempPath()) "DiagnosticoRed-$version-$PID"
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force (Join-Path $tmp 'DiagnosticoRed\app') | Out-Null
Copy-Item (Join-Path $raiz 'Diagnostico de red.cmd'), (Join-Path $raiz 'LEEME.txt') (Join-Path $tmp 'DiagnosticoRed')
Copy-Item (Join-Path $raiz 'app\diagnostico.ps1'), (Join-Path $raiz 'app\plantilla.html') (Join-Path $tmp 'DiagnosticoRed\app')

$dist = Join-Path $raiz 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $dist $Nombre
Remove-Item $zip -ErrorAction SilentlyContinue
Compress-Archive -Path (Join-Path $tmp 'DiagnosticoRed') -DestinationPath $zip
Remove-Item $tmp -Recurse -Force
$h = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
"$h  $Nombre" | Set-Content -Path (Join-Path $dist 'SHA256SUMS.txt') -Encoding ASCII
Write-Host "Listo: $zip ($([math]::Round((Get-Item $zip).Length/1KB)) KB) · versión $version"
Write-Host "SHA256: $h"

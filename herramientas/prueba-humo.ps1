# Prueba de humo: ejecuta el diagnóstico en modo rápido, sin preguntas, y comprueba
# que el informe se genere completo. La usa la CI y sirve para probar en local.
# Uso: powershell -ExecutionPolicy Bypass -File herramientas\prueba-humo.ps1
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$salida = Join-Path ([IO.Path]::GetTempPath()) "diagred-humo-$PID"
Remove-Item $salida -Recurse -Force -ErrorAction SilentlyContinue

$t = Get-Date
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $raiz 'app\diagnostico.ps1') `
    -Modo Rapido -SinPreguntas -NoAbrir -ForzarSinAdmin -Salida $salida | Out-Host
$seg = [math]::Round(((Get-Date) - $t).TotalSeconds)

$html = Get-ChildItem $salida -Filter '*.html' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $html) { throw 'No se generó el informe HTML.' }
$texto = [IO.File]::ReadAllText($html.FullName)
$json = [regex]::Match($texto, '<script id="datos" type="application/json">(.*?)</script>', 'Singleline').Groups[1].Value
if ($json -eq '/*__DATOS__*/null') { throw 'Los datos no se inyectaron en la plantilla.' }
$d = $json | ConvertFrom-Json
$fallos = @()
if ($null -eq $d.puntaje -or $d.puntaje -lt 5 -or $d.puntaje -gt 100) { $fallos += "puntaje fuera de rango: $($d.puntaje)" }
if (-not $d.hallazgos -or $d.hallazgos.Count -lt 3) { $fallos += 'muy pocos hallazgos' }
if (-not $d.resumenWhatsApp) { $fallos += 'falta el resumen de WhatsApp' }
if (-not $d.equipo) { $fallos += 'falta la sección equipo' }
if ($d.hallazgos | Where-Object { $_.estado -notin 'ok', 'aviso', 'problema', 'info' }) { $fallos += 'hay un estado de hallazgo no válido' }
$pdf = Get-ChildItem $salida -Filter '*.pdf' -ErrorAction SilentlyContinue | Select-Object -First 1

Write-Host ''
Write-Host "Duración: $seg s · puntaje $($d.puntaje) · $($d.hallazgos.Count) hallazgos · PDF: $([bool]$pdf)"
Remove-Item $salida -Recurse -Force -ErrorAction SilentlyContinue
if ($fallos) { $fallos | ForEach-Object { Write-Host "FALLA: $_" -ForegroundColor Red }; exit 1 }
Write-Host 'Prueba de humo: OK' -ForegroundColor Green

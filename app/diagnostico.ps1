<#
  Diagnóstico de red para Windows (la versión está en $Version, más abajo)
  ---------------------------------------------------------------
  Qué hace: revisa la conexión de la PC SIN CAMBIAR NADA y genera un
  informe visual (HTML + PDF) y un resumen para pegar en WhatsApp.

  Uso normal: doble clic en "Diagnostico de red.cmd" (carpeta superior).
  Uso avanzado:
    powershell -ExecutionPolicy Bypass -File diagnostico.ps1 [-Modo Completo|Rapido]
               [-SinPreguntas] [-NoAbrir] [-ForzarSinAdmin] [-SinActualizar] [-Salida <carpeta>]

  Solo lectura: no modifica la configuración de red, del sistema ni del router.
  Lo único que escribe son los archivos del informe (y un archivo temporal
  para medir la subida, que se borra al terminar).
#>
[CmdletBinding()]
param(
    [ValidateSet('', 'Completo', 'Rapido')][string]$Modo = '',
    [switch]$SinPreguntas,
    [switch]$NoAbrir,
    [switch]$ForzarSinAdmin,
    [switch]$YaElevado,
    [switch]$SinActualizar,
    [string]$Salida = ''
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
$Version = '1.1.0' # x-release-please-version
$AppDir = Split-Path -Parent $MyInvocation.MyCommand.Path
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

# ----------------------------------------------------------------- utilidades
# Tipo de equipo: laptop, escritorio, tablet o máquina virtual. Usa datos del firmware, no textos de Windows
# (no depende del idioma). Orden de confianza: máquina virtual > tipo de chasis > PCSystemType > batería.
# La batería va al final porque una PC de escritorio con un UPS por USB también "tiene batería".
function Get-TipoEquipo([object]$Cs) {
    $chasis = @()
    try { $chasis = @((Get-CimInstance Win32_SystemEnclosure -ErrorAction Stop).ChassisTypes | Where-Object { $_ }) } catch {}
    $baterias = @()
    try { $baterias = @(Get-CimInstance Win32_Battery -ErrorAction Stop) } catch {}
    $fabricante = ([string]$Cs.Manufacturer).Trim()
    $modelo = ([string]$Cs.Model).Trim()
    $portatil = @(8, 9, 10, 11, 12, 14, 18, 21, 31, 32)       # portátil, laptop, notebook, convertible, desmontable...
    $tableta = @(30)
    $escritorio = @(3, 4, 5, 6, 7, 13, 15, 16, 24, 34, 35, 36) # escritorio, torre, mini PC, todo en uno...
    $tipo = 'desconocido'; $fuente = ''
    if ("$fabricante $modelo" -match 'VMware|VirtualBox|innotek|QEMU|KVM|Xen|Virtual Machine|Parallels|Hyper-V') { $tipo = 'virtual'; $fuente = 'modelo' }
    elseif (@($chasis | Where-Object { $_ -in $portatil }).Count) { $tipo = 'laptop'; $fuente = 'chasis' }
    elseif (@($chasis | Where-Object { $_ -in $tableta }).Count) { $tipo = 'tablet'; $fuente = 'chasis' }
    elseif (@($chasis | Where-Object { $_ -in $escritorio }).Count) { $tipo = 'escritorio'; $fuente = 'chasis' }
    elseif ($Cs.PCSystemType -eq 2) { $tipo = 'laptop'; $fuente = 'PCSystemType' }
    elseif ($Cs.PCSystemType -eq 8) { $tipo = 'tablet'; $fuente = 'PCSystemType' }
    elseif ($Cs.PCSystemType -in 1, 3, 4, 5, 6, 7) { $tipo = 'escritorio'; $fuente = 'PCSystemType' }
    elseif ($baterias.Count) { $tipo = 'laptop'; $fuente = 'batería' }
    $nombres = @{ laptop = 'Laptop'; escritorio = 'PC de escritorio'; tablet = 'Tablet'; virtual = 'Máquina virtual'; desconocido = 'PC' }
    $palabras = @{ laptop = 'laptop'; escritorio = 'PC'; tablet = 'tablet'; virtual = 'PC'; desconocido = 'PC' }
    $bat = $null
    if ($baterias.Count -and $tipo -in 'laptop', 'tablet') {
        $b = $baterias[0]
        $bat = [ordered]@{ carga = $b.EstimatedChargeRemaining; usandoBateria = ($b.BatteryStatus -eq 1) }
    }
    return [ordered]@{ tipo = $tipo; nombre = $nombres[$tipo]; palabra = $palabras[$tipo]; fuente = $fuente;
        fabricante = $fabricante; modelo = $modelo; chasis = @($chasis); bateria = $bat }
}
# Aviso de versión nueva: SOLO avisa. Nunca descarga ni ejecuta nada.
# Consulta pública a GitHub (sin datos de la PC), con tiempo límite corto; si falla, se ignora.
function Get-Actualizacion([string]$Actual) {
    try {
        $r = Invoke-RestMethod -Uri 'https://api.github.com/repos/Pruvanthex/diagnostico-red/releases/latest' -TimeoutSec 5 -UseBasicParsing -Headers @{ 'User-Agent' = 'diagnostico-red'; 'Accept' = 'application/vnd.github+json' }
        $ultima = ([string]$r.tag_name).TrimStart('v')
        if (-not ($ultima -match '^\d+\.\d+\.\d+$')) { return $null }
        return [ordered]@{
            actual     = $Actual
            ultima     = $ultima
            disponible = ([version]$ultima -gt [version]$Actual)
            fecha      = if ($r.published_at) { ([datetime]$r.published_at).ToString('yyyy-MM-dd') } else { $null }
            descarga   = 'https://github.com/Pruvanthex/diagnostico-red/releases/latest/download/DiagnosticoRed.zip'
            novedades  = [string]$r.html_url
        }
    } catch { return $null }
}
function Write-Paso([string]$texto) { Write-Host ''; Write-Host "  > $texto" -ForegroundColor Cyan }
function Write-Dato([string]$texto) { Write-Host "    $texto" -ForegroundColor Gray }

function Read-SiNo([string]$pregunta, [string]$porDefecto = 'S') {
    if ($SinPreguntas) { return ($porDefecto -eq 'S') }
    $r = Read-Host "  $pregunta [S/N] (Enter = $porDefecto)"
    if ([string]::IsNullOrWhiteSpace($r)) { $r = $porDefecto }
    return ($r.Trim() -match '^[sSyY]')
}

function Test-EsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-Mediana([double[]]$valores) {
    if (-not $valores -or $valores.Count -eq 0) { return $null }
    $s = $valores | Sort-Object
    $n = $s.Count
    if ($n % 2) { return [double]$s[[int][math]::Floor($n / 2)] }
    return ([double]$s[$n / 2 - 1] + [double]$s[$n / 2]) / 2
}

function Round1($v) { if ($null -eq $v) { return $null }; return [math]::Round([double]$v, 1) }

# Hallazgos: lo que el informe muestra con semáforo
$Hallazgos = New-Object System.Collections.ArrayList
function Add-Hallazgo {
    param([string]$Categoria, [ValidateSet('ok', 'aviso', 'problema', 'info')][string]$Estado,
        [string]$Titulo, [string]$Detalle, [string]$QueHacer = '')
    [void]$Hallazgos.Add([ordered]@{ categoria = $Categoria; estado = $Estado; titulo = $Titulo; detalle = $Detalle; queHacer = $QueHacer })
}

# Ping con .NET (rápido, no depende del idioma de Windows)
function Measure-Ping {
    param([string]$Destino, [int]$Cantidad = 20, [int]$IntervaloMs = 200, [int]$TimeoutMs = 1000)
    $ping = New-Object System.Net.NetworkInformation.Ping
    $buf = New-Object byte[] 32
    $opt = New-Object System.Net.NetworkInformation.PingOptions(128, $true)
    $muestras = New-Object System.Collections.ArrayList
    $perdidos = 0
    for ($i = 0; $i -lt $Cantidad; $i++) {
        try {
            $r = $ping.Send($Destino, $TimeoutMs, $buf, $opt)
            if ($r.Status -eq 'Success') { [void]$muestras.Add([int]$r.RoundtripTime) } else { $perdidos++; [void]$muestras.Add($null) }
        } catch { $perdidos++; [void]$muestras.Add($null) }
        if ($i -lt $Cantidad - 1) { Start-Sleep -Milliseconds $IntervaloMs }
    }
    $ok = @($muestras | Where-Object { $null -ne $_ })
    $jitter = $null
    if ($ok.Count -gt 1) {
        $d = for ($j = 1; $j -lt $ok.Count; $j++) { [math]::Abs($ok[$j] - $ok[$j - 1]) }
        $jitter = Round1 (($d | Measure-Object -Average).Average)
    }
    [ordered]@{
        destino    = $Destino
        enviados   = $Cantidad
        recibidos  = $ok.Count
        perdidaPct = Round1 (100 * $perdidos / [math]::Max(1, $Cantidad))
        minMs      = if ($ok.Count) { ($ok | Measure-Object -Minimum).Minimum } else { $null }
        medianaMs  = if ($ok.Count) { Round1 (Get-Mediana $ok) } else { $null }
        maxMs      = if ($ok.Count) { ($ok | Measure-Object -Maximum).Maximum } else { $null }
        jitterMs   = $jitter
        muestras   = @($muestras)
    }
}

# Dirección del salto N hacia un destino (TTL limitado), para ubicar al operador
function Get-Salto([int]$Ttl, [string]$Destino = '1.1.1.1') {
    try {
        $ping = New-Object System.Net.NetworkInformation.Ping
        $opt = New-Object System.Net.NetworkInformation.PingOptions($Ttl, $true)
        $r = $ping.Send($Destino, 1500, (New-Object byte[] 32), $opt)
        if ($r.Status -in 'TtlExpired', 'Success' -and $r.Address) { return $r.Address.ToString() }
    } catch {}
    return $null
}

function Test-IpPrivada([string]$ip) {
    return ($ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.)')
}

# Lee la salida de "netsh wlan show interfaces" en español o inglés
function ConvertFrom-NetshWlan([string[]]$Lineas) {
    $info = [ordered]@{ conectado = $false; ssid = $null; senalPct = $null; radio = $null; canal = $null; banda = $null; recepcionMbps = $null; transmisionMbps = $null }
    foreach ($l in $Lineas) {
        $partes = $l -split '\s:\s', 2
        if ($partes.Count -lt 2) { continue }
        $etq = $partes[0].Trim(); $val = $partes[1].Trim()
        if ($etq -eq 'SSID') { $info.ssid = $val }
        elseif ($val -match '^(\d{1,3})\s*%$') { $info.senalPct = [int]$Matches[1]; $info.conectado = $true }
        elseif ($val -match '^802\.11') { $info.radio = $val }
        elseif ($etq -match '^(Channel|Canal)$' -and $val -match '^\d+') { $info.canal = [int]($val -replace '\D.*$', '') }
        elseif ($etq -match '^(Band|Banda)$') { $info.banda = $val }
        elseif ($etq -match '(Receive rate|recepci)' -and $val -match '^[\d.,]+') { $info.recepcionMbps = [double](($val -replace '[^\d.,].*$', '') -replace ',', '.') }
        elseif ($etq -match '(Transmit rate|transmisi)' -and $val -match '^[\d.,]+') { $info.transmisionMbps = [double](($val -replace '[^\d.,].*$', '') -replace ',', '.') }
    }
    if (-not $info.banda -and $info.canal) { $info.banda = if ($info.canal -gt 14) { '5 GHz' } else { '2.4 GHz' } }
    return $info
}

# Lanza un proceso curl y devuelve el objeto para esperarlo después
function Start-Curl([string]$Argumentos) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $script:Curl
    $psi.Arguments = $Argumentos
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    return [System.Diagnostics.Process]::Start($psi)
}

# Carga la línea con N descargas/subidas en paralelo durante una ventana fija.
# La velocidad se mide con los contadores de la tarjeta de red (bytes reales que pasaron),
# y al final se detienen los procesos: así la prueba nunca dura más de lo previsto.
function Invoke-Carga([string]$Argumentos, [int]$N, [string]$Sentido, [string]$Nic) {
    $procesos = @(1..$N | ForEach-Object { Start-Curl $Argumentos })
    try {
        Start-Sleep -Milliseconds 1500                     # arranque (TCP slow start)
        $s1 = Get-NetAdapterStatistics -Name $Nic -ErrorAction SilentlyContinue
        $t1 = Get-Date
        $ping = Measure-Ping '1.1.1.1' 28 250              # ~8 s midiendo latencia con la línea cargada
        $s2 = Get-NetAdapterStatistics -Name $Nic -ErrorAction SilentlyContinue
        $seg = ((Get-Date) - $t1).TotalSeconds
    } finally {
        foreach ($p in $procesos) { try { if (-not $p.HasExited) { $p.Kill() } } catch {} }
    }
    $bytes = $null
    if ($s1 -and $s2) { $bytes = if ($Sentido -eq 'bajada') { $s2.ReceivedBytes - $s1.ReceivedBytes } else { $s2.SentBytes - $s1.SentBytes } }
    return [ordered]@{
        mbps = if ($bytes -and $seg -gt 0) { Round1 ($bytes * 8 / 1e6 / $seg) } else { $null }
        mb   = if ($bytes) { Round1 ($bytes / 1MB) } else { 0 }
        segundos = Round1 $seg
        ping = $ping
    }
}

# ------------------------------------------------------------------- inicio
$Host.UI.RawUI.WindowTitle = 'Diagnóstico de red'
Clear-Host
Write-Host ''
Write-Host '  ===========================================================' -ForegroundColor DarkCyan
Write-Host "   DIAGNÓSTICO DE RED  ·  v$Version" -ForegroundColor White
Write-Host '   Revisa tu conexión sin cambiar nada en tu PC.' -ForegroundColor Gray
Write-Host '  ===========================================================' -ForegroundColor DarkCyan

$EsAdmin = (Test-EsAdmin) -and -not $ForzarSinAdmin

if (-not $Modo) {
    Write-Host ''
    Write-Host '  1) Completo: incluye prueba de velocidad (unos 2 minutos; usa entre 100 MB y 1 GB de datos)'
    Write-Host '  2) Rápido: sin prueba de velocidad (unos 40 segundos)'
    if ($SinPreguntas) { $Modo = 'Completo' }
    else {
        $r = Read-Host '  Elige 1 o 2 (Enter = 1)'
        $Modo = if ($r.Trim() -eq '2') { 'Rapido' } else { 'Completo' }
    }
}

if (-not $EsAdmin -and -not $ForzarSinAdmin -and -not $SinPreguntas -and -not $YaElevado) {
    Write-Host ''
    Write-Host '  Con permisos de administrador también se mide qué programa usa más internet.' -ForegroundColor Yellow
    Write-Host '  Sigue siendo solo lectura: no se cambia nada.' -ForegroundColor Yellow
    if (Read-SiNo '¿Abrir como administrador?' 'S') {
        $argumentos = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Modo $Modo -YaElevado"
        if ($NoAbrir) { $argumentos += ' -NoAbrir' }
        if ($SinActualizar) { $argumentos += ' -SinActualizar' }
        if ($Salida) { $argumentos += " -Salida `"$Salida`"" }
        try {
            Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argumentos -ErrorAction Stop
            exit
        } catch { Write-Host '  No se concedió el permiso; se continúa sin administrador.' -ForegroundColor Yellow }
    }
}

$Inicio = Get-Date
$Datos = [ordered]@{
    version = $Version
    fecha   = $Inicio.ToString('yyyy-MM-dd HH:mm')
    modo    = $Modo
    admin   = [bool]$EsAdmin
}

# --------------------------------------------------------------- 1. equipo
Write-Paso '[1/8] Revisando el equipo...'
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpuSamples = 1..3 | ForEach-Object { (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average; Start-Sleep -Milliseconds 700 }
    $disco = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
    $ramTotal = [double]$cs.TotalPhysicalMemory
    $ramLibre = [double]$os.FreePhysicalMemory * 1KB
    $tipoEq = Get-TipoEquipo $cs
    $Datos.equipo = [ordered]@{
        nombre          = $env:COMPUTERNAME
        tipo            = $tipoEq.tipo
        tipoNombre      = $tipoEq.nombre
        palabra         = $tipoEq.palabra
        tipoFuente      = $tipoEq.fuente
        fabricante      = $tipoEq.fabricante
        modelo          = $tipoEq.modelo
        bateria         = $tipoEq.bateria
        windows         = "$($os.Caption) ($($os.Version))"
        ramTotalGB      = Round1 ($ramTotal / 1GB)
        ramLibreGB      = Round1 ($ramLibre / 1GB)
        ramLibrePct     = Round1 (100 * $ramLibre / $ramTotal)
        cpuPct          = Round1 (($cpuSamples | Measure-Object -Average).Average)
        discoLibreGB    = Round1 ($disco.FreeSpace / 1GB)
        discoLibrePct   = Round1 (100 * $disco.FreeSpace / $disco.Size)
        diasEncendido   = Round1 (((Get-Date) - $os.LastBootUpTime).TotalDays)
    }
    $e = $Datos.equipo
    Write-Dato "$($e.tipoNombre) · $($e.fabricante) $($e.modelo)"
    if ($e.bateria -and $e.bateria.usandoBateria) { Add-Hallazgo 'Equipo' 'info' "La laptop está usando la batería ($($e.bateria.carga) %)" 'Con batería, Windows puede bajar el rendimiento del Wi-Fi y del procesador para ahorrar energía; la velocidad medida puede salir algo menor.' 'Para una medición justa, repetir la prueba con el cargador conectado.' }
    Write-Dato "$($e.windows) · RAM libre $($e.ramLibreGB) de $($e.ramTotalGB) GB · CPU $($e.cpuPct) %"
    if ($e.ramLibrePct -lt 10) { Add-Hallazgo 'Equipo' 'aviso' 'Queda poca memoria RAM libre' "Solo $($e.ramLibreGB) GB libres de $($e.ramTotalGB) GB ($($e.ramLibrePct) %). Con poca memoria, el navegador y las videollamadas van lentos aunque el internet esté bien." 'Cerrar programas y pestañas que no uses. Si pasa siempre, la PC necesita más RAM.' }
    else { Add-Hallazgo 'Equipo' 'ok' 'Memoria RAM suficiente' "$($e.ramLibreGB) GB libres de $($e.ramTotalGB) GB." }
    if ($e.cpuPct -gt 80) { Add-Hallazgo 'Equipo' 'aviso' 'El procesador está muy ocupado' "Uso medio del $($e.cpuPct) % durante la revisión. Una PC saturada parece tener internet lento." 'Abrir el Administrador de tareas (Ctrl+Shift+Esc) y ver qué programa usa más CPU.' }
    if ($e.discoLibrePct -lt 10) { Add-Hallazgo 'Equipo' 'aviso' 'El disco está casi lleno' "Quedan $($e.discoLibreGB) GB libres ($($e.discoLibrePct) %). Las descargas pueden fallar y Windows va más lento." 'Liberar espacio: Configuración > Sistema > Almacenamiento.' }
    if ($e.diasEncendido -gt 14) { Add-Hallazgo 'Equipo' 'info' "La PC lleva $([math]::Floor($e.diasEncendido)) días sin reiniciarse" 'Reiniciar de vez en cuando libera memoria y aplica actualizaciones pendientes.' 'Reiniciar la PC (no solo apagar la pantalla).' }
} catch { Write-Dato "No se pudo leer el equipo: $($_.Exception.Message)" }

# ------------------------------------------------------- 2. tarjetas de red
Write-Paso '[2/8] Revisando la tarjeta de red y el cable o Wi-Fi...'
$ruta = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
    Sort-Object { $_.RouteMetric + (Get-NetIPInterface -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).InterfaceMetric } |
    Select-Object -First 1
$Datos.puertaEnlace = if ($ruta) { $ruta.NextHop } else { $null }
$adaptadores = @()
$fisicos = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up')
foreach ($a in $fisicos) {
    $esWifi = ($a.PhysicalMediaType -match '802\.11') -or ($a.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN|802\.11')
    $ip = (Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
    $sd = Get-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword '*SpeedDuplex' -ErrorAction SilentlyContinue
    $soportaGiga = ($sd -and ($sd.ValidRegistryValues -contains '6')) -or ($a.InterfaceDescription -match 'Gigabit|GbE|1000|2\.5G|2500|I21\d|I22\d|Killer|10G')
    $eee = $null
    foreach ($k in 'EEELinkAdvertisement', '*EEE', 'EEE', 'EnableGreenEthernet', 'GreenEthernet', 'AdvancedEEE') {
        $p = Get-NetAdapterAdvancedProperty -Name $a.Name -RegistryKeyword $k -ErrorAction SilentlyContinue
        if ($p) { $eee = [ordered]@{ nombre = $p.DisplayName; activado = ("$($p.RegistryValue)" -ne '0') }; break }
    }
    $servicio = (Get-CimInstance Win32_NetworkAdapter -Filter "InterfaceIndex=$($a.ifIndex)" -ErrorAction SilentlyContinue).ServiceName
    $eventos = @()
    if ($servicio -and -not $esWifi) {
        $eventos = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = $servicio; StartTime = (Get-Date).AddDays(-14) } -ErrorAction SilentlyContinue)
    }
    $velocidadesVistas = @(); $desconexiones = 0; $ultimaDesc = $null
    foreach ($ev in $eventos) {
        if ($ev.Message -match '(\d+(?:[.,]\d+)?)\s*(G|M)bps') {
            $v = [double]($Matches[1] -replace ',', '.'); if ($Matches[2] -eq 'G') { $v *= 1000 }
            $velocidadesVistas += $v
        } elseif ($ev.Level -eq 3 -or $ev.Id -eq 27) {
            $desconexiones++
            if (-not $ultimaDesc -or $ev.TimeCreated -gt $ultimaDesc) { $ultimaDesc = $ev.TimeCreated }
        }
    }
    $fechaDriver = $null
    try { $fechaDriver = [datetime]$a.DriverDate } catch {}
    $adaptadores += [ordered]@{
        nombre          = $a.Name
        descripcion     = $a.InterfaceDescription
        tipo            = if ($esWifi) { 'Wi-Fi' } else { 'Cable (Ethernet)' }
        principal       = ($ruta -and $a.ifIndex -eq $ruta.ifIndex)
        ip              = $ip
        velocidadMbps   = Round1 ($a.ReceiveLinkSpeed / 1e6)
        duplexCompleto  = [bool]$a.FullDuplex
        soportaGigabit  = [bool]$soportaGiga
        ahorroEnergia   = $eee
        driverVersion   = $a.DriverVersionString
        driverFecha     = if ($fechaDriver) { $fechaDriver.ToString('yyyy-MM-dd') } else { $null }
        desconexiones14d = $desconexiones
        ultimaDesconexion = if ($ultimaDesc) { $ultimaDesc.ToString('yyyy-MM-dd HH:mm') } else { $null }
        horasDesdeUltimaDesconexion = if ($ultimaDesc) { Round1 ((Get-Date) - $ultimaDesc).TotalHours } else { $null }
        maxVelocidad14d = if ($velocidadesVistas.Count) { ($velocidadesVistas | Measure-Object -Maximum).Maximum } else { $null }
    }
}
$Datos.adaptadores = @($adaptadores)
$principal = $adaptadores | Where-Object { $_.principal } | Select-Object -First 1
if (-not $principal -and $adaptadores.Count) { $principal = $adaptadores[0] }

if (-not $ruta) {
    Add-Hallazgo 'Conexión' 'problema' 'La PC no tiene salida a internet' 'No hay una ruta hacia internet (puerta de enlace). La PC no está conectada a la red o el router no le dio dirección.' 'Revisar que el cable esté conectado o que el Wi-Fi esté conectado; reiniciar el router.'
} elseif (-not $principal) {
    Add-Hallazgo 'Conexión' 'info' 'La conexión principal pasa por un adaptador virtual' 'Internet sale por un adaptador que no es físico (por ejemplo, una VPN o una máquina virtual).' 'Si no usas VPN, revisar qué programa creó ese adaptador.'
}
foreach ($ad in $adaptadores) {
    Write-Dato "$($ad.tipo): $($ad.descripcion) · $($ad.velocidadMbps) Mbps · IP $($ad.ip)"
    if ($ad.ip -like '169.254.*') { Add-Hallazgo 'Conexión' 'problema' "$($ad.nombre) no recibió dirección del router" 'La IP empieza por 169.254: el router no le asignó dirección (DHCP).' 'Reiniciar el router y desconectar y conectar el cable o el Wi-Fi.' }
    if ($ad.tipo -like 'Cable*') {
        if ($ad.velocidadMbps -le 10) { Add-Hallazgo 'Conexión' 'problema' 'El cable está conectado a solo 10 Mbps' 'Es una velocidad de enlace muy baja: casi seguro un cable, conector o puerto dañado.' 'Probar otro puerto del router y otro cable.' }
        elseif ($ad.velocidadMbps -lt 1000 -and $ad.soportaGigabit) {
            $extra = if ($ad.maxVelocidad14d -ge 1000) { " En los últimos 14 días llegó a conectarse a $([math]::Round($ad.maxVelocidad14d/1000,1)) Gbps, así que algo cambió (cable movido o puerto dañado)." } else { '' }
            Add-Hallazgo 'Conexión' 'problema' "El cable va a $($ad.velocidadMbps) Mbps aunque la tarjeta admite 1 Gbps" ("Con un enlace de 100 Mbps el internet queda limitado a unos 94 Mbps, aunque el plan sea mayor. Suele ser un par de hilos dañado en el cable, el conector o el puerto del router." + $extra) 'Probar otro puerto del router; si sigue igual, otro cable (Cat 5e o Cat 6). Revisar que el conector haga clic.'
        } elseif ($ad.velocidadMbps -ge 1000) { Add-Hallazgo 'Conexión' 'ok' "Cable conectado a $([math]::Round($ad.velocidadMbps/1000,1)) Gbps" 'El enlace entre la PC y el router va a su máxima velocidad.' }
        if (-not $ad.duplexCompleto) { Add-Hallazgo 'Conexión' 'problema' 'El cable funciona en modo semidúplex' 'La tarjeta no puede enviar y recibir a la vez; suele ser un problema de cable o de negociación con el router.' 'Probar otro cable y otro puerto del router.' }
        if ($ad.desconexiones14d -ge 1) {
            $cuando = "La última fue el $($ad.ultimaDesconexion)."
            if ($ad.desconexiones14d -ge 3 -and $ad.horasDesdeUltimaDesconexion -le 72) { Add-Hallazgo 'Conexión' 'aviso' "El cable se desconectó $($ad.desconexiones14d) veces en 14 días" "Cada desconexión corta el internet unos segundos. Puede ser un conector flojo, un cable pisado o movido, o el router reiniciándose. $cuando" 'Revisar que el conector entre firme y haga clic; probar otro cable o puerto. Si se movió el cable a propósito, ignorar.' }
            else { Add-Hallazgo 'Conexión' 'info' "El cable se desconectó $($ad.desconexiones14d) vez/veces en 14 días" "$cuando Unas pocas desconexiones (por mover el cable o reiniciar el router) son normales." 'Si se repite sin tocar nada, revisar el cable y el puerto.' }
        }
        if ($ad.ahorroEnergia -and $ad.ahorroEnergia.activado) { Add-Hallazgo 'Conexión' 'aviso' 'Ahorro de energía de la tarjeta activado' "La opción «$($ad.ahorroEnergia.nombre)» apaga partes de la tarjeta en reposo. Con algunos routers causa cortes breves o retrasos; $(if ($Datos.equipo.tipo -in 'laptop', 'tablet') { 'en una laptop ahorra un poco de batería, pero si hay cortes conviene desactivarla.' } else { 'en una PC de escritorio no aporta nada.' })" 'Desactivarla en Administrador de dispositivos > tarjeta de red > Propiedades > Opciones avanzadas (requiere administrador).' }
    }
    if ($ad.driverFecha) {
        $edad = ((Get-Date) - [datetime]$ad.driverFecha).TotalDays / 365
        if ($edad -gt 5) { Add-Hallazgo 'Conexión' 'info' "El driver de $($ad.nombre) es de $(([datetime]$ad.driverFecha).Year)" "Versión $($ad.driverVersion). Un driver antiguo no siempre es un problema, pero conviene actualizarlo si hay cortes o lentitud." 'Buscar el driver más reciente en la web del fabricante de la PC o de la tarjeta.' }
    }
}

# ------------------------------------------------------------------ 3. Wi-Fi
$wifiAd = $adaptadores | Where-Object { $_.tipo -eq 'Wi-Fi' } | Select-Object -First 1
if ($wifiAd) {
    Write-Paso '[3/8] Revisando el Wi-Fi...'
    $wifi = ConvertFrom-NetshWlan (netsh wlan show interfaces 2>$null)
    $drivers = (netsh wlan show drivers 2>$null) -join ' '
    $wifi.admite5GHz = [bool]($drivers -match '802\.11(a|ac|ax|be)\b')
    $wifi.desconexiones14d = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-WLAN-AutoConfig/Operational'; Id = 8003; StartTime = (Get-Date).AddDays(-14) } -ErrorAction SilentlyContinue).Count
    $Datos.wifi = $wifi
    Write-Dato "Señal $($wifi.senalPct) % · $($wifi.banda) · canal $($wifi.canal) · $($wifi.radio)"
    if ($null -ne $wifi.senalPct) {
        if ($wifi.senalPct -lt 50) { Add-Hallazgo 'Wi-Fi' 'problema' "Señal Wi-Fi débil ($($wifi.senalPct) %)" 'Con poca señal la velocidad baja mucho y las videollamadas se cortan.' 'Acercar la PC al router, quitar obstáculos (paredes, muebles metálicos) o usar cable. Un repetidor o sistema mesh ayuda en casas grandes.' }
        elseif ($wifi.senalPct -lt 70) { Add-Hallazgo 'Wi-Fi' 'aviso' "Señal Wi-Fi regular ($($wifi.senalPct) %)" 'Funciona, pero se pierde velocidad y estabilidad.' 'Acercarse al router o usar cable para videollamadas y juegos.' }
        else { Add-Hallazgo 'Wi-Fi' 'ok' "Buena señal Wi-Fi ($($wifi.senalPct) %)" "Conectado en $($wifi.banda)." }
    } else { Add-Hallazgo 'Wi-Fi' 'info' 'No se pudo leer la señal Wi-Fi' 'Windows no entregó los datos del Wi-Fi (en Windows 11 puede requerir activar la ubicación).' '' }
    if ($wifi.banda -like '2.4*' -and $wifi.admite5GHz) { Add-Hallazgo 'Wi-Fi' 'aviso' 'Conectado al Wi-Fi de 2,4 GHz aunque la PC admite 5 GHz' 'La banda de 5 GHz es bastante más rápida y tiene menos interferencias (llega menos lejos).' 'Conectarse a la red de 5 GHz del router (suele tener «5G» en el nombre).' }
    if ($wifi.desconexiones14d -ge 5) { Add-Hallazgo 'Wi-Fi' 'aviso' "El Wi-Fi se desconectó $($wifi.desconexiones14d) veces en 14 días" 'Desconexiones frecuentes indican señal inestable o interferencias.' 'Acercarse al router, cambiar de banda o actualizar el driver del Wi-Fi.' }
} else { Write-Paso '[3/8] Wi-Fi: no se usa (conexión por cable).' }

# ------------------------------------------- 4. uso de la red en segundo plano
Write-Paso '[4/8] Midiendo qué usa internet en segundo plano (12 s)...'
$fondo = [ordered]@{ mbps = $null; programas = @(); conexiones = @(); metodo = '' }
$etl = Join-Path $env:TEMP 'diagred.etl'; $xml = Join-Path $env:TEMP 'diagred.xml'
$etwOk = $false
if ($EsAdmin) {
    Remove-Item $etl, $xml -ErrorAction SilentlyContinue
    logman stop DiagRedEtw -ets 2>$null | Out-Null
    logman start DiagRedEtw -p Microsoft-Windows-Kernel-Network 0x30 0x4 -o $etl -ets 2>$null | Out-Null
    $etwOk = ($LASTEXITCODE -eq 0)
}
$nicNombre = if ($principal) { $principal.nombre } else { $null }
$st1 = if ($nicNombre) { Get-NetAdapterStatistics -Name $nicNombre -ErrorAction SilentlyContinue } else { $null }
$t1 = Get-Date
Start-Sleep -Seconds 12
$st2 = if ($nicNombre) { Get-NetAdapterStatistics -Name $nicNombre -ErrorAction SilentlyContinue } else { $null }
$seg = ((Get-Date) - $t1).TotalSeconds
if ($etwOk) { logman stop DiagRedEtw -ets 2>$null | Out-Null }
if ($st1 -and $st2) {
    $fondo.mbps = Round1 ((($st2.ReceivedBytes - $st1.ReceivedBytes) + ($st2.SentBytes - $st1.SentBytes)) * 8 / 1e6 / $seg)
    $fondo.bajadaMbps = Round1 (($st2.ReceivedBytes - $st1.ReceivedBytes) * 8 / 1e6 / $seg)
    $fondo.subidaMbps = Round1 (($st2.SentBytes - $st1.SentBytes) * 8 / 1e6 / $seg)
}
$procs = Get-Process | Group-Object Id -AsHashTable -AsString
if ($etwOk -and (Test-Path $etl)) {
    $fondo.metodo = 'Traza del kernel (bytes por programa)'
    tracerpt $etl -o $xml -of XML -y 2>$null | Out-Null
    $porPid = @{}
    if ((Test-Path $xml) -and (Get-Item $xml).Length -lt 300MB) {
        $ns = @{ e = 'http://schemas.microsoft.com/win/2004/08/events/event' }
        Select-Xml -Path $xml -XPath '//e:Event/e:EventData' -Namespace $ns | ForEach-Object {
            $pidv = $null; $size = $null
            foreach ($d in $_.Node.Data) { if ($d.Name -eq 'PID') { $pidv = $d.'#text' } elseif ($d.Name -eq 'size') { $size = $d.'#text' } }
            if ($pidv -and $size) { $porPid[[int]$pidv] += [long]$size }
        }
    }
    $lista = foreach ($k in $porPid.Keys) {
        $n = if ($procs["$k"]) { $procs["$k"][0].ProcessName } elseif ($k -eq 4) { 'System' } else { "Proceso $k (ya cerrado)" }
        [pscustomobject]@{ programa = $n; bytes = $porPid[$k] }
    }
    $fondo.programas = @($lista | Group-Object programa | ForEach-Object {
            $b = ($_.Group | Measure-Object bytes -Sum).Sum
            [ordered]@{ programa = $_.Name; mbps = Round1 ($b * 8 / 1e6 / $seg); mb = Round1 ($b / 1MB) }
        } | Where-Object { $_.mb -ge 0.05 } | Sort-Object { $_.mbps } -Descending | Select-Object -First 8)
    Remove-Item $etl, $xml -ErrorAction SilentlyContinue
} else {
    $fondo.metodo = 'Conexiones abiertas por programa (sin administrador no se miden los bytes)'
}
$fondo.conexiones = @(Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue |
        Where-Object { $_.RemoteAddress -notmatch '^(127\.|::1|0\.0\.0\.0)' } |
        Group-Object OwningProcess | ForEach-Object {
            $n = if ($procs[$_.Name]) { $procs[$_.Name][0].ProcessName } else { "Proceso $($_.Name)" }
            [pscustomobject]@{ programa = $n; conexiones = $_.Count }
        } | Group-Object programa | ForEach-Object { [ordered]@{ programa = $_.Name; conexiones = ($_.Group | Measure-Object conexiones -Sum).Sum } } |
        Sort-Object { $_.conexiones } -Descending | Select-Object -First 8)
$Datos.usoFondo = $fondo
Write-Dato "Tráfico en segundo plano: $($fondo.mbps) Mbps"
if ($null -ne $fondo.mbps) {
    $top = $fondo.programas | Select-Object -First 1
    if ($fondo.mbps -ge 5) {
        $quien = if ($top -and $top.mbps -ge 1) { " El que más usa es «$($top.programa)» ($($top.mbps) Mbps)." } else { '' }
        Add-Hallazgo 'Uso de la red' 'aviso' "Algo está usando $($fondo.mbps) Mbps en segundo plano" ("Mientras no hacías nada, la PC movía datos de forma constante: puede ser una actualización, una nube sincronizando, cámaras o descargas." + $quien) 'Revisar ese programa: pausar sincronizaciones o descargas cuando necesites velocidad (videollamadas, juegos).'
    } else { Add-Hallazgo 'Uso de la red' 'ok' 'Poco tráfico en segundo plano' "$($fondo.mbps) Mbps mientras la PC estaba en reposo." }
}

# ------------------------------------------------ 5. red local y ruta a internet
Write-Paso '[5/8] Midiendo la red local, el operador e internet...'
$hayInternet = $false
if ($Datos.puertaEnlace) {
    $pingRouter = Measure-Ping $Datos.puertaEnlace 25 150
    $salto = $null
    foreach ($ttl in 2..4) { $s = Get-Salto $ttl; if ($s -and $s -ne $Datos.puertaEnlace) { $salto = $s; break } }
    $pingOperador = if ($salto) { Measure-Ping $salto 20 150 } else { $null }
    $pingInternet = Measure-Ping '1.1.1.1' 25 150
    $pingGoogle = Measure-Ping '8.8.8.8' 10 150
    $hayInternet = ($pingInternet.recibidos -gt 0 -or $pingGoogle.recibidos -gt 0)
    $Datos.ruta = [ordered]@{ router = $pingRouter; operador = $pingOperador; operadorIp = $salto; internet = $pingInternet; google = $pingGoogle;
        dobleNat = [bool]($salto -and $salto -match '^(192\.168\.|172\.(1[6-9]|2\d|3[01])\.)') }
    $txtOp = if ($pingOperador -and $pingOperador.recibidos -gt 0) { "$($pingOperador.medianaMs) ms" } else { 'no responde a ping (normal en muchos operadores)' }
    if ($pingOperador -and $pingOperador.recibidos -eq 0) { $pingOperador.noResponde = $true }
    Write-Dato "Router: $($pingRouter.medianaMs) ms, pérdida $($pingRouter.perdidaPct) % · Operador: $txtOp · Internet: $($pingInternet.medianaMs) ms, pérdida $($pingInternet.perdidaPct) %"

    $esWifiP = $principal -and $principal.tipo -eq 'Wi-Fi'
    if ($pingRouter.perdidaPct -gt 2) { Add-Hallazgo 'Red local' 'problema' "Se pierden paquetes entre la PC y el router ($($pingRouter.perdidaPct) %)" 'El problema está dentro de la casa: cable, Wi-Fi o el propio router. Esto causa cortes y videollamadas congeladas.' $(if ($esWifiP) { 'Acercarse al router o usar cable; reiniciar el router.' } else { 'Probar otro cable y otro puerto; reiniciar el router.' }) }
    elseif ($pingRouter.medianaMs -gt $(if ($esWifiP) { 20 } else { 5 })) { Add-Hallazgo 'Red local' 'aviso' "Respuesta lenta del router ($($pingRouter.medianaMs) ms)" 'La conexión entre la PC y el router tarda más de lo normal; suele ser el Wi-Fi o un router sobrecargado.' 'Usar cable o la banda de 5 GHz; reiniciar el router.' }
    else { Add-Hallazgo 'Red local' 'ok' 'Conexión con el router estable' "Respuesta de $($pingRouter.medianaMs) ms sin pérdidas importantes." }

    if (-not $hayInternet) { Add-Hallazgo 'Internet' 'problema' 'No hay respuesta de internet' 'El router responde, pero no se llega a internet. Puede ser una caída del operador.' 'Reiniciar el router; si sigue, llamar al operador.' }
    else {
        if ($pingOperador -and $pingRouter.perdidaPct -le 2 -and $pingOperador.perdidaPct -gt 10 -and $pingInternet.perdidaPct -gt 2) { Add-Hallazgo 'Internet' 'problema' 'Se pierden paquetes en la red del operador' "La red de la casa está bien, pero desde el primer equipo del operador se pierden paquetes ($($pingOperador.perdidaPct) %)." 'Reportarlo al operador con este informe.' }
        if ($pingInternet.perdidaPct -gt 2) { Add-Hallazgo 'Internet' 'problema' "Se pierden paquetes hacia internet ($($pingInternet.perdidaPct) %)" 'Una pérdida mayor al 2 % se nota en videollamadas, juegos y páginas que cargan a medias.' 'Si la red local está bien, reportarlo al operador.' }
        elseif ($pingInternet.medianaMs -gt 60) { Add-Hallazgo 'Internet' 'aviso' "Latencia alta hacia internet ($($pingInternet.medianaMs) ms)" 'Las páginas tardan en empezar a cargar y los juegos se sienten con retraso.' 'Revisar si algo está usando internet; si sigue, consultar al operador.' }
        else { Add-Hallazgo 'Internet' 'ok' "Buena latencia hacia internet ($($pingInternet.medianaMs) ms)" "Pérdida de paquetes: $($pingInternet.perdidaPct) %. Variación (jitter): $($pingInternet.jitterMs) ms." }
        if ($pingInternet.jitterMs -gt 20) { Add-Hallazgo 'Internet' 'aviso' "Latencia inestable (variación de $($pingInternet.jitterMs) ms)" 'Cuando el tiempo de respuesta sube y baja mucho, el audio y el video de las llamadas se entrecortan.' 'Usar cable y evitar descargas o subidas durante las llamadas.' }
    }
    if ($Datos.ruta.dobleNat) { Add-Hallazgo 'Red local' 'info' 'Hay dos routers en cadena (doble NAT)' "Después del router aparece otro equipo con dirección privada ($salto)." 'Normalmente funciona; puede dar problemas en juegos en línea o para ver cámaras desde fuera.' }
}

# --------------------------------------------------------------------- 6. DNS
Write-Paso '[6/8] Comparando servidores DNS...'
$dnsActuales = @()
if ($ruta) { $dnsActuales = @((Get-DnsClientServerAddress -InterfaceIndex $ruta.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses) }
$candidatos = @($dnsActuales | Select-Object -First 2) + @('1.1.1.1', '8.8.8.8') | Select-Object -Unique
$dominios = 'google.com', 'youtube.com', 'facebook.com', 'whatsapp.net', 'wikipedia.org', 'microsoft.com', 'netflix.com', 'gob.pe'
$dnsRes = @()
if ($hayInternet -or -not $Datos.puertaEnlace) {
    foreach ($srv in $candidatos) {
        $tiempos = @(); $fallos = 0
        foreach ($d in $dominios) {
            foreach ($i in 1..2) {
                try { $t = Measure-Command { Resolve-DnsName $d -Server $srv -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Out-Null }; $tiempos += $t.TotalMilliseconds }
                catch { $fallos++ }
            }
        }
        $dnsRes += [ordered]@{ servidor = $srv; actual = ($dnsActuales -contains $srv); medianaMs = Round1 (Get-Mediana $tiempos); fallos = $fallos; consultas = $dominios.Count * 2 }
    }
}
$Datos.dns = [ordered]@{ actuales = @($dnsActuales); resultados = @($dnsRes) }
foreach ($r in $dnsRes) { Write-Dato "$($r.servidor)$(if ($r.actual) { ' (actual)' }): $($r.medianaMs) ms, fallos $($r.fallos)" }
$actualRes = $dnsRes | Where-Object { $_.actual } | Sort-Object { $_.medianaMs } | Select-Object -First 1
$mejorAlt = $dnsRes | Where-Object { -not $_.actual -and $_.fallos -eq 0 -and $null -ne $_.medianaMs } | Sort-Object { $_.medianaMs } | Select-Object -First 1
if ($actualRes) {
    if ($actualRes.fallos -gt ($actualRes.consultas * 0.2)) { Add-Hallazgo 'DNS' 'problema' 'El DNS actual falla a menudo' "El servidor $($actualRes.servidor) no respondió $($actualRes.fallos) de $($actualRes.consultas) consultas. Las páginas pueden no abrir o tardar en empezar a cargar." "Cambiar el DNS a 1.1.1.1 y 8.8.8.8 (requiere administrador)." }
    elseif ($mejorAlt -and $actualRes.medianaMs -gt ($mejorAlt.medianaMs + 20)) { Add-Hallazgo 'DNS' 'aviso' 'Hay un DNS más rápido que el actual' "El actual ($($actualRes.servidor)) tarda $($actualRes.medianaMs) ms y $($mejorAlt.servidor) tarda $($mejorAlt.medianaMs) ms. La diferencia se nota al abrir páginas nuevas." "Cambiar el DNS a $($mejorAlt.servidor) (requiere administrador). Es reversible." }
    else { Add-Hallazgo 'DNS' 'ok' 'El DNS responde rápido' "El servidor actual ($($actualRes.servidor)) tarda $($actualRes.medianaMs) ms; no hay una alternativa claramente mejor." }
}

# --------------------------------------------- 7. configuración y seguridad
Write-Paso '[7/8] Revisando proxy, VPN y archivo hosts...'
$cfg = [ordered]@{ proxy = $null; proxyAuto = $null; vpn = @(); hostsEntradas = 0 }
try {
    $is = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
    if ($is.ProxyEnable -eq 1) { $cfg.proxy = $is.ProxyServer }
    if ($is.AutoConfigURL) { $cfg.proxyAuto = $is.AutoConfigURL }
} catch {}
$cfg.vpn = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -match 'VPN|TAP-|WireGuard|Wintun|OpenVPN|Fortinet|AnyConnect|ZeroTier|Tailscale|Hamachi|PANGP|Proton|Nord' } | ForEach-Object { $_.InterfaceDescription })
$hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
if (Test-Path $hostsPath) { $cfg.hostsEntradas = @(Get-Content $hostsPath -ErrorAction SilentlyContinue | Where-Object { $_ -match '^\s*[^#\s]' }).Count }
$Datos.config = $cfg
if ($cfg.proxy) { Add-Hallazgo 'Configuración' 'aviso' 'El internet pasa por un proxy' "Windows tiene configurado el proxy $($cfg.proxy). Si no lo pusiste tú (o tu trabajo), puede hacer lento el internet o ser un programa no deseado." 'Revisar en Configuración > Red e Internet > Proxy.' }
if ($cfg.proxyAuto) { Add-Hallazgo 'Configuración' 'info' 'Hay un script de proxy automático' "Dirección: $($cfg.proxyAuto)." 'Si no es de tu trabajo, revisar en Configuración > Red e Internet > Proxy.' }
if ($cfg.vpn.Count) { Add-Hallazgo 'Configuración' 'info' 'Hay una VPN activa' "Adaptador: $($cfg.vpn -join ', '). Una VPN puede bajar la velocidad y subir la latencia." 'Desconectarla al medir la velocidad o cuando no la necesites.' }
if ($cfg.hostsEntradas -gt 0) { Add-Hallazgo 'Configuración' 'info' "El archivo hosts tiene $($cfg.hostsEntradas) entradas" 'Ese archivo puede redirigir o bloquear sitios. Lo usan algunos programas legítimos (y también algunos no deseados).' 'Si algún sitio no abre, revisar el archivo hosts con alguien de confianza.' }
if (-not $cfg.proxy -and -not $cfg.vpn.Count) { Add-Hallazgo 'Configuración' 'ok' 'Sin proxy ni VPN' 'El internet sale directo, sin intermediarios.' }

# ------------------------------------------------- 8. prueba de velocidad
$script:Curl = Join-Path $env:SystemRoot 'System32\curl.exe'
$vel = [ordered]@{ medida = $false; motivo = '' }
if ($Modo -eq 'Rapido') { $vel.motivo = 'Modo rápido: no se midió la velocidad.'; Write-Paso '[8/8] Prueba de velocidad: omitida (modo rápido).' }
elseif (-not $hayInternet) { $vel.motivo = 'Sin internet no se puede medir la velocidad.'; Write-Paso '[8/8] Prueba de velocidad: omitida (sin internet).' }
elseif (-not (Test-Path $script:Curl)) { $vel.motivo = 'Esta versión de Windows no trae curl.exe.'; Write-Paso '[8/8] Prueba de velocidad: omitida (falta curl).' }
else {
    Write-Paso '[8/8] Prueba de velocidad (unos 30 s; no uses internet mientras tanto)...'
    # Servidor: Cloudflare (tiene nodo en Lima) con archivos de 25 MB; si no responde, servidores públicos de prueba en Europa
    $prueba = & $script:Curl -s -o NUL -w '%{http_code}' --max-time 8 'https://speed.cloudflare.com/__down?bytes=1000'
    if ($prueba -eq '200') { $urls = @(1..12 | ForEach-Object { 'https://speed.cloudflare.com/__down?bytes=25000000' }); $vel.servidor = 'Cloudflare (nodo más cercano)' }
    else { $urls = @('https://proof.ovh.net/files/100Mb.dat', 'http://ipv4.download.thinkbroadband.com/100MB.zip'); $vel.servidor = 'OVH / thinkbroadband (Europa)' }
    $argsBajada = '-s -L --max-time 20' + (($urls | ForEach-Object { " -o NUL `"$_`"" }) -join '')
    $nicCarga = (Get-NetAdapter -InterfaceIndex $ruta.ifIndex -ErrorAction SilentlyContinue).Name

    $reposo = Measure-Ping '1.1.1.1' 20 200
    $bajada = Invoke-Carga $argsBajada 6 'bajada' $nicCarga
    $conBajada = $bajada.ping
    Write-Dato "Bajada: $($bajada.mbps) Mbps"

    $archivo = Join-Path $env:TEMP 'diagred-subida.bin'
    $fs = [IO.File]::Create($archivo); $fs.SetLength(25MB); $fs.Close()
    $up = 'https://speed.cloudflare.com/__up'
    $argsSubida = "-s --max-time 20 -X POST -H `"Content-Type: application/octet-stream`" --data-binary `"@$archivo`"" + ((1..8 | ForEach-Object { " -o NUL $up" }) -join '')
    $subida = Invoke-Carga $argsSubida 4 'subida' $nicCarga
    $conSubida = $subida.ping
    Remove-Item $archivo -ErrorAction SilentlyContinue
    Write-Dato "Subida: $($subida.mbps) Mbps"

    $vel.medida = $true
    $vel.bajadaMbps = $bajada.mbps; $vel.subidaMbps = $subida.mbps
    $vel.datosUsadosMB = Round1 ($bajada.mb + $subida.mb)
    $vel.pingReposo = $reposo; $vel.pingBajando = $conBajada; $vel.pingSubiendo = $conSubida
    $vel.aumentoBajandoMs = if ($null -ne $conBajada.medianaMs -and $null -ne $reposo.medianaMs) { Round1 ($conBajada.medianaMs - $reposo.medianaMs) } else { $null }
    $vel.aumentoSubiendoMs = if ($null -ne $conSubida.medianaMs -and $null -ne $reposo.medianaMs) { Round1 ($conSubida.medianaMs - $reposo.medianaMs) } else { $null }

    if ($null -eq $vel.bajadaMbps -or $vel.bajadaMbps -eq 0) { Add-Hallazgo 'Velocidad' 'info' 'No se pudo medir la bajada' 'El servidor de prueba no respondió.' 'Probar en speedtest.net.' }
    elseif ($vel.bajadaMbps -lt 10) { Add-Hallazgo 'Velocidad' 'problema' "Bajada muy lenta ($($vel.bajadaMbps) Mbps)" 'Con menos de 10 Mbps cuesta ver video en HD o tener varias cosas a la vez.' 'Comparar con el plan contratado; si es mucho menor, reportarlo al operador.' }
    elseif ($vel.bajadaMbps -lt 25) { Add-Hallazgo 'Velocidad' 'aviso' "Bajada justa ($($vel.bajadaMbps) Mbps)" 'Alcanza para navegar y video HD, pero no para varias personas o 4K a la vez.' 'Comparar con el plan contratado.' }
    else { Add-Hallazgo 'Velocidad' 'ok' "Buena velocidad de bajada ($($vel.bajadaMbps) Mbps)" 'Compárala con tu plan en el informe (casilla «Mi plan»).' }
    if ($null -ne $vel.subidaMbps) {
        if ($vel.subidaMbps -lt 3) { Add-Hallazgo 'Velocidad' 'problema' "Subida muy lenta ($($vel.subidaMbps) Mbps)" 'Las videollamadas necesitan al menos 3 Mbps de subida; subir archivos a la nube tardará mucho.' 'Revisar el plan; la fibra suele tener mucha más subida.' }
        elseif ($vel.subidaMbps -lt 10) { Add-Hallazgo 'Velocidad' 'aviso' "Subida limitada ($($vel.subidaMbps) Mbps)" 'Alcanza para videollamadas, pero subir videos o respaldos a la nube será lento.' 'No subir archivos grandes durante las videollamadas.' }
        else { Add-Hallazgo 'Velocidad' 'ok' "Buena velocidad de subida ($($vel.subidaMbps) Mbps)" ('1 GB tarda unos ' + [math]::Ceiling(8000 / $vel.subidaMbps / 60) + ' minutos en subir a la nube.') }
    }
    $peor = (@($vel.aumentoBajandoMs, $vel.aumentoSubiendoMs) | Where-Object { $null -ne $_ } | Measure-Object -Maximum).Maximum
    if ($null -ne $peor) {
        if ($peor -gt 100) { Add-Hallazgo 'Velocidad' 'problema' "La latencia se dispara con la línea cargada (+$peor ms)" 'Esto se llama bufferbloat: cuando alguien descarga o sube algo, las videollamadas y juegos se congelan.' 'Evitar descargas y subidas grandes durante llamadas; un router con SQM (QoS inteligente) lo resuelve.' }
        elseif ($peor -gt 30) { Add-Hallazgo 'Velocidad' 'aviso' "La latencia sube con la línea cargada (+$peor ms)" 'Un poco de bufferbloat: las llamadas pueden empeorar si a la vez se sube o descarga algo grande.' 'No subir ni descargar archivos grandes durante videollamadas.' }
        else { Add-Hallazgo 'Velocidad' 'ok' 'La latencia se mantiene estable con la línea cargada' "Sube solo $peor ms al descargar o subir: buenas condiciones para videollamadas." }
    }
}
$Datos.velocidad = $vel

# ---------------------------------------------------- ¿hay versión nueva?
if (-not $SinActualizar -and $hayInternet) {
    $act = Get-Actualizacion $Version
    if ($act) { $Datos.actualizacion = $act }
}

# Los textos dicen "PC"; en una laptop o tablet se cambia la palabra (salvo "PC de escritorio").
$palabraEq = if ($Datos.equipo -and $Datos.equipo.palabra) { $Datos.equipo.palabra } else { 'PC' }
if ($palabraEq -ne 'PC') {
    foreach ($hz in $Hallazgos) {
        foreach ($campo in 'titulo', 'detalle', 'queHacer') {
            if ($hz[$campo]) { $hz[$campo] = $hz[$campo] -creplace '(?<![\w-])PC(?![\w-])(?! de escritorio)', $palabraEq }
        }
    }
}

# --------------------------------------------------- puntaje y resumen
$orden = @{ problema = 0; aviso = 1; info = 2; ok = 3 }
$lista = @($Hallazgos | Sort-Object { $orden[$_.estado] })
$nProb = @($lista | Where-Object { $_.estado -eq 'problema' }).Count
$nAviso = @($lista | Where-Object { $_.estado -eq 'aviso' }).Count
$puntaje = [math]::Max(5, 100 - 20 * $nProb - 7 * $nAviso)
$Datos.puntaje = $puntaje
$Datos.hallazgos = $lista
$Datos.duracionSeg = [math]::Round(((Get-Date) - $Inicio).TotalSeconds)

$veredicto = if ($nProb -eq 0 -and $nAviso -eq 0) { 'Todo está en orden.' } elseif ($nProb -eq 0) { "Funciona bien, con $nAviso cosa(s) mejorable(s)." } else { "Hay $nProb problema(s) que conviene revisar." }
$Datos.veredicto = $veredicto

$r = New-Object System.Text.StringBuilder
$tipoTxt = if ($Datos.equipo -and $Datos.equipo.tipo -ne 'desconocido') { "$($Datos.equipo.tipoNombre) " } else { '' }
[void]$r.AppendLine("*Diagnóstico de red* · $tipoTxt$($env:COMPUTERNAME) · $($Datos.fecha)")
[void]$r.AppendLine("Puntaje: *$puntaje/100* · $veredicto")
if ($vel.medida) { [void]$r.AppendLine("Bajada $($vel.bajadaMbps) Mbps · Subida $($vel.subidaMbps) Mbps · Ping $($vel.pingReposo.medianaMs) ms") }
if ($principal) { [void]$r.AppendLine("Conexión: $($principal.tipo) a $($principal.velocidadMbps) Mbps") }
foreach ($h in ($lista | Where-Object { $_.estado -in 'problema', 'aviso' })) {
    $ico = if ($h.estado -eq 'problema') { '🔴' } else { '🟡' }
    [void]$r.AppendLine("$ico $($h.titulo)")
}
if ($nProb -eq 0 -and $nAviso -eq 0) { [void]$r.AppendLine('🟢 Sin problemas detectados') }
[void]$r.AppendLine('Informe completo en el archivo adjunto.')
$Datos.resumenWhatsApp = $r.ToString().TrimEnd()

# ------------------------------------------------------- informe HTML + PDF
if (-not $Salida) { $Salida = [Environment]::GetFolderPath('Desktop') }
if (-not (Test-Path $Salida)) { New-Item -ItemType Directory -Force $Salida | Out-Null }
$base = "Diagnostico de red - $($env:COMPUTERNAME -replace '[^\w-]', '') - $($Inicio.ToString('yyyy-MM-dd HHmm'))"
$htmlPath = Join-Path $Salida "$base.html"
$pdfPath = Join-Path $Salida "$base.pdf"
$plantilla = [IO.File]::ReadAllText((Join-Path $AppDir 'plantilla.html'), [Text.Encoding]::UTF8)
$json = $Datos | ConvertTo-Json -Depth 10 -Compress
$json = $json -replace '</', '<\/'
[IO.File]::WriteAllText($htmlPath, $plantilla.Replace('/*__DATOS__*/null', $json), (New-Object Text.UTF8Encoding $false))

$pdfOk = $false
$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($edge) {
    try {
        $uri = ([Uri]$htmlPath).AbsoluteUri + '?pdf=1'
        $perfil = Join-Path $env:TEMP 'diagred-edge'
        $pe = Start-Process -FilePath $edge -ArgumentList @('--headless', '--disable-gpu', '--no-first-run', "--user-data-dir=`"$perfil`"", '--no-pdf-header-footer', '--print-to-pdf-no-header', "--print-to-pdf=`"$pdfPath`"", "`"$uri`"") -PassThru -WindowStyle Hidden
        # Edge puede pasar el trabajo a otro proceso: se espera a que el PDF aparezca y deje de crecer
        $limite = (Get-Date).AddSeconds(45); $tam = -1
        while ((Get-Date) -lt $limite) {
            Start-Sleep -Milliseconds 700
            if (Test-Path $pdfPath) { $n = (Get-Item $pdfPath).Length; if ($n -gt 0 -and $n -eq $tam -and $pe.HasExited) { break }; $tam = $n }
        }
        if (-not $pe.HasExited) { try { $pe.Kill() } catch {} }
        $pdfOk = (Test-Path $pdfPath) -and (Get-Item $pdfPath).Length -gt 0
        Start-Sleep -Milliseconds 800
        Remove-Item $perfil -Recurse -Force -ErrorAction SilentlyContinue   # no dejar el perfil temporal de Edge
    } catch {}
}

try { Set-Clipboard -Value $Datos.resumenWhatsApp } catch {}

# ------------------------------------------------------------- final
Write-Host ''
Write-Host '  ===========================================================' -ForegroundColor DarkCyan
$color = if ($puntaje -ge 80) { 'Green' } elseif ($puntaje -ge 60) { 'Yellow' } else { 'Red' }
Write-Host "   PUNTAJE: $puntaje/100  ·  $veredicto" -ForegroundColor $color
Write-Host '  ===========================================================' -ForegroundColor DarkCyan
foreach ($h in ($lista | Where-Object { $_.estado -in 'problema', 'aviso' })) {
    $c = if ($h.estado -eq 'problema') { 'Red' } else { 'Yellow' }
    $m = if ($h.estado -eq 'problema') { '[PROBLEMA]' } else { '[MEJORABLE]' }
    Write-Host "   $m $($h.titulo)" -ForegroundColor $c
}
Write-Host ''
Write-Host '  Informe guardado en:' -ForegroundColor White
Write-Host "    $htmlPath"
if ($pdfOk) { Write-Host "    $pdfPath" }
Write-Host ''
Write-Host '  Para enviarlo por WhatsApp:' -ForegroundColor White
Write-Host '    1. El resumen ya está copiado: pégalo en el chat (Ctrl+V).'
Write-Host "    2. Adjunta el archivo $(if ($pdfOk) { 'PDF' } else { 'HTML' }) como documento (clip > Documento)."
Write-Host ''
Write-Host "  Este diagnóstico no cambió nada en tu $palabraEq." -ForegroundColor DarkGray
if ($Datos.actualizacion -and $Datos.actualizacion.disponible) {
    Write-Host ''
    Write-Host "  Hay una versión nueva: v$($Datos.actualizacion.ultima) (tienes v$Version)." -ForegroundColor Yellow
    Write-Host "  Descárgala aquí: $($Datos.actualizacion.descarga)" -ForegroundColor Yellow
}
if (-not $NoAbrir) { Start-Process $htmlPath }
if (-not $SinPreguntas) { Write-Host ''; Read-Host '  Presiona Enter para cerrar' | Out-Null }

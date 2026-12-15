# Prueba el lector de "netsh wlan show interfaces" con salidas de ejemplo en español e inglés,
# la detección de laptop/escritorio con datos de firmware simulados y el cambio de "PC" por "laptop",
# porque en una PC con cable no se puede probar con datos reales.
# Uso: powershell -ExecutionPolicy Bypass -File herramientas\probar-parsers.ps1
$raiz = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $raiz 'app\diagnostico.ps1'), [ref]$null, [ref]$null)
$fn = $ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'ConvertFrom-NetshWlan' }, $true)[0]
Invoke-Expression $fn.Extent.Text

$es = @'
Hay 1 interfaz en el sistema:

    Nombre                 : Wi-Fi
    Descripción            : Intel(R) Wi-Fi 6 AX201 160MHz
    Estado                 : conectado
    SSID                   : CasaFamilia
    BSSID                  : aa:bb:cc:dd:ee:ff
    Tipo de red            : Infraestructura
    Tipo de radio          : 802.11n
    Autenticación          : WPA2-Personal
    Banda                  : 2,4 GHz
    Canal                  : 6
    Velocidad de recepción (Mbps)  : 72,2
    Velocidad de transmisión (Mbps) : 65
    Señal                  : 58%
'@ -split "`r?`n"

$en = @'
There is 1 interface on the system:

    Name                   : Wi-Fi
    Description            : Realtek RTL8821CE 802.11ac PCIe Adapter
    State                  : connected
    SSID                   : HomeNet-5G
    Radio type             : 802.11ac
    Channel                : 44
    Receive rate (Mbps)    : 433.3
    Transmit rate (Mbps)   : 390
    Signal                 : 91%
'@ -split "`r?`n"

$casos = @(
    @{ n = 'español'; r = (ConvertFrom-NetshWlan $es); esperado = @{ ssid = 'CasaFamilia'; senalPct = 58; canal = 6; radio = '802.11n'; recepcionMbps = 72.2; transmisionMbps = 65 } },
    @{ n = 'inglés'; r = (ConvertFrom-NetshWlan $en); esperado = @{ ssid = 'HomeNet-5G'; senalPct = 91; canal = 44; banda = '5 GHz'; recepcionMbps = 433.3 } }
)
$fallos = 0
foreach ($c in $casos) {
    foreach ($k in $c.esperado.Keys) {
        $ok = "$($c.r[$k])" -eq "$($c.esperado[$k])"
        if (-not $ok) { $fallos++ }
        '{0,-8} {1,-16} {2,-14} {3}' -f $c.n, $k, "$($c.r[$k])", $(if ($ok) { 'OK' } else { "FALLA (esperado $($c.esperado[$k]))" })
    }
}
# ---- tipo de equipo: se simulan los datos del firmware (Get-CimInstance) de varios equipos
$fnTipo = $ast.FindAll({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Get-TipoEquipo' }, $true)[0]
Invoke-Expression $fnTipo.Extent.Text
function Get-CimInstance([string]$ClassName) {
    if ($ClassName -eq 'Win32_SystemEnclosure') { return [pscustomobject]@{ ChassisTypes = $script:simChasis } }
    if ($ClassName -eq 'Win32_Battery') { return $script:simBateria }
}
$bat = @([pscustomobject]@{ EstimatedChargeRemaining = 64; BatteryStatus = 1 })
$equipos = @(
    @{ n = 'laptop (chasis 10)'; ch = @(10); pst = 2; b = $bat; mo = 'IdeaPad 3'; esp = 'laptop' },
    @{ n = 'notebook (chasis 9)'; ch = @(9); pst = 0; b = @(); mo = 'X'; esp = 'laptop' },
    @{ n = 'convertible (31)'; ch = @(31); pst = 2; b = $bat; mo = 'Yoga'; esp = 'laptop' },
    @{ n = 'torre (chasis 3)'; ch = @(3); pst = 1; b = @(); mo = 'MS-7885'; esp = 'escritorio' },
    @{ n = 'escritorio + UPS'; ch = @(3); pst = 1; b = $bat; mo = 'OptiPlex'; esp = 'escritorio' },
    @{ n = 'chasis 2, móvil'; ch = @(2); pst = 2; b = @(); mo = 'Raro'; esp = 'laptop' },
    @{ n = 'solo batería'; ch = @(2); pst = 0; b = $bat; mo = 'Raro'; esp = 'laptop' },
    @{ n = 'VMware'; ch = @(1); pst = 1; b = @(); mo = 'VMware Virtual Platform'; esp = 'virtual' },
    @{ n = 'sin datos'; ch = @(2); pst = 0; b = @(); mo = ''; esp = 'desconocido' }
)
foreach ($q in $equipos) {
    $script:simChasis = $q.ch; $script:simBateria = $q.b
    $r = Get-TipoEquipo ([pscustomobject]@{ Manufacturer = 'Marca'; Model = $q.mo; PCSystemType = $q.pst })
    $ok = $r.tipo -eq $q.esp
    if (-not $ok) { $fallos++ }
    '{0,-8} {1,-20} {2,-12} {3}' -f 'equipo', $q.n, $r.tipo, $(if ($ok) { 'OK' } else { "FALLA (esperado $($q.esp))" })
}

# ---- cambio de "PC" por "laptop" en los textos (no debe tocar "PC de escritorio" ni nombres como DESKTOP-PC1)
$rx = '(?<![\w-])PC(?![\w-])(?! de escritorio)'
$textos = @(
    @('La PC no tiene salida', 'La laptop no tiene salida'),
    @('en una PC de escritorio no', 'en una PC de escritorio no'),
    @('equipo DESKTOP-PC1 listo', 'equipo DESKTOP-PC1 listo'),
    @('Reiniciar la PC (no solo', 'Reiniciar la laptop (no solo')
)
foreach ($x in $textos) {
    $r = $x[0] -creplace $rx, 'laptop'; $ok = $r -eq $x[1]; if (-not $ok) { $fallos++ }
    '{0,-8} {1,-20} {2}' -f 'texto', $x[0].Substring(0, [math]::Min(20, $x[0].Length)), $(if ($ok) { 'OK' } else { "FALLA: $r" })
}

"Fallos: $fallos"
if ($fallos) { exit 1 }

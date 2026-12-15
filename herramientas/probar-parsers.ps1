# Prueba el lector de "netsh wlan show interfaces" con salidas de ejemplo en español e inglés,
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
"Fallos: $fallos"
if ($fallos) { exit 1 }

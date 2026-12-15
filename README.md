# Diagnóstico de red

Revisa la conexión a internet de una PC con Windows **sin cambiar nada** y arma un informe con semáforo
(HTML interactivo + PDF) y un resumen listo para pegar en WhatsApp. Pensado para ayudar a la familia
a distancia: la persona hace doble clic, te manda el PDF y tú ves qué pasa.

**Descarga (siempre la última versión):**
[DiagnosticoRed.zip](https://github.com/Pruvanthex/diagnostico-red/releases/latest/download/DiagnosticoRed.zip)
· [todas las versiones](https://github.com/Pruvanthex/diagnostico-red/releases)

## Cómo se usa

1. Descomprime el ZIP (clic derecho → *Extraer todo*).
2. Doble clic en **`Diagnostico de red.cmd`**. Si aparece «Windows protegió su PC»: *Más información* → *Ejecutar de todas formas*.
3. Elige **1 = completo** (con prueba de velocidad, ~80 s) o **2 = rápido** (~40 s).
4. Se abre el informe. En el Escritorio quedan el PDF y el HTML, y el resumen queda copiado: pégalo en WhatsApp y adjunta el PDF.

## Qué revisa

| # | Revisión | Ejemplo de lo que detecta |
|---|---|---|
| 1 | Equipo | Poca RAM, disco lleno, CPU saturada |
| 2 | Tarjeta y cable | Cable a 100 Mbps con tarjeta Gigabit (cable, conector o puerto malo), cortes, ahorro de energía, driver viejo |
| 3 | Wi-Fi | Señal débil, conectado a 2,4 GHz pudiendo usar 5 GHz |
| 4 | Segundo plano | Programas que usan internet sin que lo notes (con administrador: bytes por programa) |
| 5 | Camino | Si se pierden paquetes en la casa, en el operador o en internet; doble NAT |
| 6 | DNS | Si hay un DNS claramente más rápido |
| 7 | Configuración | Proxy, VPN, archivo hosts |
| 8 | Velocidad | Bajada, subida y latencia con la línea cargada (*bufferbloat*, lo que congela videollamadas) |

## Privacidad

- No cambia la configuración del sistema, la red ni el router.
- El informe se queda en la PC; solo sale si la persona lo envía.
- No incluye contraseñas, IP pública ni direcciones MAC. Sí incluye el nombre de la PC, la IP local, el nombre del Wi-Fi y nombres de programas.
- Para medir la velocidad se conecta a `speed.cloudflare.com` (o, si no responde, a servidores públicos de prueba de OVH y thinkbroadband).
- Al terminar consulta en GitHub si hay una versión nueva y, si la hay, lo avisa en la consola y en el informe. **Solo avisa**: nunca descarga ni instala nada. Se desactiva con `-SinActualizar`.

## Requisitos

Windows 10 (1803 o posterior) u 11. Usa lo que ya trae Windows: PowerShell 5.1, `curl.exe` y Microsoft Edge (para el PDF).

## Desarrollo

```powershell
powershell -ExecutionPolicy Bypass -File herramientas\probar-parsers.ps1   # lector del Wi-Fi (es/en)
powershell -ExecutionPolicy Bypass -File herramientas\prueba-humo.ps1      # ejecución completa en modo rápido
powershell -ExecutionPolicy Bypass -File herramientas\empaquetar.ps1       # ZIP local en dist\
```

- Flujo: rama → PR con título [Conventional Commits](https://www.conventionalcommits.org/es/) → CI en Windows → *squash merge*.
- Versiones: [release-please](https://github.com/googleapis/release-please) mantiene el CHANGELOG y abre el PR de versión; al fusionarlo se crea el tag y el Release con el ZIP y `SHA256SUMS.txt`.
- Decisiones técnicas en [`docs/adr/`](docs/adr). Guía en [CONTRIBUTING.md](CONTRIBUTING.md).

## Licencia

[MIT](LICENSE)

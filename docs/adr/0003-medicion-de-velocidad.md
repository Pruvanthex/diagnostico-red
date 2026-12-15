# 0003 · Velocidad con Cloudflare y los contadores de la tarjeta

- Estado: Aceptado · 2026-12-15

## Contexto

Se necesita medir bajada, subida y la latencia con la línea cargada (bufferbloat) sin instalar nada y sin que la prueba
se alargue en conexiones lentas.

## Decisión

- **Servidor**: `speed.cloudflare.com` (tiene nodos en muchas ciudades, entre ellas Lima). Se piden archivos de 25 MB,
  que el servicio acepta normalmente; descargas de 100 MB o más las rechaza y **no se intenta saltar ese bloqueo**.
  Si Cloudflare no responde: archivos públicos de prueba de OVH y thinkbroadband (Europa).
- **Herramienta**: `curl.exe`, que viene en Windows desde la versión 1803.
- **Carga**: 6 descargas en paralelo y luego 4 subidas, para llenar la línea como lo haría un uso real.
- **Medición**: bytes que pasan por la tarjeta (`Get-NetAdapterStatistics`) en una ventana fija de ~8 s tras 1,5 s de
  arranque; al terminar la ventana se detienen las transferencias. Durante la ventana se mide el ping a 1.1.1.1.

## Descartado

- **Speedtest de Ookla**: sus condiciones no permiten usar el servicio desde programas propios sin licencia.
- **Sumar lo que informa curl**: con varias descargas por proceso la prueba podía durar hasta minutos y las
  transferencias cortadas no informan sus bytes.
- **Un solo archivo grande**: lo rechaza Cloudflare y una sola conexión no llena líneas rápidas.

## Consecuencias

- Duración previsible (~20 s en total) en cualquier velocidad.
- Gasta entre 100 MB y 1 GB según la velocidad; se avisa al elegir el modo.
- Incluye el tráfico de fondo de esos segundos (normalmente despreciable; se mide aparte en el paso 4).

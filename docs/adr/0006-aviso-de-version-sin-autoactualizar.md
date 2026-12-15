# 0006 · Aviso de versión nueva, sin actualizarse sola

- Estado: Aceptado · 2026-12-15

## Contexto

Con releases en GitHub, cada familiar puede quedarse con una versión vieja sin saberlo. Se quiere que se entere,
sin que la herramienta deje de ser de solo lectura ni se vuelva un canal para ejecutar código descargado.

## Decisión

Al final del diagnóstico (si hay internet) se consulta `api.github.com/repos/Pruvanthex/diagnostico-red/releases/latest`
con un límite de 5 s. Si la versión publicada es mayor que `$Version`, se avisa en la consola y con un recuadro en el
informe (también en el PDF, para que quien lo recibe sepa qué versión se usó), con el enlace de descarga.
Si la consulta falla, se ignora en silencio. `-SinActualizar` la desactiva (la CI la deja activa: es solo lectura).

## Descartado

- **Actualizarse sola** (descargar y reemplazar los archivos): un script que baja y ejecuta código es justo lo que un
  atacante querría secuestrar; sin firma de código no hay forma sólida de verificarlo. Rompe el principio de ADR 0002.
- **No avisar**: las versiones viejas se quedarían para siempre en las PCs.
- **Contar como hallazgo en el puntaje**: estar desactualizado no es un problema de la red.

## Consecuencias

- Una consulta HTTPS extra a GitHub por ejecución (sin datos de la PC; GitHub ve la IP pública, como cualquier web).
- Límite de la API sin autenticar: 60 consultas por hora por IP; de sobra.
- Actualizar sigue siendo manual: descargar el ZIP y reemplazar la carpeta.

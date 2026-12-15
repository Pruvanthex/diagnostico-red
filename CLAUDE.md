# Instrucciones para Claude en este repositorio

- Herramienta de diagnóstico de red para Windows, **solo lectura**. Nunca agregar algo que cambie la configuración
  del sistema, la red o el router sin un ADR y sin que el dueño lo decida.
- Flujo: rama + PR con título Conventional Commits en español; CI verde; squash merge. No empujar a `main`.
  No editar `$Version` ni `CHANGELOG.md` a mano (los mantiene release-please).
- `app/diagnostico.ps1` en UTF-8 **con BOM** y CRLF. Compatible con Windows PowerShell 5.1 (sin operadores `??`, `?:`, `&&`).
- No depender del idioma de Windows: nada de nombres de contadores ni textos de comandos sin manejar español e inglés.
- Antes de abrir un PR: `herramientas\probar-parsers.ps1` y `herramientas\prueba-humo.ps1`.
  Para probar a mano: `-SinPreguntas -NoAbrir -Salida <carpeta temporal>` (no llenar el Escritorio del usuario).
- Nunca subir informes generados, contraseñas ni IPs reales. Textos visibles en español simple.
- La prueba de velocidad no debe saltarse bloqueos de ningún servicio (Cloudflare rechaza descargas de 100 MB o más:
  se usan varias de 25 MB, que acepta normalmente).
- Decisiones técnicas: `docs/adr/`. Registro del proyecto (bitácora): página privada de Notion del dueño.

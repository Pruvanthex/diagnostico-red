# Política de seguridad

## Versiones con soporte

Solo la última versión publicada recibe correcciones.

## Cómo reportar una vulnerabilidad

**No abras un issue público.** Usa la pestaña **Security** → **Advisories** → **Report a vulnerability**,
con los pasos para reproducirlo, la versión y el impacto. Acuse de recibo en 7 días.

## Qué hace y qué no hace la herramienta

- **Solo lectura**: no cambia la configuración de red, del sistema ni del router.
- **Archivos que escribe**: el informe (HTML y PDF) en el Escritorio o la carpeta indicada; un archivo temporal de 25 MB
  para medir la subida y un perfil temporal de Edge para el PDF, ambos borrados al terminar.
- **Con administrador** (opcional): una traza del kernel de 12 s para contar bytes por programa, borrada al terminar.
- **Conexiones de red**: pings a la puerta de enlace, al primer salto del operador, a 1.1.1.1 y 8.8.8.8; consultas DNS;
  la prueba de velocidad contra `speed.cloudflare.com` (o OVH / thinkbroadband); una consulta a la API pública de GitHub
  (`/repos/Pruvanthex/diagnostico-red/releases/latest`, sin datos de la PC) para avisar si hay versión nueva
  (desactivable con `-SinActualizar`; nunca descarga ni ejecuta nada).
- **Sin telemetría**: no envía datos a ningún servidor propio. El informe solo sale si la persona lo comparte.
- **Datos en el informe**: nombre de la PC, IP local, nombre del Wi-Fi, modelo de la tarjeta y nombres de programas.
  Nunca contraseñas, IP pública ni direcciones MAC.
- **Portapapeles**: copia el resumen de texto para WhatsApp (reemplaza lo que hubiera copiado).

## Prácticas del repositorio

- `main` protegida: solo por PR, con la CI en verde; sin *force push* ni borrado.
- Workflows con permisos mínimos (`contents: read` salvo los de publicación) y acciones fijadas por SHA.
- Dependabot semanal para las acciones de GitHub.
- Cada Release incluye `SHA256SUMS.txt` para verificar el ZIP.
- Sin firma de código por ahora (un certificado cuesta dinero cada año): Windows puede mostrar el aviso de SmartScreen.

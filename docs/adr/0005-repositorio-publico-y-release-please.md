# 0005 · Repositorio público, PRs obligatorios y release-please

- Estado: Aceptado · 2026-12-15

## Contexto

Copiar la carpeta a mano en cada mejora provoca versiones distintas en cada PC y no deja historial. Se quiere un punto
único de descarga, releases automáticos, trazabilidad y poder volver atrás.

## Decisión

- **Repositorio público** en GitHub, licencia MIT. Se revisó antes de publicar que no hubiera datos personales en los
  archivos ni en los commits (los commits usan el correo `noreply` de GitHub).
- **`main` protegida** con un ruleset: solo por PR, CI obligatoria, historia lineal, sin *force push* ni borrado.
  El administrador puede saltarse la CI solo dentro de un PR (necesario para el PR de versión, que GitHub no somete a la CI
  cuando lo crea el token del propio workflow); nunca empujar directo.
- **release-please** con Conventional Commits: mantiene el CHANGELOG y el PR de versión; al fusionarlo crea el tag,
  el Release y llama a `release.yml`, que adjunta `DiagnosticoRed.zip` (nombre fijo) y `SHA256SUMS.txt`.
- Acciones de GitHub fijadas por SHA y Dependabot semanal para actualizarlas.

## Descartado

- **Repositorio privado**: en el plan gratuito de GitHub los repos privados no permiten proteger ramas ni rulesets,
  y los familiares no podrían descargar sin cuenta e invitación.
- **Google Drive con enlace fijo**: sin historial ni automatización.
- **Instalador firmado / winget**: el certificado cuesta cada año; desproporcionado para el uso familiar.

## Consecuencias

- Enlace permanente: `https://github.com/Pruvanthex/diagnostico-red/releases/latest/download/DiagnosticoRed.zip`.
- Cualquiera puede ver el código (no contiene secretos) y el nombre de usuario de GitHub del dueño.
- Cada cambio queda en un PR con su CI; volver atrás es `git revert` por PR o bajar un Release anterior.

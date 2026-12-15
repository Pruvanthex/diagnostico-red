# Cómo trabajar en este repositorio

## Flujo

1. Crear una rama desde `main`: `feat/...`, `fix/...`, `docs/...`, `ci/...`.
2. Hacer los cambios y probarlos en local (ver abajo).
3. Abrir un PR. **El título del PR** sigue Conventional Commits en español (`feat: aviso de versión nueva`),
   porque al fusionar con *squash* ese título queda como el commit en `main` y alimenta el CHANGELOG.
4. La CI (Windows) tiene que pasar. `main` está protegida: no se puede empujar directo ni reescribir su historia.
5. Fusionar con **Squash and merge**. La rama se borra sola.

| Tipo | Cuándo | ¿Sube versión? |
|---|---|---|
| `feat:` | Algo nuevo que nota quien lo usa | Sí, menor (1.1.0) |
| `fix:` | Corrige un error | Sí, parche (1.0.1) |
| `feat!:` o `BREAKING CHANGE:` | Cambia cómo se usa | Sí, mayor (2.0.0) |
| `docs:` `ci:` `refactor:` `test:` `chore:` `build:` | Lo demás | No por sí solos |

## Versiones y releases

- release-please lee los commits de `main` y mantiene abierto un PR «chore(main): release X.Y.Z».
- Al fusionar ese PR: se actualiza `$Version` en `app/diagnostico.ps1` (línea marcada con `x-release-please-version`)
  y `CHANGELOG.md`, se crea el tag `vX.Y.Z` y el Release con `DiagnosticoRed.zip` y `SHA256SUMS.txt`.
- El enlace `releases/latest/download/DiagnosticoRed.zip` siempre baja la última versión.
- **No editar a mano** `$Version` ni el CHANGELOG.

## Volver atrás

- Deshacer un cambio ya fusionado: `git revert <sha>` en una rama y PR (`revert: ...`). Nunca reescribir `main`.
- Volver a publicar una versión anterior: en Releases sigue disponible cada versión con su ZIP.

## Probar en local

```powershell
powershell -ExecutionPolicy Bypass -File herramientas\probar-parsers.ps1
powershell -ExecutionPolicy Bypass -File herramientas\prueba-humo.ps1
```

Para probar el informe sin ensuciar el Escritorio: `app\diagnostico.ps1 -SinPreguntas -NoAbrir -Salida <carpeta temporal>`.

## Reglas del proyecto

- **Solo lectura.** El diagnóstico nunca cambia la configuración del sistema, la red ni el router.
  Una función que cambie algo necesita un ADR y debe ser opcional, con copia de seguridad y deshacer.
- **Nada de datos personales en el repo**: ni informes generados (tienen datos de la PC), ni contraseñas, ni IPs reales.
- `app/diagnostico.ps1` se guarda en **UTF-8 con BOM** (si no, PowerShell 5.1 rompe las tildes). `empaquetar.ps1` lo comprueba.
- No depender del idioma de Windows (lección: los nombres de contadores cambian en español).
- Textos visibles en español simple: el informe lo lee gente que no sabe de redes.
- Decisiones técnicas nuevas o revertidas → ADR en `docs/adr/`.

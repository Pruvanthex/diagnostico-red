## Qué cambia

<!-- 1-3 líneas. Título del PR en Conventional Commits, p. ej. "feat: aviso de versión nueva" -->

## Checklist

- [ ] El título sigue Conventional Commits (`feat:`, `fix:`, `docs:`, `ci:`, `refactor:`, `test:`, `chore:`, `build:`) en español.
- [ ] Sigue siendo **solo lectura**: no cambia la configuración del sistema, la red ni el router (o hay un ADR que lo justifica).
- [ ] Probado en local: `herramientas\probar-parsers.ps1` y `herramientas\prueba-humo.ps1`.
- [ ] `app\diagnostico.ps1` sigue en UTF-8 con BOM y compatible con PowerShell 5.1.
- [ ] No funciona solo en Windows en español (o en inglés): lo que lee del sistema no depende del idioma.
- [ ] Textos visibles en español simple.
- [ ] Sin informes generados, contraseñas ni IPs reales en el PR.
- [ ] Si hay una decisión técnica nueva o revertida: ADR en `docs/adr/`.

## Capturas

<!-- Si cambia algo visible del informe. Oculta el nombre de la PC y la red Wi-Fi. -->

## Notas para el revisor

<!-- Riesgos, lo que no se pudo probar (p. ej. Wi-Fi real, Windows 11). -->

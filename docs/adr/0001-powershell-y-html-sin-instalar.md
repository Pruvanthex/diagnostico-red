# 0001 · PowerShell + página HTML, sin instalar nada

- Estado: Aceptado · 2026-12-15

## Contexto

La herramienta se manda por WhatsApp a familiares que no saben de computadoras. Tiene que leer datos del sistema
(tarjeta de red, registro de eventos, Wi-Fi), funcionar en cualquier Windows 10/11 y mostrar un resultado visual.

## Decisión

Un script de Windows PowerShell 5.1 (viene en todo Windows 10/11) hace las revisiones y rellena una plantilla HTML
autocontenida (HTML, CSS y JavaScript en un solo archivo, sin librerías ni internet). Un `.cmd` hace de botón de doble clic
y abre PowerShell con `-ExecutionPolicy Bypass` solo para esa ejecución.

## Descartado

- **Programa .exe** (C#, Rust, Tauri): más trabajo, y Windows y los antivirus desconfían de los .exe sin firma.
- **Python**: habría que instalarlo en cada PC.
- **Electron**: más de 100 MB.
- **Página web**: el navegador no puede ver la tarjeta de red ni el registro de Windows.
- **Cambiar la política de ejecución de Windows**: deja la PC más expuesta; el `Bypass` del lanzador no deja nada cambiado.

## Consecuencias

- ZIP de unos 30 KB y el código se puede leer con el Bloc de notas.
- Windows puede mostrar SmartScreen («Windows protegió su PC») porque no hay firma.
- Hay que escribir para PowerShell 5.1 (sin sintaxis de PowerShell 7) y guardar el `.ps1` con BOM.

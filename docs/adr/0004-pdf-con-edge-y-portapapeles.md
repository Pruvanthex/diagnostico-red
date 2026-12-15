# 0004 · PDF con Edge y resumen al portapapeles

- Estado: Aceptado · 2026-12-15

## Contexto

El informe se recibe en un celular por WhatsApp. Un HTML no siempre se abre bien en el celular; un PDF sí.

## Decisión

- El PDF se genera con Microsoft Edge sin ventana (`--headless --print-to-pdf`), con un **perfil temporal** que se
  borra al terminar, para no tocar el Edge de la persona. El script espera a que el archivo aparezca y deje de crecer,
  porque Edge pasa el trabajo a otro proceso.
- Se copia al portapapeles un resumen corto con semáforo; la persona lo pega en el chat y adjunta el PDF.

## Descartado

- **Librería de PDF**: habría que distribuirla con el ZIP.
- **Enviar por WhatsApp automáticamente**: requiere la API de WhatsApp Business (de pago, con cuenta verificada), y
  además la persona debe decidir qué comparte.

## Consecuencias

- Si la PC no tiene Edge, solo se genera el HTML (el LEEME lo explica).
- Copiar el resumen reemplaza lo que hubiera en el portapapeles.

# 0002 · Solo diagnostica: nunca cambia nada

- Estado: Aceptado · 2026-12-15

## Contexto

Se corre en PCs de otras personas, a distancia y sin supervisión. Los «optimizadores» de red que cambian decenas de
ajustes suelen empeorar la conexión y son difíciles de deshacer. En el caso que originó el proyecto, la causa real era
física (un puerto del router dañado que dejaba el cable a 100 Mbps): ningún ajuste de Windows la habría resuelto.

## Decisión

La herramienta solo lee y explica. Cada hallazgo trae un «Qué hacer» en lenguaje simple para que una persona decida.

## Descartado

- **Modo arreglos automático**: riesgo de dejar una PC sin internet a distancia. Queda como idea futura solo para
  la PC del dueño, opcional, con copia de seguridad y deshacer (requeriría un ADR nuevo).

## Consecuencias

- Se puede correr sin miedo y con o sin administrador.
- Los arreglos los hace una persona siguiendo el informe.

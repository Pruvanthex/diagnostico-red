# Changelog

## [1.1.1](https://github.com/Pruvanthex/diagnostico-red/compare/v1.1.0...v1.1.1) (2026-12-15)


### Correcciones

* distinguir laptop de PC de escritorio en el informe ([#4](https://github.com/Pruvanthex/diagnostico-red/issues/4)) ([ff1028f](https://github.com/Pruvanthex/diagnostico-red/commit/ff1028fea2e373977573e9a5aa4657bec14f4158))

## [1.1.0](https://github.com/Pruvanthex/diagnostico-red/compare/v1.0.0...v1.1.0) (2026-12-15)


### Nuevas funciones

* aviso cuando hay una versión nueva ([#2](https://github.com/Pruvanthex/diagnostico-red/issues/2)) ([0a01bb3](https://github.com/Pruvanthex/diagnostico-red/commit/0a01bb33315ffe8c9eca3b847db0e3856a30d8dd))

## 1.0.0 (2026-12-15)

Primera versión.

### Nuevas funciones

- Revisión de solo lectura en 8 pasos: equipo, tarjeta de red y cable, Wi-Fi, tráfico en segundo plano,
  red local/operador/internet (pérdida, latencia, variación), DNS comparado, proxy/VPN/hosts y prueba de velocidad.
- Prueba de velocidad con 6 descargas y 4 subidas en paralelo; mide también la latencia con la línea cargada (bufferbloat).
- Con administrador: bytes por programa con la traza del kernel (ETW). Sin administrador: conexiones por programa.
- Informe HTML autocontenido (claro/oscuro, filtros, gráfico con detalle al pasar el mouse, tabla, casilla «Mi plan»)
  y PDF generado con Edge para enviar por WhatsApp. Resumen copiado al portapapeles.
- Puntaje 0-100: −20 por problema, −7 por mejorable (mínimo 5).

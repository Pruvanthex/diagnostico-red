# Changelog

## [1.1.0](https://github.com/Pruvanthex/diagnostico-red/compare/v1.0.0...v1.1.0) (2026-12-15)


### Nuevas funciones

* diagnóstico de red v1.0.0 ([c62ca6d](https://github.com/Pruvanthex/diagnostico-red/commit/c62ca6d33f99da89ade6783610be9ac5da27905a))


### Documentación

* README, guía de trabajo, seguridad y ADR 0001-0005 ([1eef04b](https://github.com/Pruvanthex/diagnostico-red/commit/1eef04b5107021f709726943bf15841e162c1562))


### Empaquetado

* empaquetador del ZIP con SHA256SUMS ([d1ba49d](https://github.com/Pruvanthex/diagnostico-red/commit/d1ba49d1882f0813e1526c3e27a417cf23a780fe))


### Integración continua

* CI en Windows, release-please y publicación del ZIP ([e08db5f](https://github.com/Pruvanthex/diagnostico-red/commit/e08db5f81d6dd3cd4729d613248fb6e45eb4cbd3))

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

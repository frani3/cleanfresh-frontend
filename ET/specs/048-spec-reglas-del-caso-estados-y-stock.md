---
id: 048
type: spec
status: implemented
---

# Spec 048 — Reglas del caso: flujo de estados estricto y stock por sucursal

## Qué debe hacer

El caso del profesor fija dos reglas clave que hoy el sistema no cumple (la pauta del EFT las lista en "Reglas clave"):

- **"No se puede despachar sin aceptar"** (Gestión de Pedidos). Hoy `PUT /api/orders/{numeroOrden}/estado` acepta cualquier salto de estado.
- **"Stock decrece al aceptar pedido"** (Catálogo). Hoy `catalog` guarda solo si un servicio está habilitado en cada sucursal (un sí o un no), sin cantidades.

Decisiones del autor: **flujo estricto**, **cupos por servicio y sucursal** y **devolver el cupo al cancelar** una orden que ya lo había descontado.

### Flujo de estados

| Desde | Puede pasar a |
|---|---|
| `CREADO` | `ACEPTADO`, `CANCELADO` |
| `ACEPTADO` | `EN_PREPARACION`, `CANCELADO` |
| `EN_PREPARACION` | `DESPACHADO`, `CANCELADO` |
| `DESPACHADO` | `ENTREGADO` |
| `ENTREGADO`, `CANCELADO` | (final) |

Repetir el estado actual sigue siendo una operación sin efecto (200, sin aviso nuevo). Cualquier otro salto responde **409** con un mensaje claro.

### Stock (cupos)

- Cada servicio tiene, por sucursal, una cantidad de **cupos** (stock disponible). El contrato actual (`sucursales`: mapa de sí/no) no cambia; la respuesta suma un mapa `cupos`.
- **Aceptar** una orden descuenta 1 cupo del servicio y la sucursal de esa orden. Sin cupos, la orden no se acepta (409).
- **Cancelar** una orden que ya había descontado (estaba `ACEPTADO` o `EN_PREPARACION`) devuelve el cupo. Cancelar desde `CREADO` no toca el stock.
- El **Admin** fija los cupos desde el catálogo; el Operador y el Cliente los ven (y "Agotado" cuando es 0). Crear una orden **no** exige cupos: el descuento ocurre al aceptar, como dice el caso.

### Cómo se descuenta

`orders` llama a `catalog` (por HTTP, en la red interna de Docker, `CATALOG_SERVICE_URL`) con una operación atómica `UPDATE ... SET cupos = cupos - 1 WHERE cupos > 0`, que es segura con peticiones simultáneas. La reserva se hace **antes** de guardar el nuevo estado; si `catalog` no responde, la orden no cambia (503). Limitación conocida: dos servicios no comparten transacción, así que si la base de `orders` fallara justo después de reservar, el cupo quedaría descontado (se documenta; un patrón *saga* u *outbox* lo resolvería).

## Fuera de alcance

- CRUD de servicios (crear, editar precio, eliminar): hoy el catálogo es de solo lectura. Si se quiere, va en otra spec.
- Cantidad por pedido (hoy cada orden es de un servicio) y reservas con vencimiento.
- Cambiar los eventos de Kafka, los comandos de RabbitMQ o los avisos: no cambian.

## Acceptance Criteria

1. Despachar una orden `CREADO` responde **409** y la orden sigue `CREADO`; lo mismo para cualquier salto que no esté en la tabla (por ejemplo `CREADO` → `ENTREGADO` o `ENTREGADO` → `CREADO`).
2. El flujo completo `CREADO` → `ACEPTADO` → `EN_PREPARACION` → `DESPACHADO` → `ENTREGADO` funciona, y `CANCELADO` es posible hasta antes de `DESPACHADO`.
3. Repetir el estado actual responde 200 sin duplicar avisos ni eventos; un estado inválido sigue dando 400 y una orden inexistente, 404.
4. El BFF reenvía el 409 (hoy un código no previsto terminaría en 500) con el mensaje de `orders`; el frontend lo muestra y ofrece solo los estados siguientes válidos.
5. `catalog` guarda cupos por (servicio, sucursal) en una tabla nueva; el contrato JSON existente no cambia y la respuesta suma `cupos`. Con una base existente (la RDS), los servicios que no tienen cupos reciben un valor por defecto al arrancar.
6. `PUT /api/catalog/{id}/stock` (solo **Admin**; 403 al Operador y al Cliente, 404 si el servicio no existe, 400 si el cupo es negativo) fija los cupos de una sucursal.
7. Aceptar una orden descuenta exactamente 1 cupo de su servicio y sucursal; con 0 cupos responde **409** ("Sin cupos…") y la orden no cambia.
8. Repetir `ACEPTADO` no descuenta dos veces. Dos aceptaciones simultáneas con un solo cupo: una gana y la otra recibe 409.
9. Cancelar una orden `ACEPTADO` o `EN_PREPARACION` devuelve 1 cupo; cancelar una `CREADO` no cambia el stock.
10. Si `catalog` no responde al aceptar, la respuesta es **503** y la orden queda como estaba.
11. El Admin edita los cupos en el catálogo; el Operador y el Cliente ven los cupos por sucursal y "Agotado" cuando es 0.
12. Los avisos de RabbitMQ y los eventos de Kafka no cambian (mismo contenido y mismos tipos).
13. Las pruebas de `orders`, `catalog` y el BFF cubren las transiciones permitidas y prohibidas, el descuento, el 409 por falta de cupos, la devolución y el 503; y los scripts de verificación y de demostración (`verificar.sh`, `mq/verificar-flujo.sh`, `demo-notificaciones.sh`, `demo-desacople.sh`) siguen en "Todo OK" con el flujo estricto.

## Verificación

| # | AC | Estado |
|---|---|---|
| 1 a 3 | Flujo de estados estricto en `orders` | ✅ `OrderStockTests` prueba las 30 combinaciones de estados (solo pasan las 9 del flujo); verificado en AWS: `verificar.sh` ("no se puede despachar una orden que no se aceptó", HTTP 409) |
| 4 | El BFF reenvía 409 y 503 con su motivo | ✅ `CatalogAdminRoutesTests`; en AWS el motivo llega en el cuerpo ("Sin cupos de Planchado en Providencia") |
| 5 y 6 | Cupos en `catalog` y `PUT /stock` solo Admin | ✅ `CatalogCuposTests`, `CatalogAdminRoutesTests`; en la RDS los cupos se completaron solos al arrancar (20 en sucursales habilitadas, 0 en las no habilitadas) |
| 7 a 10 | Descuento al aceptar, 409 sin cupos, devolución al cancelar y 503 | ✅ `verificar-stock.sh` en AWS, "Todo OK": 10 → 9 al aceptar, repetir no descuenta dos veces, 409 sin cupos, cancelar devuelve, catálogo detenido → 503 y la orden sigue CREADO |
| 8 | Dos aceptaciones simultáneas con un cupo | 🟡 La reserva es un `UPDATE ... WHERE cupos > 0` atómico (así lo garantiza la base); no se probó con peticiones realmente en paralelo |
| 11 | Pantalla: estados válidos, cupos y edición del Admin | ⏳ Falta verlo en el navegador con el login real (compila sin advertencias; `utils/orders.test.js` y `utils/catalog.test.js`) |
| 12 | Avisos y eventos sin cambios | ✅ Las pruebas de los publicadores de RabbitMQ y Kafka siguen en verde; `verificar.sh` y `mq/verificar-flujo.sh` en "Todo OK" |
| 13 | Pruebas y scripts | ✅ `orders` 82, `catalog` 17, BFF 108, frontend 59; `verificar.sh`, `verificar-stock.sh` y `mq/verificar-flujo.sh` en "Todo OK" en AWS. `demo-notificaciones.sh` no se repitió |

**Cambios sobre el plan original:** (1) cada orden recuerda si reservó un cupo (`stock_reservado`), porque las órdenes de ejemplo ya vienen `ACEPTADO` sin haberlo descontado y al cancelarlas inventarían stock; (2) si `catalog` no responde al
**cancelar**, también se responde 503, para no dejar el stock descuadrado; (3) un servicio que no existe en el catálogo de esa sucursal no se puede aceptar (409); (4) los scripts de verificación reponen los cupos de prueba antes de empezar,
porque cada orden despachada consume uno para siempre.

---
id: 048
type: spec
status: draft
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
| 1 a 13 | — | ⏳ Pendiente de aprobación del plan |

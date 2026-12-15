---
id: 051
type: spec
status: implemented
---

# Spec 051 — Rutas de ejemplo del caso del profesor (alias en el BFF)

## Qué debe hacer

El caso del EFT da "endpoints esenciales (ejemplos)" con nombres en inglés, distintos de las rutas del proyecto (en español). Son ejemplos, pero quien pruebe con ellas no debería recibir 404. El BFF —lo único que ve el navegador y la
API Gateway— acepta las del caso **además** de las propias, con los mismos permisos por rol; los microservicios internos no cambian.

| El caso | Qué hace en el proyecto |
|---|---|
| `PUT /api/orders/{id}/status` con `{"status": "EN_PREPARACIÓN"}` | Igual que `PUT /api/orders/{numeroOrden}/estado`: `{id}` puede ser el N° de orden (`ORD-0007`) o el id numérico, y el estado se acepta con o sin tilde |
| `GET /api/orders?status=&from=&to=` | Lista con filtros de estado y de rango de fechas de creación (`AAAA-MM-DD`, extremos incluidos; acepta también fecha y hora), después del filtro por rol |
| `GET /api/orders/{id}` | Por N° de orden o por id; 404 si no existe |
| `GET`, `POST /api/catalog/products` y `PUT`, `DELETE /api/catalog/products/{id}` | Igual que `/api/catalog`; `PUT` conserva lo que no se manda, así sirve para "precio/stock": `stock` (un número) va a todas las sucursales y `cupos` fija cada una |
| `GET /api/report/kpis?range=` y `GET /api/report/top-products?range=` | Las mismas consultas de `/api/reportes` (`/kpis` y `/top-servicios`); también `/sales-by-hour` |
| `GET /api/audit` con usuario, rango de fechas y tipo de evento | `/api/auditoria`: `user`, `from`, `to`, `type`, `entityId`, `page` y `size` equivalen a `usuario`, `desde`, `hasta`, `tipo`, `entidadId`, `pagina` y `tamano`; también `/types` y `/orders/{numero}` |

## Fuera de alcance

- Cambiar las rutas del proyecto (siguen funcionando igual y las usa el frontend).
- Las rutas `/api/report/*` y `/api/audit/*` que el caso no menciona.
- Cambiar los nombres de los campos de las respuestas (siguen en español).

## Acceptance Criteria

1. `PUT /api/orders/{id}/status` cambia el estado con `{"status": ...}`, con el N° de orden o el id numérico y con el estado escrito con tilde (`EN_PREPARACIÓN`); `/estado` con `{"estado": ...}` sigue funcionando; el Cliente recibe 403.
2. `GET /api/orders?status=&from=&to=` filtra por estado (con o sin tilde) y por rango de fechas con los extremos incluidos; se pueden combinar; una fecha inválida o un rango al revés responde 400; sin filtros devuelve lo de siempre.
3. `GET /api/orders/{id}` encuentra la orden por su N° o por su id y responde 404 si no existe.
4. `/api/catalog/products` (lista, alta, edición y baja) equivale a `/api/catalog` con los mismos permisos: todos leen y solo el Admin modifica.
5. `PUT /api/catalog/products/{id}` con solo `precio` y `stock` cambia el precio, pone ese stock en todas las sucursales y conserva el resto; con solo `cupos` cambia únicamente los cupos.
6. `/api/report/kpis`, `/top-products` y `/sales-by-hour` devuelven lo mismo que sus equivalentes de `/api/reportes`; solo el Admin; una ruta desconocida da 404 y no se reenvía.
7. `/api/audit` (y `/types` y `/orders/{numero}`) devuelve lo mismo que `/api/auditoria`, traduce los filtros del caso a los del servicio, descarta los que no conoce y es solo del Admin.
8. Todo está protegido en la API Gateway (401 sin token) y cubierto por pruebas.

## Verificación

| # | AC | Estado |
|---|---|---|
| 1 a 7 | Alias en el BFF | ✅ `AliasesDelCasoTests` (18 pruebas): estado con tilde, id numérico, filtros y rango, 400 por fecha inválida, 404, `products` con edición parcial, `report`, `audit` con traducción y descarte de filtros, y 403 por rol |
| 8 | API Gateway y despliegue | ✅ BFF reconstruido en AWS (`health` 200); las 8 rutas nuevas responden 401 sin token por la API Gateway. ⏳ Falta probarlas con un token real de cada rol (se hace con el login real desde el navegador) |

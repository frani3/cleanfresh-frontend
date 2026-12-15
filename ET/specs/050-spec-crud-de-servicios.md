---
id: 050
type: spec
status: implemented
---

# Spec 050 — CRUD de servicios del catálogo (Admin)

## Qué debe hacer

El caso lista, para el módulo Catálogo, el CRUD de productos (`POST` y `PUT /api/catalog/products`) a cargo del Admin. Hasta ahora `catalog` era de solo lectura y el formulario "Nuevo servicio" / "Editar servicio" del frontend
solo cambiaba el estado de React: al recargar la página los cambios desaparecían. Esta spec lo guarda de verdad.

- `catalog`: `POST /api/catalog` (crear), `PUT /api/catalog/{id}` (editar), `DELETE /api/catalog/{id}` (eliminar). Validan los datos (400), el nombre es único sin importar mayúsculas (409) y un servicio inexistente da 404.
- BFF: los mismos endpoints en `/api/catalog`, **solo para el rol Admin** (403 al Operador y al Cliente). Conservan el código y el motivo del error.
- Frontend: el formulario del Admin guarda en el backend y, si lo rechaza, muestra el motivo sin cerrarse; desactivar o reactivar una sucursal y eliminar un servicio también se guardan. El **Operador** sigue marcando la disponibilidad
  solo en su pantalla (Spec 021): modificar el catálogo es del Admin.
- Comparte con la Spec 048 el stock por sucursal (cupos), que el formulario también edita.

## Fuera de alcance

- Subir imágenes de los servicios o descripciones largas.
- Que `orders` bloquee o reasigne las órdenes de un servicio que se elimina: la orden conserva su texto; si estaba sin aceptar y su servicio ya no existe, no se puede aceptar (409) pero sí cancelar.

## Acceptance Criteria

1. `POST /api/catalog` crea un servicio (201) con sus sucursales y cupos; sin nombre, con precio negativo, duración 0 o sin sucursales responde 400; un nombre repetido (sin importar mayúsculas) responde 409.
2. `PUT /api/catalog/{id}` edita todos los datos y conserva los cupos de las sucursales que se mantienen; 404 si no existe.
3. `DELETE /api/catalog/{id}` elimina el servicio (204) y un segundo intento responde 404.
4. Por el BFF, solo el Admin puede crear, editar y eliminar: el Operador y el Cliente reciben 403 y sin token, 401; todos los roles siguen leyendo el catálogo.
5. El BFF entrega al frontend el código y el motivo del error de `catalog` (400, 404, 409, 503).
6. En el frontend, el Admin crea, edita, desactiva por sucursal y elimina servicios, y los cambios sobreviven a recargar la página; un error del servidor se ve en el formulario.
7. Hay pruebas automáticas de los servicios y de las rutas del BFF para los criterios 1 a 5.

## Verificación

| # | AC | Estado |
|---|---|---|
| 1 a 3 | CRUD en `catalog` | ✅ `CatalogCuposTests` (9) y `CatalogControllerTests` (2): crear, duplicado 409, datos inválidos 400, editar conservando cupos, eliminar y 404 |
| 4 y 5 | Roles y errores en el BFF | ✅ `CatalogAdminRoutesTests` (10): Operador y Cliente 403, sin token 401, 409 con su motivo, 404 y 503 |
| 6 | Frontend | ⏳ Falta verlo en el navegador con el login real (el código compila y la lógica pura tiene pruebas, `utils/catalog.test.js`) |
| 7 | Pruebas | ✅ `catalog` 17, BFF 108 |

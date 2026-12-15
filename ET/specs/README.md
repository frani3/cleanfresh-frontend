# Índice de specs y fixes — ET

Misma metodología Spec-Driven Development de EP1, EP2 y EP5 (spec → plan → aprobación → implementación → verificación por AC). La numeración **continúa** la de EP5 (el índice anterior llega hasta la 047, en [`../../EP5/specs/README.md`](../../EP5/specs/README.md)).
Estas specs salen de la revisión de la pauta del EFT (Evaluación Final Transversal).

## Índice

| # | Tipo | Título | Estado | Archivo |
|---|------|--------|--------|---------|
| 048 | Spec | Reglas del caso: flujo de estados estricto y stock por sucursal | 🟡 Implementada y verificada en AWS; falta verla en el navegador con el login real | [048-spec-reglas-del-caso-estados-y-stock.md](048-spec-reglas-del-caso-estados-y-stock.md) |
| 049 | Spec | Frontend desplegado en la nube (nginx en EC2, detrás de la API Gateway) | 🟡 Desplegada y probada por HTTP; falta el login real desde esa dirección | [049-spec-frontend-en-la-nube.md](049-spec-frontend-en-la-nube.md) |
| 050 | Spec | CRUD de servicios del catálogo (Admin) | 🟡 Backend verificado; falta verla en el navegador con el login real | [050-spec-crud-de-servicios.md](050-spec-crud-de-servicios.md) |
| 051 | Spec | Rutas de ejemplo del caso (alias en el BFF) | ✅ Implementada, 18 pruebas; desplegada en AWS (401 sin token); falta probarla con un token real | [051-spec-rutas-del-caso.md](051-spec-rutas-del-caso.md) |

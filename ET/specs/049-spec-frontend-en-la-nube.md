---
id: 049
type: spec
status: draft
---

# Spec 049 — Frontend desplegado en la nube (S3 y CloudFront)

## Qué debe hacer

La pauta del EFT puntúa "Despliega todos los componentes backend y frontend en la nube" (nivel máximo: "ambos tipos de componentes desplegados, accesibles y funcionando integrados"). Hoy el backend corre en AWS pero el frontend solo en
`localhost:3000`. Esta spec publica el frontend en AWS.

- **Amazon S3** guarda el resultado de `npm run build` (bucket privado).
- **Amazon CloudFront** lo sirve por **HTTPS** con la dirección que da AWS (`https://<id>.cloudfront.net`). HTTPS no es un lujo: Cognito solo acepta URL de retorno `https`, salvo `localhost`.
- Cualquier ruta devuelve `index.html` (la aplicación es de una sola página).
- **Cognito**: el App Client agrega la nueva URL como *callback* y *logout*; `localhost:3000` se mantiene para el desarrollo.
- **BFF**: hoy el CORS permite solo `http://localhost:3000`; pasa a leer los orígenes permitidos de una variable de entorno (`CORS_ALLOWED_ORIGINS`), con `http://localhost:3000` por defecto. El CORS lo sigue resolviendo el BFF, no la API Gateway.
- El proceso queda en un script reproducible (`EP2/despliegue/frontend-nube.ps1` o `.sh`) y documentado en `EP5/despliegue/AWS.md`.

## Riesgo

**No está comprobado que la cuenta de AWS Academy permita crear distribuciones de CloudFront.** Se prueba primero; si estuviera bloqueado, la alternativa sería otro modo de servir el sitio por HTTPS (por ejemplo, un balanceador con
certificado), que exige un dominio y es más costoso, o aceptar el frontend local y justificarlo en la defensa.

## Fuera de alcance

- Dominio propio y certificado propio (se usa el dominio de CloudFront).
- Integración continua (el despliegue es manual, con un script).
- Cambios de diseño del frontend.

## Acceptance Criteria

1. `npm run build` termina sin errores, con las variables `REACT_APP_*` de la cuenta actual.
2. La dirección `https://<id>.cloudfront.net` carga la aplicación y no responde "AccessDenied"; una ruta cualquiera (`/algo`) devuelve la aplicación, no un error.
3. **Iniciar sesión** lleva al Hosted UI y, tras el login, regresa a la dirección de CloudFront (sin `redirect_mismatch`) con la sesión iniciada; **cerrar sesión** vuelve a ella.
4. Los tres roles funcionan desde CloudFront: el Cliente pide un servicio, el Operador lo ve y cambia su estado, y el Admin ve la Analítica y la Auditoría (sin errores de CORS en la consola del navegador).
5. `localhost:3000` sigue funcionando para desarrollo.
6. El bucket no es público: solo CloudFront puede leerlo.
7. El procedimiento queda en un script y en `AWS.md`, y la nueva dirección, en `CLAUDE.md`.

## Verificación

| # | AC | Estado |
|---|---|---|
| 1 a 7 | — | ⏳ Pendiente de aprobación del plan y de que el laboratorio esté encendido |

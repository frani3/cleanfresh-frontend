---
id: 049
type: spec
status: approved
---

# Spec 049 — Frontend desplegado en la nube (nginx en EC2, detrás de la API Gateway)

## Qué debe hacer

La pauta del EFT puntúa "Despliega todos los componentes backend y frontend en la nube" (nivel máximo: "ambos tipos de componentes desplegados, accesibles y funcionando integrados"). Hoy el backend corre en AWS pero el frontend solo en
`localhost:3000`. Esta spec publica el frontend en AWS.

**Por qué no S3 + CloudFront.** La cuenta de AWS Academy no tiene permiso para CloudFront (`no identity-based policy allows cloudfront:ListDistributions`), y un sitio de S3 solo sirve HTTP, que Cognito rechaza como URL de retorno (solo acepta `https`, salvo `localhost`).

**Diseño.** El frontend se sirve por la misma API Gateway, que ya tiene HTTPS y la dirección `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com`:

- Un contenedor **nginx** en la EC2 del BFF (puerto 80) sirve el resultado de `npm run build`; cualquier ruta devuelve `index.html` (aplicación de una sola página).
- La API Gateway reparte por ruta: `/api/*` sigue yendo al BFF con el JWT Authorizer (y `OPTIONS` sin él), y todo lo demás (`GET /` y `GET /{proxy+}`) va al nginx, **sin** authorizer, porque la página y sus archivos son públicos.
- **Mismo origen:** la aplicación y la API comparten dirección, así que el navegador no necesita CORS entre ellas. `localhost:3000` sigue funcionando para desarrollo (con el CORS del BFF, que no cambia).
- **Cognito**: el App Client agrega `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/` como *callback* y *logout*, y mantiene `http://localhost:3000/`.
- El grupo de seguridad del BFF abre el puerto 80 (la API Gateway no tiene IP fija).
- El proceso queda en un script reproducible (`EP2/despliegue/frontend-nube.ps1`) y documentado en `EP5/despliegue/AWS.md`.

## Riesgo

El nginx queda expuesto en el puerto 80 de la IP del BFF, además de por la API Gateway. Solo sirve archivos estáticos públicos (el resultado del `build`), sin secretos: los `REACT_APP_*` van dentro del paquete del navegador de todos modos.

## Fuera de alcance

- Dominio propio y certificado propio (se usa el dominio de la API Gateway).
- Integración continua (el despliegue es manual, con un script).
- Cambios de diseño del frontend.

## Acceptance Criteria

1. `npm run build` termina sin errores, con las variables `REACT_APP_*` de la cuenta actual.
2. `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/` carga la aplicación sin autenticarse, y una ruta cualquiera (`/algo`) devuelve la aplicación, no un error.
3. `/api/*` sigue funcionando como antes: 401 sin token y con token falso, 200 con un token válido, y el preflight `OPTIONS` responde 200.
4. **Iniciar sesión** lleva al Hosted UI y, tras el login, regresa a esa dirección (sin `redirect_mismatch`) con la sesión iniciada; **cerrar sesión** vuelve a ella.
5. Los tres roles funcionan desde esa dirección: el Cliente pide un servicio, el Operador lo ve y cambia su estado, y el Admin ve la Analítica y la Auditoría.
6. `localhost:3000` sigue funcionando para desarrollo.
7. El procedimiento queda en un script y en `AWS.md`, y la nueva dirección, en `CLAUDE.md`.

## Verificación

| # | AC | Estado |
|---|---|---|
| 1 a 7 | — | ⏳ Pendiente: se hace después del frontend de la Spec 048 |

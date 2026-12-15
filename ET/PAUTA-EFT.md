# Pauta del EFT contra el proyecto

Revisión de los 26 indicadores de la pauta de la Evaluación Final Transversal (Pedidos360, adaptado a Clean&Fresh) con la evidencia de cada uno y qué mostrar en la defensa. Se hizo el 14 y 15 de diciembre de 2026 contra el entorno real de AWS.

**Leyenda:** ✅ cumplido y verificado · 🟡 cumplido pero con algo sin comprobar (se dice qué) · ⏳ pendiente

La **excepción autorizada** por el profesor (todo en AWS, cada recurso de Azure por su equivalente) está en la tabla de [`RESUMEN-ET.md`](RESUMEN-ET.md).

## Dimensión Encargo

| # | Indicador | Estado | Evidencia |
|---|---|---|---|
| 1 | Backend completo, compila y responde a todas las pruebas | ✅ | 8 servicios con **430 pruebas y 0 fallos** (corridas el 15-12): `orders` 82, `catalog` 17, BFF 126, `notificaciones` 58, `reportes` 30, `auditoria` 28, `kafka-admin` 36, `mq-admin` 53. En AWS, `verificar.sh`, `verificar-stock.sh` y `mq/verificar-flujo.sh` en "Todo OK" |
| 2 | Frontend completo y sin errores | 🟡 | `npm run build` con `CI=true` ("Compiled successfully", las advertencias cuentan como error) y 59 pruebas de lógica. **No recorrí todas las vistas en el navegador**: lo hace quien presenta |
| 3 | Frontend integrado con el IDaaS | 🟡 | Authorization Code + PKCE contra el User Pool de Cognito. El autor confirmó el login real en `localhost:3000`; **falta hacerlo desde la dirección de la nube** |
| 4 | Backend valida el JWT y controla el acceso | ✅ | BFF: firma, vigencia, emisor, `token_use`, `client_id` y scope, y `@PreAuthorize` por rol. 401 y 403 probados (`CatalogAdminRoutesTests`, `AdminRoutesTests`, `KafkaAdminRoutesTests`…). En AWS: 401 sin token y con token falso |
| 5 | Backend con base de datos cloud | ✅ | RDS PostgreSQL 16.13 sin acceso público; 5 bases, una por servicio, con su usuario y aislamiento comprobado (`verificar.sh`, apartado 4) |
| 6 | Compose levanta un clúster RabbitMQ | ✅ | `EP2/despliegue/mq/docker-compose.yml`; `verificar-mq.sh` "Todo OK": 2 nodos, 6 espejos sincronizados, enrutamiento. **Debe correrse con `notificaciones` apagado** (si no, lo consume) |
| 7 | Microservicios escriben y leen de las colas | ✅ | `mq/verificar-flujo.sh` "Todo OK": `orders` publica aviso, ticket y boleta; `notificaciones` los consume con ACK manual e idempotencia |
| 8 | Microservicios registran los mensajes de las DLQ | ✅ | Mismo script, apartados 5 y 6: un mensaje venenoso pasa por la DLQ y `notificaciones` lo registra (cola de origen, motivo) |
| 9 | Administrador de RabbitMQ (crear y eliminar colas, exchanges y bindings) | 🟡 | `mq-admin` con 53 pruebas y su script `verificar-admin.sh`; **no se repitió en esta cuenta de AWS** la creación y eliminación desde el administrador |
| 10 | Compose con Zookeeper ×3 y 3 brokers | ✅ | `EP5/despliegue/kafka/`; `verificar-kafka.sh` "Todo OK" el 15-12 (después de reiniciar el laboratorio) |
| 11 | Microservicios producen y consumen en los tópicos | ✅ | `orders` produce, `reportes` y `auditoria` consumen; grupos `Stable` con lag 0; un pedido llega de punta a punta |
| 12 | Administrador de Kafka | 🟡 | `kafka-admin` con 36 pruebas; en AWS se comprobaron el clúster, los tópicos y los grupos. **No se ejercitaron en esta cuenta** crear, modificar y borrar un tópico desde el BFF (sí en local) |

## Dimensión Defensa (lo que hay que mostrar)

| # | Indicador | Estado | Qué mostrar |
|---|---|---|---|
| 13 | Crea una instancia del API Manager en la nube | ✅ | Consola de API Gateway → `cleanfresh-api` (`ldu36ctp17`) |
| 14 | Configurada para llamar a todos los endpoints del backend | ✅ | Rutas → `ANY /api/{proxy+}` al BFF: cubre todos los endpoints (`/api/orders`, `/catalog`, `/reportes`, `/auditoria`, `/kafka`, `/mq`…) |
| 15 | Expuesta al frontend | ✅ | La aplicación se sirve desde la misma API Gateway (`GET /` y `GET /{proxy+}`); el CORS del BFF acepta ese origen y `localhost:3000` (preflight 200; un origen ajeno, 403) |
| 16 | Valida los JWT antes de dar acceso | ✅ | Autorizadores → `cognito` (tipo JWT, emisor del User Pool, audiencia = client id). Sin token y con token falso: **401**; con token válido: 200 (lo demuestra el login real) |
| 17 | Tenant con usuarios en la nube | ✅ | Consola de Cognito → User Pool `cleanfresh-users`: 3 usuarios `CONFIRMED` y 3 grupos (`Admin`, `Operador`, `Cliente`) |
| 18 | Frontend con OAuth 2.0 y OpenID Connect, recibe JWT | 🟡 | Iniciar sesión en vivo; mostrar el JWT en el navegador (claims `cognito:groups`, `client_id`, `token_use`, `scope`). **Falta el login real desde la nube** |
| 19 | Backend y frontend desplegados en la nube | 🟡 | 4 EC2 + RDS + API Gateway; el frontend responde por HTTPS en `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/` (nginx en la EC2 del BFF). Falta recorrerlo con el login real |
| 20 | Dos nodos de RabbitMQ activos | ✅ | Panel `http://3.214.166.58:15672` → Overview: `rabbit@rabbit1` y `rabbit@rabbit2` |
| 21 | Clúster de RabbitMQ funcional | ✅ | Queues → columna Node `rabbit1 +1`; demo del nodo caído (`EP2/demostraciones/RABBITMQ.md`, demo 2) |
| 22 | Tres colas | ✅ | `q.cmd.email`, `q.cmd.kitchen`, `q.cmd.invoice`, cada una con su función en el sistema |
| 23 | DLQ por cola, con redirección demostrada | ✅ | Las tres DLQ; demo 3 de `RABBITMQ.md` (mensaje no procesable → DLQ → registrado) |
| 24 | Exchanges direct y topic | ✅ | `cmd.direct`, `cmd.topic` y `cmd.dead.dlx`; bindings en Exchanges → cada uno |
| 25 | Dos tópicos con 3 particiones y 3 réplicas | ✅ | Kafbat → Topics: `orders.events` y `audit.timeline` (más 3 DLT, todos 3/3) |
| 26 | Kafka-UI con Compose, administrando brokers y tópicos | ✅ | Kafbat UI `http://3.220.33.167:8090` (la imagen es la continuación de Kafka-UI): Brokers, Topics, Messages, Consumers |

## Lo que encontré al revisar y cómo se resolvió

- **`rabbit2` no se reincorporaba al clúster tras reiniciar el laboratorio.** El contenedor aparecía `healthy`, pero `cluster_status` solo veía `rabbit1`, y las colas no tenían espejo. Se arregló con `docker compose restart rabbit2` en la EC2 de RabbitMQ (los 6 espejos quedaron sincronizados). **Después de cada reinicio del laboratorio hay que comprobarlo** antes de la defensa
  (Overview del panel: 2 nodos; o `verificar-mq.sh` con `notificaciones` apagado).
- **`verificar-mq.sh` falla con `notificaciones` encendido** (`cayó en [ninguna]`): no es un defecto, el consumidor se lleva los mensajes de prueba. Se corre con `docker compose stop notificaciones` y se vuelve a encender.
- Las reglas y rutas del caso que faltaban se implementaron (Specs 048 a 051): flujo de estados estricto, stock por sucursal, CRUD de servicios, frontend en la nube y las rutas de ejemplo del caso como alias.

## Diferencias con el caso que conviene tener clara

| El caso dice | El proyecto | Cómo se defiende |
|---|---|---|
| Azure AD, MSAL, Angular 18+, Oracle | Cognito, `oidc-client-ts` (React), PostgreSQL en RDS | Excepción autorizada: todo en AWS. La lógica pedida (IDaaS, JWT, roles, validación de emisor y audiencia) es la misma |
| Rol **Auditor** para la auditoría | La auditoría es del Admin (de solo lectura) | Decisión documentada en `EP5/ARQUITECTURA.md`; la pauta no puntúa el rol |
| Endpoints de ejemplo (`/api/orders/{id}/status`, `/api/catalog/products`, `/api/report/…`, `/api/audit`) | Las rutas propias (`/estado`, `/api/catalog`, `/api/reportes`, `/api/auditoria`, en español) **y también las del caso**, como alias en el BFF (Spec 051) | Resuelto: las dos formas funcionan con los mismos permisos. Los nombres de los campos de las respuestas siguen en español |
| `ms-pedidos360-notify` sin base de datos | `notificaciones` guarda los avisos en PostgreSQL | Necesario para que el Operador y el Cliente vean sus avisos y para registrar las DLQ |
| RabbitMQ y Kafka en máquinas propias | Cada uno en su EC2, pero los dos nodos de RabbitMQ (y los 3 brokers) comparten máquina | Se declara como limitación (`ET/GUIA-DE-ESTUDIO.md`, sección 6) |
| Pantallas `/login`, `/dashboard`, `/orders`… | Una sola página con tarjetas según el rol (diseño *bento*) | La pauta pide "todas las vistas funcionando", no rutas concretas |

## Lo que falta antes de la defensa

1. **Recorrer la aplicación en el navegador desde `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/`** con los tres roles (indicadores 2, 3, 18 y 19): Cliente pide un servicio, Operador cambia estados y ve los cupos, Admin edita el catálogo y ve Analítica y Auditoría.
2. **Ensayar las demostraciones en esta cuenta**: nodo de RabbitMQ caído y DLQ (`RABBITMQ.md`), broker de Kafka caído y DLT (`KAFKA.md`). Están probadas en cuentas anteriores o en local, no en esta.
3. **Comprobar el estado después de reiniciar el laboratorio** (ver arriba) y que las IP permitidas en los grupos de seguridad incluyan la del equipo que presenta.
4. Decidir si se **cierra el registro abierto** ("Sign up") del User Pool. (Los alias de rutas del caso ya están, Spec 051.)

# Clean&Fresh Manager — Contexto del Proyecto

## Descripción General

Sistema de gestión para una cadena de lavanderías llamada **Clean&Fresh**, desarrollado como caso adaptado del caso semestral Pedidos360 para la asignatura **DSY1107 Cloud Native 1** de DuocUC. Trabajo individual, **Evaluación Parcial N°1 (EP1)**.

---

## Stack Tecnológico

| Componente | Tecnología |
|---|---|
| Frontend | React (Create React App, **NO Vite**), JavaScript |
| Autenticación Frontend | `oidc-client-ts` + `react-oidc-context` |
| BFF | Spring Boot 4.1.1, Java 21, Maven |
| Microservicios | Spring Boot 4.1.1, Java 21, Maven |
| IDaaS | AWS Cognito (User Pool) |
| JDK local | Java 21 en `C:\Program Files\Eclipse Adoptium\jdk-21.0.12.101-hotspot` |

> **Historial:** el proyecto arrancó con MSAL + Azure Entra External ID
> (CIAM); se migró a AWS Cognito porque cambió el requisito de la
> pauta. La lógica de roles/guards/interceptor es equivalente, cambian
> el proveedor y algunos nombres de claim (ver más abajo).

---

## AWS Cognito — User Pool

| Dato | Valor |
|---|---|
| Authority (issuer) | `https://cognito-idp.us-east-1.amazonaws.com/us-east-1_eFGKMGDBh` |
| Client ID | `4rh9n3es84q79dispnf8k7ggeo` |
| Dominio (Hosted UI) | `https://cleanfresh-etzmc945.auth.us-east-1.amazoncognito.com` |
| Redirect URI (callback) | `http://localhost:3000/` (con la barra final; el código usa `${origin}/`) |
| Logout URI | `http://localhost:3000` |
| Scope | `openid email profile https://api.cleanfresh.com/access_as_user` |

### Usuarios de prueba

Uno por rol (Admin, Operador, Cliente), como grupos del User Pool
(`cognito:groups`). El User Pool actual (`cleanfresh-users`, App Client `cleanfresh-spa`) se
creó de nuevo al migrar a la cuenta de AWS Academy nueva (diciembre de 2026): el de EP2 ya no
existe. El access token solo trae `username` (un UUID), no el correo.

**Cuentas para revisar la aplicación** (solo de prueba; entran por el Hosted UI de Cognito en
`http://localhost:3000`):

| Rol | Correo | Contraseña |
|---|---|---|
| Admin | `admin@cleanfresh.com` | `CleanFresh2026!` |
| Operador | `operador@cleanfresh.com` | `CleanFresh2026!` |
| Cliente | `cliente@cleanfresh.com` | `CleanFresh2026!` |

> **Ojo:** estas claves son de usuarios de prueba y están a propósito en el repositorio para que
> otra persona pueda revisar el software (excepción a la regla de la Spec 043). El repositorio es
> **público**: al terminar la evaluación hay que cambiar las claves o eliminar el User Pool. No
> reutilizar estas claves en ningún otro sitio.

---

## Repositorios GitHub (usuario: frani3)

| Proyecto | URL |
|---|---|
| Frontend | https://github.com/frani3/cleanfresh-frontend |
| BFF | https://github.com/frani3/ms-cleanfresh-bff |
| MS Orders | https://github.com/frani3/ms-cleanfresh-orders |
| MS Catalog | https://github.com/frani3/ms-cleanfresh-catalog |
| MS Notificaciones (EP2) | https://github.com/frani3/ms-cleanfresh-notificaciones |
| MS Reportes (EP2) | https://github.com/frani3/ms-cleanfresh-reportes |
| MS Auditoría (EP2) | https://github.com/frani3/ms-cleanfresh-auditoria |
| MS Administrador de RabbitMQ (EP2) | https://github.com/frani3/ms-cleanfresh-mq-admin |
| MS Administrador de Kafka (EP5) | https://github.com/frani3/ms-cleanfresh-kafka-admin |

---

## Puertos Locales

| Servicio | Puerto |
|---|---|
| Frontend | http://localhost:3000 |
| BFF | http://localhost:8080 |
| ms-cleanfresh-orders | http://localhost:8081 |
| ms-cleanfresh-catalog | http://localhost:8082 |
| ms-cleanfresh-notificaciones (EP2) | http://localhost:8083 |
| ms-cleanfresh-reportes (EP2) | http://localhost:8084 |
| ms-cleanfresh-auditoria (EP2) | http://localhost:8085 |
| ms-cleanfresh-mq-admin (EP2) | http://localhost:8086 |
| ms-cleanfresh-kafka-admin (EP5) | http://localhost:8087 |
| RabbitMQ (AMQP / panel), clúster local de `EP2/despliegue/mq/` | localhost:5672–5673 / http://localhost:15672–15673 |
| Kafka (3 brokers) y Kafbat UI (antes Kafbat UI), de `EP5/despliegue/kafka/` y `kafka-ui/` | localhost:9092, 9093 y 9094 / http://localhost:8090 |

---

## Despliegue en AWS (EP2, Spec 029)

El entorno de EP1 (3 EC2 + API Gateway) dejó de existir al renovarse el
laboratorio, y en EP2 se recreó con otra arquitectura. **El frontend está desplegado en la nube** (Spec 049): se abre en
`https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/` (nginx en la EC2 del BFF, detrás de la API Gateway, que reparte por ruta);
`localhost:3000` sigue sirviendo para desarrollo. Detalle y verificación en
[`EP2/ARQUITECTURA.md`](EP2/ARQUITECTURA.md) y `EP2/EVIDENCIA-EP2.md`.

| Recurso | Valor |
|---|---|
| EC2 #1 `cleanfresh-bff` (`t3.small`) | **Elastic IP `54.234.252.2`**:8080 (IP fija), BFF en Docker; IP privada `172.31.24.231` |
| EC2 #2 `cleanfresh-ms` (`t3.large`, 20 GB) | **Elastic IP `184.73.111.61`** (solo SSH); IP privada `172.31.21.74`. 7 microservicios con `docker compose` en 8081–8087 (el 8086 es el administrador de RabbitMQ y el 8087 el de Kafka) |
| RDS PostgreSQL 16 `cleanfresh-db` (`db.t3.micro`) | `cleanfresh-db.cfcxeqczwzat.us-east-1.rds.amazonaws.com:5432`, bases `orders_db`, `catalog_db`, `notificaciones_db`, `reportes_db` y `auditoria_db` (se crean con `EP5/despliegue/rds-crear-bases.sh`), un usuario por servicio, sin acceso público |
| EC2 #3 `cleanfresh-mq` (`t3.medium`) | **Elastic IP `3.214.166.58`** (solo SSH y panel); IP privada `172.31.16.16` (la que usan los servicios). Clúster RabbitMQ de dos nodos con `docker compose` en `~/cleanfresh-frontend/EP2/despliegue/mq`: AMQP 5672 y 5673, panel y API de administración 15672 y 15673 (Spec 033). Reemplaza a SQS |
| EC2 #4 `cleanfresh-kafka` (`t3.medium`, 20 GB) | **Elastic IP `3.220.33.167`** (SSH y Kafbat UI en `:8090`, solo desde la IP del autor); IP privada `172.31.16.117` (la que usan los servicios, puertos 9092–9094). Zookeeper ×3 y 3 brokers con `docker compose` en `EP5/despliegue/kafka`, y Kafbat UI en `EP5/despliegue/kafka-ui` (Spec 047) |
| API Gateway (`cleanfresh-api`, HTTP API) | `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com` |
| Ruta `ANY /api/{proxy+}` | → BFF (`http://54.234.252.2:8080/api/{proxy}`), con JWT Authorizer de Cognito (audience = client id) |
| Ruta `OPTIONS /api/{proxy+}` | → BFF, sin authorizer (el preflight no manda token) |
| Rutas `GET /` y `GET /{proxy+}` | → nginx `:80` de la EC2 del BFF (el frontend: el `build` de React, cualquier ruta devuelve `index.html`), sin authorizer porque son archivos públicos. Las crea `EP2/despliegue/frontend-nube.ps1` |

> **Por qué el frontend va por la API Gateway:** la cuenta de Academy no tiene permiso para CloudFront y un sitio de S3 solo sirve HTTP, que Cognito rechaza como URL de retorno (solo acepta `https` y `localhost`).
> El grupo de seguridad del BFF abre el puerto 80 y el App Client de Cognito tiene registrada la dirección de la API Gateway como callback y logout, además de `localhost:3000`.

**IPs al apagar el laboratorio:** las 4 EC2 tienen **Elastic IP**, así que sus IP públicas no
cambian al apagar el laboratorio. La del BFF es la que importa: las integraciones `ANY` y
`OPTIONS` de la API Gateway usan `http://54.234.252.2:8080/{proxy}`. Los servicios se hablan
por las IP privadas. Una Elastic IP sin asociar cobra: **liberar las 4 al terminar la evaluación**.
Al reiniciar, los contenedores arrancan solos (`restart: unless-stopped`).

Grupos de seguridad: `cleanfresh-sg-bff` (8080 y 80 públicos: el 80 sirve el frontend, 22 desde la IP del
autor), `cleanfresh-sg-ms` (8081–8087 solo desde `cleanfresh-sg-bff`; 22 desde la IP del autor), `cleanfresh-sg-rds` (5432 solo desde
`cleanfresh-sg-ms`), `cleanfresh-sg-mq` (5672–5673 y 15672–15673 desde `cleanfresh-sg-ms`; panel y SSH desde la IP del
autor) y `cleanfresh-sg-kafka` (9092–9094 desde `cleanfresh-sg-ms`; 22 y 8090 desde la IP del autor). **Si cambia la IP
pública del autor, hay que actualizar las reglas de SSH, del panel y de Kafbat.**

**Migración de cuenta (diciembre de 2026):** al agotarse el crédito de la cuenta anterior, todo se recreó en otra
cuenta de AWS Academy con AWS CLI (Cognito, grupos de seguridad, RDS, 4 EC2, Elastic IP y API Gateway). Las
llaves SSH son ahora `labsuser.pem` (la llave `vockey` de Academy). Los datos de la cuenta anterior no se migraron.

**CORS**: lo resuelve el propio BFF; no se configura CORS en API Gateway (si se
activa, pisa los headers del BFF y rompe el preflight).

**Después de reiniciar el laboratorio:** el segundo nodo de RabbitMQ (`rabbit2`) puede arrancar sin unirse al clúster (el contenedor sale `healthy`, pero `cluster_status` solo ve `rabbit1` y las colas pierden su espejo). Se arregla con `docker compose restart rabbit2` en la EC2 de RabbitMQ; comprobarlo en el panel (Overview: 2 nodos) antes de una demostración. `mq/verificar-mq.sh` se corre con `notificaciones` apagado (si no, el consumidor se lleva los mensajes de prueba).

**Operación:** el swap de la EC2 #2 es persistente (`/etc/fstab`). Con
`t3.small` los 5 servicios Java dejaron la máquina sin responder tras un
reinicio; por eso es `t3.medium`.

**Costo real:** son recursos reales de AWS con costo — apagar o eliminar las
4 EC2 (con sus Elastic IP), la RDS y la API Gateway después de la evaluación si no se van a usar.

---

## Variables de Entorno

### Frontend (`.env` en raíz del proyecto)
```
REACT_APP_COGNITO_AUTHORITY=https://cognito-idp.us-east-1.amazonaws.com/us-east-1_eFGKMGDBh
REACT_APP_COGNITO_CLIENT_ID=4rh9n3es84q79dispnf8k7ggeo
REACT_APP_COGNITO_DOMAIN=https://cleanfresh-etzmc945.auth.us-east-1.amazoncognito.com
REACT_APP_API_SCOPE=https://api.cleanfresh.com/access_as_user
REACT_APP_BFF_URL=https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/api
```

### BFF (variables de entorno del proceso, no `.env`)
```
COGNITO_ISSUER_URI=https://cognito-idp.us-east-1.amazonaws.com/us-east-1_eFGKMGDBh
COGNITO_CLIENT_ID=4rh9n3es84q79dispnf8k7ggeo
COGNITO_DOMAIN=https://cleanfresh-etzmc945.auth.us-east-1.amazoncognito.com   # opcional: nombre legible del cliente (Spec 032)
CORS_ALLOWED_ORIGINS=http://localhost:3000,https://ldu36ctp17.execute-api.us-east-1.amazonaws.com   # orígenes del navegador (Spec 049); por defecto solo localhost:3000
```

---

## Configuración Frontend (`src/authConfig.js`)

```javascript
import { UserManager } from "oidc-client-ts";

export const cognitoAuthConfig = {
  authority: process.env.REACT_APP_COGNITO_AUTHORITY,
  client_id: process.env.REACT_APP_COGNITO_CLIENT_ID,
  redirect_uri: `${window.location.origin}/`,
  response_type: "code",
  scope: `openid email profile ${process.env.REACT_APP_API_SCOPE}`,
  post_logout_redirect_uri: window.location.origin,
  loadUserInfo: true,
};

export const cognitoDomain = process.env.REACT_APP_COGNITO_DOMAIN;

// Compartida entre el AuthProvider (index.js) y apiService.js (que no
// es un componente y no puede usar el hook useAuth()).
export const userManager = new UserManager(cognitoAuthConfig);
```

> **IMPORTANTE:** el BFF recibe el **access_token** (no el idToken) —
> al revés que con Azure CIAM. Acá sí hay un scope de API custom
> (`https://api.cleanfresh.com/access_as_user`), así que el access
> token es el que corresponde para autorizar llamadas al BFF.
> `apiService.js` usa `user.access_token`.
>
> **Ojo con los claims:** el access token de Cognito **no** trae
> `name`/`email`/`preferred_username` (esos son del idToken) — el
> único identificador de la persona ahí es `username`. El BFF lo usa en
> vez de `preferred_username` (ver `OrderService.java`).

> **Callback:** la app usa `${window.location.origin}/` como `redirect_uri`, así
> que el App Client de Cognito debe tener registrado `http://localhost:3000/`
> (con barra final y `http`). `public/redirect.html` es un resto de EP1: ya no
> se usa y no hace falta registrarlo. Si falta la URL exacta, el Hosted UI
> responde `redirect_mismatch` al pulsar "Iniciar sesión".

---

## Configuración BFF (`src/main/resources/application.yaml`)

```yaml
server:
  port: 8080

spring:
  application:
    name: ms-cleanfresh-bff
  security:
    oauth2:
      resourceserver:
        jwt:
          # Los access tokens de Cognito no traen claim "aud" (a diferencia
          # de Azure) — no se usa "audiences" acá, esa validación la hace
          # CognitoTokenValidator contra "client_id" (ver SecurityConfig).
          issuer-uri: ${COGNITO_ISSUER_URI}

management:
  endpoints:
    web:
      exposure:
        include: health
  endpoint:
    health:
      show-details: never

cognito:
  client-id: ${COGNITO_CLIENT_ID}

microservices:
  orders:
    base-url: http://localhost:8081
  catalog:
    base-url: http://localhost:8082
```

---

## Estructura del BFF (`ms-cleanfresh-bff`)

```
src/main/java/com/cleanfresh/ms_cleanfresh_bff/
├── config/
│   └── SecurityConfig.java        # JWT validation, CORS, stateless, @EnableMethodSecurity
├── controller/
│   ├── HealthController.java      # GET /api/health — requiere token (solo /actuator/health es público)
│   ├── OrderController.java       # GET /api/orders, /api/orders/{id}, /api/orders/estado/{estado}; PUT /api/orders/{numeroOrden}/estado (Admin/Operador, Spec 030)
│   ├── NotificacionController.java # GET /api/notificaciones, POST /api/notificaciones/leidas — filtrados por rol (Spec 030)
│   ├── CatalogController.java     # GET /api/catalog, /api/catalog/{id}, /api/catalog/disponibles
│   ├── ReportesController.java    # GET /api/reportes — solo Admin (EP2, respuesta fija)
│   ├── AuditoriaController.java   # GET /api/auditoria — solo Admin (EP2, respuesta fija)
│   └── MqAdminController.java     # GET/POST/DELETE /api/mq/** — solo Admin; reenvía al administrador de RabbitMQ (:8086) con lista blanca de rutas (Spec 033)
├── service/
│   ├── OrderService.java
│   ├── CatalogService.java
│   ├── NotificacionService.java   # qué avisos ve cada rol (Spec 030)
│   └── AccesoPorRol.java          # rol, username y sucursal en turno (compartido)
├── repository/
│   ├── OrderRepository.java       # RestClient → ms-cleanfresh-orders:8081
│   ├── CatalogRepository.java     # RestClient → ms-cleanfresh-catalog:8082
│   └── NotificacionRepository.java # RestClient → ms-cleanfresh-notificaciones:8083
└── dto/
    ├── OrderResponse.java
    └── ServiceResponse.java
```

### Roles y autorización en el BFF

- Los roles vienen en el claim `cognito:groups` del JWT (grupos del User Pool), con prefijo `ROLE_`
- `SecurityConfig` extrae roles con `JwtGrantedAuthoritiesConverter` usando `setAuthoritiesClaimName("cognito:groups")`
- Los controllers usan `@PreAuthorize("hasAnyRole('Admin','Operador','Cliente')")` según corresponda
- `CognitoTokenValidator` (en `config/`) reemplaza la validación de `audiences` de Azure: chequea `token_use == "access"` y `client_id` contra el de esta app, sobre el `JwtDecoder` custom que registra `SecurityConfig`

---

## Estructura del Frontend (`cleanfresh-frontend`)

```
src/
├── authConfig.js                  # Configuración Cognito + UserManager compartido
├── index.js                       # AuthProvider (react-oidc-context) wrapping App
├── App.jsx                        # AuthGuard -> Navbar + BentoDashboard
├── App.css                        # Estilos globales + bento grid
├── components/
│   ├── AuthGuard.jsx               # Pantalla de login / protección de la app
│   ├── Navbar.jsx                  # Logo, nombre usuario, rol, botón logout
│   ├── NotificationBell.jsx        # Campanita del encabezado: contador de sin leer que lleva al módulo (Specs 030 y 034)
│   ├── NotificationsPanel.jsx      # Módulo de notificaciones: lista, filtro Todas/Sin leer y botón de leído (Spec 034)
│   ├── AnalyticsPanel.jsx          # Pestaña Analítica del Admin: KPIs, lead time, ventas por hora, top servicios (Spec 045)
│   ├── AuditPanel.jsx              # Pestaña Auditoría del Admin: filtros, línea de tiempo paginada e historia de una orden (Spec 045)
│   └── OrderFilters.jsx            # Búsqueda y filtros de órdenes (Spec 031)
├── hooks/
│   ├── useNotifications.js         # Una sola consulta de avisos cada 15 s, compartida por campanita y módulo (Spec 034)
│   └── useOrderFilters.js
├── utils/
│   └── notifications.js            # Lógica pura de los avisos (formato, filtro, destinatario) + notifications.test.js
├── pages/
│   └── BentoDashboard.jsx         # Dashboard bento único con tarjetas por rol
└── services/
    └── apiService.js              # Llamadas al BFF con access_token como Bearer
```

### Diseño actual

El frontend usa un **diseño bento grid** en una sola página. No hay React Router ni sidebar. Según el rol del usuario se muestran diferentes tarjetas:

| Rol | Tarjetas visibles |
|---|---|
| Admin | Estado BFF, KPIs, Órdenes recientes, Notificaciones, Catálogo, **Analítica** y **Auditoría** (las dos con datos reales de Kafka, Spec 045) |
| Operador | KPIs operacionales, Órdenes, Catálogo |
| Cliente | Mis órdenes, Catálogo con botón solicitar, Puntos de fidelidad |

### Lectura de roles

Con `react-oidc-context`, `auth.user` ya refleja el resultado completo
del login/silent renew procesado por `oidc-client-ts` — no hace falta
el workaround que sí necesitaba MSAL (forzar `acquireTokenSilent` tras
cada F5 porque la cuenta cacheada podía traer claims incompletos). Se
lee directo:

```javascript
const auth = useAuth();
const roles = auth.user?.profile?.["cognito:groups"] || [];
const isAdmin = roles.includes("Admin");
```

---

### Avisos por rol (Spec 030)

`orders` publica comandos por RabbitMQ al crear una orden (`ORDEN_CREADA`), al pasar a
`DESPACHADO` (`ORDEN_LISTA`: aviso y boleta) y, desde la Spec 035, en **cada cambio de estado** a ACEPTADO,
EN_PREPARACION, ENTREGADO o CANCELADO (`ORDEN_ESTADO`, aviso solo al Cliente; repetir el estado o volver a CREADO
no avisa) (Spec 033; antes era SQS); `notificaciones` guarda los avisos dirigidos en
su base: el de pedido nuevo va a la **sucursal** de la orden (le llega al Operador
que la tenga en turno) y el de pedido listo al **cliente** dueño (su `username`).
El BFF decide qué ve cada rol (el Cliente solo lo suyo por el `username` del token;
el Operador los de su sucursal en turno; el Admin todos, en solo lectura) y el
frontend los muestra en el **módulo de notificaciones** (Spec 034): una pestaña propia para el
Admin y una tarjeta de ancho completo para el Operador y el Cliente, con filtro Todas/Sin leer y botón
**Marcar leído** por aviso (más "Marcar todas leídas"). Ver un aviso ya no lo marca como leído; la
campanita del encabezado solo muestra el contador y lleva al módulo. El Admin lo ve en solo lectura, con el
destinatario de cada aviso. Para marcar uno: `POST /api/notificaciones/{id}/leida` en el BFF (el destinatario
sale del token; ajeno o inexistente = 404; Admin = 403) → `PUT /api/notificaciones/{id}/leida` en
`notificaciones`. El cambio de estado de una orden se guarda en el backend (`PUT /api/orders/{numeroOrden}/estado`) y el
**flujo es estricto** (Spec 048, ver "Reglas del caso" más abajo). **Actualización automática (Spec 035):** "Tus pedidos" del Cliente se consulta cada
15 s y, tanto en el Cliente como en el Operador, al llegar un aviso nuevo se refrescan las órdenes (el Admin no: sus
órdenes creadas a mano en pantalla se perderían). **Fecha y hora (Spec 036):** `orders` guarda el instante de creación de cada orden nueva (`fecha_hora`, devuelto como
`fechaHora`; las anteriores no lo tienen y se muestran solo con la fecha). "Gestión de órdenes" (Operador) y
"Tus pedidos" (Cliente) muestran fecha y hora y van con el más reciente arriba (`src/utils/orders.js`); el Admin no cambia.
La tabla `notificaciones` es única por `(tipo, numero_orden,
mensaje)`; `MigracionEsquema` quita al arrancar la restricción vieja `(tipo, numero_orden)` de una base existente.

**Nombre legible (Spec 032):** una orden guarda `cliente` (el `username` de Cognito, un UUID, que
dice de quién es) y, aparte, `clienteNombre` (el `name` o el `email` del usuario). El BFF lo pide a
Cognito con el access token del usuario (`/oauth2/userInfo`, usa `COGNITO_DOMAIN`); nunca lo manda el
navegador. Las pantallas y los avisos muestran `clienteNombre` y, si no existe, `cliente`. El
Cliente ahora elige la sucursal en el catálogo y ve qué servicios hay disponibles allí.

---

### Mensajería con RabbitMQ (Spec 033)

Reemplaza a SQS. Clúster de dos nodos (`rabbit1`, `rabbit2`) en su propia EC2, con colas espejadas (política
`ha-all`), 3 colas de comandos (`q.cmd.email`, `q.cmd.kitchen`, `q.cmd.invoice`) cada una con su DLQ, y los exchanges
`cmd.direct` (direct), `cmd.topic` (topic) y `cmd.dead.dlx` (direct). **Topología como la guía del profesor (Spec 037):** colas
sin argumentos, dead-lettering por **políticas** (`policy.email.dlx`, `policy.kitchen.dlx`, `policy.invoice.dlx`; prioridad 1, llevan
también la replicación porque solo rige una política por cola) y 9 bindings (`cmd.topic`: `email.#`, `kitchen.#`, `invoice.#`). **Los servicios se ven por su nombre en la consola de RabbitMQ (Spec 038):**
conexiones `ms-cleanfresh-notificaciones` y `ms-cleanfresh-orders`, y consumidores `ms-cleanfresh-notificaciones.<cola>`. Cada mensaje lleva su **tipo de notificación** como propiedad AMQP `type` (`ORDEN_CREADA`, `ORDEN_LISTA`, `ORDEN_ESTADO`) y las cabeceras
`destinatario` (`SUCURSAL`/`CLIENTE`/`TALLER`) y `estado`, visibles en la consola en Queues → cola → Get messages (Spec 039). La demostración para el
profesor (notificaciones en los dos sentidos y con el servicio caído) es `EP2/despliegue/demo-notificaciones.sh` (`EP2/demostraciones/OPERACION.md` 5.9 y `RABBITMQ.md`). `orders` publica comandos
(`email.send`, `kitchen.ticket`, `invoice.gen`; las órdenes de *Servicio exprés* van por `cmd.topic` con las
variantes `.high`, `.thermal` y `.pdf`) y `notificaciones` los consume con ACK manual, 3 intentos e idempotencia por
`eventId`; lo que falla va a la DLQ y queda registrado (`/api/muertos`). `ms-cleanfresh-mq-admin` crea y elimina
colas, exchanges y bindings, declara la topología base y da métricas con alerta de DLQ; se llega solo por
el BFF (`/api/mq/**`, rol Admin). Archivos y scripts de verificación en `EP2/despliegue/mq/`; detalle en
`EP2/specs/033-spec-rabbitmq.md` y `EP2/ARQUITECTURA.md`. Es opcional en local (`RABBIT_ENABLED=false`).

---

### Eventos y analítica con Kafka (Specs 044 y 045, EP5)

RabbitMQ sigue siendo para **comandos**; **Kafka es para eventos**: hechos que ya ocurrieron y que varios servicios leen a su ritmo. Clúster de **Zookeeper ×3 y 3
brokers** (`EP5/despliegue/kafka/`, con `kafka-init` que crea los tópicos) y **Kafbat UI** en su propio compose (`EP5/despliegue/kafka-ui/`). Tópicos (3 particiones y 3 réplicas,
`min.insync.replicas=2`): `orders.events` (`delete`, 7 días; clave = número de orden), `audit.timeline` (`compact,delete`, 30 días) y un DLT por consumidor
(`orders.events.reportes.DLT`, `orders.events.auditoria.DLT`, `audit.timeline.auditoria.DLT`, 14 días).

- **`orders` produce** (`KAFKA_ENABLED=true`; apagado por defecto): un evento de negocio por cada creación o cambio de estado en `orders.events` (`OrderCreated`, `OrderAccepted`,
  `OrderPreparing`, `OrderDispatched`, `OrderDelivered`, `OrderCancelled`) y un registro de auditoría en `audit.timeline` (quién, qué, cuándo, desde dónde). El envío es asíncrono:
  si Kafka cae, la orden se guarda y responde igual. El BFF le manda quién hizo la acción en las cabeceras `X-Actor` (el `username` del token) y `X-Origen` (la IP).
  `catalog` es de solo lectura y no publica.
- **`reportes` consume** `orders.events` (grupo `reportes-kpis`) y calcula KPIs, ventas por hora, lead time, estados activos y servicios más pedidos (`/api/reportes/**`).
  **`auditoria` consume** `audit.timeline` y `orders.events` (grupo `auditoria-registro`) y guarda la línea de tiempo y la trazabilidad de cada orden (`/api/auditoria/**`, solo lectura).
  Los dos usan PostgreSQL (`reportes_db` y `auditoria_db`), commit manual, idempotencia por `eventId`, validación, reintentos con espera creciente y DLT con el mensaje original y el error.
- **`ms-cleanfresh-kafka-admin`** (:8087, `AdminClient`): crea, lista, describe, modifica y elimina tópicos y sus configuraciones, sube particiones, y lista y describe consumer groups con
  su lag (también resetea offsets); se llega solo por el BFF (`/api/kafka/**`, rol Admin). Su topología base está en su `application.yaml`.
- El BFF republica `/api/reportes/**` y `/api/auditoria/**` como proxies de solo lectura (solo Admin, lista blanca de rutas). El panel Admin tiene las pestañas **Analítica** y **Auditoría**
  con esos datos (`AnalyticsPanel.jsx` y `AuditPanel.jsx`).
- Documentación, evidencia y specs en [`EP5/README.md`](EP5/README.md).

---

## Módulos del Sistema

### Servicios de lavandería (catálogo)
- Lavado y secado — $18.000
- Lavado en seco — $25.000
- Planchado — $9.500
- Lavado de edredones — $32.000
- Servicio exprés — $12.000

### Estados de órdenes
`CREADO → ACEPTADO → EN_PREPARACION → DESPACHADO → ENTREGADO / CANCELADO`

### Reglas del caso (Specs 048 y 050)

- **Flujo estricto:** solo se avanza en orden y se puede **cancelar hasta antes de despachar** (`CREADO`/`ACEPTADO`/`EN_PREPARACION` → `CANCELADO`); `ENTREGADO` y `CANCELADO` son finales. "No se puede despachar sin aceptar":
  cualquier salto que no esté permitido responde **409** con su motivo. Repetir el estado actual es válido y no avisa de nuevo. Lo aplica `orders` (`OrderService.TRANSICIONES`) y la pantalla solo ofrece los siguientes válidos (`src/utils/orders.js`).
- **Stock por sucursal (cupos):** cada servicio tiene cupos por sucursal (tabla `servicio_cupos` en `catalog_db`; 20 por defecto en las sucursales habilitadas). **Aceptar** una orden descuenta 1 (reserva atómica en `catalog`, que `orders`
  llama por la red de Docker con `CATALOG_SERVICE_URL=http://catalog:8082`); sin cupos, 409; **cancelar** una orden que ya lo había descontado lo devuelve; si `catalog` no responde, 503 y la orden no cambia. Crear una orden no exige cupos.
  El Admin fija los cupos (`PUT /api/catalog/{id}/stock`); el Operador y el Cliente los ven. `CATALOG_STOCK_ENABLED=false` apaga el control (desarrollo sin catálogo).
- **CRUD de servicios (Admin):** `POST`, `PUT` y `DELETE /api/catalog` (por el BFF, solo Admin). El Operador solo marca la disponibilidad en su pantalla (Spec 021).
- **Rutas del caso (Spec 051):** el BFF acepta además las de ejemplo del caso del profesor: `PUT /api/orders/{id}/status` (`{"status"}`), `GET /api/orders?status=&from=&to=`, `/api/catalog/products`, `/api/report/kpis` y `top-products`, y `/api/audit`. Mismos permisos que las propias.
- **Cuidado al repetir los scripts de verificación:** cada orden despachada consume un cupo para siempre; por eso `verificar.sh`, `mq/verificar-flujo.sh` y `demo-notificaciones.sh` reponen los cupos de prueba antes de empezar.
  `EP2/despliegue/verificar-stock.sh` demuestra el descuento, el 409, la devolución y el 503.

---

## Comandos para levantar el entorno local

```powershell
# Configurar Java 21 (requerido en TODAS las terminales Java)
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-21.0.12.101-hotspot"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"

# (EP2) orders, catalog y notificaciones necesitan una base PostgreSQL: sin
# DB_URL/DB_USER/DB_PASSWORD no arrancan. Ver el README de cada repo para levantar una
# con Docker (orders_db / catalog_db, un usuario por servicio).
# (EP2) RabbitMQ: orders y notificaciones lo traen apagado (RABBIT_ENABLED=false); para
# activarlo, levantar el clúster local de EP2/despliegue/mq/ (docker compose up -d) y
# definir RABBIT_ENABLED=true, RABBITMQ_ADDRESSES=localhost:5672,localhost:5673,
# RABBITMQ_USER y RABBITMQ_PASSWORD. El administrador (ms-cleanfresh-mq-admin, 8086)
# necesita RABBITMQ_USER y RABBITMQ_PASSWORD.

# Terminal 1 — ms-cleanfresh-orders (puerto 8081)
cd C:\Users\franc\ms-cleanfresh-orders
$env:DB_URL="jdbc:postgresql://localhost:5432/orders_db"
$env:DB_USER="orders_user"; $env:DB_PASSWORD="<clave>"
java -jar target/ms-cleanfresh-orders-0.0.1-SNAPSHOT.jar

# Terminal 2 — ms-cleanfresh-catalog (puerto 8082)
cd C:\Users\franc\ms-cleanfresh-catalog
$env:DB_URL="jdbc:postgresql://localhost:5432/catalog_db"
$env:DB_USER="catalog_user"; $env:DB_PASSWORD="<clave>"
java -jar target/ms-cleanfresh-catalog-0.0.1-SNAPSHOT.jar

# Terminal 3 — BFF (puerto 8080)
cd C:\Users\franc\ms-cleanfresh-bff
$env:COGNITO_ISSUER_URI="https://cognito-idp.us-east-1.amazonaws.com/us-east-1_eFGKMGDBh"
$env:COGNITO_CLIENT_ID="4rh9n3es84q79dispnf8k7ggeo"
java -jar target/ms-cleanfresh-bff-0.0.1-SNAPSHOT.jar

# Terminal 4 — Frontend (puerto 3000)
cd C:\Users\franc\cleanfresh-frontend
npm start

# Si necesitas recompilar algún proyecto Java (Windows):
.\mvnw.cmd clean package -DskipTests
```

---

## Requisitos EP1 — Pauta de Evaluación

> Los títulos de los indicadores ("MSAL"/"BFF") quedaron como los dio
> el profesor originalmente; el mecanismo de auth detrás cambió de
> MSAL/Azure a `react-oidc-context`/Cognito, pero lo que evalúa cada
> punto (login real con IDaaS, roles desde el token, JWT validado en
> el BFF) es lo mismo.

### Indicador 1 — MSAL (60%)

Para nota máxima se requiere:
- ✅ Login y logout funcionando correctamente
- ✅ Token adjuntado en todas las llamadas al backend
- ✅ Roles y scopes leídos correctamente desde los claims del token
- ✅ Guards/protección de vistas según rol
- ✅ Tokens obtenidos para consumir el API Gateway

### Indicador 2 — BFF (40%)

Para nota máxima se requiere:
- ✅ Validar issuer del token correctamente
- ✅ Validar audience del token
- ✅ Verificar firma y vigencia del token
- ✅ Aplicar autorización por rol en los endpoints (`@PreAuthorize`)
- ✅ Responder con códigos de error adecuados (401, 403)

### Requisitos adicionales del profesor (instrucciones específicas EP1)

- ✅ El código del frontend debe estar completo, modular, sin errores de compilación y con vistas funcionales
- ✅ El código de todos los componentes del backend debe compilar, seguir buenas prácticas y responder a pruebas básicas
- ✅ El backend debe corresponder a **varios microservicios** construidos en Java con Spring Boot
- ✅ El frontend debe implementar el flujo de login con IDaaS y utilizar el JWT en las llamadas al backend
- ✅ El backend debe incluir filtros que validen el JWT recibido desde el IDaaS
- ⚠️ La integración del backend con **base de datos cloud** debe estar configurada correctamente mediante entidades, repositorios y propiedades de conexión (**PENDIENTE**)
- ✅ Los archivos `.gitignore` deben estar correctamente configurados para no subir `.env` ni `node_modules`
- ✅ Entrega mediante enlaces de repositorios GitHub a AVA y correo del docente

---

## Arquitectura del Sistema (EP1)

```
Frontend React (localhost:3000)
        |
        | access_token (Bearer)
        v
BFF Spring Boot (localhost:8080)
        |
        |-- valida JWT contra el User Pool de Cognito
        |-- extrae rol del claim "cognito:groups"
        |-- valida token_use=access y client_id (CognitoTokenValidator)
        |-- aplica @PreAuthorize por rol
        |
        |-- RestClient --> ms-cleanfresh-orders (localhost:8081)
        |-- RestClient --> ms-cleanfresh-catalog (localhost:8082)
        |
AWS Cognito (User Pool, Hosted UI)
        |
        |-- emite access_token con claims "cognito:groups", "client_id", "token_use", "username"
        |-- issuer: https://cognito-idp.us-east-1.amazonaws.com/us-east-1_eFGKMGDBh
```

---

## Decisiones técnicas importantes

1. **access_token como Bearer:** a diferencia de Azure CIAM (que no soportaba scopes de API custom, por eso se usaba el idToken), acá sí hay un scope propio (`https://api.cleanfresh.com/access_as_user`), así que el BFF valida el **access_token**. `apiService.js` usa `user.access_token` en vez de `result.idToken`.

2. **Sin claim `aud` en el access token:** Cognito no lo incluye (a diferencia de Azure). El BFF reemplaza esa validación con `CognitoTokenValidator`, que chequea `token_use == "access"` y `client_id` contra el de esta app.

3. **Roles en el token:** los roles llegan como grupos del User Pool, en el claim `cognito:groups`. El BFF los extrae con `JwtGrantedAuthoritiesConverter` y los prefija con `ROLE_` (ej: `ROLE_Admin`).

4. **Identidad limitada en el access token:** el access token no trae `name`/`email`/`preferred_username` (son del idToken) — solo `username`. El BFF usa ese claim donde antes usaba `preferred_username` (mapeo operador→sucursal, autor de un pedido nuevo).

5. **`onSigninCallback` en vez de manejo manual de cuenta activa:** `oidc-client-ts` no tiene el problema de caché que tenía MSAL (cuenta reconstruida con claims incompletos tras F5) — no hace falta el workaround de forzar `acquireTokenSilent` que sí era necesario antes.

6. **Diseño bento grid:** Se eliminó el sidebar y React Router. Toda la interfaz está en un solo `BentoDashboard.jsx` con tarjetas bento según rol.

---

## Documentación por entrega (`EP1/`, `EP2/` y `EP5/`)

La documentación se separa por entrega, en la raíz del repo del frontend
(`CLAUDE.md` y `README.md` se quedan en la raíz: Claude Code carga el primero
automáticamente y el segundo es la portada del repo):

- **`EP1/`** — entrega 1 (cerrada): Cognito + BFF + API Gateway + EC2.
  Incluye `EP1/specs/` (specs/fixes 001–028), `EP1/EVIDENCIA-EP1.md` y las
  explicaciones `EP1/EXPLICACION-*.md`.
- **`EP2/`** — entrega 2: RabbitMQ y despliegue en AWS. El índice
  de todo es [`EP2/README.md`](EP2/README.md) (Spec 043):
  - [`EP2/ARQUITECTURA.md`](EP2/ARQUITECTURA.md) y `EP2/EVIDENCIA-EP2.md`
  - `EP2/demostraciones/`: [`OPERACION.md`](EP2/demostraciones/OPERACION.md) (operar y verificar; antes
    `GUIA-DEMOSTRACION.md`) y [`RABBITMQ.md`](EP2/demostraciones/RABBITMQ.md) (las 3 demos de RabbitMQ)
  - `EP2/despliegue/`: compose, scripts y `mq/` (clúster RabbitMQ)
  - [`EP2/specs/README.md`](EP2/specs/README.md): índice de specs (029 a 043)
- **`EP5/`** — entrega 5 (en curso): **Kafka** para eventos y analítica, además de RabbitMQ (comandos). Índice en
  [`EP5/README.md`](EP5/README.md): `despliegue/kafka/` (Zookeeper ×3 + brokers ×3), `despliegue/kafka-ui/`, `specs/` (044 en adelante)
  y `EVIDENCIA-EP5.md`. Toda documentación nueva de Kafka va acá.
- **`ET/`** — examen transversal: [`GUIA-CONCEPTOS-Y-DEMO.md`](ET/GUIA-CONCEPTOS-Y-DEMO.md) (conceptos en palabras simples, diagramas de RabbitMQ y Kafka, y una guía de comandos para copiar y pegar), [`GUIA-DEFENSA-TECNICA.md`](ET/GUIA-DEFENSA-TECNICA.md)(ET/GUIA-DEFENSA-TECNICA.md) (cómo funciona, cómo se crea y cómo explicar cada indicador de la presentación, con su peso y un guion de video), [`CHECKLIST-REVISION.md`](ET/CHECKLIST-REVISION.md) (qué revisar antes, durante y después de la defensa), [`PAUTA-EFT.md`](ET/PAUTA-EFT.md) (los 26 indicadores de la pauta contra el proyecto, con evidencia y qué mostrar), [`RESUMEN-ET.md`](ET/RESUMEN-ET.md) (resumen de EP1, EP2 y EP5 para el profesor) y
  [`GUIA-DE-ESTUDIO.md`](ET/GUIA-DE-ESTUDIO.md) (conceptos, demostraciones y preguntas de práctica para quien presenta).

**Reglas de la documentación (Spec 043):** los datos que cambian (IP, recursos) se escriben una sola vez, en este
archivo, y los demás documentos lo enlazan; ningún archivo del repo lleva contraseñas ni tokens; los otros 7 repos
(BFF y microservicios) tienen un `CLAUDE.md` **corto** con lo propio del servicio y un enlace a este, así que ya no hay que
sincronizar copias de este archivo.

Los cambios funcionales se documentan con metodología Spec-Driven
Development manual (índice en [`EP1/specs/README.md`](EP1/specs/README.md)):
cada ítem tiene su spec o fix con Acceptance Criteria, numerados de forma
única sin importar el tipo. La numeración **continúa** en EP2 (029, 030, ...)
para que "Spec NNN" siga siendo inequívoco entre entregas. Ver el índice antes
de tocar algo ya resuelto.

---

## Pendientes

- [x] **Spec 047 (Kafka en AWS) y migración de cuenta:** todo el entorno se recreó en la cuenta de Academy nueva y quedó verificado con `verificar-kafka.sh` (clúster y
  `--solo-apps`), `mq/verificar-mq.sh` y `verificar.sh` (todos `Todo OK`); la API Gateway responde 401 sin token y 200 en el preflight. Falta anotar la evidencia de esta cuenta en `EP5/EVIDENCIA-EP5.md`.
- [ ] **Specs 048, 049 y 050 (EFT):** implementadas y verificadas en AWS por HTTP y con los scripts (`verificar.sh`, `verificar-stock.sh` y `mq/verificar-flujo.sh` en "Todo OK"); falta **hacer el login real desde `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/`**
  con los tres roles y ver en el navegador los estados válidos, el stock y el CRUD de servicios (índice en [`ET/specs/README.md`](ET/specs/README.md)).
- [ ] **Migración de cuenta:** el frontend ya inicia sesión y funciona contra la API Gateway nueva (confirmado por el autor); sin repetir todavía en esta cuenta: el recorrido por rol con captura (Analítica y Auditoría del Admin), `mq/verificar-flujo.sh`, `demo-notificaciones.sh`,
  la prueba con Kafka apagado (`KAFKA_ENABLED=false`) y la caída de un broker y el DLT desde Kafbat.
- [ ] **Spec 033 (RabbitMQ):** falta probar el 403 de `/api/mq/**` con el rol Cliente (solo se probó Operador, y
  Admin con 200) y repetir en AWS la creación/eliminación de colas desde el administrador (se verificó contra el
  clúster local). La DLQ de `q.cmd.invoice` solo se probó en vivo en local.

- [x] Conectar microservicios a **base de datos cloud** con entidades JPA y repositorios Spring Data — hecho en EP2 (Spec 029): `orders` y `catalog` sobre PostgreSQL en RDS, verificado en vivo
- [x] Migración a Cognito probada en vivo (Fix 027) — login, interceptor y creación de pedidos por Cliente confirmados funcionando; se corrigieron 3 problemas reales en el proceso (typo de `.env`, jar del BFF desactualizado, mismatch `username`/email en "Tus pedidos") y se agregó validación de `scope` en `CognitoTokenValidator`
- [ ] **Al terminar la evaluación:** liberar las 4 Elastic IP (`54.234.252.2`, `184.73.111.61`, `3.214.166.58` y `3.220.33.167`), apagar o eliminar las 4 EC2, la RDS y la API Gateway (cobran mientras existan), y cambiar las claves de las cuentas de prueba o eliminar el User Pool (el repositorio es público)
- [ ] El mapa `SUCURSAL_POR_OPERADOR` en `OrderService.java` (BFF) sigue con el valor viejo de Azure (`operador@cleanfreshchain.onmicrosoft.com`), así que no coincide con el `username` (UUID) del Operador de Cognito. No bloquea nada: el Operador filtra por su selector "Sucursal en turno" (`?sucursal=`), y el mapa solo es un respaldo
- [x] Grupos de Cognito `Admin`/`Operador`/`Cliente` confirmados en vivo en EP2: el Admin ve Reportería/Auditoría y recibe 200 en `/api/reportes` y `/api/auditoria`; el Operador recibe 403 en ambas
- [ ] **Seguridad:** `GET /api/orders` devuelve todas las órdenes a un Cliente; hoy es la pantalla la que filtra las suyas en el navegador. Debería filtrarse en el BFF por el `username` del token (como ya se hace con los avisos)
- [x] Texto "JWT Azure CIAM" en la tarjeta de estado del panel Admin — corregido a "JWT AWS Cognito" (Spec 045)
- [ ] Verificar el 403 de `/api/reportes` y `/api/auditoria` con el rol Cliente (solo se probó Operador)
- [x] Corregir que al hacer F5 con rol Admin/Operador no muestre vista de Cliente — ya no aplica el workaround original de MSAL; `react-oidc-context` no tiene ese problema de caché
- [x] Mejorar diseño bento: ajustar overflow de tabla de órdenes, max-height del JSON del BFF — resuelto (`overflow-x: auto` + columnas compactas en la tabla, `max-height: 300px` en el bloque de estado del BFF)
- [ ] Ver `EP1/specs/README.md` → "Pendiente de verificación visual" para los ítems de responsive que faltan probar en navegador

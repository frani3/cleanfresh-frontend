# Clean&Fresh: conceptos y demostración paso a paso

Documento de estudio y de apoyo para explicar el proyecto con palabras simples. Tiene dos partes:

- **Parte 1 — Conceptos** (secciones 1 a 6): qué es cada cosa, dónde participa en el proyecto y cómo se integra con lo demás.
- **Parte 2 — Guía práctica** (secciones 7 a 11): cómo levantar todo, entrar a las interfaces y hacer los ejemplos de RabbitMQ y Kafka **copiando y pegando comandos**.

Los valores (IP, cuentas) están en [`../CLAUDE.md`](../CLAUDE.md). Para el detalle técnico de cada indicador de la pauta, ver [`GUIA-DEFENSA-TECNICA.md`](GUIA-DEFENSA-TECNICA.md).

---

# PARTE 1 — CONCEPTOS

## 1. Arquitectura del proyecto

**Clean&Fresh** es un sistema para una cadena de lavanderías: el cliente pide un servicio, el operador de la sucursal lo atiende y el administrador ve reportes y auditoría. Está hecho con **microservicios** desplegados en AWS.

```
                                  ┌─────────────────────────┐
   Usuario ──── login ──────────► │  AWS COGNITO            │   (quién eres y qué rol tienes)
   (navegador)                    │  User Pool + Hosted UI  │
        │                         └────────────┬────────────┘
        │ token (JWT)                          │ claves públicas para validar el token
        ▼                                      ▼
 ┌──────────────────────────────────────────────────────────┐
 │ AWS API GATEWAY  (HTTP API)   https://…execute-api…      │
 │  · /api/*  → valida el JWT → BFF                         │
 │  · /  y archivos → frontend (nginx)                      │
 └───────────────┬─────────────────────────────┬────────────┘
                 │                             │
                 ▼                             ▼
   ┌──────────────────────────┐     ┌────────────────────┐
   │ EC2 #1  BFF  :8080       │     │ nginx :80          │   Frontend React
   │ Spring Boot              │     │ (misma EC2 del BFF)│
   └─────────────┬────────────┘     └────────────────────┘
                 │ red privada
                 ▼
   ┌─────────────────────────────────────────────────────────────┐
   │ EC2 #2  7 microservicios (Docker Compose)                   │
   │  orders:8081  catalog:8082  notificaciones:8083             │
   │  reportes:8084 auditoria:8085 mq-admin:8086 kafka-admin:8087│
   └───────┬──────────────────────┬──────────────────────┬───────┘
           │ SQL                  │ COMANDOS             │ EVENTOS
           ▼                      ▼                      ▼
   ┌───────────────┐   ┌────────────────────┐   ┌──────────────────────┐
   │ AWS RDS       │   │ EC2 #3 RabbitMQ    │   │ EC2 #4 Kafka         │
   │ PostgreSQL 16 │   │ 2 nodos (clúster)  │   │ 3 brokers + 3 ZK     │
   │ 5 bases       │   │ rabbit1, rabbit2   │   │ + Kafbat UI          │
   └───────────────┘   └────────────────────┘   └──────────────────────┘
```

### Componentes, nombre y tecnología

| Componente | Nombre | Tecnología | Dónde / puerto |
|---|---|---|---|
| Frontend | `cleanfresh-frontend` | React 19 (Create React App), `oidc-client-ts`, servido por **nginx** 1.27 | EC2 #1, `:80` (por la API Gateway) |
| Identidad (IDaaS) | User Pool `cleanfresh-users` | **AWS Cognito** (Hosted UI, OAuth 2.0 / OIDC) | AWS |
| API Manager | `cleanfresh-api` | **AWS API Gateway** (HTTP API) con JWT Authorizer | AWS |
| BFF | `ms-cleanfresh-bff` | **Spring Boot 4.1.1**, Java 21, Spring Security | EC2 #1, `:8080` |
| Órdenes | `ms-cleanfresh-orders` | Spring Boot, JPA, Spring AMQP, Spring Kafka | EC2 #2, `:8081` |
| Catálogo | `ms-cleanfresh-catalog` | Spring Boot, JPA (servicios, sucursales, **stock**) | EC2 #2, `:8082` |
| Notificaciones | `ms-cleanfresh-notificaciones` | Spring Boot, consumidor de RabbitMQ | EC2 #2, `:8083` |
| Reportes | `ms-cleanfresh-reportes` | Spring Boot, consumidor de Kafka (KPIs) | EC2 #2, `:8084` |
| Auditoría | `ms-cleanfresh-auditoria` | Spring Boot, consumidor de Kafka (línea de tiempo) | EC2 #2, `:8085` |
| Admin de RabbitMQ | `ms-cleanfresh-mq-admin` | Spring Boot (API de administración de RabbitMQ) | EC2 #2, `:8086` |
| Admin de Kafka | `ms-cleanfresh-kafka-admin` | Spring Boot (`AdminClient` de Kafka) | EC2 #2, `:8087` |
| Base de datos | `cleanfresh-db` | **PostgreSQL 16** en **AWS RDS** (una base y un usuario por servicio) | AWS, `:5432` |
| Mensajería de comandos | RabbitMQ | **RabbitMQ 3.13** con panel de administración, 2 nodos | EC2 #3, `:5672`/`:5673`, panel `:15672` |
| Mensajería de eventos | Kafka | **Apache Kafka 3.6** (imágenes Confluent 7.6.1), 3 brokers + 3 Zookeeper | EC2 #4, `:9092`–`:9094` |
| Interfaz de Kafka | Kafbat UI | **Kafbat UI** v1.0.0 (continuación de Kafka-UI) | EC2 #4, `:8090` |
| Contenedores | — | **Docker** 25 y **Docker Compose** 2.29 sobre **Amazon Linux 2023** | las 4 EC2 |

**La idea en una frase:** el usuario se identifica en Cognito, el API Gateway deja pasar solo a quien trae un token válido, el BFF aplica los permisos por rol y llama a los microservicios; cuando algo ocurre en una orden, `orders` avisa **por dos vías**: a RabbitMQ (*"haz esto"*, un comando) y a Kafka (*"esto pasó"*, un evento).

---

## 2. Cognito

**Qué es, en pocas palabras:** el servicio de AWS que se encarga de **quién eres** (login) y **qué puedes hacer** (rol). La aplicación nunca ve ni guarda una contraseña.

| Concepto | En pocas palabras | Dónde participa en el proyecto |
|---|---|---|
| **IDaaS** (*Identity as a Service*) | Un servicio externo que maneja usuarios, contraseñas y login, en vez de programarlo uno mismo | Cognito es nuestro IDaaS: el frontend lo usa para el inicio de sesión |
| **Tenant** | El "directorio" propio de una organización dentro del servicio de identidad (así se llama en Azure) | En AWS el tenant es el **User Pool**; es nuestro directorio de usuarios |
| **User Pool** | La lista de usuarios de la aplicación, con sus grupos y políticas | `cleanfresh-users`: 3 usuarios (`admin@`, `operador@`, `cliente@cleanfresh.com`) y 3 grupos (`Admin`, `Operador`, `Cliente`). El **grupo es el rol** |
| **Access token** | Un "pase" de acceso que Cognito entrega tras el login; se manda en cada llamada a la API | El frontend lo guarda y lo manda en `Authorization: Bearer …`; el API Gateway y el BFF lo validan |
| **JWT** (*JSON Web Token*) | Formato del token: tres partes (cabecera, datos, **firma**). La firma impide falsificarlo o modificarlo | Dentro van el rol (`cognito:groups`), el usuario (`username`), quién lo emitió (`iss`), para qué app (`client_id`) y cuándo vence (`exp`, 60 min) |

**Cómo se integra con lo demás**
- **Frontend:** redirige a Cognito para el login (flujo *Authorization Code + PKCE*) y lee el rol del token para mostrar la vista de Admin, Operador o Cliente.
- **API Gateway:** su *JWT Authorizer* comprueba la firma, el emisor y la vigencia; sin token válido responde **401** y la petición no pasa.
- **BFF:** vuelve a validar el token y decide permisos por rol (**403** si el rol no alcanza).
- **`orders`:** el BFF le pasa quién hizo la acción (`username` del token) para la auditoría en Kafka.

---

## 3. API Manager (API Gateway)

**Qué es, en palabras simples:** la **puerta de entrada** de toda la API. Todo lo que llega desde internet pasa primero por ahí: ahí se revisa el token y se decide a qué servidor se manda cada petición. Los microservicios no se exponen a internet.

**HTTP API:** es uno de los tipos de API Gateway, la versión simple y barata, con **JWT Authorizer** incorporado. La nuestra es `cleanfresh-api`, con dirección `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com` (HTTPS y certificado ya incluidos).

| Ruta de la API Gateway | A dónde va | ¿Pide token? |
|---|---|---|
| `ANY /api/{proxy+}` | al **BFF** (`http://54.234.252.2:8080/api/…`) | **Sí** (JWT Authorizer) |
| `OPTIONS /api/{proxy+}` | al BFF (consulta previa de CORS) | No |
| `GET /` y `GET /{proxy+}` | al **frontend** (nginx) | No (son archivos públicos) |

`{proxy+}` significa "cualquier cosa que venga después": una sola ruta expone **todos** los endpoints del BFF.

### CORS

- **Qué es:** una regla de seguridad **del navegador**. Una página web solo puede llamar libremente a su propio sitio (mismo "origen": protocolo + dominio + puerto). Para llamar a otro origen, ese servidor tiene que **permitirlo expresamente**.
- **Cómo funciona:** antes de una llamada "delicada" (con `Authorization` o JSON), el navegador envía una **pregunta previa**, el *preflight*: una petición `OPTIONS` que dice "¿acepta peticiones del origen X?". Si el servidor responde con las cabeceras `Access-Control-Allow-*` que lo autorizan, el navegador envía la petición real; si no, la bloquea y en la consola aparece el error CORS.
- **Por qué es importante:** impide que **una página maliciosa** en otra pestaña use tu sesión para llamar a la API. Y si está mal configurado, la aplicación "no funciona" aunque el servidor esté bien (el error se ve solo en el navegador).
- **En el proyecto:** el **BFF** lo resuelve, con una lista de orígenes permitidos (`localhost:3000` para desarrollo y la dirección de la API Gateway). La ruta `OPTIONS` va **sin token**, porque el navegador no manda credenciales en el preflight. Además, el frontend se sirve **desde la misma dirección** que la API, así que en producción ni siquiera hay preflight.

### Dónde está el BFF

- **BFF** = *Backend For Frontend*: un servidor propio que atiende solo al frontend; concentra la seguridad y oculta los microservicios.
- Vive en la **EC2 #1** (`cleanfresh-bff`), como contenedor Docker llamado `bff`, en el puerto **8080**, con la IP elástica `54.234.252.2`. La API Gateway le llega por esa IP.
- El BFF habla con los 7 microservicios por la **IP privada** de la EC2 #2 (`172.31.21.74`, puertos 8081–8087), que solo aceptan tráfico de él.

---

## 4. Despliegue en la nube

### Cómo funciona Docker Compose aquí

- **Docker** empaqueta cada programa en un **contenedor** (una caja con el programa y todo lo que necesita). **Docker Compose** es un archivo (`docker-compose.yml`) que **describe varios contenedores juntos**: qué imagen usa cada uno, qué puertos abre, sus variables, sus discos y la red que comparten. Con `docker compose up -d` se levanta todo; con `down` se baja.
- Compose crea una **red privada** entre los contenedores y les pone nombre: un servicio se encuentra por el **nombre del servicio** (por ejemplo `orders` llama a `http://catalog:8082`, y los brokers se ven como `kafka1:29092`).
- Las **variables** (claves, direcciones) vienen del archivo `.env`, que no se sube a GitHub.
- `restart: unless-stopped` hace que los contenedores **arranquen solos** si la máquina se reinicia; los **`healthcheck`** y `depends_on` ordenan el arranque (por ejemplo, un broker espera a que Zookeeper esté sano).
- El caso exige **un compose por máquina**: apps, RabbitMQ y Kafka.

### Dónde está cada cosa

| Máquina (EC2) | Compose / cómo corre | Servicios (contenedores) | Red | Volúmenes (datos que sobreviven) |
|---|---|---|---|---|
| **#1 `cleanfresh-bff`** | Dos contenedores con `docker run` (no compose) | `bff` (`:8080`) y `frontend` (nginx, `:80`) | red por defecto de Docker | `~/frontend-dist` (el `build` de React) y `~/frontend-nginx.conf`, montados en nginx |
| **#2 `cleanfresh-ms`** | `EP2/despliegue/docker-compose.yml` | `orders`, `catalog`, `notificaciones`, `mq-admin`, `reportes`, `auditoria`, `kafka-admin` | `despliegue_default` (los servicios se llaman por nombre) | Ninguno: son servicios sin estado; los datos están en **RDS** |
| **#3 `cleanfresh-mq`** | `EP2/despliegue/mq/docker-compose.yml` | `rabbit1`, `rabbit2`, `mq-init` (carga la topología y termina) | `cleanfresh-mq_default` | `rabbit1-data`, `rabbit2-data` (colas y mensajes) |
| **#4 `cleanfresh-kafka`** | `EP5/despliegue/kafka/docker-compose.yml` | `zk1`, `zk2`, `zk3`, `kafka1`, `kafka2`, `kafka3`, `kafka-init` (crea los tópicos y termina) | `cleanfresh-kafka-net` (nombre fijo) | `zk1-3-data`/`-log`, `kafka1-3-data` (los mensajes) |
| (misma #4) | `EP5/despliegue/kafka-ui/docker-compose.yml` | `kafka-ui` (Kafbat, `:8090`) | se une a `cleanfresh-kafka-net` (red externa) | Ninguno |

Los **puertos** y los **grupos de seguridad** (el firewall de AWS) controlan quién entra: los microservicios solo aceptan al BFF, y RabbitMQ y Kafka solo a los microservicios (más tu IP para administrar).

---

## 5. RabbitMQ

### 5.1 Diagrama dentro del proyecto

```
                          ┌───────────────────────── EC2 #3 · CLÚSTER RABBITMQ ──────────────────────────┐
                          │                                                                               │
 ms-cleanfresh-orders     │  EXCHANGES                      COLAS (con su espejo en el otro nodo)         │      ms-cleanfresh-notificaciones
 (PRODUCTOR)              │                                                                               │      (CONSUMIDOR, ACK manual)
 al crear / cambiar       │  ┌───────────────┐  email.send       ┌──────────────┐  falla 3 veces           │
 estado de una orden      │  │  cmd.direct   │ ───────────────►  │ q.cmd.email  │ ──────────────┐          │      ┌───────────────────────┐
        │                 │  │   (direct)    │  kitchen.ticket   ├──────────────┤               │          │      │ aviso al Operador o   │
        │  publica        │  │ clave exacta  │ ───────────────►  │ q.cmd.kitchen│ ──────────────┤ rechazo  │ ───► │ al Cliente            │
        ├────────────────►│  │               │  invoice.gen      ├──────────────┤               │ (sin     │      │ ticket de taller      │
        │  (con           │  └───────────────┘ ───────────────►  │ q.cmd.invoice│ ──────────────┤ reencolar)│     │ boleta                │
        │   confirmación) │  ┌───────────────┐  email.#          └──────────────┘               ▼          │      └───────────────────────┘
        └────────────────►│  │  cmd.topic    │  kitchen.#                              ┌────────────────┐  │
                          │  │   (topic)     │  invoice.#         (mismas 3 colas)     │ cmd.dead.dlx   │  │      El revisor registra los muertos
                          │  │ por patrón    │ ───────────────►                        │   (direct)     │  │      en la base (/api/muertos)
                          │  └───────────────┘                                         └───────┬────────┘  │
                          │                                                                    ▼           │
                          │                        ┌── DLQ: q.cmd.email.dlq · q.cmd.kitchen.dlq · q.cmd.invoice.dlq ──┐
                          │   NODOS:  rabbit@rabbit1 (:5672, panel :15672)   ⇄   rabbit@rabbit2 (:5673, panel :15673) │
                          └───────────────────────────────────────────────────────────────────────────────────────────┘
                                          ms-cleanfresh-mq-admin (:8086) administra todo esto por la API del panel (solo Admin, vía BFF)
```

### 5.2 Cómo funciona y qué componentes usa (paso a paso)

1. Ocurre algo en una orden (se crea, se acepta, se despacha…). Cuando la base ya la guardó, **`orders` publica un mensaje** en un **exchange** con una **clave de enrutamiento** (por ejemplo `email.send`).
2. El exchange mira sus **bindings** (reglas) y **copia el mensaje a la cola que corresponde** (`q.cmd.email`).
3. **`notificaciones` está suscrito** a las tres colas: recibe el mensaje, lo procesa (guarda el aviso, el ticket o la boleta) y **confirma (ACK)**.
4. Si falla 3 veces, el mensaje se **rechaza sin reencolar** y RabbitMQ lo manda a la **DLQ** de esa cola; un revisor lo registra. Así un mensaje malo **no bloquea** al resto.

Componentes importantes: panel de administración (`:15672`), **exchanges** `cmd.direct` / `cmd.topic` / `cmd.dead.dlx`, **colas** y sus **DLQ**, **políticas** (`ha-all` para el espejo y una por cola para la DLQ), contenedor `mq-init` (carga la configuración al arrancar) y `mq-admin` (administra por HTTP).

### 5.3 Conceptos básicos, en palabras simples y cómo se relacionan

| Concepto | En palabras simples | En el proyecto |
|---|---|---|
| **Broker** | El "correo": recibe mensajes y los entrega, sin que quien envía y quien recibe tengan que conocerse ni estar activos a la vez | RabbitMQ |
| **Productor** | Quien **envía** mensajes | `orders` |
| **Consumidor** | Quien **recibe y procesa** mensajes | `notificaciones` |
| **Cola** (*queue*) | La "fila de espera" donde los mensajes esperan su turno | `q.cmd.email`, `q.cmd.kitchen`, `q.cmd.invoice` |
| **Durable** | La cola **sobrevive** a un reinicio del broker (su definición se guarda) | Las 6 colas son durables |
| **Mensaje persistente** | El mensaje se **escribe a disco**, no solo a memoria | Se publican con `delivery_mode = 2` |

**Cómo funcionan juntos:** el productor deja el mensaje en el broker y sigue con lo suyo, sin esperar al consumidor (**desacople**). El broker lo guarda en la cola; como la cola es *durable* y el mensaje *persistente*, **si el broker o el consumidor caen, el mensaje espera** y se entrega cuando el servicio vuelve. El consumidor confirma con un **ACK**; solo entonces el mensaje se borra de la cola.

### 5.4 Nodo, clúster y colas

- **Nodo:** una instancia de RabbitMQ. Aquí hay dos: **`rabbit@rabbit1`** (AMQP `:5672`, panel `:15672`) y **`rabbit@rabbit2`** (AMQP `:5673`, panel `:15673`).
- **Clúster:** los dos nodos **unidos** funcionan como **un solo broker**: comparten la configuración (exchanges, colas, políticas). El contenido de una cola vive en un nodo, y por eso se agrega un **espejo** en el otro (política `ha-all`): si cae un nodo, el otro tiene la copia y **el mensaje no se pierde**. Se unen con la misma "cookie" (secreto compartido) y el comando `join_cluster`.
- **Colas (6 en total):**

| Cola | DLQ asociada |
|---|---|
| `q.cmd.email` | `q.cmd.email.dlq` |
| `q.cmd.kitchen` | `q.cmd.kitchen.dlq` |
| `q.cmd.invoice` | `q.cmd.invoice.dlq` |

### 5.5 Exchanges y *topic*

- Un **exchange** es el **"clasificador de correo"**: el productor no envía a una cola, envía al exchange, y este decide a qué cola(s) va según su tipo y los **bindings**.
- **Direct:** el mensaje va a la cola cuyo binding coincide **exactamente** con la clave. Ejemplo: `email.send` → `q.cmd.email`.
- **Topic:** el binding admite **comodines**: `*` = exactamente una palabra, `#` = cero o más. Ejemplo: el binding `email.#` captura `email.send` **y también** `email.send.high`.

| Exchange | Tipo | Bindings | Se usa para |
|---|---|---|---|
| `cmd.direct` | direct | `email.send`, `kitchen.ticket`, `invoice.gen` | Órdenes normales |
| `cmd.topic` | topic | `email.#`, `kitchen.#`, `invoice.#` | Variantes del servicio exprés: `email.send.high`, `kitchen.ticket.thermal`, `invoice.gen.pdf` |
| `cmd.dead.dlx` | direct | `email.send`, `kitchen.ticket`, `invoice.gen` → su `…dlq` | Destino de los mensajes muertos |

### 5.6 Tipos de mensajes

Todos son **comandos** ("haz esto") con un **sobre común**: `type`, `eventId` (para no procesar dos veces lo mismo), `timestamp`, `traceId`, `correlationId` y `payload` (los datos de la orden).

| Cuándo | Qué publica `orders` | Tipo de notificación (`type`) | Destinatario |
|---|---|---|---|
| Se **crea** una orden | `email.send` y `kitchen.ticket` | `ORDEN_CREADA` | La **sucursal** (aviso al Operador) y el **taller** (ticket) |
| Se **acepta, prepara, entrega o cancela** | `email.send` | `ORDEN_ESTADO` | El **Cliente** dueño de la orden |
| Se **despacha** | `email.send` e `invoice.gen` | `ORDEN_LISTA` | El **Cliente** (aviso) y la **boleta** |

Cada mensaje trae además cabeceras `destinatario` (`SUCURSAL`, `CLIENTE` o `TALLER`) y `estado`. Las órdenes de **Servicio exprés** usan el exchange `topic` con la clave más larga (`.high`, `.thermal`, `.pdf`).

### 5.7 Función de cada cola

| Cola | Para qué sirve | Qué hace `notificaciones` al recibir |
|---|---|---|
| **`q.cmd.email`** | **Avisos** a las personas | Guarda el aviso para el Operador de la sucursal o para el Cliente, que lo ven en el módulo de notificaciones (campanita) |
| **`q.cmd.kitchen`** | **Ticket de taller**: la hoja de trabajo de la sucursal | Registra el ticket de la orden nueva (`/api/tickets`) |
| **`q.cmd.invoice`** | **Boleta** del pedido | Genera y registra la boleta al despachar (`/api/boletas`) |

### 5.8 Cómo se integra con lo demás

- **`orders` → RabbitMQ:** publica **después** de que la orden quedó guardada; si RabbitMQ falla, la orden se guarda igual y el error queda en el log.
- **RabbitMQ → `notificaciones` → PostgreSQL:** los avisos, tickets, boletas y mensajes muertos se guardan en `notificaciones_db`.
- **BFF → `notificaciones`:** el BFF decide qué avisos ve cada rol (Cliente solo los suyos, Operador los de su sucursal, Admin todos).
- **Frontend:** muestra esos avisos y se refresca solo cada 15 segundos.
- **`mq-admin`:** administra exchanges, colas y bindings; se usa solo por el BFF y con rol Admin.

---

## 6. Kafka

### 6.1 Diagrama dentro del proyecto

```
 ms-cleanfresh-orders                         EC2 #4 · CLÚSTER KAFKA (docker compose)
 (PRODUCTOR, asíncrono)                ┌────────────────────────────────────────────────────────────────┐
 tras guardar la orden:                │   ZOOKEEPER (coordina, 3 nodos)        BROKERS (guardan, 3 nodos)│
        │                              │   ┌────┐ ┌────┐ ┌────┐                ┌────────┐ ┌────────┐ ┌────────┐
        │ evento de negocio            │   │zk1 │ │zk2 │ │zk3 │                │ kafka1 │ │ kafka2 │ │ kafka3 │
        ├──────────────────────────────┼──►└────┘ └────┘ └────┘                │ :9092  │ │ :9093  │ │ :9094  │
        │   orders.events              │                                       └────────┘ └────────┘ └────────┘
        │   (clave = n° de orden)      │   TÓPICOS (3 particiones y 3 réplicas cada uno)
        │                              │   ┌─ orders.events  ─ P0 · P1 · P2 ─ cada partición copiada en los 3 brokers
        │ registro de auditoría        │   ├─ audit.timeline ─ P0 · P1 · P2
        └──────────────────────────────┼──►├─ orders.events.reportes.DLT      (mensajes que reportes no pudo procesar)
            audit.timeline             │   ├─ orders.events.auditoria.DLT     (… que auditoria no pudo procesar)
                                       │   └─ audit.timeline.auditoria.DLT
                                       └───────────────┬───────────────────────────────┬────────────────┘
                                                       │ grupo reportes-kpis           │ grupo auditoria-registro
                                                       ▼                               ▼
                                       ms-cleanfresh-reportes                ms-cleanfresh-auditoria
                                       KPIs, ventas por hora,                línea de tiempo y trazabilidad
                                       lead time, top servicios              de cada orden
                                                       │                               │
                                                       └───────► PostgreSQL ◄──────────┘          Kafbat UI (:8090)
                                                          reportes_db / auditoria_db              observa y administra todo
                                                                   │
                                      BFF (solo Admin) ◄───────────┘──► panel Admin: pestañas Analítica y Auditoría
```

### 6.2 Tópico, partición y offset, en palabras simples

| Concepto | En palabras simples | Ejemplo |
|---|---|---|
| **Tópico** | Un "canal" o **diario** donde se anotan eventos del mismo tema, en orden. Lo escrito **no se borra al leerlo**: se conserva el tiempo de retención | `orders.events` (7 días) |
| **Partición** | Una **"hoja" del diario**: el tópico se divide en partes para repartir el trabajo. **Dentro de una partición el orden está garantizado**; entre particiones, no | `orders.events` tiene 3 (P0, P1, P2) |
| **Offset** | El **número de línea** de un evento dentro de su partición (0, 1, 2…). Sirve para saber **por dónde va cada lector** | "el grupo `reportes-kpis` va por el offset 57 de la P1" |

**Diferencia con RabbitMQ:** en una cola el mensaje **desaparece** al confirmarse; en Kafka **queda guardado** y varios lectores independientes (cada uno con su propio offset) pueden leer lo mismo y hasta **releerlo**.

### 6.3 Particiones y orden

- Cada tópico del sistema tiene **3 particiones**: **P0, P1 y P2**.
- **Orden:** Kafka solo garantiza el orden **dentro de una partición**. Para que los eventos de una misma orden se lean en orden, se usa el **número de orden como clave** (`ORD-0007`): la clave siempre cae en la **misma partición**, así `OrderCreated` → `OrderAccepted` → … se leen en esa secuencia.
- Las particiones también permiten **paralelismo**: un grupo puede tener hasta 3 consumidores trabajando a la vez, uno por partición.

| Tópico | Política | Retención | Contenido |
|---|---|---|---|
| `orders.events` | `delete` | 7 días | `OrderCreated`, `OrderAccepted`, `OrderPreparing`, `OrderDispatched`, `OrderDelivered`, `OrderCancelled` |
| `audit.timeline` | `delete` | 30 días | Quién, qué, cuándo y desde dónde (no se compacta: cada clave lleva un `eventId` único y la auditoría conserva todos los registros) |
| `orders.events.reportes.DLT`, `orders.events.auditoria.DLT`, `audit.timeline.auditoria.DLT` | `delete` | 14 días | Mensajes fallidos (ver 6.6) |

### 6.4 Réplicas

- Una **réplica** es una **copia** de una partición en otro broker. Con **factor de replicación 3**, cada partición está en **los 3 brokers**.
- Una de las copias es el **líder** (atiende lecturas y escrituras) y las otras son **seguidores** que lo copian. Las copias al día forman el **ISR** (*réplicas sincronizadas*).
- Regla de seguridad: `min.insync.replicas = 2` con `acks = all` → un evento solo se da por guardado si está en **al menos 2 brokers**. Resultado: **si cae 1 broker no se pierde nada** y el sistema sigue; si cayeran 2, se dejan de aceptar escrituras antes que arriesgar perder datos.

### 6.5 Qué significa "nodo" en Kafka y qué hacen

| Nodo | Cuántos | Qué hace |
|---|---|---|
| **Broker** (`kafka1`, `kafka2`, `kafka3`) | 3 | Es el servidor que **guarda las particiones** y atiende a productores y consumidores. Cada uno es líder de algunas particiones y seguidor de otras |
| **Zookeeper** (`zk1`, `zk2`, `zk3`) | 3 | Es el **coordinador**: lleva la lista de brokers vivos, elige al *controller* y guarda los metadatos del clúster. Son 3 para que haya mayoría si cae uno (en versiones nuevas lo reemplaza KRaft) |

### 6.6 Cómo funcionan los mensajes fallidos

1. Un consumidor (`reportes` o `auditoria`) recibe un evento y **lo valida**.
2. Si el fallo es **pasajero** (por ejemplo, la base no responde un instante), **reintenta** con espera creciente: 0,5 s, 1 s y 2 s.
3. Si el fallo **no se arregla reintentando** (no es JSON, falta un campo, tipo desconocido), no insiste: lo envía directo a su **DLT** (*Dead Letter Topic*), un tópico propio de cada consumidor.
4. En el DLT queda el **mensaje original** más el **error** (clase de la excepción, tópico, partición y offset de origen) en las cabeceras `kafka_dlt-*`.
5. El consumidor **sigue con el siguiente evento**: un mensaje malo no detiene el flujo. Además el administrador de Kafka avisa cuando un DLT tiene mensajes.

**Idempotencia:** cada evento tiene un `eventId`; si llega repetido, se ignora.

### 6.7 Kafbat UI: qué muestra y cómo se configura

- **Qué es:** una página web para **ver y operar** el clúster (es la continuación de Kafka-UI).
- **Qué muestra:**

| Sección | Qué se ve |
|---|---|
| **Dashboard** | El clúster `cleanfresh` en línea, 3 brokers, 65 particiones (5 tópicos × 3 + 50 internas de `__consumer_offsets`) |
| **Brokers** | Los 3 brokers, cuál es el controller y cuántas particiones tiene cada uno |
| **Topics** | Cada tópico con particiones y réplicas; en uno: configuración (retención, política) y estado de las réplicas (líder e ISR); se pueden **crear** y borrar tópicos |
| **Messages** (dentro de un tópico) | Los eventos: clave, partición, offset, cabeceras (`type`, `eventId`, `traceId`) y el JSON; también se puede **producir** un mensaje |
| **Consumers** | Los grupos `reportes-kpis` y `auditoria-registro`, con su estado, sus miembros y el **lag** (eventos pendientes) |

- **Cómo se configura** (archivo `EP5/despliegue/kafka-ui/docker-compose.yml`): un contenedor con la imagen `ghcr.io/kafbat/kafka-ui:v1.0.0`, que se une a la red del clúster y se conecta a los brokers por la dirección **interna**:

```yaml
kafka-ui:
  image: ghcr.io/kafbat/kafka-ui:v1.0.0
  ports: ["8090:8080"]
  networks: [kafka-net]              # la red del clúster (cleanfresh-kafka-net)
  environment:
    KAFKA_CLUSTERS_0_NAME: cleanfresh
    KAFKA_CLUSTERS_0_BOOTSTRAPSERVERS: kafka1:29092,kafka2:29092,kafka3:29092
    AUTH_TYPE: LOGIN_FORM            # entra con usuario y clave
```

### 6.8 Cómo se integra con lo demás

- **`orders` → Kafka:** tras guardar la orden publica el evento y el registro de auditoría, en un hilo aparte: **si Kafka cae, la orden se crea igual** (el evento queda en el log como fallido).
- **Kafka → `reportes` y `auditoria`:** cada uno lee a su ritmo y guarda en su propia base (`reportes_db`, `auditoria_db`).
- **BFF → `reportes` / `auditoria` (solo Admin):** alimentan las pestañas **Analítica** y **Auditoría** del panel.
- **`kafka-admin` + BFF:** crean, modifican y borran tópicos y muestran los consumer groups (solo Admin).
- **Relación con RabbitMQ:** no se reemplazan, se complementan (RabbitMQ = *"haz esto"*, Kafka = *"esto pasó"*); si uno cae, el otro sigue.

---

# PARTE 2 — GUÍA PRÁCTICA (copiar y pegar)

> **Estado de verificación:** los ejemplos 10.1 a 10.4 (RabbitMQ) y 11.1 a 11.6 (Kafka, incluido el broker caído) se ejecutaron en AWS tal como están escritos (16-12-2026) y funcionan. Sin probar de punta a punta: 10.5 (apagar `rabbit1`), la conexión por túnel SSH a las dos interfaces web y los comandos de la sección 7. Si algo falla, copia el mensaje de error. Cada vez que se reinicia el laboratorio conviene repetir el recorrido una vez antes de presentar.

Convenciones: los bloques de código se pegan **tal cual**. Cada paso dice **en qué máquina** se ejecuta y **qué decir**. Para conectarse a una máquina (PowerShell, en tu PC):

```powershell
ssh -i "C:\Users\franc\Downloads\labsuser.pem" ec2-user@<IP>
```

| Máquina | IP | Uso |
|---|---|---|
| **MS** (microservicios) | `184.73.111.61` | Crear órdenes y ver avisos; hablar con RabbitMQ por su API |
| **MQ** (RabbitMQ) | `3.214.166.58` | Inspeccionar el clúster |
| **KAFKA** | `3.220.33.167` | Inspeccionar y probar Kafka |
| **BFF** | `54.234.252.2` | Backend y frontend |

> Si la conexión no entra, tu IP no está permitida en los grupos de seguridad: ejecuta `.\EP2\despliegue\permitir-mi-ip.ps1` (ver la lista de revisión).

## 7. Levantar todo

Con el laboratorio de AWS encendido, **normalmente todo arranca solo** (los contenedores tienen `restart: unless-stopped`). Revisa y, si algo no está, levántalo **en este orden** (cada servicio depende del anterior):

**1) RabbitMQ — máquina MQ**
```bash
cd ~/cleanfresh-frontend/EP2/despliegue/mq
sudo docker compose up -d
sudo docker compose ps          # rabbit1 y rabbit2 en "healthy"
sudo docker compose exec rabbit1 rabbitmqctl cluster_status | grep -A3 "Running Nodes"   # deben salir rabbit1 y rabbit2
```
Si solo aparece `rabbit1`: `sudo docker compose restart rabbit2` y esperar ~75 s (a veces `rabbit2` no se une tras reiniciar el laboratorio).

**2) Kafka y Kafbat — máquina KAFKA**
```bash
cd ~/cleanfresh-frontend/EP5/despliegue/kafka
sudo docker compose up -d
sudo docker compose ps          # 3 zk y 3 kafka en "healthy" (kafka-init termina solo)
cd ../kafka-ui && sudo docker compose up -d
```

**3) Microservicios — máquina MS** (esperar ~90 s: las aplicaciones Java tardan en arrancar)
```bash
cd ~/cleanfresh/cleanfresh-frontend/EP2/despliegue
sudo docker compose up -d
sudo docker compose ps          # los 7 servicios "Up"
```

**4) BFF y frontend — máquina BFF**
```bash
sudo docker start bff frontend
sudo docker ps --format '{{.Names}} {{.Status}}'
curl -s localhost:8080/actuator/health     # {"status":"UP"}
```

**5) Comprobación de punta a punta — máquina MS**
```bash
cd ~/cleanfresh/cleanfresh-frontend/EP2/despliegue
bash verificar.sh        # debe terminar en "Todo OK"
```

## 8. Acceder a la UI de RabbitMQ

- **Dirección:** `http://3.214.166.58:15672` (nodo 1) o `:15673` (nodo 2).
- **Usuario y clave:** están en el `.env` de la máquina MQ. Léelos **antes** de presentar, en privado:
  ```bash
  grep -E '^RABBITMQ_(USER|PASSWORD)=' ~/cleanfresh-frontend/EP2/despliegue/mq/.env
  ```
- Si tu IP no está permitida, un túnel por SSH (deja la terminal abierta y entra a `http://localhost:15682`):
  ```powershell
  ssh -i "C:\Users\franc\Downloads\labsuser.pem" -N -L 15682:localhost:15672 ec2-user@3.214.166.58
  ```
- **Qué mirar:** **Overview** → *Nodes* (los 2 nodos en verde) · **Queues** → las 6 colas, columna *Node* (`rabbit1 +1`: la cola tiene espejo) · **Exchanges** → `cmd.direct`, `cmd.topic`, `cmd.dead.dlx`; dentro de cada uno, **Bindings**.

## 9. Acceder a la UI de Kafka (Kafbat)

- **Dirección:** `http://3.220.33.167:8090`. **Usuario:** `admin`.
- **Clave:** está en el `.env` de la máquina KAFKA; léela en privado:
  ```bash
  grep -E '^KAFKA_UI_(USER|PASSWORD)=' ~/cleanfresh-frontend/EP5/despliegue/kafka-ui/.env
  ```
- Túnel alternativo (entra a `http://localhost:18090`):
  ```powershell
  ssh -i "C:\Users\franc\Downloads\labsuser.pem" -N -L 18090:localhost:8090 ec2-user@3.220.33.167
  ```
- **Qué mirar:** **Dashboard** (clúster en línea, 3 brokers) · **Topics** → `orders.events` → *Overview* (3 particiones, réplicas `1,2,3`), *Messages*, *Settings* · **Consumers** (`reportes-kpis`, `auditoria-registro`, lag 0).

## 10. Ejemplo de RabbitMQ con comandos

Se usan **dos terminales**: **MS** (donde se crean órdenes y se habla con RabbitMQ) y **MQ** (para mirar el clúster).

### 10.0 Preparar la terminal MS (una vez)

```bash
cd ~/cleanfresh/cleanfresh-frontend/EP2/despliegue
set -a; . ./.env; set +a
MQ=http://172.31.16.16:15672/api          # API del panel de RabbitMQ (IP privada de la máquina MQ)
A="-u $RABBITMQ_USER:$RABBITMQ_PASSWORD"  # usuario y clave leídos del .env (no se muestran)
```

### 10.1 Ver el clúster, las colas y los exchanges — terminal MQ

```bash
cd ~/cleanfresh-frontend/EP2/despliegue/mq
sudo docker compose exec rabbit1 rabbitmqctl cluster_status | grep -A3 "Running Nodes"
sudo docker compose exec rabbit1 rabbitmqctl list_queues name messages consumers slave_pids
sudo docker compose exec rabbit1 rabbitmqctl list_exchanges name type | grep cmd
sudo docker compose exec rabbit1 rabbitmqctl list_bindings source_name destination_name routing_key | grep "^cmd"
sudo docker compose exec rabbit1 rabbitmqctl list_policies
```
**Qué decir:** "Dos nodos en el clúster; seis colas, cada una con su espejo (`slave_pids` con `rabbit2`) y un consumidor (`notificaciones`); tres exchanges, dos tipos: `direct` y `topic`; y políticas para el espejo (`ha-all`) y para las DLQ."

### 10.2 Ejemplo 1 — el flujo real: un pedido llega a notificaciones — terminal MS

```bash
# 1) Crear una orden (como si la hiciera el Cliente)
N=$(curl -s -X POST localhost:8081/api/orders -H 'Content-Type: application/json' \
  -d '{"cliente":"demo-profe","servicio":"Planchado","total":9500,"sucursal":"Providencia"}' | grep -o 'ORD-[0-9]*' | head -1)
echo "Orden creada: $N"; sleep 3

# 2) RabbitMQ llevó dos comandos: aviso a la sucursal (q.cmd.email) y ticket de taller (q.cmd.kitchen)
curl -s "localhost:8083/api/notificaciones?sucursal=Providencia" | grep -o "\"mensaje\":\"Nuevo pedido $N[^\"]*"
curl -s localhost:8083/api/tickets | grep -o "\"numeroOrden\":\"$N\"" | head -1

# 3) Avanzar la orden hasta despacharla (el flujo es estricto)
for e in ACEPTADO EN_PREPARACION DESPACHADO; do
  curl -s -o /dev/null -w "$e -> HTTP %{http_code}\n" -X PUT localhost:8081/api/orders/$N/estado \
    -H 'Content-Type: application/json' -d "{\"estado\":\"$e\"}"
done; sleep 3

# 4) Al despachar: aviso al cliente (ORDEN_LISTA) y boleta (q.cmd.invoice)
curl -s "localhost:8083/api/notificaciones?cliente=demo-profe" | grep -o "\"mensaje\":\"Tu pedido $N[^\"]*"
curl -s localhost:8083/api/boletas | grep -o "\"numeroBoleta\":\"[^\"]*\",\"numeroOrden\":\"$N\""
```
> **Ojo con la salida del paso 4:** el Cliente ve **un aviso por cada cambio de estado** (aceptado, en preparación y listo), así que el `grep` imprime tres líneas `Tu pedido …`, no una; la boleta aparece solo al despachar.
**Qué decir:** "`orders` guardó la orden y publicó comandos en RabbitMQ; `notificaciones` los consumió: un aviso al operador y un ticket al crear; y al despachar, un aviso al cliente y una boleta. `orders` no esperó a nadie. (Cada orden aceptada descuenta un cupo de stock.)" Guarda el número `$N` para el ejemplo de Kafka.

### 10.3 Ejemplo 2 — direct vs topic: dónde cae cada mensaje — terminal MS

Primero **se apaga el consumidor** para que los mensajes de prueba se queden en la cola y se puedan ver (si no, `notificaciones` se los lleva al instante):

```bash
sudo docker compose stop notificaciones

publicar() {   # exchange clave
  curl -s $A -X POST $MQ/exchanges/%2F/$1/publish -H 'content-type: application/json' \
   -d "{\"properties\":{\"delivery_mode\":2},\"routing_key\":\"$2\",\"payload\":\"{\\\"prueba\\\":\\\"$2\\\"}\",\"payload_encoding\":\"string\"}"
  echo "   <- exchange $1, clave $2"
}
publicar cmd.direct email.send              # {"routed":true}  -> q.cmd.email
publicar cmd.direct email.send.high         # {"routed":false} -> direct exige la clave EXACTA: no hay binding
publicar cmd.topic  email.send.high         # {"routed":true}  -> topic: el patrón email.# sí la captura
publicar cmd.topic  kitchen.ticket.thermal  # {"routed":true}  -> q.cmd.kitchen
```
Ver dónde cayeron (los contadores del panel tardan ~5 s en actualizarse):
```bash
sleep 6
for q in q.cmd.email q.cmd.kitchen q.cmd.invoice; do echo -n "$q: "; curl -s $A $MQ/queues/%2F/$q | grep -o '"messages":[0-9]*' | head -1; done
curl -s $A -X POST $MQ/queues/%2F/q.cmd.email/get -H 'content-type: application/json' \
  -d '{"count":5,"ackmode":"ack_requeue_true","encoding":"auto"}' | grep -o '"routing_key":"[^"]*"'
```
Dejar todo como estaba:
```bash
for q in q.cmd.email q.cmd.kitchen q.cmd.invoice; do curl -s $A -X DELETE $MQ/queues/%2F/$q/contents; done
sudo docker compose start notificaciones
```
**Qué decir:** "El exchange *direct* solo enruta si la clave coincide exacta: `email.send.high` no tiene binding y no se entrega. El *topic* usa patrones: `email.#` captura también `email.send.high`. Por eso el servicio exprés usa topic." (Mientras `notificaciones` está apagado, los mensajes **esperan** en la cola: es el desacople.)

### 10.4 Ejemplo 3 — un mensaje fallido va a la DLQ — terminal MS

Con `notificaciones` **encendido**, se publica un mensaje que no es JSON válido:
```bash
curl -s $A -X POST $MQ/exchanges/%2F/cmd.direct/publish -H 'content-type: application/json' \
  -d '{"properties":{"delivery_mode":2},"routing_key":"email.send","payload":"esto no es json","payload_encoding":"string"}'
echo
# esperar a que falle 3 veces, pase a la DLQ y lo registre el revisor (hasta ~100 s)
for i in $(seq 1 20); do curl -s localhost:8083/api/muertos | grep -q 'esto no es json' && break; sleep 5; done
curl -s localhost:8083/api/muertos | grep -o '"colaOrigen":"[^"]*","motivo":"[^"]*"' | tail -1
```
**Qué decir:** "El mensaje no se puede procesar: `notificaciones` lo intenta 3 veces y lo **rechaza sin reencolar**; RabbitMQ lo manda por `cmd.dead.dlx` a `q.cmd.email.dlq` y un revisor lo registra con su cola de origen y el motivo (`rejected`). La cola principal sigue libre." En el panel, `q.cmd.email.dlq` muestra 1 mensaje y vuelve a 0 cuando queda registrado.

### 10.5 (Opcional) Ejemplo 4 — cae un nodo y no se pierde nada

Terminal **MS** (apagar el consumidor y crear una orden):
```bash
sudo docker compose stop notificaciones
curl -s -X POST localhost:8081/api/orders -H 'Content-Type: application/json' \
  -d '{"cliente":"demo-nodo","servicio":"Planchado","total":9500,"sucursal":"Providencia"}' | grep -o 'ORD-[0-9]*' | head -1
```
Terminal **MQ** (caer el nodo 1 y ver que `rabbit2` conserva los mensajes):
```bash
cd ~/cleanfresh-frontend/EP2/despliegue/mq
sudo docker compose stop rabbit1
sleep 15
sudo docker compose exec rabbit2 rabbitmqctl list_queues name messages | grep -E "email|kitchen"
sudo docker compose start rabbit1
```
Terminal **MS** (volver a encender el consumidor, que ahora procesa lo que esperaba):
```bash
sudo docker compose start notificaciones
```
**Qué decir:** "Con `rabbit1` caído, `rabbit2` tenía el espejo: los mensajes siguen ahí. Al volver el consumidor, se procesan. Nada se perdió."

## 11. Ejemplo de Kafka con comandos

Todo en la terminal **KAFKA**. Preparación (una vez):
```bash
cd ~/cleanfresh-frontend/EP5/despliegue/kafka
K="sudo docker compose exec -T kafka1"
B=kafka1:29092,kafka2:29092,kafka3:29092
```

### 11.1 Ver los tópicos, sus particiones y réplicas
```bash
$K kafka-topics --bootstrap-server $B --list
$K kafka-topics --bootstrap-server $B --describe --topic orders.events
$K kafka-configs --bootstrap-server $B --describe --entity-type topics --entity-name orders.events
```
**Cómo leer el `--describe`:** `PartitionCount: 3` y `ReplicationFactor: 3`; en cada línea `Partition: N` → `Leader` (el broker líder), `Replicas` (dónde están las 3 copias) e `Isr` (las que están al día: `1,2,3`). Las configuraciones muestran `retention.ms=604800000` (7 días), `cleanup.policy=delete` y `min.insync.replicas=2`.

### 11.2 Ejemplo 1 — eventos con clave: el orden se conserva por orden
Se crea un tópico de prueba, se envían eventos de dos órdenes mezclados y se leen mostrando la partición y el offset:
```bash
$K kafka-topics --bootstrap-server $B --create --topic demo.eventos --partitions 3 --replication-factor 3
printf 'ORD-1:creada\nORD-2:creada\nORD-1:aceptada\nORD-1:despachada\nORD-2:aceptada\n' | \
  $K kafka-console-producer --bootstrap-server $B --topic demo.eventos --property parse.key=true --property key.separator=:
$K kafka-console-consumer --bootstrap-server $B --topic demo.eventos --from-beginning --timeout-ms 8000 \
  --property print.key=true --property print.partition=true --property print.offset=true
```
**Qué decir:** "Cada línea muestra `Partition`, `Offset`, la clave y el evento. Los tres eventos de `ORD-1` están en **la misma partición** con offsets crecientes: la clave garantiza el orden de esa orden. `ORD-2` puede estar en otra. Entre particiones no hay orden garantizado."

Limpiar:
```bash
$K kafka-topics --bootstrap-server $B --delete --topic demo.eventos
```

> **Mensaje que verás:** al final de cada `kafka-console-consumer --timeout-ms` aparece `ERROR Error processing message … TimeoutException … Processed a total of N messages`. Es normal: solo significa que no llegaron más eventos en ese tiempo.
>
> **Actor en auditoría:** al cambiar estados llamando directo a `orders` (como en 10.2) el actor sale `desconocido`; por la aplicación real el BFF manda el `username` del token en `X-Actor`.

### 11.3 Ejemplo 2 — un pedido real genera su evento
Usa el número de orden del ejemplo 1 de RabbitMQ (reemplaza `ORD-0030`):
```bash
N=ORD-0030
$K kafka-console-consumer --bootstrap-server $B --topic orders.events --from-beginning --timeout-ms 10000 \
  --property print.key=true --property print.partition=true --property print.offset=true | grep "$N" | cut -c1-260
$K kafka-console-consumer --bootstrap-server $B --topic audit.timeline --from-beginning --timeout-ms 10000 \
  --property print.key=true --property print.partition=true --property print.offset=true | grep "$N" | cut -c1-260
```
**Qué decir:** "El mismo pedido que viajó por RabbitMQ también publicó **eventos**: uno por cada cambio de estado (`OrderCreated`, `OrderAccepted`, …) en `orders.events`, todos con la clave `$N` y por lo tanto en la misma partición; y en `audit.timeline` los registros de auditoría con quién lo hizo y desde qué IP."

### 11.4 Consumer groups y lag
```bash
$K kafka-consumer-groups --bootstrap-server $B --describe --group reportes-kpis
$K kafka-consumer-groups --bootstrap-server $B --describe --group auditoria-registro
```
**Cómo leerlo:** por partición, `CURRENT-OFFSET` (hasta dónde leyó el grupo), `LOG-END-OFFSET` (el último evento escrito) y **`LAG`** (la diferencia: eventos pendientes). **LAG 0** = al día. Cada grupo lleva su propio avance: por eso `reportes` y `auditoria` leen **los mismos eventos** sin molestarse.

### 11.5 Ejemplo 3 — un mensaje fallido va al DLT
```bash
echo 'ORD-9999:esto no es json' | $K kafka-console-producer --bootstrap-server $B --topic orders.events \
  --property parse.key=true --property key.separator=:
sleep 10
$K kafka-console-consumer --bootstrap-server $B --topic orders.events.reportes.DLT --from-beginning --timeout-ms 8000 \
  --property print.key=true --property print.headers=true | cut -c1-400
```
> La salida es larga (trae el *stacktrace* del error). Para ver solo lo importante, agrega `| grep -a -o 'kafka_dlt-original-topic[^,]*\|kafka_dlt-original-consumer-group[^,	]*'` en vez del `cut`.

**Qué decir:** "Publiqué un evento que no es JSON. `reportes` y `auditoria` no pueden procesarlo y, como reintentar no lo arregla, **cada uno lo manda a su DLT** con el mensaje original y las cabeceras del error (`kafka_dlt-exception-…`, `kafka_dlt-original-topic`, partición y offset). Los pedidos siguientes se procesaron con normalidad." En Kafbat: Topics → `orders.events.reportes.DLT` → Messages. *(El mensaje queda en el DLT 14 días y el administrador de Kafka mostrará una alerta; es esperable.)*

### 11.6 (Opcional) Ejemplo 4 — cae un broker y el sistema sigue
El tópico de prueba se crea **antes** de apagar el broker (crear uno con 3 réplicas exige los 3 brokers):
```bash
$K kafka-topics --bootstrap-server $B --create --topic demo.caida --partitions 3 --replication-factor 3
sudo docker compose stop kafka3
sleep 15
$K kafka-topics --bootstrap-server kafka1:29092,kafka2:29092 --describe --topic demo.caida
echo 'ORD-8888:con-un-broker-caido' | $K kafka-console-producer --bootstrap-server kafka1:29092,kafka2:29092 --topic demo.caida \
  --producer-property acks=all --property parse.key=true --property key.separator=:
$K kafka-console-consumer --bootstrap-server kafka1:29092,kafka2:29092 --topic demo.caida --from-beginning --max-messages 1 --timeout-ms 15000
sudo docker compose start kafka3
```
**Qué mirar:** en el `--describe`, el `Isr` ahora es `1,2` en las particiones y los **líderes pasaron a otro broker**; aun así el mensaje se **publica con `acks=all` y se lee**: un broker caído no detiene el sistema (`min.insync.replicas=2`). Tras `start`, espera ~1 minuto, ejecuta el `--describe` otra vez (`Isr` vuelve a `1,2,3`) y limpia: `$K kafka-topics --bootstrap-server $B --delete --topic demo.caida`.
*(Si prefieres una comprobación automática: `bash verificar-kafka.sh --caida` detiene `kafka3`, publica y lee con `acks=all`, lo vuelve a encender y espera la resincronización.)*

---

# Cómo se conecta todo (resumen para explicar)

| Cuando pasa esto… | …interviene | Y deja como resultado |
|---|---|---|
| El usuario inicia sesión | Cognito (OAuth/OIDC) | Un **JWT** con su rol |
| Llama a la API | API Gateway (valida el JWT) y BFF (valida y aplica el rol) | **401** sin token válido, **403** sin el rol |
| Crea una orden | `orders` + PostgreSQL | La orden guardada |
| Avanza o acepta una orden | `orders` (flujo estricto) + `catalog` (descuenta un **cupo**) | **409** si el salto no es válido o no hay cupos |
| Se guarda un cambio de estado | `orders` → **RabbitMQ** → `notificaciones` | Aviso, ticket o boleta (comando) |
| Se guarda un cambio de estado | `orders` → **Kafka** → `reportes` y `auditoria` | KPIs y línea de tiempo (evento) |
| Un mensaje no se puede procesar | **DLQ** (RabbitMQ) / **DLT** (Kafka) | Apartado y registrado; el flujo sigue |
| El Admin abre Analítica o Auditoría | BFF → `reportes` / `auditoria` | Datos reales calculados desde Kafka |

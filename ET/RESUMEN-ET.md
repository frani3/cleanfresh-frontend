# Clean&Fresh Manager — Resumen para el examen transversal (ET)

Sistema de gestión para una cadena de lavanderías (casos Pedidos360 adaptado), desarrollado en tres entregas que se
fueron apoyando una en otra. Asignatura **DSY1107 Cloud Native 1**, DuocUC. Trabajo individual.

| Entrega | Tema | Qué se agregó |
|---|---|---|
| **EP1** | Identidad y seguridad | Login con **AWS Cognito**, roles, **BFF** que valida el token, **API Gateway** |
| **EP2** | Mensajería de comandos | **RabbitMQ** en clúster de dos nodos, colas con DLQ, exchanges, administrador |
| **EP5** | Eventos y analítica | **Apache Kafka** (3 brokers), reportes y auditoría en tiempo casi real, administrador |

## Equivalencias con el caso (excepción autorizada por el profesor: todo en AWS)

Por no poder usar los recursos de Azure, el profesor autorizó reemplazar cada uno por su equivalente en AWS. La lógica pedida por el caso se mantiene; cambia el proveedor.

| El caso pide | Se usó | Dónde se ve |
|---|---|---|
| Azure AD / Entra External ID (tenant con usuarios) | **AWS Cognito**, User Pool `cleanfresh-users` con usuarios y grupos Admin, Operador y Cliente | Consola de Cognito → Users |
| App Registration `Pedidos360` (clientId, redirectUri, authority) | **App Client** `cleanfresh-spa` (client id, callback `http://localhost:3000/`, authority = issuer del User Pool) | Cognito → App clients |
| MSAL (Angular) con guards por rol | `oidc-client-ts` y `react-oidc-context` (React), con guards por rol leídos de `cognito:groups` | `src/authConfig.js` |
| JWT Authorizer con issuer y audience de Azure | **API Gateway** HTTP API con JWT Authorizer de Cognito: issuer del User Pool y audiencia = client id | API Gateway → Authorizers |
| `oauth2.resourceserver.jwt.issuer-uri` en Spring | Igual, con el issuer del User Pool, más validación de `token_use`, `client_id` y scope | BFF, `SecurityConfig` |
| Base de datos Oracle (OCI) | **PostgreSQL en Amazon RDS**, una base y un usuario por servicio | Consola de RDS |
| Despliegue en EC2 con Docker Compose | Igual: 4 EC2, un compose por máquina (apps, RabbitMQ, Kafka) | Consola de EC2 |

## Arquitectura final

```
Frontend React ──login──► AWS Cognito (User Pool, grupos Admin / Operador / Cliente)
      │  access_token (Bearer)
      ▼
API Gateway (JWT Authorizer) ──► BFF Spring Boot ──► 7 microservicios (Docker, EC2) ──► PostgreSQL (RDS)
                                  valida el token         orders · catalog · notificaciones · reportes
                                  y el rol (401 / 403)    auditoria · mq-admin · kafka-admin
                                                              │
                                  comandos ───────────► RabbitMQ (2 nodos)  ──► notificaciones
                                  eventos  ───────────► Kafka (3 brokers)   ──► reportes y auditoria
```

Cuatro máquinas EC2 (BFF, microservicios, RabbitMQ y Kafka), cada una con su `docker compose`, una base PostgreSQL
(RDS) con una base y un usuario por servicio, y todo detrás de un único punto de entrada.

## EP1 — Cognito y BFF

- **Login y logout reales** con el Hosted UI de Cognito (Authorization Code + PKCE): la aplicación nunca toca una contraseña.
- **Roles** (Admin, Operador, Cliente) como grupos del User Pool; el frontend los lee del token y muestra una vista distinta por rol (guards).
- **Un interceptor** agrega el `access_token` a cada llamada al servidor.
- **El BFF valida el token** antes de hacer nada: emisor (issuer), `token_use = access`, `client_id` de la aplicación, scope `access_as_user`, firma y vigencia. Sin token o con token falso responde **401**; con token válido pero rol insuficiente, **403**, con `@PreAuthorize` por rol.
- Los microservicios solo aceptan tráfico del BFF (reglas de red entre grupos de seguridad).

## EP2 — RabbitMQ

- **Clúster de dos nodos** (`rabbit1` y `rabbit2`) con colas espejadas (política `ha-all`) y panel de administración.
- **Topología:** 3 colas de comandos (`q.cmd.email`, `q.cmd.kitchen`, `q.cmd.invoice`), cada una con su **cola de mensajes muertos (DLQ)**; exchanges `cmd.direct`, `cmd.topic` y `cmd.dead.dlx`; 9 bindings.
- **`orders` produce comandos** (aviso, ticket de taller, boleta) y **`notificaciones` los consume** con confirmación manual (ACK), 3 intentos e idempotencia por `eventId`; lo que falla va a la DLQ y queda registrado.
- **Tres demostraciones:** (1) con `notificaciones` caído el pedido se crea igual y el mensaje espera en la cola; (2) se cae un nodo del clúster con un mensaje dentro y el otro lo conserva; (3) un mensaje no procesable va a la DLQ.
- **Microservicio administrador** (`mq-admin`): crea y elimina colas, exchanges y bindings, y avisa cuando una DLQ no está vacía.
- Los datos pasaron de memoria a **PostgreSQL en RDS**.

## EP5 — Kafka

- **Clúster de Zookeeper ×3 y 3 brokers**, con Kafbat UI para administrarlo. Cada tópico con 3 particiones, 3 réplicas y `min.insync.replicas = 2`.
- **Dos tópicos de negocio:** `orders.events` (cada cambio de una orden; clave = número de orden; retención de 7 días) y `audit.timeline` (quién hizo qué, cuándo y desde dónde; política `compact,delete`, 30 días), más un tópico de mensajes fallidos (DLT) por consumidor.
- **`orders` produce** con DTO tipados, `acks = all` e idempotencia, de forma asíncrona (si Kafka cae, la orden igual se guarda).
- **`reportes` y `auditoria` consumen** con `@KafkaListener`, cada uno en su **consumer group** (`reportes-kpis` y `auditoria-registro`), con confirmación manual, idempotencia, validación, reintentos con espera creciente y DLT.
- **Panel Admin** con pestañas **Analítica** (KPIs, ventas por hora, lead time, servicios más pedidos) y **Auditoría** (línea de tiempo e historia de una orden), con datos reales.
- **Microservicio administrador** (`kafka-admin`): crea, lista, modifica y elimina tópicos y sus configuraciones, sube particiones y muestra los consumer groups con su lag.
- **RabbitMQ no cambió:** RabbitMQ lleva los *comandos* (algo que alguien debe hacer) y Kafka los *eventos* (algo que ya ocurrió y que varios servicios leen a su ritmo).

## Cómo encajan las tres entregas: la vida de un pedido

1. El Cliente inicia sesión con Cognito y pide un servicio; el token viaja en la llamada (**EP1**).
2. API Gateway y el BFF validan el token y el rol; el BFF añade quién es el usuario y su IP y llama a `orders` (**EP1**).
3. `orders` guarda la orden en PostgreSQL y, **ya confirmada la transacción**, publica: comandos en RabbitMQ (aviso a la sucursal, ticket de taller) (**EP2**) y eventos en Kafka (`OrderCreated` y su registro de auditoría) (**EP5**).
4. `notificaciones` avisa al Operador; `reportes` actualiza los KPIs y `auditoria` guarda la trazabilidad; el Admin lo ve en su panel (**EP2** y **EP5**).


## Ajustes por la pauta del EFT (Specs 048 a 050)

Al revisar la pauta del examen contra el sistema se cerraron tres diferencias, ya desplegadas en AWS y verificadas con scripts:

- **Flujo de estados estricto** ("no se puede despachar sin aceptar"): solo se avanza en orden y se puede cancelar hasta antes de despachar; cualquier otro salto responde 409 con su motivo.
- **Stock por sucursal** ("el stock decrece al aceptar un pedido"): cada servicio tiene cupos por sucursal; aceptar descuenta uno (reserva atómica en `catalog`), cancelar una orden aceptada lo devuelve, sin cupos no se acepta (409) y si el catálogo no responde, 503.
  El Admin edita los cupos y el CRUD de servicios se guarda de verdad en el backend.
- **Frontend desplegado en la nube:** la aplicación se abre en `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/` (nginx en la EC2 del BFF, detrás de la misma API Gateway). La cuenta de Academy no permite CloudFront, y Cognito solo acepta
  URL de retorno `https`, así que la API Gateway reparte por ruta: `/api/*` al BFF con el JWT Authorizer y el resto a la aplicación.

## Estado de verificación

- **EP1 y EP2:** verificados en vivo en AWS (evidencia en `EP1/EVIDENCIA-EP1.md` y `EP2/EVIDENCIA-EP2.md`).
- **EP5:** verificado completo en local (`EP5/EVIDENCIA-EP5.md`, secciones 1 a 7). En AWS, tras recrear el entorno en una cuenta nueva, se verificaron el clúster, el administrador, los consumer groups (lag 0), RabbitMQ y el flujo completo de un pedido; **quedan sin repetir en AWS** la caída de un broker y el DLT desde Kafbat (ambos comprobados en local).
- **Specs 048 a 050 (EFT):** backend verificado en AWS con `verificar.sh`, `verificar-stock.sh` y `mq/verificar-flujo.sh` ("Todo OK"); la aplicación responde por HTTPS en la dirección de la API Gateway. **Falta el recorrido en el navegador con el login real de los tres roles.**
- **Limitaciones conocidas** (se explican con honestidad en la guía de estudio): los dos nodos de RabbitMQ y los tres brokers de Kafka corren en una misma EC2 cada uno (no son máquinas distintas), y los eventos que Kafka no recibe mientras está caído no se reenvían después (un patrón *outbox* lo resolvería).

## Dónde está cada cosa

| Qué | Dónde |
|---|---|
| Datos del entorno (IP, Cognito, cuentas de prueba) | [`CLAUDE.md`](../CLAUDE.md) |
| EP1: Cognito y BFF explicados, y su evidencia | [`EP1/`](../EP1/) |
| EP2: arquitectura, demostraciones de RabbitMQ y evidencia | [`EP2/README.md`](../EP2/README.md) |
| EP5: arquitectura, demostraciones de Kafka y evidencia | [`EP5/README.md`](../EP5/README.md) |
| Guía para dominar los conceptos | [`GUIA-DE-ESTUDIO.md`](GUIA-DE-ESTUDIO.md) |

Repositorios: [frontend](https://github.com/frani3/cleanfresh-frontend), [BFF](https://github.com/frani3/ms-cleanfresh-bff), [orders](https://github.com/frani3/ms-cleanfresh-orders),
[catalog](https://github.com/frani3/ms-cleanfresh-catalog), [notificaciones](https://github.com/frani3/ms-cleanfresh-notificaciones), [reportes](https://github.com/frani3/ms-cleanfresh-reportes),
[auditoría](https://github.com/frani3/ms-cleanfresh-auditoria), [administrador de RabbitMQ](https://github.com/frani3/ms-cleanfresh-mq-admin) y [administrador de Kafka](https://github.com/frani3/ms-cleanfresh-kafka-admin).

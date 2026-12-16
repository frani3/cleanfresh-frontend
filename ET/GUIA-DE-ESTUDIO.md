# Guía de estudio del ET — Clean&Fresh Manager

Para quien tiene que **explicar y defender** todo el sistema sin haberlo construido. La idea es que, leyéndola de principio a fin, puedas responder por qué se hizo cada cosa, cómo funciona y qué se demostró en
cada evaluación. Complementa el [resumen para el profesor](RESUMEN-ET.md).

Cada parte sigue el mismo orden: **qué problema resuelve → conceptos → cómo quedó en el proyecto → qué se demostró → preguntas que pueden hacerte**.

## Índice

0. [Lo esencial en 2 minutos](#0-lo-esencial-en-2-minutos)
1. [EP1: Cognito y BFF (identidad y seguridad)](#1-ep1-cognito-y-bff)
2. [EP2: RabbitMQ (comandos)](#2-ep2-rabbitmq)
3. [EP5: Kafka (eventos)](#3-ep5-kafka)
4. [RabbitMQ frente a Kafka](#4-rabbitmq-frente-a-kafka)
5. [La vida de un pedido, de punta a punta](#5-la-vida-de-un-pedido)
6. [Limitaciones que debes conocer (y admitir)](#6-limitaciones-que-debes-conocer)
7. [Demostración en vivo en 10 minutos](#7-demostración-en-vivo-en-10-minutos)
8. [Preguntas de práctica](#8-preguntas-de-práctica)
9. [Glosario](#9-glosario)

---

## 0. Lo esencial en 2 minutos

El sistema tiene **tres capas** que corresponden a las tres evaluaciones:

| Capa | Pregunta que responde | Tecnología | Evaluación |
|---|---|---|---|
| Identidad | ¿Quién eres y qué puedes hacer? | AWS Cognito, JWT, BFF, API Gateway | EP1 |
| Comandos | ¿Qué debe hacerse ahora? (enviar un aviso, imprimir un ticket, generar una boleta) | RabbitMQ | EP2 |
| Eventos | ¿Qué ya ocurrió? (la orden pasó a ACEPTADO) | Kafka | EP5 |

Los datos: **7 microservicios** Java (Spring Boot 4.1.1, Java 21) en contenedores Docker sobre EC2, con **PostgreSQL** en RDS (una base y un usuario por servicio) y un **frontend** React que solo habla con el BFF.

Las cuentas de prueba están en [`CLAUDE.md`](../CLAUDE.md) (sección "Usuarios de prueba"), una por rol.

**Importante para la defensa:** el caso del profesor habla de Azure AD, MSAL Angular y Oracle. El profesor autorizó una excepción: usar **solo recursos de AWS**, reemplazando cada recurso de Azure por su equivalente. La tabla
de equivalencias está en el [resumen](RESUMEN-ET.md#equivalencias-con-el-caso-excepción-autorizada-por-el-profesor-todo-en-aws). Si te preguntan por qué Cognito y no Azure, esa es la respuesta: la lógica es la misma (IDaaS, tokens JWT
firmados, roles en claims, validación de emisor y audiencia); solo cambia el proveedor.

---

## 1. EP1: Cognito y BFF

### Qué problema resuelve

Un sistema con distintos tipos de usuario necesita saber **quién** es cada uno (autenticación) y **qué puede hacer** (autorización). La evaluación pedía delegar el login a un proveedor externo en vez de programar uno casero:
igual que "Iniciar sesión con Google", la aplicación nunca ve la contraseña.

### Conceptos

| Concepto | Qué es, en simple |
|---|---|
| **IDaaS** | Identidad como servicio: un tercero (aquí AWS Cognito) administra usuarios, contraseñas y el login |
| **User Pool** | El "directorio" de usuarios de Cognito (`cleanfresh-users`) |
| **App Client** | La aplicación registrada en Cognito (`cleanfresh-spa`). Es público (SPA, sin *secret*) |
| **Hosted UI** | La pantalla de login que sirve Cognito. Nosotros solo redirigimos a ella |
| **OIDC / OAuth 2.0** | Los estándares detrás del login. OAuth da *autorización* (tokens de acceso); OIDC agrega *identidad* |
| **Authorization Code + PKCE** | El flujo de login para aplicaciones de navegador: el navegador recibe un *código* de un solo uso y lo cambia por tokens; PKCE evita que alguien robe ese código |
| **JWT** | Token con tres partes (cabecera, claims, firma). Cognito lo **firma**: nadie puede inventarlo ni modificarlo sin que se note |
| **Access token vs ID token** | El *ID token* dice quién eres (nombre, correo); el *access token* sirve para **autorizar llamadas** a un servidor. El BFF recibe el **access token** |
| **Claim** | Un dato dentro del token. Importantes aquí: `cognito:groups` (roles), `client_id`, `token_use`, `username` (un UUID, no el correo) y `iss` (emisor) |
| **Scope** | Permiso que el token declara tener. Aquí un scope propio: `https://api.cleanfresh.com/access_as_user` |
| **Issuer (emisor)** | Quién emitió el token (la URL del User Pool). El BFF comprueba que sea **este** Cognito |
| **JWKS** | Las claves públicas de Cognito con las que se verifica la firma |
| **Guard** | En el frontend: proteger qué se muestra según el rol |
| **Interceptor** | Código que agrega el token automáticamente a toda llamada al servidor |
| **BFF** | *Backend For Frontend*: un servidor propio, el único que habla con el navegador. Es el "portero" del sistema |
| **401 vs 403** | **401**: no estás autenticado (sin token, token falso o vencido). **403**: estás autenticado, pero tu rol no alcanza |

### Cómo quedó en el proyecto

**Frontend** (`react-oidc-context` + `oidc-client-ts`):
- "Iniciar sesión" redirige al Hosted UI; al volver, la librería procesa el código y guarda los tokens.
- Los roles se leen directo de `auth.user.profile["cognito:groups"]`; según eso se muestran las tarjetas de Admin, Operador o Cliente.
- Un interceptor de axios agrega `Authorization: Bearer <access_token>` a cada petición.
- El logout borra la sesión local y cierra también la de Cognito.

**BFF** (Spring Boot, Spring Security como *resource server*): antes de mirar qué se pide, valida **seis cosas** del token (en `SecurityConfig` y `CognitoTokenValidator`):
1. **Firma** correcta (con las claves de Cognito).
2. **Vigencia** (no vencido).
3. **Issuer**: lo emitió nuestro User Pool.
4. **`token_use = access`**: no se acepta el ID token.
5. **`client_id`** igual al de nuestra aplicación (Cognito no pone `aud` en el access token, así que esta comprobación reemplaza a la de *audience*).
6. **Scope** `access_as_user`.

Si algo falla: **401**. Si todo pasa, `@PreAuthorize` revisa el rol: un Cliente que intenta algo de Admin recibe **403**.

**API Gateway**: delante del BFF, con un *JWT Authorizer* de Cognito que corta primero las peticiones sin token válido. Las peticiones `OPTIONS` (preflight de CORS) pasan sin authorizer porque el navegador no manda token en ellas; el **CORS lo resuelve el BFF**, no la API Gateway.

**Red**: los microservicios solo aceptan tráfico del BFF (grupos de seguridad). Ellos **no validan el JWT**: confían en el BFF, que es el único punto de autenticación y autorización.

**El BFF también agrega identidad**: al llamar a `orders` envía `X-Actor` (el `username` del token) y `X-Origen` (la IP). El navegador no puede inventarlos; eso hace confiable la auditoría de EP5.

### Qué se demostró

Según la pauta de EP1 (ver [`EP1/EVIDENCIA-EP1.md`](../EP1/EVIDENCIA-EP1.md)):
- **Indicador 1 (60 %)**: login y logout, guards por rol (sin fallos ni al recargar la página), token en cada llamada, tokens para consumir la API Gateway y roles leídos de los claims.
- **Indicador 2 (40 %)**: validación de issuer, audience (client_id), firma y vigencia; autorización por rol con `@PreAuthorize`; y los códigos **401** y **403** correctos.

### Preguntas que pueden hacerte

- *¿Por qué un BFF en vez de que el frontend llame directo a los servicios?* Porque el navegador no es de fiar: cualquiera podría manipular las peticiones. Concentrar la seguridad en un solo punto evita repetirla en cada servicio y oculta los servicios internos.
- *¿Por qué el access token y no el ID token?* El ID token es para que la aplicación sepa quién eres; el access token es el que se usa para autorizar llamadas a una API. Además hay un scope propio de API.
- *¿Por qué Cognito no tiene `aud`?* Su access token no lo incluye; en su lugar trae `client_id`, que el BFF compara con el de la aplicación.
- *¿Qué diferencia hay entre 401 y 403?* Ver el glosario: 401 = no sé quién eres; 403 = sé quién eres y no te toca.
- *¿Pueden falsificar el rol?* No: viene en el token firmado por Cognito, y el grupo lo asigna el administrador del User Pool, no el usuario.
- *¿Qué es PKCE?* Una protección del flujo de código para aplicaciones sin *secret*: el navegador genera un secreto temporal y solo quien lo conoce puede canjear el código por tokens.

---

## 2. EP2: RabbitMQ

### Qué problema resuelve

Cuando se crea un pedido hay que **avisar a la sucursal, imprimir un ticket de taller y (al despachar) generar la boleta**. Si `orders` hiciera todo eso él mismo, estaría **acoplado** a esos servicios: si uno cae, el
pedido falla. Con una cola, `orders` solo deja un mensaje ("avisa a la sucursal") y sigue; quien deba hacerlo lo hará cuando pueda. Es **comunicación asíncrona**.

### Conceptos

| Concepto | Qué es |
|---|---|
| **Broker** | El servidor de mensajería (RabbitMQ) |
| **Productor / Consumidor** | Quien publica un mensaje / quien lo recibe |
| **Cola (queue)** | Donde esperan los mensajes. Aquí: `q.cmd.email`, `q.cmd.kitchen`, `q.cmd.invoice` |
| **Exchange** | El "buzón de entrada": recibe el mensaje y decide a qué cola(s) va. Tipos: **direct** (clave exacta) y **topic** (patrones con `*` y `#`) |
| **Binding** | La regla que une un exchange con una cola, con una clave o patrón |
| **Routing key** | La etiqueta con que se publica el mensaje (`email.send`, `kitchen.ticket`, `invoice.gen`) |
| **ACK / NACK** | Confirmación (manual) de que el mensaje se procesó / de que no se pudo. Sin ACK el mensaje no se da por entregado |
| **DLQ / DLX** | Cola de mensajes muertos / exchange al que va lo que se rechaza: el mensaje no se pierde, queda apartado y registrado |
| **Persistente** | Mensaje guardado en disco (`delivery_mode = 2`); sobrevive a un reinicio |
| **Clúster y cola espejada** | Dos nodos que se replican. Con la política `ha-all`, cada cola está copiada en ambos |
| **Idempotencia** | Procesar el mismo mensaje dos veces no duplica el efecto (aquí, por `eventId`) |
| **Política (policy)** | Configuración que RabbitMQ aplica a colas por nombre. Aquí: espejos y dead-lettering |

**`*` y `#`:** en un exchange *topic*, `*` casa exactamente **una** palabra y `#` casa **cero o más**. Por eso `kitchen.#` casa `kitchen.ticket.thermal`, pero `email.*` no casa `email.send.high`.

### Cómo quedó en el proyecto

```
orders ── publica comandos ──► cmd.direct / cmd.topic ──► q.cmd.email    ┐
 (confirmación del broker,                              q.cmd.kitchen   ├─► notificaciones (3 listeners, ACK manual)
  mensajes persistentes)                                q.cmd.invoice   ┘
                                    rechazo ──► cmd.dead.dlx ──► q.cmd.*.dlq (6 colas en total)
```

- **Topología**: 6 colas (3 flujos, cada uno con su DLQ), 3 exchanges (`cmd.direct`, `cmd.topic`, `cmd.dead.dlx`) y 9 bindings. La topología está definida como en la guía del profesor: colas sin argumentos y dead-letter por **políticas**
  (`policy.email.dlx`, `policy.kitchen.dlx`, `policy.invoice.dlx`).
- **Qué publica `orders`**: al crear una orden, `kitchen.ticket` y `email.send`; al despacharla, `email.send` (aviso al Cliente) e `invoice.gen` (boleta); y desde la Spec 035, un aviso al Cliente en cada cambio de estado.
  Las órdenes de *Servicio exprés* usan `cmd.topic` con variantes (`.high`, `.thermal`, `.pdf`); las demás, `cmd.direct`.
- **Un sobre común** para cada mensaje: `type`, `eventId`, `timestamp`, `traceId`, `correlationId` y `payload`.
- **`notificaciones` consume** con **ACK manual**, **3 intentos** e **idempotencia** por `eventId`. Lo que falla tres veces se rechaza sin reencolar y va a la DLQ por `cmd.dead.dlx`; un revisor lo registra (cuerpo, cola de origen, motivo).
- **Avisos por rol**: el pedido nuevo le llega al Operador de la sucursal; el pedido listo, al Cliente dueño. El Admin ve todo, en solo lectura.
- **`ms-cleanfresh-mq-admin`** (:8086): crea y elimina colas, exchanges y bindings, declara la topología base y mide las colas con alerta de DLQ. Solo se llega por el BFF y con rol Admin.
- **Infraestructura**: clúster de dos nodos (`rabbit1`, `rabbit2`) con Docker Compose en su propia EC2; el mismo compose levanta `mq-init`, que carga la topología.
- **Por qué RabbitMQ y no SQS**: la pauta puntuaba cosas que SQS no da (dos nodos, clúster, exchanges direct y topic, compose).

### Qué se demostró (las tres demos del profesor; ver [`EP2/demostraciones/RABBITMQ.md`](../EP2/demostraciones/RABBITMQ.md))

1. **El servicio de notificaciones cae.** Se detiene `notificaciones`, se hace un pedido: se crea igual, y el mensaje queda en la cola (persistente) hasta que el servicio vuelve. *Desacoplamiento.*
2. **Cae un nodo con un mensaje dentro.** Se detiene `rabbit1`; el espejo en `rabbit2` toma su lugar y el mensaje no se pierde; los servicios se reconectan solos. Al volver `rabbit1`, se resincroniza.
3. **Cola muerta (DLQ).** Un mensaje que no se puede procesar va a su DLQ, con el motivo registrado.

Además: los datos pasaron de **memoria a PostgreSQL en RDS**, y todo corre en **Docker** sobre EC2 con grupos de seguridad.

### Preguntas que pueden hacerte

- *¿Qué es un exchange y para qué sirve?* Recibe los mensajes y los enruta a las colas según sus bindings; así el productor no necesita saber qué colas existen.
- *¿Diferencia entre direct y topic?* Direct: la clave debe coincidir exacta. Topic: la clave se compara con patrones (`*`, `#`).
- *¿Qué pasa si el consumidor falla?* Reintenta hasta 3 veces; si sigue fallando, se rechaza sin reencolar y va a la DLQ. El consumidor no se bloquea.
- *¿Para qué sirve el ACK manual?* Para que el broker solo borre el mensaje cuando el servicio confirmó haberlo procesado; si el servicio cae a la mitad, el mensaje no se pierde.
- *¿Qué garantiza la idempotencia?* Que un mensaje reentregado no cree dos avisos ni dos boletas.
- *¿Cómo se garantiza que no se pierda un mensaje si cae un nodo?* Colas espejadas con `ha-all` y mensajes persistentes.
- *¿Por qué `orders` sigue funcionando si `notificaciones` cae?* Porque no lo llama: deja un mensaje en la cola y continúa.

---

## 3. EP5: Kafka

### Qué problema resuelve

`reportes` y `auditoria` necesitan **toda la historia** de las órdenes, sin molestar a `orders`, y con la posibilidad de **recalcular** si cambia una regla. Una cola de trabajo no sirve: el mensaje desaparece al leerlo.
Kafka **conserva** los eventos (7 días en `orders.events`) y permite que varios servicios los lean, cada uno a su ritmo.

### Conceptos (los de la guía del profesor)

| Concepto | Qué es | En nuestro proyecto |
|---|---|---|
| **Broker** | Servidor que guarda los registros | 3 brokers (`kafka1`, `kafka2`, `kafka3`) |
| **Tópico (topic)** | Registro lógico de eventos | `orders.events`, `audit.timeline` y tres DLT |
| **Partición** | Fragmento ordenado de un tópico, con offsets propios. Kafka garantiza orden **dentro de una partición**, no entre ellas | 3 por tópico |
| **Offset** | Posición de un registro dentro de una partición | |
| **Productor** | Quien envía registros (`KafkaTemplate`) | `orders` (clase `KafkaOrderEventPublisher`) |
| **Consumidor** | Quien lee (`@KafkaListener`) | `reportes` y `auditoria` |
| **Consumer group** | Conjunto de consumidores que se reparten las particiones. Grupos **distintos** leen todos los eventos cada uno | `reportes-kpis` y `auditoria-registro` |
| **Lag** | Cuántos registros le faltan por leer a un grupo (final del log menos su offset confirmado) | Debe estar en 0 |
| **Réplica / ISR** | Copias de cada partición en otros brokers / las que están sincronizadas | 3 réplicas; `min.insync.replicas=2` |
| **`acks=all`** | El productor espera confirmación de todas las réplicas sincronizadas | Con `min.insync.replicas=2` un evento confirmado está en al menos 2 brokers |
| **Retención** | Cuánto tiempo se conserva un registro | 7 días / 30 días |
| **Cleanup policy** | `delete` borra lo viejo; `compact` conserva el último registro por clave | ambos usan `delete` (`compact` no se usa: las claves de `audit.timeline` son únicas) |
| **Rebalanceo** | Reasignar particiones entre los miembros de un grupo cuando alguien entra o sale | Estrategia cooperativa (`CooperativeStickyAssignor`) |
| **Commit manual** | El offset solo avanza después de guardar el evento | |
| **DLT** | Tópico de mensajes fallidos (*Dead Letter Topic*) | Uno por consumidor |
| **Zookeeper** | Servicio que coordina el clúster (en esta versión) | 3 nodos |

**Ideas de la guía del profesor que conviene dominar:**
- Leer un registro **no lo elimina**; en RabbitMQ, tras el ACK, el mensaje suele retirarse.
- `auto-offset-reset=earliest` solo actúa si el grupo **no tiene** offset confirmado; no reinicia la lectura de un grupo que ya avanzó.
- `KafkaTemplate.send()` devuelve un `CompletableFuture`: que la API responda `202 Accepted` solo significa que **se aceptó la solicitud**, no que Kafka haya guardado el registro. Por eso nuestro productor registra el resultado
  del envío (éxito con partición y offset, o error).
- Dentro de un mismo grupo, cada partición la lee **un solo consumidor a la vez**; el número de particiones es el techo de paralelismo del grupo.
- Los grupos **no** garantizan procesamiento exactamente una vez: por eso se usa idempotencia.
- El rebalanceo de consumidores **no** prueba alta disponibilidad del broker; eso lo dan las réplicas.

### Cómo quedó en el proyecto

**Productor (`orders`)**: tras confirmarse la transacción en la base, publica **dos** mensajes con el mismo `traceId`, desde un hilo aparte con cola acotada:
- en `orders.events`: el evento de negocio (`OrderCreated`, `OrderAccepted`, `OrderPreparing`, `OrderDispatched`, `OrderDelivered` u `OrderCancelled`), con la **clave = número de orden**, para que todos los eventos de una orden caigan
  en la **misma partición** y se lean en orden;
- en `audit.timeline`: quién lo hizo, qué, cuándo y desde qué IP (clave `orden:<número>:<eventId>`).

Con **DTO tipados**, serializador JSON de Jackson, `acks=all`, idempotencia del productor, compresión `lz4` y reintentos. **Es asíncrono**: si Kafka cae, la orden se guarda y la respuesta HTTP no se demora; el fallo queda en el log.

**Consumidores**:
- `reportes` (`@KafkaListener` sobre `orders.events`): mantiene el resumen de cada orden y calcula KPIs, ventas por hora, lead time, estados activos y servicios más pedidos.
- `auditoria` (dos `@KafkaListener`, uno por tópico, con una fábrica de contenedores por tópico): guarda la línea de tiempo y los eventos de negocio y los une por `traceId` para reconstruir la historia de una orden.
- **Manejo de errores** de los dos: validación del contrato; *commit manual*; idempotencia por `eventId`; **reintentos con espera creciente** (500 ms, 1 s, 2 s) para los errores pasajeros; y **DLT** con el mensaje original y el error
  para lo que no se arregla reintentando (JSON roto, tipo desconocido, campos faltantes).
- La lógica de negocio está **separada de la infraestructura**: los listeners solo reciben y delegan en servicios.

**Parámetros de los tópicos** (los define `crear-topicos.sh` y el `application.yaml` del administrador, no el código de los servicios): 3 particiones, 3 réplicas, `min.insync.replicas=2`, retención y política según la tabla de arriba.

**Administrador (`ms-cleanfresh-kafka-admin`, :8087)**: usa `AdminClient` para crear, listar, describir, modificar y eliminar tópicos y sus configuraciones, subir particiones, listar y describir consumer groups con su lag y resetear
offsets. Los tópicos base están protegidos (borrarlos exige `force=true`). Solo se llega por el BFF con rol Admin.

**Panel Admin**: pestañas **Analítica** y **Auditoría**, con datos reales de Kafka. La auditoría es de solo lectura.

**Kafbat UI** (la interfaz gráfica para consultar tópicos, mensajes, particiones y grupos): en su propio compose, protegida con usuario y clave y accesible solo desde la IP del autor.

### Qué se demostró (8 demostraciones; ver [`EP5/demostraciones/KAFKA.md`](../EP5/demostraciones/KAFKA.md))

1. **El clúster**: Zookeeper ×3, 3 brokers, tópicos con 3 particiones y 3 réplicas, y su configuración en Kafbat.
2. **Un pedido genera eventos en dos tópicos**: el mensaje aparece en `orders.events` (con clave, partición, cabeceras) y en `audit.timeline`; al cambiar el estado, llega `OrderAccepted` con la **misma clave y la misma partición**.
3. **Reportes y auditoría reales** en el panel Admin.
4. **Consumer groups**: dos grupos estables con lag 0; cada uno recibe todos los eventos.
5. **Cae un broker y el sistema sigue**: se detiene `kafka3`, se elige un nuevo líder, el ISR baja a 2 y aún se puede publicar; al volver se resincroniza.
6. **DLT**: un mensaje que no es JSON va a los DLT de los dos consumidores, y los demás siguen procesándose.
7. **El administrador** de Kafka (crear, modificar y borrar un tópico, y ver los grupos y su lag).
8. **RabbitMQ sigue funcionando igual**: Kafka no lo reemplazó.

### Preguntas que pueden hacerte

- *¿Por qué la clave es el número de orden?* Para que los eventos de una misma orden vayan a la misma partición y se lean en orden.
- *¿Qué pasa si `reportes` se cae un rato?* Su lag crece; los eventos siguen en el log. Cuando vuelve, retoma desde su último offset confirmado, sin reenviar nada.
- *¿Y si un mensaje viene roto?* Va a su DLT con el motivo; el consumo continúa.
- *¿Qué significa `min.insync.replicas=2` con `acks=all`?* Que una escritura solo se confirma si está en al menos 2 brokers. Con 2 brokers caídos se dejan de aceptar escrituras antes que arriesgar perder datos.
- *¿Por qué `audit.timeline` no usa `compact`?* Porque cada clave incluye un `eventId` único (nunca se repite, no habría nada que compactar) y una auditoría debe conservar todos los registros; solo se borra lo viejo a los 30 días (`delete`).
- *¿Qué hace el commit manual?* El offset solo avanza después de guardar el evento; si el servicio cae antes, el evento se vuelve a leer (de ahí la idempotencia).
- *¿Qué ocurre si Kafka está caído cuando se crea una orden?* La orden se guarda y responde bien; el evento se registra como fallido en el log. Es una limitación conocida (ver la sección 6).

---

## 4. RabbitMQ frente a Kafka

| | **RabbitMQ** (comandos) | **Kafka** (eventos) |
|---|---|---|
| Qué viaja | "Envía este aviso": una tarea que alguien debe ejecutar | "La orden pasó a ACEPTADO": un hecho que ya ocurrió |
| Quién lo lee | Un consumidor; tras el ACK el mensaje desaparece | Varios grupos independientes, cada uno con su offset |
| Después de leerlo | Se borra | **Se conserva** (retención): se puede releer |
| Orden | Por cola | Por partición (clave = número de orden) |
| Fallos | Reintentos y DLQ | Reintentos y DLT |
| Alta disponibilidad | Colas espejadas (`ha-all`) en 2 nodos | Réplicas e ISR en 3 brokers |
| Para qué se usa aquí | Notificaciones: aviso, ticket, boleta | Analítica y auditoría |

**Regla para recordar:** RabbitMQ es para *"haz esto"*; Kafka es para *"esto ya pasó"*. Se complementan: `orders` publica en los dos, y **si uno cae, el otro sigue funcionando**, porque cada publicador maneja sus propios errores. Lo que se comprobó en la práctica es una dirección: con Kafka apagado
(`KAFKA_ENABLED=false`), RabbitMQ recibe exactamente los mismos comandos (`EP5/EVIDENCIA-EP5.md`, sección 6); la otra dirección (RabbitMQ caído con Kafka encendido) está garantizada por diseño, pero no se probó por separado.

---

## 5. La vida de un pedido

Ejemplo: el Cliente pide "Lavado en seco" y el Admin lo ve en Analítica.

| # | Qué pasa | Entrega |
|---|---|---|
| 1 | El Cliente inicia sesión en Cognito y pulsa **Solicitar** | EP1 |
| 2 | El navegador manda `POST /api/orders` con el access token | EP1 |
| 3 | API Gateway valida el token con su authorizer y lo envía al BFF | EP1 |
| 4 | El BFF valida firma, issuer, `token_use`, `client_id` y scope; revisa el rol; añade `X-Actor` y `X-Origen` | EP1 |
| 5 | `orders` guarda la orden en PostgreSQL (`orders_db`) y **se confirma la transacción** | EP2 |
| 6 | **Después del commit**, `orders` publica comandos en RabbitMQ (aviso a la sucursal y ticket de taller) | EP2 |
| 7 | `notificaciones` los consume con ACK manual y guarda el aviso; el Operador de la sucursal lo ve | EP2 |
| 8 | Al mismo tiempo, `orders` publica en Kafka: `OrderCreated` en `orders.events` y el registro de auditoría en `audit.timeline` (asíncrono) | EP5 |
| 9 | `reportes` y `auditoria` leen, validan y guardan, y confirman el offset | EP5 |
| 10 | El Admin abre **Analítica** y **Auditoría**: el BFF reenvía a `reportes` y `auditoria` (solo lectura, solo Admin) | EP1 y EP5 |

**Por qué "después del commit":** para no publicar nunca un evento de una orden que no se guardó.

---

## 6. Limitaciones que debes conocer

Conviene decirlas tú antes de que las pregunten; demuestran que entiendes el diseño.

- **Los nodos no están en máquinas distintas.** Los dos nodos de RabbitMQ corren en una misma EC2, y los 3 brokers y los 3 Zookeeper de Kafka, en otra. Protege contra la caída de un *proceso* o un contenedor, no contra la caída de
  la máquina. En producción irían en máquinas (o zonas de disponibilidad) distintas.
- **Colas espejadas están obsoletas en RabbitMQ 3.13** (se retiran en la 4.0), y con dos nodos no sirven las colas *quorum*. Por eso la imagen está fijada en `3.13`.
- **Los eventos que Kafka no recibe no se reenvían.** Si Kafka está caído más allá del plazo del productor (30 s), el evento se registra en el log y se pierde para Kafka (la orden y los comandos de RabbitMQ no se pierden). Un patrón
  *outbox* lo resolvería; queda como mejora.
- **`GET /api/orders` devuelve todas las órdenes** a un Cliente; hoy la pantalla filtra las suyas. Debería filtrarse en el BFF por el `username` del token (como ya se hace con los avisos). Está en los pendientes.
- **Los microservicios confían en el BFF** y no validan el JWT; eso es seguro solo mientras la red impida que alguien más los llame (grupos de seguridad).
- **Sin verificar aún en la cuenta nueva de AWS**: la caída de un broker y el DLT desde Kafbat (sí comprobados en local), y el recorrido completo por rol con capturas. Ver `EP5/EVIDENCIA-EP5.md`, sección 8.
- **Se recreó el entorno en otra cuenta de AWS** (diciembre de 2026) porque se acabó el crédito; los datos de la cuenta anterior no se migraron.

---

## 7. Demostración en vivo en 10 minutos

Prepara antes: las cuatro EC2 y la RDS encendidas, `npm start`, Kafbat abierto y las cuentas de `CLAUDE.md`.

| Min | Qué mostrar | Qué decir |
|---|---|---|
| 0–2 | Login como **Cliente**, pedir un servicio | "Cognito hace el login; el token viaja en cada llamada y el BFF lo valida" |
| 2–3 | Consola del navegador o `curl`: sin token → **401**; con rol insuficiente → **403** | "401 es no autenticado; 403 es sin permiso" |
| 3–5 | Panel de RabbitMQ: mensajes en `q.cmd.email` y `q.cmd.kitchen`; **Get messages** con *requeue true* | "orders publica comandos; notificaciones los consume con ACK manual" |
| 5–6 | Detener `notificaciones` (o un nodo), pedir otro servicio | "El pedido se crea igual; el mensaje espera en la cola" |
| 6–8 | Kafbat: `orders.events` → **Messages** (clave, partición, cabeceras); `audit.timeline` | "Cada cambio de la orden es un evento; la clave mantiene el orden" |
| 8–9 | Kafbat → **Consumers**: dos grupos, lag 0 | "Cada grupo lee todos los eventos a su ritmo" |
| 9–10 | Admin → **Analítica** y **Auditoría** | "Los reportes no consultan a `orders`: salen de los eventos" |

Si hay tiempo: detener `kafka3` y ver que el sistema sigue; y publicar un mensaje malo para ver el DLT. Los pasos exactos están en [`EP2/demostraciones/RABBITMQ.md`](../EP2/demostraciones/RABBITMQ.md) y [`EP5/demostraciones/KAFKA.md`](../EP5/demostraciones/KAFKA.md).

---

## 8. Preguntas de práctica

**Generales**
1. ¿Por qué hay dos sistemas de mensajería? *(Comandos vs eventos; ver la sección 4.)*
2. ¿Qué pasa si Kafka cae? ¿Y si cae RabbitMQ? *(El pedido se crea igual; el otro sistema sigue.)*
3. ¿Qué es cloud native en este proyecto? *(Contenedores, microservicios, servicios administrados —Cognito, RDS, API Gateway—, configuración por variables de entorno, reinicio automático.)*
4. ¿Por qué una base por servicio? *(Aislamiento: cada servicio solo ve sus datos; un usuario de base por servicio.)*

**Kafka (guía del profesor, adaptada)**
5. ¿Diferencia entre un tópico de Kafka y una cola de trabajo tradicional? *(El registro se conserva y varios grupos lo leen; en la cola se retira tras el ACK.)*
6. ¿Por qué `reportes` y `auditoria` reciben el mismo evento? *(Tienen grupos distintos; cada grupo lee todos los eventos.)*
7. ¿Por qué un grupo no vuelve a leer un evento ya consumido tras reiniciar? *(Tiene un offset confirmado; `earliest` solo aplica si no hay offset.)*
8. Si un grupo muestra offset 3 y el final del log es 5, ¿qué significa lag 2? *(Le faltan 2 eventos por procesar; siguen en el log, no se perdieron.)*
9. ¿Relación entre particiones y paralelismo? *(Un grupo no puede usar más consumidores útiles que particiones; aquí, 3.)*
10. ¿Por qué no basta el rebalanceo para decir que Kafka es altamente disponible? *(El rebalanceo reasigna consumidores; la disponibilidad del broker la dan las réplicas y el ISR.)*
11. ¿Qué significa que `send()` devuelva un `CompletableFuture`? *(Que enviar es asíncrono; un log o un 202 no prueban que el broker lo guardó; hay que mirar el resultado.)*

**RabbitMQ**
12. ¿Qué diferencia hay entre la DLQ y reencolar? *(Reencolar lo devuelve a la misma cola para reintentarlo; la DLQ lo aparta para no bloquear y para revisarlo.)*
13. ¿Qué hace la política `ha-all`? *(Replica cada cola en todos los nodos.)*
14. ¿Qué pasa con los mensajes de una cola cuando cae su nodo principal? *(El espejo del otro nodo toma su lugar; el mensaje persistente se conserva.)*

**Seguridad**
15. ¿Qué valida el BFF y en qué orden? *(Firma, vigencia, issuer, `token_use`, `client_id`, scope; luego el rol.)*
16. ¿Dónde se asignan los roles? *(En Cognito, como grupos del User Pool; viajan en el token firmado.)*
17. ¿Por qué el frontend no puede saltarse el BFF? *(Los microservicios solo aceptan tráfico del BFF por red.)*

---

## 9. Glosario

| Término | Significado |
|---|---|
| **ACK** | Confirmación de que un mensaje se procesó |
| **Access token** | Token que autoriza llamadas a la API |
| **API Gateway** | Puerta de entrada de AWS; aquí valida el JWT y reenvía al BFF |
| **Asíncrono** | Se envía algo y se sigue sin esperar la respuesta |
| **BFF** | Servidor propio que atiende al frontend y protege el sistema |
| **Broker** | Servidor de mensajería (RabbitMQ o Kafka) |
| **Claim** | Dato dentro de un token |
| **Commit manual** | Confirmar el avance solo después de procesar |
| **Consumer group** | Conjunto de consumidores que se reparten las particiones |
| **DLQ / DLT** | Cola / tópico de mensajes fallidos |
| **DTO** | Objeto que define el formato de los datos intercambiados |
| **Exchange** | En RabbitMQ, el que recibe mensajes y los enruta a colas |
| **Guard** | Protección de vistas según el rol |
| **Idempotencia** | Repetir una operación no cambia el resultado |
| **ISR** | Réplicas sincronizadas de una partición en Kafka |
| **JWT** | Token firmado con claims |
| **Lag** | Eventos pendientes de un consumer group |
| **Offset** | Posición de un registro en una partición |
| **OIDC / PKCE** | Estándar de identidad sobre OAuth 2.0 / protección del flujo de código |
| **Partición** | Fragmento ordenado de un tópico |
| **Retención** | Tiempo que Kafka conserva los registros |
| **Rebalanceo** | Reasignación de particiones entre consumidores de un grupo |
| **Scope** | Permiso declarado en un token |
| **Tópico** | Registro lógico de eventos en Kafka |
| **Zookeeper** | Coordinador del clúster de Kafka (en esta versión) |

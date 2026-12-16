# Guía técnica para la defensa del EFT

Cómo funciona, cómo se crea y cómo explicar en lenguaje técnico cada indicador de la pauta de la **presentación** (la defensa, 80 % del EFT; ahora **presencial**, ver la sección 0). La pauta dice "crear" y "mostrar la creación"; esta guía explica **cómo se hace cada cosa**, con los comandos y la consola reales, y **cómo está hecha en este proyecto**, para que puedas explicarla y mostrar el resultado sin construirlo en cámara.

Complementa a [`PAUTA-EFT.md`](PAUTA-EFT.md) (estado de cada indicador) y [`CHECKLIST-REVISION.md`](CHECKLIST-REVISION.md) (qué revisar antes). Los valores concretos (IP, IDs, cuentas) están en [`../CLAUDE.md`](../CLAUDE.md).

## 0. Lo que pide la presentación

- **Formato (actualizado por el profesor): presentación presencial y grupal.** Cada grupo debe **demostrar la completitud del encargo** y **saber explicar los distintos elementos de la solución**, y se hacen **preguntas aleatorias a cada integrante**. La pauta escrita hablaba de un video individual de 5 a 10 minutos; ya no aplica. **Confirma con el profesor la duración** que tendrá cada grupo.
- **Se presenta desde un iPad conectado de forma remota al PC de la casa.** Todo lo que se muestra corre en ese PC; cuida la **legibilidad** (zoom del navegador y letra grande en la terminal) y evita teclear comandos largos en vivo: deja los comandos listos. Detalles y comprobaciones en el punto 0 de [`CHECKLIST-REVISION.md`](CHECKLIST-REVISION.md).
- **Consecuencia para dos personas:** como la pregunta puede caerle a cualquiera y sobre cualquier bloque, **los dos tienen que dominar todo**, aunque se repartan quién muestra qué (ver "Cómo repartirse la presentación"). Un integrante que solo sabe su mitad pierde puntos cuando le toca la otra.
- **Se evalúa lo que se muestra en la nube**, no el código: por eso cada punto de esta guía termina en "qué mostrar". Y se evalúa la **completitud del encargo**: tener a mano los repositorios, los `docker-compose.yml` y las pruebas (ver "Completitud del encargo").
- **Excepción autorizada:** todo en AWS, cada recurso de Azure por su equivalente (tabla en [`RESUMEN-ET.md`](RESUMEN-ET.md)). Los nombres: *API Manager* = Amazon API Gateway; *tenant* = Cognito User Pool; *App Registration* = App Client; *Kafka-ui* = Kafbat UI (su continuación).

### Peso de cada indicador (para decidir qué ensayar más y cómo repartir el tiempo)

| # | Indicador | Peso | Bloque | Tiempo sugerido |
|---|---|---|---|---|
| 1 | Crea una instancia del API Manager | 7 % | A | 0:30 |
| 2 | Configura el API Manager para llamar a todos los endpoints | 9 % | A | 0:45 |
| 3 | El API Manager se llama desde el frontend y expone los endpoints | 9 % | A | 0:45 |
| 4 | El API Manager valida los JWT (rechaza inválidos, acepta válidos) | **10 %** | A | 1:00 |
| 5 | Tenant que almacena usuarios | 6 % | B | 0:30 |
| 6 | Tenant con OAuth 2.0 / OpenID Connect, login con JWT | **11 %** | B | 1:15 |
| 7 | Backend y frontend desplegados en la nube | 9 % | C | 0:45 |
| 8 | Dos nodos de RabbitMQ | 2 % | D | 0:20 |
| 9 | Clúster de RabbitMQ | 5 % | D | 0:40 |
| 10 | Tres colas con funciones distintas | 6 % | D | 0:30 |
| 11 | Una DLQ por cola, con redirección demostrada | 6 % | D | 0:45 |
| 12 | Exchanges direct y topic | 5 % | D | 0:30 |
| 13 | Dos tópicos con 3 particiones y 3 réplicas | 9 % | E | 0:45 |
| 14 | Kafka-UI con Docker Compose, administrando brokers y tópicos | 6 % | E | 0:45 |
| | **Total** | 100 % | | **≈ 10 min** |

Los de mayor peso son el **login OAuth/OIDC (11 %)**, la **validación de JWT (10 %)** y las rutas, la exposición, el despliegue y los tópicos de Kafka (9 % cada uno). Si el tiempo se acorta, recorta los de 2 %, 5 % y 6 %, no estos. (La columna de tiempo supone ≈10 minutos; ajústala a lo que diga el profesor.)

### Orden sugerido de la demostración (hilo conductor: "el recorrido de un pedido")

1. **Qué es el sistema** (15 s): lavandería, 4 EC2, RDS, API Gateway, Cognito; el pedido atraviesa IDaaS → API Manager → BFF → microservicios → RabbitMQ y Kafka.
2. **Bloque B → A (3 min):** login en la aplicación (OAuth/OIDC, JWT) → consola de Cognito (tenant y usuarios) → consola de API Gateway (instancia, rutas, authorizer) → prueba 401/200.
3. **Bloque C (45 s):** consola de EC2 y `docker compose ps`.
4. **Bloque D (3 min):** panel de RabbitMQ: nodos, clúster, colas, exchanges y una DLQ funcionando.
5. **Bloque E (1:30):** Kafbat: brokers, dos tópicos 3/3 y consumers.
6. **Cierre (15 s):** el pedido que hice al inicio aparece en la analítica (Kafka) y en el aviso (RabbitMQ).

**No mostrar en el proyector:** claves (`.env`, el archivo de la RDS, el `.pem`) ni un token completo.

### Cómo repartirse la presentación (los dos deben saberlo todo)

Una división natural, pensando en que cada uno muestra lo que mejor domina pero **el otro puede ser interrogado sobre eso**:

| Quién muestra | Bloques | Por qué |
|---|---|---|
| Integrante 1 | Visión general, **B y A** (Cognito y API Manager), **C** (despliegue) | Es el hilo de la seguridad y la entrada del pedido |
| Integrante 2 | **D** (RabbitMQ) y **E** (Kafka), y el cierre | Es la mensajería: comandos y eventos |

Reglas para la ronda de preguntas aleatorias:
- **Responde quien recibe la pregunta**, aunque no haya sido quien mostró ese bloque. El compañero solo completa si se lo piden.
- Si no sabes algo, **di lo que sí sabes y dónde está** ("esto lo configuramos con una política `ha-all`; ahora no recuerdo el parámetro exacto, pero está en el compose"). Es mejor que improvisar.
- Antes de presentar, háganse **preguntas cruzadas**: cada uno lee en voz alta las "posibles preguntas" de los bloques que menos domina y el otro verifica la respuesta.

### Completitud del encargo (lo que hay que tener a mano)

El encargo es grupal y se evalúa que **esté completo**. Ten abiertas estas pestañas y sabe explicar cada una:

| Qué | Dónde | Qué decir |
|---|---|---|
| Los 9 repositorios | GitHub `frani3` (lista en `CLAUDE.md`) | Un servicio por repositorio: BFF, `orders`, `catalog`, `notificaciones`, `reportes`, `auditoria`, `mq-admin`, `kafka-admin` y el frontend con la documentación y los compose |
| Un compose por máquina | `EP2/despliegue/docker-compose.yml` (apps), `EP2/despliegue/mq/` (RabbitMQ), `EP5/despliegue/kafka/` y `kafka-ui/` (Kafka) | Cada VM corre su propio compose, como pide el caso |
| Pruebas | `mvnw test` en cualquier servicio, o los reportes: 430 pruebas en 8 servicios | Backend que compila y responde a las pruebas |
| OpenAPI (Swagger) por servicio | `/swagger-ui.html` de cada servicio (no está expuesto a Internet: se ve con un túnel SSH, por ejemplo `ssh -L 8081:localhost:8081 …` y luego `http://localhost:8081/swagger-ui.html`) | Requisito técnico obligatorio del caso |
| Scripts de verificación | `EP2/despliegue/verificar.sh`, `verificar-stock.sh`, `mq/verificar-flujo.sh`, `EP5/despliegue/kafka/verificar-kafka.sh` | Cada afirmación del sistema tiene una comprobación automática |
| Documentación | `CLAUDE.md`, `EP*/`, `ET/` y las specs con sus criterios de aceptación | Metodología Spec-Driven: especificación, criterios y verificación por cada cambio |

---

## Visión de conjunto: el recorrido de una petición

```
Navegador (React)
   │ 1. redirige a Cognito (Authorization Code + PKCE) ──► Cognito (Hosted UI)  ──► devuelve code → tokens (JWT)
   │ 2. GET/POST https://<api>.execute-api.../api/…   con  Authorization: Bearer <access_token>
   ▼
API Gateway (HTTP API)  ── JWT Authorizer: firma, iss, client_id, exp  → 401 si no pasa
   │ 3. integración HTTP_PROXY → http://<EIP del BFF>:8080/api/{proxy}
   ▼
BFF Spring Boot  ── valida otra vez (token_use, scope) + @PreAuthorize por rol (403)
   │ 4. IP privada
   ▼
Microservicios (Docker) ── PostgreSQL (RDS)
   ├─ RabbitMQ (clúster de 2 nodos): comandos → notificaciones
   └─ Kafka (3 brokers): eventos → reportes y auditoría
```

---

# Bloque A — API Manager (Amazon API Gateway)

## 1. Crear una instancia del API Manager

**Concepto.** Un *API Manager* es la puerta de entrada gestionada de una API: recibe las peticiones de los clientes, las autentica, las enruta al backend y centraliza el control (autorización, límites, métricas). En AWS es **API Gateway**, que ofrece tres tipos; se usó **HTTP API** porque es la variante más simple y barata, y la única con **JWT Authorizer** nativo (REST API usa Lambda authorizers o Cognito authorizers; WebSocket es otro caso).

**Cómo se crea**
- *Consola:* API Gateway → **Create API** → **HTTP API → Build** → nombre `cleanfresh-api` → agregar integración → rutas → etapa (stage) → Create.
- *CLI* (lo que se usó):
  ```bash
  aws apigatewayv2 create-api --name cleanfresh-api --protocol-type HTTP
  ```
  Devuelve el `ApiId` (`ldu36ctp17`) y el endpoint `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com` (HTTPS y certificado incluidos, sin configurar nada).
- Se completa con un **stage** `$default` con *auto-deploy*: cada cambio en rutas o integraciones se publica solo.
  ```bash
  aws apigatewayv2 create-stage --api-id <id> --stage-name '$default' --auto-deploy
  ```

**En el proyecto.** La instancia es `cleanfresh-api`, con 4 rutas, 3 integraciones y 1 authorizer (siguientes puntos).

**Qué mostrar y decir.** Consola → API Gateway → `cleanfresh-api`: "Es un API Gateway de tipo HTTP API, con endpoint HTTPS gestionado por AWS y stage `$default` con despliegue automático. Es el único punto de entrada: los microservicios no están expuestos a Internet, solo el BFF y el frontend estático se alcanzan a través de esta API."

**Posibles preguntas.** *¿Por qué HTTP API y no REST API?* Menor costo y latencia, JWT authorizer nativo, y no se necesitan las funciones extra de REST (planes de uso, API keys, validación de modelos). *¿Qué es un stage?* Un entorno publicado de la API (`dev`, `prod`…); `$default` es el que se sirve en la raíz del dominio.

## 2. Configurar el API Manager para llamar a todos los endpoints del backend

**Concepto.** El gateway necesita saber **a qué backend** va cada petición. Tiene tres piezas:
- **Integración:** el destino. Con `HTTP_PROXY` el gateway reenvía la petición tal cual a una URL HTTP (método, cabeceras y cuerpo) y devuelve la respuesta sin transformarla.
- **Ruta:** el patrón `MÉTODO /ruta` que activa una integración. `ANY` significa cualquier método; `{proxy+}` es una **variable de ruta voraz** (*greedy*) que captura el resto de la ruta, con cualquier profundidad.
- **Precedencia:** gana la ruta más específica (`/api/{proxy+}` antes que `/{proxy+}`, y un método explícito antes que `ANY`).

Con una sola ruta voraz se exponen **todos** los endpoints, presentes y futuros, sin declarar uno por uno.

**Cómo se crea** (lo que se hizo):
```bash
# Integración: reenvía /api/<lo que sea> al BFF, que corre en una EC2 con IP elástica
aws apigatewayv2 create-integration --api-id <id> --integration-type HTTP_PROXY \
  --integration-method ANY --integration-uri 'http://54.234.252.2:8080/api/{proxy}' \
  --payload-format-version 1.0

# Ruta voraz hacia esa integración
aws apigatewayv2 create-route --api-id <id> --route-key 'ANY /api/{proxy+}' \
  --target integrations/<id-integración> --authorization-type JWT --authorizer-id <id-authorizer>
```
`{proxy}` en la URI de la integración se reemplaza por lo capturado por `{proxy+}`: `/api/orders/ORD-0007/estado` llega al BFF como `http://…:8080/api/orders/ORD-0007/estado`.

**En el proyecto.** Una ruta voraz cubre todos los endpoints del BFF (`/api/orders`, `/api/catalog`, `/api/notificaciones`, `/api/reportes`, `/api/auditoria`, `/api/kafka`, `/api/mq` y las rutas del caso `/api/report` y `/api/audit`). El BFF, a su vez, enruta por IP privada a los 7 microservicios. La IP del BFF es **elástica**, para que la integración no apunte a una dirección que cambie al apagar el laboratorio.

**Qué mostrar y decir.** Rutas → `ANY /api/{proxy+}` → integración. Y, desde la terminal o el navegador, llamar a **tres endpoints distintos** (por ejemplo `/api/orders`, `/api/catalog`, `/api/reportes/kpis`) para probar que todos pasan por el mismo patrón: "Una ruta con variable voraz y una integración HTTP proxy exponen todos los endpoints; el gateway no transforma nada, solo enruta y autentica."

**Posibles preguntas.** *¿Por qué una ruta voraz y no una por endpoint?* Mantenimiento: agregar un endpoint al BFF no obliga a tocar el gateway. *¿Por qué `payload-format-version 1.0`?* Es el formato que usan las integraciones HTTP proxy. *¿Y si se cambia la IP del BFF?* Hay que actualizar la integración; por eso la IP es elástica.

## 3. El API Manager se llama desde el frontend y expone los endpoints

**Concepto.** Dos cosas distintas:
1. **El frontend usa el gateway como base de todas sus llamadas.** Aquí: `REACT_APP_BFF_URL=https://<api>.execute-api.us-east-1.amazonaws.com/api`, y un *interceptor* de axios adjunta `Authorization: Bearer <access_token>` a cada petición. Ninguna llamada va directo al BFF ni a los microservicios.
2. **CORS** (*Cross-Origin Resource Sharing*): el navegador impide que una página de un origen (`esquema + host + puerto`) llame a otro, salvo que el servidor lo autorice con cabeceras `Access-Control-Allow-*`. Para peticiones "no simples" (con `Authorization` o `application/json`), el navegador manda primero un **preflight** `OPTIONS` sin credenciales y solo si la respuesta autoriza el origen envía la petición real.

**Cómo está resuelto.**
- La ruta `OPTIONS /api/{proxy+}` **sin authorizer** (el preflight no lleva token) y el **CORS lo resuelve el BFF** (Spring Security), con una lista de orígenes permitidos (`CORS_ALLOWED_ORIGINS`: `localhost:3000` para desarrollo y el dominio de la API Gateway). No se activa el CORS del gateway, porque pisaría las cabeceras del BFF y rompería el preflight.
- Además, el **frontend se sirve desde el mismo dominio** (rutas `GET /` y `GET /{proxy+}` → nginx): aplicación y API comparten origen, así que en producción el navegador ni siquiera hace preflight.

**Qué mostrar y decir.** Abrir la aplicación en la URL del gateway, abrir DevTools → Network y mostrar que las llamadas van a `…execute-api…/api/…` con el encabezado `Authorization: Bearer …`, estado 200 y sin errores CORS en la consola. "El frontend consume todos los endpoints a través del API Manager; el interceptor agrega el access token; el preflight se resuelve sin token."

**Posibles preguntas.** *¿Qué es un preflight?* La consulta `OPTIONS` que hace el navegador antes de una petición con cabeceras personalizadas. *¿Por qué el `OPTIONS` va sin authorizer?* Porque el navegador no envía credenciales en el preflight; con authorizer siempre daría 401. *¿Por qué sirven el frontend por la API Gateway?* La cuenta no permite CloudFront y Cognito solo acepta URL de retorno HTTPS (salvo `localhost`).

## 4. El API Manager valida JWT: rechaza inválidos y acepta válidos

**Concepto.** Un **JWT** (JSON Web Token, RFC 7519) tiene tres partes en Base64URL: **cabecera** (`alg: RS256`, `kid`), **claims** (`iss`, `sub`, `exp`, `client_id`, `scope`, `cognito:groups`…) y **firma**. Cognito firma con su clave privada RSA; cualquiera puede verificar con la clave pública, publicada en `…/.well-known/jwks.json` (JWKS). Eso permite validar **sin consultar a Cognito en cada petición**.

El **JWT Authorizer** de API Gateway hace, antes de enrutar:
1. Obtiene las claves públicas del `issuer` (descubrimiento OIDC) y verifica la **firma** (por el `kid`).
2. Verifica que `iss` sea el configurado.
3. Verifica la **audiencia**: el claim `aud` o, en los access tokens de Cognito (que no traen `aud`), `client_id`.
4. Verifica la vigencia: `exp` (y `nbf`/`iat`).
5. Si la ruta exige *scopes*, los compara con `scope`.

Si algo falla, responde **401 Unauthorized** y la petición **nunca llega al backend**.

**Cómo se crea** (lo que se hizo):
```bash
aws apigatewayv2 create-authorizer --api-id <id> --authorizer-type JWT --name cognito \
  --identity-source '$request.header.Authorization' \
  --jwt-configuration Audience=<client-id>,Issuer=https://cognito-idp.us-east-1.amazonaws.com/<user-pool-id>
```
y se asocia a la ruta con `--authorization-type JWT --authorizer-id …`. La ruta `OPTIONS` y las que sirven el frontend van sin authorizer.

**Defensa en profundidad.** El BFF **vuelve a validar** (emisor, firma, vigencia, `token_use = access`, `client_id` y *scope* `access_as_user`) y aplica **autorización por rol** con `@PreAuthorize` sobre el claim `cognito:groups`: **401** = no estás autenticado, **403** = autenticado sin el rol. Es una segunda barrera por si alguien llegara al BFF sin pasar por el gateway.

**Qué mostrar y decir** (la prueba de "rechaza y acepta"):
```powershell
# 1. Sin token  -> 401
curl.exe -s -o NUL -w "%{http_code}`n" https://<api>.execute-api.us-east-1.amazonaws.com/api/orders
# 2. Token falso -> 401
curl.exe -s -o NUL -w "%{http_code}`n" -H "Authorization: Bearer abc.def.ghi" https://<api>.../api/orders
# 3. Token válido -> 200 (el access token se copia de la sesión del navegador; ver punto 6)
curl.exe -s -o NUL -w "%{http_code}`n" -H "Authorization: Bearer <access_token>" https://<api>.../api/orders
```
Y mostrar en la consola del gateway el authorizer `cognito` (tipo JWT, emisor y audiencia). "El gateway rechaza antes de tocar el backend: sin token y con token manipulado dan 401; con el token que emitió Cognito responde 200." El token expira a los 60 minutos: sácalo justo antes de presentar.

**Posibles preguntas.** *¿Cómo valida la firma sin llamar a Cognito?* Con las claves públicas del JWKS, cacheadas. *¿Qué pasa si se altera un claim (por ejemplo, el rol)?* La firma deja de coincidir → 401. *¿Diferencia entre authorizer del gateway y validación del BFF?* El primero corta tráfico inválido en el borde; el segundo agrega validaciones propias (scope, tipo de token) y **autorización por rol**, que el gateway no hace. *¿401 vs 403?* 401 identidad inválida o ausente; 403 identidad válida sin permiso.

---

# Bloque B — IDaaS (Amazon Cognito)

## 5. Crear un tenant que almacena usuarios

**Concepto.** **IDaaS** (*Identity as a Service*) es delegar la gestión de identidades —usuarios, contraseñas, login, emisión de tokens— a un servicio gestionado, en vez de programar un login propio. En Azure se llama *tenant* (directorio); en Cognito es el **User Pool**: un directorio de usuarios con atributos, grupos, políticas de contraseña y un servidor de autorización OAuth 2.0 / OIDC integrado. Un **grupo** agrupa usuarios y aparece en el token como `cognito:groups`: así se implementan los **roles**.

**Cómo se crea** (lo que se hizo):
```bash
# El directorio. El correo es el nombre de usuario (por eso en el token el `username` es un UUID).
aws cognito-idp create-user-pool --pool-name cleanfresh-users \
  --username-attributes email --auto-verified-attributes email --mfa-configuration OFF

# Roles = grupos
aws cognito-idp create-group --user-pool-id <pool> --group-name Admin     # y Operador, Cliente

# Usuarios (creados por el administrador, con la clave definitiva)
aws cognito-idp admin-create-user --user-pool-id <pool> --username admin@cleanfresh.com \
  --user-attributes Name=email,Value=admin@cleanfresh.com Name=email_verified,Value=true \
  --temporary-password '…' --message-action SUPPRESS
aws cognito-idp admin-set-user-password --user-pool-id <pool> --username admin@cleanfresh.com --password '…' --permanent
aws cognito-idp admin-add-user-to-group --user-pool-id <pool> --username admin@cleanfresh.com --group-name Admin
```
En la consola: Cognito → *Create user pool* → opciones de inicio de sesión (correo) → políticas → App client → Users → *Create user*.

**En el proyecto.** User Pool `cleanfresh-users`, 3 usuarios `CONFIRMED` (`admin@`, `operador@` y `cliente@cleanfresh.com`), cada uno en su grupo.

**Qué mostrar y decir.** Consola → Cognito → User pools → `cleanfresh-users` → **Users** (los 3, estado Confirmed) y **Groups** (los 3 grupos con su usuario). "El tenant es un User Pool: almacena los usuarios en la nube y los roles son grupos que viajan firmados dentro del JWT."

**Posibles preguntas.** *¿Por qué los roles en el token y no en una base propia?* Porque el token es firmado y no se puede manipular; el backend decide por el claim. *¿Dónde se guardan las contraseñas?* En Cognito (hash gestionado por AWS): la aplicación nunca las ve.

## 6. Configurar el tenant con OAuth 2.0 y OpenID Connect y demostrar el login con JWT válido

**Concepto.**
- **OAuth 2.0** (RFC 6749) es un protocolo de **autorización delegada**: la aplicación obtiene un *access token* para llamar a una API sin conocer la contraseña. **OpenID Connect** (OIDC) es una capa sobre OAuth 2.0 que agrega **autenticación**: el *ID token* (JWT con la identidad del usuario), el endpoint `userinfo` y el descubrimiento `…/.well-known/openid-configuration`.
- **Flujo usado: Authorization Code + PKCE** (RFC 7636), el indicado para aplicaciones de navegador (SPA) que **no pueden guardar un secreto**:
  1. La app genera un `code_verifier` aleatorio y su `code_challenge = BASE64URL(SHA-256(code_verifier))`.
  2. Redirige al endpoint `/oauth2/authorize` con `response_type=code`, `client_id`, `redirect_uri`, `scope` y `code_challenge` (método `S256`).
  3. El usuario inicia sesión en el **Hosted UI** de Cognito (la app nunca toca la contraseña).
  4. Cognito redirige de vuelta con un `code` de un solo uso.
  5. La app llama al endpoint `/oauth2/token` con el `code` y el `code_verifier`; Cognito comprueba que coincida con el `challenge` y entrega **id_token, access_token y refresh_token**.
  PKCE evita que alguien que intercepte el `code` pueda canjearlo.
- **Access token vs ID token:** el ID token identifica al usuario (para la app); el **access token** autoriza llamadas a la API (es el que se manda al backend, con el *scope* `https://api.cleanfresh.com/access_as_user`).
- **Scopes personalizados** requieren un **resource server**: se registra el identificador de la API y sus scopes.

**Cómo se configura** (lo que se hizo):
```bash
# Dominio del Hosted UI
aws cognito-idp create-user-pool-domain --user-pool-id <pool> --domain cleanfresh-etzmc945
# Resource server con el scope propio de la API
aws cognito-idp create-resource-server --user-pool-id <pool> --identifier https://api.cleanfresh.com \
  --name cleanfresh-api --scopes ScopeName=access_as_user,ScopeDescription="Acceso como usuario"
# App client público (SPA, sin secret), flujo de código, scopes y URL de retorno
aws cognito-idp create-user-pool-client --user-pool-id <pool> --client-name cleanfresh-spa --no-generate-secret \
  --allowed-o-auth-flows code --allowed-o-auth-flows-user-pool-client \
  --allowed-o-auth-scopes openid email profile https://api.cleanfresh.com/access_as_user \
  --callback-urls http://localhost:3000/ https://<api>.execute-api.us-east-1.amazonaws.com/ \
  --logout-urls http://localhost:3000 https://<api>.execute-api.us-east-1.amazonaws.com \
  --supported-identity-providers COGNITO --explicit-auth-flows ALLOW_USER_SRP_AUTH ALLOW_REFRESH_TOKEN_AUTH
```
La URL de retorno (`redirect_uri`) debe coincidir **exactamente** con una registrada (si no: `redirect_mismatch`), y debe ser HTTPS salvo `localhost`.

**En el frontend.** `oidc-client-ts` + `react-oidc-context` implementan el flujo (`authority`, `client_id`, `redirect_uri`, `response_type: "code"`, `scope`); el access token se guarda en la sesión del navegador y un interceptor lo adjunta a cada llamada. Los **roles se leen del claim `cognito:groups`** para mostrar la vista de Admin, Operador o Cliente (*guards*).

**Qué mostrar y decir** (la demostración con mayor peso, 11 %):
1. Abrir la aplicación en una ventana nueva, pulsar **Iniciar sesión**: la URL cambia a `…amazoncognito.com/…` (el Hosted UI) con `response_type=code`, `code_challenge`, `code_challenge_method=S256`.
2. Entrar con una cuenta y volver a la aplicación con la sesión iniciada.
3. **Mostrar el JWT.** En DevTools → Console, con la sesión iniciada:
   ```js
   const k = Object.keys(sessionStorage).find(k => k.startsWith('oidc.user:'));
   const t = JSON.parse(sessionStorage[k]).access_token;
   console.log(JSON.parse(atob(t.split('.')[1])));   // claims: iss, client_id, token_use, scope, cognito:groups, exp…
   ```
   Señalar `token_use: "access"`, `client_id`, `scope` con `access_as_user`, `cognito:groups` y `exp`. (Se decodifica localmente: no pegues el token en sitios de terceros.)
4. Decir: "El frontend obtiene el JWT con Authorization Code + PKCE contra Cognito; el token está firmado con RS256, lo valida el API Manager y el BFF, y el rol sale del claim `cognito:groups`."

**Posibles preguntas.** *¿Por qué no el flujo implícito?* Está obsoleto: expone el token en la URL; el de código con PKCE es el recomendado. *¿Por qué el access token y no el ID token para la API?* El ID token es para la aplicación; el access token es el que está pensado para autorizar llamadas a un recurso, y lleva el scope. *¿Qué es el refresh token?* Permite renovar tokens sin volver a pedir la contraseña. *¿Cuánto dura el token?* 60 minutos por defecto (configurable en el App Client).

---

# Bloque C — Despliegue en la nube

## 7. Backend y frontend desplegados, activos e integrados

**Concepto.** **Despliegue cloud-native con contenedores:** cada servicio se empaqueta como imagen **Docker** y se orquesta con **Docker Compose** (un archivo declara servicios, redes, volúmenes, variables, *healthchecks* y política de reinicio). Cada compose corre en su propia máquina virtual (**EC2**), con **grupos de seguridad** (firewalls con estado) que abren solo los puertos necesarios, y los datos van a una base gestionada (**RDS**).

**Mapa de lo desplegado:**

| Componente | Dónde | Cómo |
|---|---|---|
| Frontend | EC2 del BFF, puerto 80 | Contenedor nginx sirve el `build` de React; se publica por la API Gateway |
| API Manager | API Gateway | HTTP API con JWT authorizer |
| IDaaS | Cognito | User Pool + App Client + dominio |
| BFF | EC2 #1 (`:8080`) | Contenedor Spring Boot |
| 7 microservicios | EC2 #2 (8081–8087) | `docker compose` con restart automático |
| RabbitMQ (2 nodos) | EC2 #3 | `docker compose` |
| Kafka (3 brokers + 3 ZK) y Kafbat | EC2 #4 | `docker compose` (dos archivos) |
| Base de datos | RDS PostgreSQL | Una base y un usuario por servicio, sin acceso público |

**Cómo se hizo.** EC2 Amazon Linux 2023 → instalar Docker y el plugin Compose → clonar el repositorio → `.env` con las variables → `docker compose up -d --build`. El **puerto de cada servicio solo es alcanzable desde el grupo de seguridad que corresponde** (microservicios solo desde el BFF, RDS solo desde los microservicios). Las IP públicas son **Elastic IP** para que no cambien al apagar el laboratorio. `restart: unless-stopped` levanta los contenedores tras un reinicio.

**Qué mostrar y decir.** Consola de **EC2** (4 instancias *running*) → por SSH, `sudo docker compose ps` en la de microservicios (7 servicios `Up`) → abrir la aplicación en el navegador y hacer un pedido, que recorre todo: "Backend y frontend están desplegados, activos e integrados: el pedido pasa por Cognito, el API Manager, el BFF y los microservicios, y publica en RabbitMQ y Kafka." Opcional: mostrar `RDS → cleanfresh-db` con acceso público "No".

**Posibles preguntas.** *¿Por qué un compose por máquina?* Separa los ciclos de vida y los recursos (los brokers no compiten por memoria con las JVM); además lo pide el caso. *¿Cómo se comunican los servicios?* Por IP privada dentro de la VPC; los grupos de seguridad cierran el resto. *¿Qué pasa si se reinicia una EC2?* Los contenedores arrancan solos (`restart: unless-stopped`).

---

# Bloque D — RabbitMQ

## 8. Configurar dos nodos de RabbitMQ

**Concepto.** **RabbitMQ** es un *message broker* que implementa AMQP 0-9-1: desacopla productores y consumidores mediante colas. Un **nodo** es una instancia del broker (un nodo Erlang/OTP). Los nodos se identifican como `rabbit@<host>`.

**Cómo se configura** (ver `EP2/despliegue/mq/docker-compose.yml`): dos servicios con la misma imagen `rabbitmq:3.13-management` (incluye el panel de administración) y estas variables:
```yaml
rabbit1:
  hostname: rabbit1
  environment: { RABBITMQ_NODENAME: rabbit@rabbit1, RABBITMQ_ERLANG_COOKIE: <igual>, … }
  ports: ["5672:5672", "15672:15672"]        # AMQP y panel
rabbit2:
  hostname: rabbit2
  environment: { RABBITMQ_NODENAME: rabbit@rabbit2, RABBITMQ_ERLANG_COOKIE: <igual>, … }
  ports: ["5673:5672", "15673:15672"]
```
Dos requisitos de un clúster: **hostnames resolubles entre sí** (la red de Docker lo da) y la **misma cookie de Erlang** (el "secreto" compartido con que los nodos se autentican entre sí).

**Qué mostrar y decir.** `docker compose ps` en la EC2 de RabbitMQ (`rabbit1` y `rabbit2` *healthy*) y el panel (`http://<IP>:15672`) → **Overview → Nodes**: dos nodos en verde. "Dos nodos RabbitMQ configurados con Docker Compose, cada uno con su nombre de nodo, sus volúmenes y la misma cookie."

**Pregunta probable.** *¿Por qué los nodos están en la misma máquina?* Es una limitación declarada: protege contra la caída de un proceso, no de la máquina; en producción irían en máquinas o zonas distintas.

## 9. Clúster de RabbitMQ con los dos nodos

**Concepto.** Un **clúster** une los nodos en un solo broker lógico: comparten **metadatos** (exchanges, bindings, usuarios, políticas), pero **el contenido de una cola vive en un solo nodo** (el *maestro*) salvo que se replique. Por eso se agrega la **alta disponibilidad**: la política `ha-all` con `ha-sync-mode: automatic` crea un **espejo** de cada cola en el otro nodo (*classic mirrored queues*): si cae el maestro, el espejo se promueve y el mensaje persistente no se pierde. (Nota técnica: las colas espejadas están **obsoletas** y se retiran en RabbitMQ 4.0; las *quorum queues* las reemplazan pero necesitan idealmente 3 o más nodos; por eso con dos nodos y la 3.13 se usan espejadas.)

**Cómo se forma** (script `join-cluster.sh`, solo la primera vez):
```bash
rabbitmqctl stop_app            # detiene la aplicación RabbitMQ (no el nodo Erlang)
rabbitmqctl reset               # limpia el estado del nodo
rabbitmqctl join_cluster rabbit@rabbit1
rabbitmqctl start_app
```
Y la política, cargada por el contenedor `mq-init`:
```bash
rabbitmqctl set_policy ha-all "^q\.cmd\." '{"ha-mode":"all","ha-sync-mode":"automatic"}' --apply-to queues
```
Verificación: `rabbitmqctl cluster_status` (sección *Running Nodes* con ambos) y `rabbitmqctl list_queues name slave_pids synchronised_slave_pids`.

**Qué mostrar y decir.** Panel → **Queues**: columna *Node* con `rabbit1 +1` (el `+1` indica un espejo en otro nodo). Mostrar `cluster_status` por SSH. Si hay tiempo, la **demo del nodo caído**: `docker compose stop rabbit1` → el espejo en `rabbit2` conserva el mensaje y la aplicación sigue → `start rabbit1` y se resincroniza (`EP2/demostraciones/RABBITMQ.md`, demo 2). "El clúster se forma uniendo `rabbit2` a `rabbit1` con `join_cluster`; la política `ha-all` replica las colas en los dos nodos."

**Cuidado.** Tras reiniciar el laboratorio, comprobar **antes** que Overview muestre los dos nodos (si no, `docker compose restart rabbit2`).

**Posibles preguntas.** *¿Qué se comparte en un clúster y qué no?* Metadatos sí; el contenido de las colas no, salvo mediante réplicas. *¿Para qué sirve la cookie?* Autenticación entre nodos. *¿Qué pasa si cae el nodo maestro de una cola sin espejo?* La cola queda no disponible hasta que vuelva (y sus mensajes persistentes se conservan en disco).

## 10. Tres colas para diferentes funcionalidades

**Concepto.** Una **cola** es un búfer FIFO que guarda mensajes hasta que un consumidor los procesa. Se declara **durable** (sobrevive a reinicios) y los mensajes se publican **persistentes** (`delivery_mode = 2`, se escriben a disco). El consumidor confirma con **ACK** (aquí manual): sin ACK el mensaje no se da por entregado, así que si el servicio cae a mitad, no se pierde.

**En el proyecto** (tres colas = tres funciones del sistema):

| Cola | Función | Quién produce | Quién consume |
|---|---|---|---|
| `q.cmd.email` | Avisos al Operador y al Cliente | `orders` | `notificaciones` |
| `q.cmd.kitchen` | Ticket de taller de la sucursal | `orders` | `notificaciones` |
| `q.cmd.invoice` | Boleta del pedido | `orders` | `notificaciones` |

Los mensajes llevan un **sobre común** (`type`, `eventId`, `timestamp`, `traceId`, `correlationId`, `payload`); el consumidor es **idempotente** (ignora un `eventId` repetido) y reintenta 3 veces.

**Cómo se crean.** Panel → **Queues → Add a new queue** (nombre, durable); o por API/`definitions.json`: el contenedor `mq-init` carga toda la topología llamando a `POST /api/definitions` de la API de administración (por eso es repetible), y el microservicio `mq-admin` ofrece lo mismo por HTTP (crear y eliminar colas, exchanges y bindings).

**Qué mostrar y decir.** Panel → Queues (3 principales + 3 DLQ). Hacer un pedido en la aplicación y mostrar cómo aumentan los contadores, o **Get messages** en una cola para ver el mensaje (propiedades `type`, `delivery_mode 2`, cabeceras `destinatario` y `estado`; usar *Ack mode: Nack message requeue true* para no consumirlo). "Tres colas con funciones distintas, integradas: `orders` publica, `notificaciones` consume con ACK manual."

## 11. Una DLQ por cola, con redirección de mensajes fallidos

**Concepto.** Una **DLQ** (*dead letter queue*) recibe los mensajes "muertos" de otra cola. Un mensaje muere cuando: **(1)** el consumidor lo rechaza (`basic.reject`/`nack`) con `requeue=false`, **(2)** vence su TTL, o **(3)** la cola excede su longitud máxima. Se enruta a un **dead letter exchange (DLX)** con una *routing key* y RabbitMQ agrega la cabecera `x-death` (motivo, cola de origen, contador). Sirve para **no bloquear la cola** con un mensaje venenoso y poder revisarlo.

**Cómo se configura** (aquí, con **políticas**, como la guía del profesor):
```bash
rabbitmqctl set_policy policy.email.dlx "^q\.cmd\.email$" \
  '{"dead-letter-exchange":"cmd.dead.dlx","dead-letter-routing-key":"email.send","ha-mode":"all","ha-sync-mode":"automatic"}' \
  --priority 1 --apply-to queues
```
(y lo análogo para `kitchen` e `invoice`). Una política por cola; llevan también `ha-mode` porque en RabbitMQ solo rige una política por cola. El exchange `cmd.dead.dlx` (direct) enruta cada clave a su DLQ (`q.cmd.email.dlq`, etc.).

**En el proyecto.** `notificaciones` intenta procesar un mensaje **3 veces**; si sigue fallando lo **rechaza sin reencolar** y RabbitMQ lo pasa a la DLQ; un revisor lo **registra** en la base (cuerpo, cola de origen, motivo).

**Qué mostrar y decir** (demostrar la redirección):
1. Panel → Queues → `q.cmd.email` → **Publish message** con un cuerpo inválido (por ejemplo `esto no es json`).
2. Ver que el mensaje entra, se reintenta y a los pocos segundos `q.cmd.email.dlq` tiene **1 mensaje** y `q.cmd.email` vuelve a 0.
3. En la DLQ → **Get messages**: la cabecera `x-death` muestra el motivo `rejected` y la cola de origen.
4. (Opcional) `curl` a `notificaciones` `/api/muertos` para mostrar que quedó registrado.
"Cada cola tiene su DLQ asociada por un DLX; el mensaje venenoso, tras 3 intentos, se redirige a la DLQ en lugar de bloquear la cola, y queda registrado."

**Posibles preguntas.** *¿Diferencia entre reencolar y DLQ?* Reencolar devuelve el mensaje a la misma cola (puede entrar en bucle); la DLQ lo aparta. *¿Qué es `x-death`?* Cabecera con la historia de muertes del mensaje. *¿Por qué reintentar 3 veces antes?* Distingue un fallo transitorio (por ejemplo, la base caída un instante) de uno definitivo.

## 12. Exchanges direct y topic

**Concepto.** El productor **no publica en colas, publica en un exchange**; el exchange las enruta según sus **bindings** (reglas que lo unen a colas con una clave o patrón) y la **routing key** del mensaje:
- **direct:** va a las colas cuyo binding coincide **exactamente** con la routing key.
- **topic:** la routing key son palabras separadas por puntos y el binding admite comodines: `*` sustituye **exactamente una** palabra y `#` **cero o más**.
- (También existen *fanout*, que copia a todas las colas, y *headers*.)
Un mensaje que no coincide con ningún binding se descarta (o se devuelve si se publica con *mandatory*).

**En el proyecto:**

| Exchange | Tipo | Bindings | Uso |
|---|---|---|---|
| `cmd.direct` | direct | `email.send` → `q.cmd.email`; `kitchen.ticket` → `q.cmd.kitchen`; `invoice.gen` → `q.cmd.invoice` | Órdenes normales: enrutamiento exacto |
| `cmd.topic` | topic | `email.#` → `q.cmd.email`; `kitchen.#` → `q.cmd.kitchen`; `invoice.#` → `q.cmd.invoice` | Variantes: el servicio exprés publica `email.send.high`, `kitchen.ticket.thermal`, `invoice.gen.pdf` |
| `cmd.dead.dlx` | direct | `email.send`, `kitchen.ticket`, `invoice.gen` → su `…dlq` | Exchange de las DLQ |

**Cómo se crea.** Panel → **Exchanges → Add a new exchange** (nombre, tipo, durable) y, en el exchange, **Bindings → Add binding from this exchange** (cola destino y routing key); o por `definitions.json`.

**Qué mostrar y decir.** Panel → Exchanges (los tres con su tipo) → abrir `cmd.topic` y mostrar sus bindings. Prueba en vivo con **Publish message** en el exchange: routing key `email.send.high` en `cmd.topic` → cae en `q.cmd.email`; la misma clave en `cmd.direct` → *"Message published, but not routed"*. "Direct enruta por coincidencia exacta; topic por patrón. Usamos los dos: direct para el flujo normal y topic para las variantes, que comparten el prefijo."

**Posibles preguntas.** *¿Por qué `#` y no `*`?* `email.*` no casa `email.send.high` (tres palabras); `#` sí. *¿Qué pasa con un mensaje sin binding?* Se pierde, salvo `mandatory` (el productor lo recibe de vuelta): `orders` publica con `mandatory` y confirmación del broker.

---

# Bloque E — Kafka

## 13. Dos tópicos con 3 particiones y 3 réplicas

**Concepto.**
- **Tópico:** registro lógico y ordenado de eventos, **persistente**: leer no borra; se conserva según la **retención**. (Diferencia clave con una cola: varios grupos leen lo mismo, cada uno con su avance.)
- **Partición:** unidad de paralelismo y de orden. Un tópico se divide en particiones; **el orden solo se garantiza dentro de una partición**. El **key** del mensaje decide la partición (hash), así que los eventos de una misma orden (`key = ORD-0007`) caen en la misma y se leen en orden.
- **Réplica:** copia de una partición en otro **broker**. Cada partición tiene un **líder** (atiende lecturas y escrituras) y **seguidores**; las réplicas al día forman el **ISR** (*in-sync replicas*). Con **factor de replicación 3** hay 3 copias, y por eso **hacen falta al menos 3 brokers**.
- **Durabilidad:** con `acks=all` el productor espera a todas las réplicas del ISR, y `min.insync.replicas=2` exige al menos 2 sincronizadas: **se tolera la caída de 1 broker sin perder datos**, y con 2 caídos se rechazan escrituras antes que arriesgar perderlas.
- **Zookeeper** (3 nodos) mantiene los metadatos y elige al *controller* del clúster (en versiones nuevas lo reemplaza KRaft).

**Cómo se crean:**
- *Kafbat UI:* **Topics → Add a topic** → nombre, **Number of partitions = 3**, y en *Custom parameters* el factor de replicación y las configuraciones (`cleanup.policy`, `retention.ms`, `min.insync.replicas`).
- *CLI* (`crear-topicos.sh`, ejecutado por el contenedor `kafka-init`):
  ```bash
  kafka-topics --bootstrap-server kafka1:29092 --create --topic orders.events --partitions 3 --replication-factor 3
  kafka-configs --bootstrap-server kafka1:29092 --alter --entity-type topics --entity-name orders.events \
    --add-config cleanup.policy=delete,retention.ms=604800000,min.insync.replicas=2
  ```
- *Por código:* el microservicio `kafka-admin` usa el `AdminClient` de Kafka (`/api/kafka/topics`).

**En el proyecto** (cumplen 3 particiones y 3 réplicas; además hay un DLT por consumidor, también 3/3):

| Tópico | Política | Retención | Contenido |
|---|---|---|---|
| `orders.events` | `delete` | 7 días | Eventos de negocio: `OrderCreated`, `OrderAccepted`, `OrderPreparing`, `OrderDispatched`, `OrderDelivered`, `OrderCancelled` |
| `audit.timeline` | `delete` | 30 días | Quién, qué, cuándo y desde dónde. No se compacta: las claves son únicas y se conservan todos los registros |

**Qué mostrar y decir.** Kafbat → **Topics**: los dos tópicos (columnas *Partitions* y *Replication Factor* en 3) → abrir `orders.events` → **Overview**: tabla de particiones con líder y réplicas `1, 2, 3` en el ISR. Para cubrir "la creación": mostrar el formulario **Add a topic** (y, si alcanza el tiempo, crear un tópico de prueba `demo.eventos` con 3/3 y borrarlo). "Dos tópicos con 3 particiones y 3 réplicas sobre 3 brokers; `min.insync.replicas=2` con `acks=all`; el key es el número de orden para preservar el orden por pedido."

**Posibles preguntas.** *¿Por qué 3 réplicas necesitan 3 brokers?* Cada réplica de una partición debe estar en un broker distinto. *¿Qué es el ISR?* Las réplicas sincronizadas con el líder; solo ellas pueden ser elegidas líder. *¿Para qué sirven 3 particiones?* Hasta 3 consumidores del mismo grupo en paralelo. *¿`delete` vs `compact`?* `delete` borra por antigüedad; `compact` conserva el último valor de cada clave.

## 14. Docker Compose con Kafka-UI para administrar el clúster

**Concepto.** **Kafka-UI** (hoy **Kafbat UI**, su continuación mantenida) es una interfaz web para operar un clúster Kafka: **brokers** (estado, controller, particiones por broker), **tópicos** (crear, configurar, borrar, ver y *producir* mensajes), **consumer groups** (miembros, particiones asignadas y **lag**) y más. Se conecta al clúster como un cliente cualquiera, con la lista de **bootstrap servers**.

**Cómo se configura** (`EP5/despliegue/kafka-ui/docker-compose.yml`):
```yaml
kafka-ui:
  image: ghcr.io/kafbat/kafka-ui:v1.0.0
  ports: ["8090:8080"]
  networks: [kafka-net]                     # la red del clúster, creada por el otro compose (external)
  environment:
    KAFKA_CLUSTERS_0_NAME: cleanfresh
    KAFKA_CLUSTERS_0_BOOTSTRAPSERVERS: kafka1:29092,kafka2:29092,kafka3:29092
    AUTH_TYPE: LOGIN_FORM                   # usuario y clave en variables de entorno
```
Dos detalles técnicos de Kafka en Docker: los brokers anuncian **dos listeners** (`INTERNAL` `kafkaN:29092`, para la red de Docker —Kafbat, `kafka-init`, entre brokers—, y `EXTERNAL` `<IP privada>:9092-9094`, para los microservicios de otra máquina); si el `advertised.listeners` fuera incorrecto, los clientes conectarían al bootstrap pero fallarían al leer los metadatos. Y el clúster está en **otro** compose (`EP5/despliegue/kafka/`: 3 Zookeeper, 3 brokers y `kafka-init`) del que Kafbat solo comparte la red.

**Qué mostrar y decir** (ejecución de docker-compose en la nube + administración):
1. Por SSH a la EC2 de Kafka: `cd ~/cleanfresh-frontend/EP5/despliegue/kafka && sudo docker compose ps` → 3 `zk` y 3 `kafka` *healthy*; y `cd ../kafka-ui && sudo docker compose ps`.
2. Para **ver a Compose levantando algo** sin riesgo: `sudo docker compose up -d` (muestra cada servicio *Running*/*Healthy*) o recrear solo Kafbat, que no guarda estado: `sudo docker compose up -d --force-recreate` en `kafka-ui`.
3. En Kafbat, recorrer: **Dashboard** (clúster Online, 3 brokers, 65 particiones = 5 tópicos × 3 + 50 de `__consumer_offsets`), **Brokers**, **Topics** (configuración y **Messages** de `orders.events`: clave, partición, offset, cabeceras `type`, `eventId`, `traceId`), **Consumers** (`reportes-kpis` y `auditoria-registro`, *Stable*, lag 0).
"Kafbat UI, levantado con Docker Compose en la misma red del clúster, permite administrar brokers, tópicos y consumer groups; aquí vemos el flujo de un pedido como eventos."

**Posibles preguntas.** *¿Qué es el lag?* La diferencia entre el último offset de la partición y el último confirmado por el grupo: los eventos pendientes de procesar. *¿Por qué Kafbat y no Kafka-UI?* Es el mismo proyecto, ahora mantenido por Kafbat; las variables de configuración son las mismas. *¿Por qué Zookeeper?* Lo pide el caso; en versiones recientes lo reemplaza KRaft.

---

# Apéndice 1 — Glosario técnico (para sonar preciso)

| Término | Definición breve |
|---|---|
| **IDaaS** | Identidad como servicio: un tercero gestiona usuarios, login y tokens |
| **OAuth 2.0 / OIDC** | Autorización delegada / capa de autenticación sobre ella (ID token) |
| **PKCE** | Extensión del flujo de código que protege el `code` con un secreto efímero (S256) |
| **JWT / JWKS** | Token firmado (cabecera.claims.firma) / conjunto de claves públicas con que se verifica |
| **Claim / scope** | Dato dentro del token / permiso que el token declara tener |
| **Resource server** | Registro de una API y sus scopes en el servidor de autorización |
| **BFF** | *Backend For Frontend*: servidor propio que atiende al frontend y concentra la seguridad |
| **HTTP_PROXY / ruta voraz** | Integración que reenvía la petición sin transformarla / `{proxy+}` captura el resto de la ruta |
| **CORS / preflight** | Política del navegador entre orígenes / consulta `OPTIONS` previa |
| **Nodo / clúster** | Instancia del broker / varios nodos que actúan como un solo broker |
| **Cola espejada** | Cola con réplica en otro nodo (`ha-all`) |
| **Exchange / binding / routing key** | Enrutador de mensajes / regla que lo une a una cola / etiqueta del mensaje |
| **ACK / DLQ / DLX** | Confirmación de proceso / cola de mensajes muertos / exchange al que van |
| **Idempotencia** | Repetir una operación no cambia el resultado (aquí, por `eventId`) |
| **Tópico / partición / offset** | Flujo de eventos / fragmento ordenado / posición dentro de la partición |
| **Líder / ISR / `min.insync.replicas`** | Réplica que atiende / réplicas sincronizadas / mínimo para aceptar una escritura |
| **Consumer group / lag** | Consumidores que se reparten particiones / eventos pendientes de leer |
| **Elastic IP / grupo de seguridad** | IP pública fija / firewall con estado de AWS |

# Apéndice 2 — Si algo falla durante la presentación

| Síntoma | Causa probable | Solución |
|---|---|---|
| 401 con un token que debería ser válido | El access token venció (60 min) | Cerrar sesión, volver a entrar y copiar el token nuevo |
| La aplicación no carga o `redirect_mismatch` | URL de retorno distinta a las registradas | Entrar por `https://<api>.execute-api…/` (con la barra final) o por `http://localhost:3000/` |
| Error CORS en la consola | Origen que no está en `CORS_ALLOWED_ORIGINS` | Usar uno de los orígenes registrados |
| Panel de RabbitMQ con un solo nodo, o colas sin `+1` | `rabbit2` no se unió tras reiniciar el laboratorio | `sudo docker compose restart rabbit2` en la EC2 de RabbitMQ y esperar ~75 s |
| `verificar-mq.sh` falla en el enrutamiento | `notificaciones` está consumiendo los mensajes de prueba | `docker compose stop notificaciones` mientras se corre |
| 409 al aceptar una orden | Sin cupos del servicio en esa sucursal | Admin → Catálogo → subir los cupos |
| Kafbat o el panel de RabbitMQ no abren | Tu IP no está en el grupo de seguridad | Agregar la IP actual al grupo `cleanfresh-sg-kafka` / `cleanfresh-sg-mq` |
| Servicios sin responder justo tras encender el laboratorio | Las JVM tardan ~90 s en arrancar | Esperar y reintentar |
| `aws …` da `AccessDenied` con credenciales "válidas" | Credenciales de una sesión anterior del laboratorio | Copiar las nuevas de *AWS Details → AWS CLI* |

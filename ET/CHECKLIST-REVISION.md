# Lista de cosas a revisar antes y después de la defensa

**Formato de la presentación (actualizado por el profesor): presencial y grupal.** Cada grupo demuestra la completitud del encargo y explica los elementos de la solución, y se hacen **preguntas aleatorias a cada integrante**: los dos deben dominar todo. El detalle de cada indicador, su peso y cómo repartirse la demostración está en [`GUIA-DEFENSA-TECNICA.md`](GUIA-DEFENSA-TECNICA.md). Confirmar con el profesor la duración.

## 0. Por ir en persona (lo que cambia respecto de grabar en casa)

- [ ] **La red de la sala tiene otra IP pública.** Los grupos de seguridad solo dejan entrar a SSH, Kafbat (`:8090`) y el panel de RabbitMQ (`:15672`) desde `190.5.59.49`. **Ejecutar `.P2desplieguepermitir-mi-ip.ps1`** (detecta la IP de la red donde estás y abre solo esos puertos en los 4 grupos; con `-Quitar <ip>` retira la anterior). Hacerlo **el día anterior desde la red del lugar o desde un celular** para saber si funciona. *Estado del script: el código ya corre y llega hasta la llamada a AWS, pero no se pudo probar contra AWS porque las credenciales del laboratorio habían caducado; probarlo apenas se renueven.*
- [ ] **La red de la institución puede bloquear puertos salientes** distintos de 80 y 443 (SSH `22`, `8090`, `15672`). Llevar **el celular como punto de acceso (hotspot)** como plan B, y probarlo antes con `Test-NetConnection 3.220.33.167 -Port 8090` y `-Port 22`.
- [ ] **Encender el laboratorio de AWS Academy al menos 15 minutos antes** (los servicios tardan ~90 s y `rabbit2` puede no unirse) y recordar que **una sesión del laboratorio dura unas pocas horas**: no encenderlo demasiado temprano.
- [ ] **Llevar:** el notebook cargado y su cargador, `labsuser.pem` (ruta conocida), las cuentas de prueba (`CLAUDE.md`), y tener **iniciada sesión en AWS Academy** en el navegador.
- [ ] **Pestañas abiertas de antemano** (y ya logueadas, para no escribir claves ante el curso): la aplicación en la URL de la API Gateway, consola de API Gateway, Cognito (Users), EC2, RabbitMQ (Overview y Queues), Kafbat (Dashboard y Topics) y GitHub con los repositorios.
- [ ] **Dos terminales SSH ya conectadas:** EC2 de microservicios y EC2 de Kafka/RabbitMQ, con `docker compose ps` listo.
- [ ] **Ensayar una vez completa la demostración** y que **cada integrante responda las "posibles preguntas"** de los bloques que menos domina (guía técnica).
- [ ] **Plan B si no hay Internet o AWS falla:** capturas o un video corto de respaldo con la demostración completa, grabado de antemano. La evidencia escrita está en `EP5/EVIDENCIA-EP5.md` y `ET/PAUTA-EFT.md`.

Marca cada punto cuando lo hayas comprobado. Está ordenada por prioridad. Lo que ya está verificado figura en [`PAUTA-EFT.md`](PAUTA-EFT.md); acá solo está lo que **falta o puede romperse**.

Datos para tener a mano (los valores completos están en [`../CLAUDE.md`](../CLAUDE.md)):

| Qué | Dónde |
|---|---|
| La aplicación | https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/ |
| Cuentas de prueba | `CLAUDE.md`, sección "Usuarios de prueba" |
| Kafbat UI | http://3.220.33.167:8090 (usuario `admin`; la clave está en `~/cleanfresh-frontend/EP5/despliegue/kafka-ui/.env` de la EC2 de Kafka) |
| Panel de RabbitMQ | http://3.214.166.58:15672 (usuario y clave en el `.env` de la EC2 de RabbitMQ) |
| SSH | `ssh -i "<ruta>\labsuser.pem" ec2-user@<IP>` (IP en `CLAUDE.md`) |

---

## 1. Antes de empezar cada sesión (5 minutos)

- [ ] **Laboratorio de AWS Academy encendido** (círculo verde) y las 4 EC2 en `running`.
- [ ] **RabbitMQ: los 2 nodos en el clúster.** Panel → Overview debe mostrar `rabbit@rabbit1` y `rabbit@rabbit2`. Si solo aparece uno (pasó tras reiniciar el laboratorio): en la EC2 de RabbitMQ, `cd ~/cleanfresh-frontend/EP2/despliegue/mq && sudo docker compose restart rabbit2`, esperar ~75 s y revisar que las colas muestren `+1`.
- [ ] **Los 7 microservicios arriba** (`sudo docker compose ps` en la EC2 de microservicios) y esperar ~90 s: arrancan lento.
- [ ] **Kafka sano:** Kafbat → Brokers (3) y Consumers (`reportes-kpis` y `auditoria-registro`, lag 0).
- [ ] **Tu IP pública está permitida** en los grupos de seguridad (SSH, Kafbat `:8090` y panel de RabbitMQ `:15672`). Hoy solo está `190.5.59.49/32`: **si presentas en otra red, ver el punto 0**.
- [ ] **Credenciales del CLI vigentes** si vas a usar AWS CLI (`aws sts get-caller-identity` responde aunque estén revocadas: prueba con `aws ec2 describe-instances`).
- [ ] **Stock de prueba suficiente:** cada orden aceptada consume un cupo. Revisar los cupos de "Planchado" en Providencia (Admin → Catálogo) o ejecutar `EP2/despliegue/verificar-stock.sh` (los deja como estaban).

## 2. Recorrido en el navegador, con login real (lo más importante: nadie lo ha hecho todavía)

Desde `https://ldu36ctp17.execute-api.us-east-1.amazonaws.com/` (no desde `localhost`):

- [ ] **Iniciar sesión** lleva al Hosted UI y vuelve a la misma dirección sin `redirect_mismatch`; **cerrar sesión** también vuelve.
- [ ] **Cliente:** elige sucursal, ve los cupos ("N cupos" / "Agotado"), pide un servicio y aparece en "Tus pedidos".
- [ ] **Operador:** elige la sucursal en turno, ve el aviso del pedido nuevo, abre la orden y el selector **solo ofrece los estados siguientes válidos**. Aceptar baja el cupo en el catálogo.
- [ ] **Operador intenta un salto no permitido** (si se puede forzar) y la pantalla muestra el motivo, no un error genérico.
- [ ] **Admin → Catálogo:** edita los cupos de una sucursal, crea un servicio, desactiva una sucursal, elimina el servicio de prueba. **Recargar la página** y comprobar que los cambios siguen.
- [ ] **Admin → Analítica y Auditoría:** muestran el pedido nuevo (KPIs, ventas por hora, línea de tiempo con quién lo hizo y desde qué IP).
- [ ] **Consola del navegador sin errores de CORS** en las tres cuentas.
- [ ] **Mostrar el JWT** (pestaña Application → Session Storage, clave `oidc.user:…`, o jwt.io): claims `cognito:groups`, `client_id`, `token_use` y `scope`.
- [ ] **Permisos (403):** con el Cliente, abrir en la consola `fetch` a `/api/reportes/kpis`, `/api/auditoria`, `/api/mq/…` y `/api/kafka/…`: deben dar 403 (solo se probó con el Operador, y en cuentas anteriores).
- [ ] **Rutas del caso con token real** (Spec 051): `PUT /api/orders/{id}/status`, `GET /api/orders?status=&from=&to=`, `/api/catalog/products`, `/api/report/kpis` y `/api/audit` (solo con pruebas automáticas y 401 sin token).

## 3. Demostraciones que no se han ensayado en esta cuenta de AWS

- [ ] **RabbitMQ, demo 1:** `notificaciones` caído, el pedido se crea y el mensaje espera (`EP2/demostraciones/RABBITMQ.md`).
- [ ] **RabbitMQ, demo 2:** se cae `rabbit1` con un mensaje dentro y el otro nodo lo conserva.
- [ ] **RabbitMQ, demo 3:** un mensaje no procesable pasa por la DLQ y queda registrado.
- [ ] **Kafka, demo 5:** se detiene `kafka3` y el sistema sigue (`./verificar-kafka.sh --caida` lo hace solo).
- [ ] **Kafka, demo 6:** un mensaje que no es JSON llega a los DLT.
- [ ] **Kafka, demo 7:** el administrador crea, modifica y elimina un tópico desde el BFF (`EP5/demostraciones/KAFKA.md`, bloque de la consola del navegador).
- [ ] **RabbitMQ, administrador** (`mq-admin`): crear y eliminar una cola, un exchange y un binding por `/api/mq/**` en esta cuenta (`verificar-admin.sh`).
- [ ] **`EP2/despliegue/demo-notificaciones.sh`** completo (no se repitió tras los cambios de estados y stock).
- [ ] Recordar: **`verificar-mq.sh` se corre con `notificaciones` apagado**, o falla (lo consume).

## 4. Qué mostrar en la consola de AWS (indicadores de la Defensa)

- [ ] **API Gateway** `cleanfresh-api`: rutas (`ANY /api/{proxy+}` con JWT, `OPTIONS`, `GET /`, `GET /{proxy+}`) y el autorizador `cognito` (emisor y audiencia).
- [ ] **Cognito:** User Pool `cleanfresh-users`, sus 3 usuarios y 3 grupos, y el App Client (callbacks).
- [ ] **EC2:** las 4 instancias; **RDS:** `cleanfresh-db` sin acceso público; **grupos de seguridad** (solo los puertos necesarios).
- [ ] Tener a mano **dónde está cada compose** (apps, RabbitMQ y Kafka, uno por máquina).

## 5. Riesgos y cosas incómodas que conviene conocer

- [ ] **Registro abierto en Cognito** ("Sign up"): se decidió dejarlo así. Una cuenta nueva no tiene grupo y casi todo le da 403.
- [ ] **El Cliente recibe todas las órdenes** en `GET /api/orders`: la pantalla filtra las suyas en el navegador. Debería filtrarse en el BFF por el `username` del token (está en los pendientes de `CLAUDE.md`).
- [ ] **Las claves de las cuentas de prueba están en un repositorio público.** Cambiarlas o eliminar el User Pool al terminar.
- [ ] **Datos de prueba que ensucian el panel:** los scripts de verificación crearon órdenes (`Verificacion-…`, `cli-flujo-…`, `Demo-…`). Decidir si se dejan o se limpian antes de mostrar la analítica.
- [ ] **Limitaciones declaradas:** los 2 nodos de RabbitMQ y los 3 brokers de Kafka comparten máquina; los eventos que Kafka no recibe mientras está caído no se reenvían (falta un patrón *outbox*); dos aceptaciones simultáneas con un solo cupo no se probaron en paralelo real (la base lo garantiza con un `UPDATE` atómico).
- [ ] **Si el profesor pregunta por Azure, MSAL o Oracle:** la excepción (todo en AWS, cada recurso de Azure por su equivalente) está en la tabla de [`RESUMEN-ET.md`](RESUMEN-ET.md). Guardar la confirmación del profesor.
- [ ] **El frontend es React**, no Angular: tener lista la misma explicación.

## 6. Para que tu compañero revise el software

- [ ] Tiene el repositorio, `npm install`, y un `.env` con los valores de `CLAUDE.md` ("Variables de Entorno").
- [ ] Para **usar** la aplicación no necesita el `labsuser.pem`; sí lo necesita para entrar por SSH, y su IP debe estar permitida en los grupos de seguridad.
- [ ] El **laboratorio debe estar encendido** mientras revisa.
- [ ] Lee la [guía de estudio](GUIA-DE-ESTUDIO.md) y esta lista.

## 7. Al terminar la evaluación (cuestan dinero)

- [ ] **Liberar las 4 Elastic IP** (`54.234.252.2`, `184.73.111.61`, `3.214.166.58`, `3.220.33.167`): cobran aunque la instancia esté detenida.
- [ ] **Detener o eliminar** las 4 EC2, la RDS `cleanfresh-db` y la API Gateway `cleanfresh-api`. La RDS no siempre se detiene sola al cerrar el laboratorio.
- [ ] **Cambiar las claves de las 3 cuentas o eliminar el User Pool** (el repositorio es público).
- [ ] Borrar los archivos con secretos de tu PC si ya no los necesitas: `C:\Users\franc\.cleanfresh-secrets\` (clave de la RDS, de RabbitMQ y de las cuentas) y `C:\Users\franc\Downloads\labsuser.pem`.
- [ ] Revisar que no queden los archivos temporales `C:\Users\franc\AppData\Local\Temp\cognito-ids.json`, `sg-ids.json`, `ec2-ids.json` y `apigw.json` (solo tienen identificadores, no claves).

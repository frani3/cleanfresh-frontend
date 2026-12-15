import axios from "axios";
import { userManager, bffApiUrl } from "../authConfig";

const apiClient = axios.create({
  baseURL: bffApiUrl,
});

// A diferencia de MSAL (donde se necesitaba idToken porque el tenant
// CIAM no soportaba scopes de API custom), con Cognito sí hay un scope
// de API propio (ver REACT_APP_API_SCOPE) — por eso acá se manda el
// access_token, no el idToken.
apiClient.interceptors.request.use(async (config) => {
  let user = await userManager.getUser();

  if (!user || user.expired) {
    user = await userManager.signinSilent().catch(() => null);
  }

  if (!user) {
    throw new Error("apiService: no hay una sesión activa para autenticar la petición.");
  }

  config.headers = config.headers || {};
  config.headers.Authorization = `Bearer ${user.access_token}`;
  return config;
});

export async function getHealth() {
  const response = await apiClient.get("/health");
  return response.data;
}

// Traduce la forma del catálogo que expone el BFF (nombre/precio/
// duracionHoras/sucursales) a la que ya espera el resto del frontend
// (name/price/eta/branches) — así los componentes no necesitan saber
// que del otro lado hay un DTO distinto.
// Specs 048 y 050: además trae el stock por sucursal (`stock`, los cupos) y la descripción.
function mapService(item) {
  return {
    id: item.id,
    name: item.nombre,
    description: item.descripcion || "",
    price: item.precio,
    eta: `${item.duracionHoras}h`,
    branches: item.sucursales,
    stock: item.cupos || {},
  };
}

export async function getCatalog() {
  const response = await apiClient.get("/catalog");
  return response.data.map(mapService);
}

// Specs 048 y 050 (solo Admin): crear, editar y eliminar servicios del catálogo y fijar sus cupos por sucursal. El cuerpo
// ya viene armado (ver utils/catalog.js). Los errores (400, 403, 404, 409, 503) los maneja quien llama.
export async function createService(request) {
  const response = await apiClient.post("/catalog", request);
  return mapService(response.data);
}

export async function updateService(id, request) {
  const response = await apiClient.put(`/catalog/${encodeURIComponent(id)}`, request);
  return mapService(response.data);
}

export async function deleteService(id) {
  await apiClient.delete(`/catalog/${encodeURIComponent(id)}`);
}

export async function setServiceStock(id, sucursal, cupos) {
  const response = await apiClient.put(`/catalog/${encodeURIComponent(id)}/stock`, { sucursal, cupos });
  return mapService(response.data);
}

// El motivo de un error del BFF: el mensaje que trae (por ejemplo "Sin cupos de Planchado en Providencia") o, si no, un
// texto según el código.
export function describeApiError(error, porDefecto = "error desconocido.") {
  const message = error?.response?.data?.message;
  if (message) return message;
  const status = error?.response?.status;
  if (status === 403) return "no tienes permiso para esta acción.";
  if (status === 404) return "ya no existe.";
  if (status === 409) return "la operación no es posible en el estado actual.";
  if (status === 503) return "el servicio no está disponible, intenta de nuevo en un momento.";
  return error?.message || porDefecto;
}

// Idem para órdenes: numeroOrden/cliente/servicio/estado/fecha/total/
// sucursal -> id/customer/service/status/createdAt/price/branch.
function mapOrder(item, actor) {
  return {
    id: item.numeroOrden,
    // Spec 032: customer es lo que se muestra (nombre legible si el backend lo tiene, si no
    // el identificador); customerId es el identificador estable de Cognito, que es con lo
    // que se sabe de quién es la orden.
    customer: item.clienteNombre || item.cliente,
    customerId: item.cliente,
    branch: item.sucursal,
    service: item.servicio,
    price: item.total,
    status: item.estado,
    createdAt: item.fecha,
    // Spec 036: instante exacto de creación (ISO-8601, UTC); null en las órdenes anteriores, que solo
    // tienen la fecha.
    createdAtTime: item.fechaHora || null,
    // El backend no trackea quién hizo cada cambio de estado; arrancamos
    // el historial con una sola entrada "de origen" (Spec 020) y a partir
    // de acá el frontend va sumando entradas reales por sesión. Para un
    // pedido recién creado (Spec 025) sí sabemos quién fue: quien llamó
    // a createOrder().
    history: [{ status: item.estado, actor: actor || "Sistema", timestamp: item.fecha }],
  };
}

// `sucursal` es opcional: el BFF la usa para el Operador (Spec 019); si
// no se pasa, el BFF cae a su mapeo fijo email->sucursal (Spec 016).
export async function getOrders(sucursal) {
  const response = await apiClient.get("/orders", {
    params: sucursal ? { sucursal } : undefined,
  });
  return response.data.map((item) => mapOrder(item));
}

// Spec 025: crea un pedido real en el backend (POST), visible para
// cualquier sesión que después haga GET /orders — a diferencia del
// resto del CRUD de este frontend, que solo vive en el estado de React.
// El BFF ignora cualquier "cliente" que se mande acá: lo resuelve del
// JWT de la sesión.
export async function createOrder({ service, price, branch }) {
  const response = await apiClient.post("/orders", {
    servicio: service,
    total: price,
    sucursal: branch,
  });
  return mapOrder(response.data, response.data.cliente);
}

// Spec 030: cambia el estado de una orden en el backend (antes solo vivía
// en el estado de React). `numeroOrden` es el id que usa la pantalla
// (ORD-0014). El Operador manda su sucursal en turno: el BFF solo le deja
// cambiar órdenes de esa sucursal.
export async function updateOrderStatus(numeroOrden, estado, sucursal) {
  const response = await apiClient.put(
    `/orders/${encodeURIComponent(numeroOrden)}/estado`,
    { estado },
    { params: sucursal ? { sucursal } : undefined }
  );
  return response.data;
}

// Spec 030: avisos del usuario de la sesión. El BFF decide cuáles le
// corresponden según su rol; el Operador indica su sucursal en turno.
export async function getNotifications(sucursal) {
  const response = await apiClient.get("/notificaciones", {
    params: sucursal ? { sucursal } : undefined,
  });
  return response.data;
}

export async function markNotificationsRead(sucursal) {
  await apiClient.post("/notificaciones/leidas", null, {
    params: sucursal ? { sucursal } : undefined,
  });
}

// Spec 034: marca UN aviso como leído. El BFF toma el destinatario del token; el Operador
// manda su sucursal en turno. Un aviso ajeno o inexistente responde 404.
export async function markNotificationRead(id, sucursal) {
  await apiClient.post(`/notificaciones/${encodeURIComponent(id)}/leida`, null, {
    params: sucursal ? { sucursal } : undefined,
  });
}

// Spec 045: reportes calculados con los eventos de Kafka (solo Admin). `range` es last1h, last24h, last7d o last30d.
export async function getReportKpis(range) {
  const response = await apiClient.get("/reportes/kpis", { params: { range } });
  return response.data;
}

export async function getSalesByHour(range) {
  const response = await apiClient.get("/reportes/ventas-por-hora", { params: { range } });
  return response.data;
}

export async function getTopServices(range) {
  const response = await apiClient.get("/reportes/top-servicios", { params: { range, limite: 5 } });
  return response.data;
}

export async function getBranchReport(range) {
  const response = await apiClient.get("/reportes", { params: { range } });
  return response.data;
}

// Spec 045: auditoría de Kafka (solo Admin). `params` son los filtros ya armados (usuario, tipo, entidadId, desde, hasta, pagina, tamano).
export async function getAuditLog(params) {
  const response = await apiClient.get("/auditoria", { params });
  return response.data;
}

export async function getAuditTypes() {
  const response = await apiClient.get("/auditoria/tipos");
  return response.data;
}

// La historia completa de una orden: cada estado con quién lo hizo y desde dónde.
export async function getOrderTrace(numeroOrden) {
  const response = await apiClient.get(`/auditoria/ordenes/${encodeURIComponent(numeroOrden)}`);
  return response.data;
}

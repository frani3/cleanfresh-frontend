// Lógica pura del catálogo (Specs 048 y 050): pasar el servicio de la pantalla al cuerpo que espera el BFF, y el texto del
// stock. Está separada de los componentes para probarla sin navegador.

// "24h" -> 24. Si no es un número reconocible devuelve null y el backend responde 400.
export function etaToHours(eta) {
  const match = /^(\d+(?:[.,]\d+)?)\s*h?$/i.exec(String(eta ?? "").trim());
  return match ? Number(match[1].replace(",", ".")) : null;
}

// El servicio como lo maneja la pantalla ({ name, price, eta, branches, stock, description }) -> el cuerpo de
// POST /api/catalog y PUT /api/catalog/{id}. `disponible` es true si se ofrece en al menos una sucursal.
export function serviceToRequest(service) {
  const branches = service.branches || {};
  return {
    nombre: (service.name || "").trim(),
    descripcion: service.description || "",
    precio: service.price,
    duracionHoras: etaToHours(service.eta),
    disponible: Object.values(branches).some(Boolean),
    sucursales: branches,
    cupos: service.stock || undefined,
  };
}

// Cupos de un servicio en una sucursal; undefined si no se conocen (servicio sin stock cargado).
export function stockIn(service, branch) {
  const value = service?.stock?.[branch];
  return Number.isInteger(value) ? value : undefined;
}

// "12 cupos", "1 cupo" o "Agotado" (0). Sin dato devuelve "".
export function stockLabel(cupos) {
  if (!Number.isInteger(cupos)) return "";
  if (cupos === 0) return "Agotado";
  return cupos === 1 ? "1 cupo" : `${cupos} cupos`;
}

// Un cupo es válido si es un entero igual o mayor que 0 (lo mismo que exige el backend).
export function isValidStock(value) {
  const text = String(value ?? "").trim();
  return /^\d+$/.test(text);
}

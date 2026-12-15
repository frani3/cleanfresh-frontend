import { etaToHours, isValidStock, serviceToRequest, stockIn, stockLabel } from "./catalog";

describe("etaToHours", () => {
  test("saca las horas del tiempo de entrega", () => {
    expect(etaToHours("24h")).toBe(24);
    expect(etaToHours("2h")).toBe(2);
    expect(etaToHours("1.5h")).toBe(1.5);
    expect(etaToHours("12")).toBe(12);
  });

  test("un valor que no es un tiempo devuelve null", () => {
    expect(etaToHours("rápido")).toBeNull();
    expect(etaToHours("")).toBeNull();
    expect(etaToHours(undefined)).toBeNull();
  });
});

describe("serviceToRequest", () => {
  const servicio = {
    name: "  Planchado ",
    description: "Planchado de prendas",
    price: 15000,
    eta: "1h",
    branches: { Providencia: true, Maipú: false },
    stock: { Providencia: 20, Maipú: 0 },
  };

  test("arma el cuerpo que espera el BFF", () => {
    expect(serviceToRequest(servicio)).toEqual({
      nombre: "Planchado",
      descripcion: "Planchado de prendas",
      precio: 15000,
      duracionHoras: 1,
      disponible: true,
      sucursales: { Providencia: true, Maipú: false },
      cupos: { Providencia: 20, Maipú: 0 },
    });
  });

  test("sin ninguna sucursal habilitada el servicio queda no disponible", () => {
    expect(serviceToRequest({ ...servicio, branches: { Providencia: false } }).disponible).toBe(false);
  });

  test("sin stock cargado no manda cupos (el backend usa el valor por defecto)", () => {
    expect(serviceToRequest({ ...servicio, stock: undefined }).cupos).toBeUndefined();
  });
});

describe("stock", () => {
  test("stockIn devuelve los cupos de la sucursal o undefined", () => {
    expect(stockIn({ stock: { Providencia: 7 } }, "Providencia")).toBe(7);
    expect(stockIn({ stock: { Providencia: 0 } }, "Providencia")).toBe(0);
    expect(stockIn({ stock: {} }, "Maipú")).toBeUndefined();
    expect(stockIn({}, "Maipú")).toBeUndefined();
  });

  test("stockLabel escribe el stock y marca el agotado", () => {
    expect(stockLabel(12)).toBe("12 cupos");
    expect(stockLabel(1)).toBe("1 cupo");
    expect(stockLabel(0)).toBe("Agotado");
    expect(stockLabel(undefined)).toBe("");
  });

  test("isValidStock acepta enteros desde 0 y rechaza negativos, decimales y vacío", () => {
    expect(isValidStock("0")).toBe(true);
    expect(isValidStock("25")).toBe(true);
    expect(isValidStock("-1")).toBe(false);
    expect(isValidStock("2.5")).toBe(false);
    expect(isValidStock("")).toBe(false);
    expect(isValidStock("abc")).toBe(false);
  });
});

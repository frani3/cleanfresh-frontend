#!/bin/bash
# Verifica el stock del catálogo y el flujo estricto de estados (Spec 048), contra orders (:8081) y catalog (:8082) de esta máquina:
#   1. Aceptar una orden descuenta 1 cupo; cancelarla lo devuelve.
#   2. Sin cupos no se puede aceptar (409) y la orden sigue CREADO; al devolver un cupo, se acepta.
#   3. Un cupo fijado por el Admin (PUT /stock) se respeta.
#   4. Con el catálogo caído, aceptar responde 503 y la orden no cambia.
# Se ejecuta en la EC2 de los microservicios, desde EP2/despliegue. Deja el stock como estaba. Necesita docker compose (paso 4).
cd "$(dirname "$0")"
ORDERS=${ORDERS_URL:-localhost:8081}
CATALOG=${CATALOG_URL:-localhost:8082}
fallos=0
ok()    { printf '  \033[32mOK\033[0m   %s\n' "$1"; }
fallo() { printf '  \033[31mFALLO\033[0m %s\n' "$1"; fallos=$((fallos+1)); }
json=(-H 'Content-Type: application/json')

SERVICIO="Planchado"; SUCURSAL="Providencia"; ID=3   # id de "Planchado" en el catálogo sembrado
cupos() { curl -s "$CATALOG/api/catalog/$ID" | grep -o "\"$SUCURSAL\":[0-9]*" | tail -1 | cut -d: -f2; }
crear() { curl -s -X POST "$ORDERS/api/orders" "${json[@]}" -d "{\"cliente\":\"verif-stock\",\"servicio\":\"$SERVICIO\",\"total\":9500,\"sucursal\":\"$SUCURSAL\"}" | grep -o 'ORD-[0-9]*' | head -1; }
estado() { curl -s -o /tmp/vs.out -w '%{http_code}' -X PUT "$ORDERS/api/orders/$1/estado" "${json[@]}" -d "{\"estado\":\"$2\"}"; }
fijar() { curl -s -o /dev/null -w '%{http_code}' -X PUT "$CATALOG/api/catalog/$ID/stock" "${json[@]}" -d "{\"sucursal\":\"$SUCURSAL\",\"cupos\":$1}"; }
estado_de() { curl -s "$ORDERS/api/orders" | grep -o "\"numeroOrden\":\"$1\"[^}]*" | grep -o '"estado":"[^"]*"' | head -1 | cut -d'"' -f4; }

ORIGINAL=$(cupos)
echo "Stock inicial de $SERVICIO en $SUCURSAL: $ORIGINAL cupos"
[ -n "$ORIGINAL" ] || { echo "No se pudo leer el stock (¿catalog arriba?)"; exit 1; }

echo "1) Aceptar descuenta un cupo y cancelar lo devuelve"
fijar 10 >/dev/null
A=$(crear); [ -n "$A" ] && ok "orden creada: $A (crear no descuenta stock: $(cupos) cupos)" || fallo "no se creó la orden"
[ "$(cupos)" = "10" ] || fallo "crear la orden cambió el stock"
[ "$(estado "$A" ACEPTADO)" = "200" ] && ok "$A aceptada" || fallo "no se aceptó $A"
[ "$(cupos)" = "9" ] && ok "aceptar descontó 1 cupo (10 -> 9)" || fallo "stock tras aceptar: $(cupos) (se esperaba 9)"
estado "$A" ACEPTADO >/dev/null
[ "$(cupos)" = "9" ] && ok "repetir ACEPTADO no descuenta dos veces" || fallo "repetir ACEPTADO cambió el stock a $(cupos)"
[ "$(estado "$A" CANCELADO)" = "200" ] && ok "$A cancelada" || fallo "no se canceló $A"
[ "$(cupos)" = "10" ] && ok "cancelar una orden aceptada devolvió el cupo (9 -> 10)" || fallo "stock tras cancelar: $(cupos) (se esperaba 10)"
C=$(crear); estado "$C" CANCELADO >/dev/null
[ "$(cupos)" = "10" ] && ok "cancelar una orden que nunca se aceptó no toca el stock" || fallo "cancelar una orden sin aceptar cambió el stock a $(cupos)"

echo "2) Sin cupos no se puede aceptar"
fijar 1 >/dev/null
B1=$(crear); B2=$(crear)
[ "$(estado "$B1" ACEPTADO)" = "200" ] && ok "$B1 aceptada con el último cupo (1 -> $(cupos))" || fallo "no se aceptó $B1"
cod=$(estado "$B2" ACEPTADO)
[ "$cod" = "409" ] && ok "$B2 no se acepta sin cupos (HTTP 409): $(grep -o '"message":"[^"]*' /tmp/vs.out | cut -d'"' -f4)" || fallo "aceptar sin cupos respondió HTTP $cod (se esperaba 409)"
[ "$(estado_de "$B2")" = "CREADO" ] && ok "la orden sin cupos sigue CREADO" || fallo "la orden quedó en $(estado_de "$B2")"
estado "$B1" CANCELADO >/dev/null
[ "$(estado "$B2" ACEPTADO)" = "200" ] && ok "al devolverse un cupo, $B2 sí se acepta" || fallo "no se aceptó $B2 tras devolver un cupo"
estado "$B2" CANCELADO >/dev/null

echo "3) El Admin fija los cupos"
[ "$(fijar -1)" = "400" ] && ok "un cupo negativo se rechaza (HTTP 400)" || fallo "un cupo negativo no respondió 400"
[ "$(fijar 7)" = "200" ] && [ "$(cupos)" = "7" ] && ok "fijar 7 cupos queda guardado" || fallo "no se guardó el stock fijado"

echo "4) Con el catálogo caído no se acepta (503) y la orden no cambia"
D=$(crear)
docker compose stop catalog >/dev/null 2>&1; sleep 3
cod=$(estado "$D" ACEPTADO)
[ "$cod" = "503" ] && ok "sin catálogo, aceptar responde 503: $(grep -o '"message":"[^"]*' /tmp/vs.out | cut -d'"' -f4)" || fallo "con el catálogo caído respondió HTTP $cod (se esperaba 503)"
[ "$(estado_de "$D")" = "CREADO" ] && ok "la orden sigue CREADO (no se aceptó sin reservar el cupo)" || fallo "la orden quedó en $(estado_de "$D")"
docker compose start catalog >/dev/null 2>&1
for i in $(seq 1 30); do [ -n "$(cupos)" ] && break; sleep 4; done
estado "$D" CANCELADO >/dev/null

fijar "$ORIGINAL" >/dev/null
[ "$(cupos)" = "$ORIGINAL" ] && ok "stock restaurado ($ORIGINAL cupos)" || fallo "no se restauró el stock"
echo
[ "$fallos" = "0" ] && echo "Todo OK" || { echo "$fallos comprobación(es) fallaron"; exit 1; }

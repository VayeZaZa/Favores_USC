"use strict";
const test = require("node:test");
const assert = require("node:assert/strict");
const { enviarNotificacion } = require("../envio");
function escenario() {
  const enviados = [], confirmados = new Set(), quitados = [];
  const opciones = {
    id: "n1", datos: { idDestinatario: "autor", idEmisor: "ayudante", tipo: "favor",
      idReferencia: "f1", titulo: "Favor aceptado", mensaje: "Revisa tu favor" },
    listar: async (uid) => { assert.equal(uid, "autor"); return [{id: "d1", token: "t1"}, {id: "d2", token: "t2"}]; },
    entregado: async (d) => confirmados.has(d.id),
    confirmar: async (d) => { confirmados.add(d.id); },
    quitar: async (d) => { quitados.push(d.id); },
    send: async (m) => { enviados.push(m); },
  };
  return { opciones, enviados, confirmados, quitados };
}
test("envía a ambos dispositivos con payload visible y destino, sin depender de la app", async () => {
  const s = escenario();
  await enviarNotificacion(s.opciones);
  assert.equal(s.enviados.length, 2);
  assert.equal(s.enviados[0].android.priority, "high");
  assert.equal(s.enviados[0].android.notification.channelId, "favores_usc");
  assert.equal(s.enviados[0].notification.title, "Favor aceptado");
  assert.equal(s.enviados[0].data.idDestinatario, "autor");
  await enviarNotificacion(s.opciones);
  assert.equal(s.enviados.length, 2);
});
test("un token inválido se retira sin impedir los demás envíos", async () => {
  const s = escenario();
  s.opciones.send = async (m) => {
    if (m.token === "t1") throw Object.assign(new Error(), { code: "messaging/registration-token-not-registered" });
    s.enviados.push(m);
  };
  await enviarNotificacion(s.opciones);
  assert.deepEqual(s.quitados, ["d1"]);
  assert.equal(s.enviados.length, 1);
});
test("reintenta solo el dispositivo fallido y no filtra tokens en errores", async () => {
  const s = escenario();
  s.opciones.send = async (m) => {
    if (m.token === "t1") throw new Error("secreto-token");
    s.enviados.push(m);
  };
  await assert.rejects(enviarNotificacion(s.opciones), /^Error: Envíos pendientes de reintento: 1$/);
  s.opciones.send = async (m) => { s.enviados.push(m); };
  await enviarNotificacion(s.opciones);
  assert.deepEqual(s.enviados.map(m => m.token), ["t2", "t1"]);
});
test("sin token no envía y datos inválidos no consultan dispositivos", async () => {
  const s = escenario();
  s.opciones.listar = async () => [];
  assert.equal((await enviarNotificacion(s.opciones)).enviados, 0);
  s.opciones.listar = async () => { throw new Error("No debe consultar"); };
  for (const cambio of [{tipo: "desconocido"}, {idDestinatario: "../otro"}, {titulo: ""}]) {
    assert.equal((await enviarNotificacion({...s.opciones, datos: {...s.opciones.datos, ...cambio}})).invalidas, 1);
  }
});
test("si falla el recibo después de enviar, conserva la etiqueta al reintentar", async () => {
  const s = escenario();
  s.opciones.confirmar = async () => { throw new Error("sin red"); };
  await assert.rejects(enviarNotificacion(s.opciones));
  s.opciones.confirmar = async (d) => { s.confirmados.add(d.id); };
  await enviarNotificacion(s.opciones);
  assert.equal(s.enviados.length, 4);
  assert.ok(s.enviados.every(m => m.android.notification.tag === "n1"));
});

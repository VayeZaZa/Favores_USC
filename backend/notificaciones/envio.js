"use strict";

function valido(id, n) {
  const identificador = (v) => typeof v === "string" && v.length > 0 &&
    v.length <= 128 && !v.includes("/") && v !== "." && v !== "..";
  return identificador(id) && n && identificador(n.idDestinatario) &&
    identificador(n.idEmisor) && identificador(n.idReferencia) &&
    ["favor", "objeto", "chat", "solicitud", "insignia"].includes(n.tipo) &&
    typeof n.titulo === "string" && n.titulo.length > 0 && n.titulo.length <= 200 &&
    typeof n.mensaje === "string" && n.mensaje.length <= 1000;
}

async function enviarNotificacion({ id, datos, listar, entregado, confirmar, quitar, send }) {
  if (!valido(id, datos)) return { invalidas: 1, enviados: 0 };
  const dispositivos = await listar(datos.idDestinatario);
  let enviados = 0;
  let fallos = 0;
  for (const dispositivo of dispositivos) {
    try {
      if (typeof dispositivo.token !== "string" || !dispositivo.token ||
          await entregado(dispositivo)) continue;
      try {
        await send({
          token: dispositivo.token,
          notification: { title: datos.titulo, body: datos.mensaje },
          data: { idNotificacion: id, idDestinatario: datos.idDestinatario,
            tipo: datos.tipo, idReferencia: datos.idReferencia },
          android: { priority: "high", ttl: 24 * 60 * 60 * 1000,
            notification: { channelId: "favores_usc", icon: "ic_notificacion", tag: id } },
        });
      } catch (error) {
        if (["messaging/registration-token-not-registered", "messaging/invalid-registration-token"].includes(error.code)) {
          await quitar(dispositivo);
          continue;
        }
        throw error;
      }
      // Si falla este guardado tras enviar, un reintento puede repetir el push.
      // La etiqueta estable reemplaza el aviso en Android; no es exactly-once.
      await confirmar(dispositivo);
      enviados++;
    } catch (_) {
      fallos++;
    }
  }
  if (fallos) throw new Error(`Envíos pendientes de reintento: ${fallos}`);
  return { invalidas: 0, enviados };
}

module.exports = { valido, enviarNotificacion };

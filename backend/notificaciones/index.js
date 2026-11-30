"use strict";
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { enviarNotificacion } = require("./envio");
initializeApp();

exports.enviarNotificacionPush = onDocumentCreated({
  document: "notificaciones/{id}", region: "us-west1",
  retry: true, maxInstances: 5, timeoutSeconds: 120,
}, async (evento) => {
  if (!evento.data) return;
  const db = getFirestore();
  await enviarNotificacion({
    id: evento.params.id, datos: evento.data.data(),
    listar: async (uid) => (await db.collection("usuarios").doc(uid)
      .collection("dispositivosPush").get()).docs.map((doc) => ({
        id: doc.id, token: doc.data().token, ref: doc.ref,
      })),
    entregado: async (dispositivo) => (await evento.data.ref
      .collection("entregasPush").doc(dispositivo.id).get()).exists,
    confirmar: (dispositivo) => evento.data.ref.collection("entregasPush")
      .doc(dispositivo.id).set({ fecha: FieldValue.serverTimestamp() }),
    quitar: (dispositivo) => dispositivo.ref.delete(),
    send: (mensaje) => getMessaging().send(mensaje),
  });
});

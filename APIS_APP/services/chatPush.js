// Envia notificação push (Firebase Cloud Messaging) para o app do cliente
// quando um funcionário responde no chat. O token FCM fica persistido em
// `clientes.fcm_token` (ver APIS_APP/routes/auth-app.js:126), não no Map em
// memória usado por src/server.js (mecanismo separado e não-persistente).
//
// Mesma estrutura de mensagem (notification/android/apns) usada em
// APIS_APP/src/server.js:586-608 (função sendPushNotification).
async function enviarPushNovaMensagem(supabase, admin, { cnpjDestino, remetenteNome, conteudo, conversaId }) {
  try {
    const { data: cliente, error } = await supabase
      .from('clientes')
      .select('fcm_token')
      .eq('cnpj', cnpjDestino)
      .single();

    if (error || !cliente || !cliente.fcm_token) {
      return false;
    }

    const message = {
      notification: {
        title: remetenteNome,
        body: conteudo,
      },
      data: {
        tipo: 'nova_mensagem_chat',
        conversa_id: String(conversaId),
      },
      token: cliente.fcm_token,
      android: {
        notification: {
          icon: 'ic_launcher',
          sound: 'default',
          clickAction: 'FLUTTER_NOTIFICATION_CLICK'
        }
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
            category: 'FLUTTER_NOTIFICATION_CLICK'
          }
        }
      }
    };

    await admin.messaging().send(message);
    return true;
  } catch (error) {
    console.error('Erro ao enviar push de nova mensagem do chat:', error);
    return false;
  }
}

module.exports = { enviarPushNovaMensagem };

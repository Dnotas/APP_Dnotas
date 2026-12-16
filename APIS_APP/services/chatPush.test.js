const { enviarPushNovaMensagem } = require('./chatPush');

test('sem fcm_token cadastrado, nao chama o Firebase e retorna false', async () => {
  const supabase = { from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { fcm_token: null }, error: null }) }) }) }) };
  const send = jest.fn();
  const admin = { messaging: () => ({ send }) };
  const ok = await enviarPushNovaMensagem(supabase, admin, { cnpjDestino: '123', remetenteNome: 'Ana', conteudo: 'oi', conversaId: 'c1' });
  expect(ok).toBe(false);
  expect(send).not.toHaveBeenCalled();
});

test('com fcm_token, manda a notificacao com data.tipo=nova_mensagem_chat e retorna true', async () => {
  const supabase = { from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { fcm_token: 'TOKEN123' }, error: null }) }) }) }) };
  const send = jest.fn().mockResolvedValue('message-id-1');
  const admin = { messaging: () => ({ send }) };
  const ok = await enviarPushNovaMensagem(supabase, admin, { cnpjDestino: '123', remetenteNome: 'Ana', conteudo: 'oi', conversaId: 'c1' });
  expect(ok).toBe(true);
  const mensagemEnviada = send.mock.calls[0][0];
  expect(mensagemEnviada.token).toBe('TOKEN123');
  expect(mensagemEnviada.data.tipo).toBe('nova_mensagem_chat');
  expect(mensagemEnviada.data.conversa_id).toBe('c1');
});

test('se o Firebase falhar, nao propaga erro, retorna false', async () => {
  const supabase = { from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { fcm_token: 'TOKEN123' }, error: null }) }) }) }) };
  const admin = { messaging: () => ({ send: jest.fn().mockRejectedValue(new Error('fcm fora do ar')) }) };
  const ok = await enviarPushNovaMensagem(supabase, admin, { cnpjDestino: '123', remetenteNome: 'Ana', conteudo: 'oi', conversaId: 'c1' });
  expect(ok).toBe(false);
});

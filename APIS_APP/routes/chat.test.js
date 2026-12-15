jest.mock('@supabase/supabase-js');
jest.mock('firebase-admin', () => ({ messaging: () => ({ send: jest.fn() }) }));
const { createClient } = require('@supabase/supabase-js');
const request = require('supertest');
const express = require('express');

function appComChatRouter(supabaseMock) {
  createClient.mockReturnValue(supabaseMock);
  const chatRoutes = require('../routes/chat');
  const app = express();
  app.use(express.json());
  app.use('/api/chat', chatRoutes);
  return app;
}

test('envia audio m4a com sucesso', async () => {
  const supabaseMock = {
    from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { nome_empresa: 'Empresa X' }, error: null }) }) }) }),
    rpc: async () => ({ data: 'msg-1', error: null }),
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/messages/send')
    .field('conversa_id', 'conv-1')
    .field('cliente_cnpj', '123')
    .field('conteudo', '[audio]')
    .field('tipo_conteudo', 'audio')
    .attach('arquivo', Buffer.from('fake-audio'), { filename: 'nota.m4a', contentType: 'audio/mp4' });
  expect(res.status).toBe(200);
  expect(res.body.success).toBe(true);
});

test('rejeita tipo de arquivo nao permitido', async () => {
  const app = appComChatRouter({});
  const res = await request(app)
    .post('/api/chat/messages/send')
    .field('conversa_id', 'conv-1')
    .field('cliente_cnpj', '123')
    .field('conteudo', 'oi')
    .attach('arquivo', Buffer.from('x'), { filename: 'virus.exe', contentType: 'application/octet-stream' });
  expect(res.status).toBe(500);
  expect(res.body.success).toBe(false);
});

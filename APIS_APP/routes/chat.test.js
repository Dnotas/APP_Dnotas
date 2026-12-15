jest.mock('@supabase/supabase-js');
jest.mock('firebase-admin', () => ({ messaging: () => ({ send: jest.fn() }) }));
const request = require('supertest');
const express = require('express');
const fs = require('fs');
const path = require('path');

// `chat.js` cria o cliente Supabase (`createClient(...)`) uma única vez, no
// require do módulo. Sem `jest.resetModules()`, requires subsequentes nos
// testes reaproveitam o módulo já cacheado e o `supabase` interno fica preso
// no mock da primeira chamada — testes seguintes com outro `supabaseMock`
// passariam a usar o mock errado silenciosamente. Resetar o registry e
// reconfigurar o mock antes de cada `require('../routes/chat')` garante que
// cada teste (e cada novo describe block das tarefas 2 e 4) tenha seu próprio
// `supabase` isolado.
function appComChatRouter(supabaseMock) {
  jest.resetModules();
  const { createClient } = require('@supabase/supabase-js');
  createClient.mockReturnValue(supabaseMock);
  const chatRoutes = require('../routes/chat');
  const app = express();
  app.use(express.json());
  app.use('/api/chat', chatRoutes);
  return app;
}

afterEach(() => {
  // As rotas de upload usam multer.diskStorage de verdade (não mockado);
  // remove os arquivos gravados em disco durante os testes.
  fs.rmSync(path.join(__dirname, '..', 'uploads', 'chat'), { recursive: true, force: true });
});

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

test('nao vaza o mock do supabase de um teste para outro (regressao do cache de modulo)', async () => {
  const mockA = {
    from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { nome_empresa: 'Empresa A' }, error: null }) }) }) }),
    rpc: async () => ({ data: 'msg-A', error: null }),
  };
  const mockB = {
    from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { nome_empresa: 'Empresa B' }, error: null }) }) }) }),
    rpc: async () => ({ data: 'msg-B', error: null }),
  };

  const appA = appComChatRouter(mockA);
  const resA = await request(appA)
    .post('/api/chat/messages/send')
    .field('conversa_id', 'conv-1')
    .field('cliente_cnpj', '123')
    .field('conteudo', 'oi');
  expect(resA.body.data.mensagem_id).toBe('msg-A');

  const appB = appComChatRouter(mockB);
  const resB = await request(appB)
    .post('/api/chat/messages/send')
    .field('conversa_id', 'conv-1')
    .field('cliente_cnpj', '456')
    .field('conteudo', 'oi');
  expect(resB.body.data.mensagem_id).toBe('msg-B');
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

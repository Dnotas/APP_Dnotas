jest.mock('@supabase/supabase-js');
jest.mock('firebase-admin', () => ({ messaging: () => ({ send: jest.fn() }) }));
// As outras rotas montadas por server.js têm suas próprias dependências (algumas
// crescem até process.exit(1) se faltar variável de ambiente, ver config/supabase.js) —
// mockadas como routers vazios pra isolar só o que este arquivo testa: as rotas
// de FCM definidas diretamente em server.js.
jest.mock('../routes/webhook', () => require('express').Router());
jest.mock('../routes/client-filiais', () => require('express').Router());
jest.mock('../routes/auth-app', () => require('express').Router());
jest.mock('../routes/chat', () => require('express').Router());
jest.mock('../routes/admin', () => require('express').Router());
jest.mock('../routes/funcionarios', () => require('express').Router());

const request = require('supertest');

// Mesmo padrão de routes/chat.test.js: reseta o registry de módulos e reconfigura
// o mock do createClient antes de cada require('./server'), pra cada teste ter
// seu próprio `supabase` isolado.
function appComSupabaseMock(supabaseMock) {
  jest.resetModules();
  const { createClient } = require('@supabase/supabase-js');
  createClient.mockReturnValue(supabaseMock);
  return require('./server');
}

describe('POST /api/fcm/register', () => {
  it('persiste o token FCM em clientes.fcm_token, não só em memória', async () => {
    const eqMock = jest.fn().mockResolvedValue({ error: null });
    const updateMock = jest.fn(() => ({ eq: eqMock }));
    const fromMock = jest.fn(() => ({ update: updateMock }));
    const supabaseMock = { from: fromMock };

    const app = appComSupabaseMock(supabaseMock);

    const res = await request(app)
      .post('/api/fcm/register')
      .send({ cnpj: '12.345.678/0001-00', fcm_token: 'tok123', platform: 'ios' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(fromMock).toHaveBeenCalledWith('clientes');
    expect(updateMock).toHaveBeenCalledWith({ fcm_token: 'tok123' });
    expect(eqMock).toHaveBeenCalledWith('cnpj', '12345678000100');
  });

  it('continua respondendo sucesso mesmo se a gravação no banco falhar (não derruba o registro em memória)', async () => {
    const eqMock = jest.fn().mockResolvedValue({ error: { message: 'boom' } });
    const updateMock = jest.fn(() => ({ eq: eqMock }));
    const fromMock = jest.fn(() => ({ update: updateMock }));
    const supabaseMock = { from: fromMock };

    const app = appComSupabaseMock(supabaseMock);

    const res = await request(app)
      .post('/api/fcm/register')
      .send({ cnpj: '12345678000100', fcm_token: 'tok456', platform: 'android' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
  });
});

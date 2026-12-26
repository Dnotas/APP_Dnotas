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

// Builder de chain .select(...).eq(...)....single()/.maybeSingle() — aceita
// qualquer quantidade de .eq() antes do fechamento.
function chainEq(resultado) {
  const node = {
    eq: () => node,
    single: async () => resultado,
    maybeSingle: async () => resultado,
  };
  return node;
}

function authGetUserOk(userId = 'auth-1') {
  return async () => ({ data: { user: { id: userId } }, error: null });
}

describe('POST /api/solicitacoes/relatorio', () => {
  it('deriva filial_id do cadastro do cliente, ignorando qualquer filial_id mandado no corpo', async () => {
    const fromClientes = { select: () => chainEq({ data: { filial_id: 'filial-real' }, error: null }) };
    const insertMock = jest.fn(() => ({ select: async () => ({ data: [{ id: 'sol-1' }], error: null }) }));
    const fromSolicitacoes = { insert: insertMock };

    const from = jest.fn((table) => {
      if (table === 'clientes') return fromClientes;
      if (table === 'solicitacoes_relatorios') return fromSolicitacoes;
      throw new Error(`tabela inesperada: ${table}`);
    });

    const app = appComSupabaseMock({ from });

    const res = await request(app)
      .post('/api/solicitacoes/relatorio')
      .send({
        cliente_cnpj: '12345678000100',
        data_inicio: '2026-01-01',
        data_fim: '2026-01-01',
        tipo_periodo: 'dia_unico',
        filial_id: 'filial-forjada'
      });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(insertMock).toHaveBeenCalledWith([
      expect.objectContaining({ filial_id: 'filial-real' })
    ]);
  });
});

describe('GET /api/admin/solicitacoes/pendentes', () => {
  it('rejeita sem token', async () => {
    const app = appComSupabaseMock({ from: jest.fn(), auth: { getUser: jest.fn() } });
    const res = await request(app).get('/api/admin/solicitacoes/pendentes');
    expect(res.status).toBe(401);
  });

  it('funcionário comum só vê solicitações da própria filial', async () => {
    const eqMock = jest.fn().mockResolvedValue({ data: [], error: null });
    const orderMock = jest.fn(() => ({ eq: eqMock }));
    const inMock = jest.fn(() => ({ order: orderMock }));
    const fromSolicitacoes = { select: () => ({ in: inMock }) };

    const from = jest.fn((table) => {
      if (table === 'funcionarios') {
        return { select: () => chainEq({ data: { id: 'f1', nome: 'Ana', role: 'operator', ativo: true, organizacao_id: 'filial-xyz' }, error: null }) };
      }
      if (table === 'solicitacoes_relatorios') return fromSolicitacoes;
      throw new Error(`tabela inesperada: ${table}`);
    });

    const app = appComSupabaseMock({ from, auth: { getUser: authGetUserOk() } });

    const res = await request(app)
      .get('/api/admin/solicitacoes/pendentes')
      .set('Authorization', 'Bearer tok-valido');

    expect(res.status).toBe(200);
    expect(eqMock).toHaveBeenCalledWith('filial_id', 'filial-xyz');
  });

  it('super_admin vê solicitações de todas as filiais (não filtra por filial_id)', async () => {
    const eqMock = jest.fn().mockResolvedValue({ data: [], error: null });
    const orderMock = jest.fn().mockResolvedValue({ data: [], error: null });
    orderMock.eq = eqMock; // nunca deve ser chamado neste teste
    const inMock = jest.fn(() => ({ order: orderMock, eq: eqMock }));
    const fromSolicitacoes = { select: () => ({ in: inMock }) };

    const from = jest.fn((table) => {
      if (table === 'funcionarios') {
        return { select: () => chainEq({ data: { id: 'f2', nome: 'Dono', role: 'super_admin', ativo: true, organizacao_id: 'matriz-master' }, error: null }) };
      }
      if (table === 'solicitacoes_relatorios') return fromSolicitacoes;
      throw new Error(`tabela inesperada: ${table}`);
    });

    const app = appComSupabaseMock({ from, auth: { getUser: authGetUserOk() } });

    const res = await request(app)
      .get('/api/admin/solicitacoes/pendentes')
      .set('Authorization', 'Bearer tok-valido');

    expect(res.status).toBe(200);
    expect(eqMock).not.toHaveBeenCalled();
  });
});

describe('POST /api/admin/relatorios/processar/:solicitacao_id', () => {
  it('rejeita sem token', async () => {
    const app = appComSupabaseMock({ from: jest.fn(), auth: { getUser: jest.fn() } });
    const res = await request(app).post('/api/admin/relatorios/processar/sol-1').send({ relatorios_dados: [] });
    expect(res.status).toBe(401);
  });

  it('bloqueia (404) funcionário de uma filial processando solicitação de outra filial', async () => {
    const from = jest.fn((table) => {
      if (table === 'funcionarios') {
        return { select: () => chainEq({ data: { id: 'f1', nome: 'Ana', role: 'operator', ativo: true, organizacao_id: 'filial-a' }, error: null }) };
      }
      if (table === 'solicitacoes_relatorios') {
        return { select: () => chainEq({ data: { id: 'sol-1', cliente_cnpj: '123', filial_id: 'filial-b' }, error: null }) };
      }
      throw new Error(`tabela inesperada: ${table}`);
    });

    const app = appComSupabaseMock({ from, auth: { getUser: authGetUserOk() } });

    const res = await request(app)
      .post('/api/admin/relatorios/processar/sol-1')
      .set('Authorization', 'Bearer tok-valido')
      .send({ relatorios_dados: [] });

    expect(res.status).toBe(404);
  });

  it('usa o nome do funcionário do token como processado_por, ignorando o corpo', async () => {
    const updateMock = jest.fn(() => ({ eq: async () => ({ data: null, error: null }) }));
    const fromSolicitacoes = {
      select: () => chainEq({ data: { id: 'sol-1', cliente_cnpj: '123', filial_id: 'filial-a' }, error: null }),
      update: updateMock,
    };

    const from = jest.fn((table) => {
      if (table === 'funcionarios') {
        return { select: () => chainEq({ data: { id: 'f1', nome: 'Ana Real', role: 'operator', ativo: true, organizacao_id: 'filial-a' }, error: null }) };
      }
      if (table === 'solicitacoes_relatorios') return fromSolicitacoes;
      if (table === 'relatorios_processados') return { insert: async () => ({ error: null }) };
      throw new Error(`tabela inesperada: ${table}`);
    });

    const app = appComSupabaseMock({ from, auth: { getUser: authGetUserOk() } });

    const res = await request(app)
      .post('/api/admin/relatorios/processar/sol-1')
      .set('Authorization', 'Bearer tok-valido')
      .send({ relatorios_dados: [], processado_por: 'Nome Forjado' });

    expect(res.status).toBe(200);
    expect(updateMock).toHaveBeenCalledWith(
      expect.objectContaining({ processado_por: 'Ana Real' })
    );
  });
});

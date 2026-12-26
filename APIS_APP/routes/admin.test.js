jest.mock('@supabase/supabase-js');
const request = require('supertest');
const express = require('express');

// Mesmo padrão de routes/chat.test.js: reseta o registry e reconfigura o mock
// do createClient antes de cada require('../routes/admin'), já que
// config/supabase.js e config/supabaseAdmin.js criam seus clientes uma
// única vez no require do módulo. Como os dois usam createClient, nos testes
// eles acabam sendo o MESMO mock — o que é conveniente aqui, já que só
// precisamos descrever um objeto com as chamadas (.auth, .from) usadas tanto
// pela verificação do token quanto pelas rotas em si.
function appComAdminRouter(supabaseMock) {
  jest.resetModules();
  const { createClient } = require('@supabase/supabase-js');
  createClient.mockReturnValue(supabaseMock);
  const adminRoutes = require('./admin');
  const app = express();
  app.use(express.json());
  app.use('/api/admin', adminRoutes);
  return app;
}

// Builder de chain .select(...).eq(...).eq(...)....single() — aceita
// qualquer quantidade de .eq() antes do .single() final.
function chainEq(resultado) {
  const node = {
    eq: () => node,
    single: async () => resultado,
  };
  return node;
}

function authGetUserOk(userId = 'auth-1') {
  return async () => ({ data: { user: { id: userId } }, error: null });
}

describe('POST /api/admin/funcionarios', () => {
  it('rejeita sem token', async () => {
    const app = appComAdminRouter({ auth: {}, from: jest.fn() });
    const res = await request(app).post('/api/admin/funcionarios').send({});
    expect(res.status).toBe(401);
  });

  it('bloqueia um admin comum tentando criar um super_admin (escalada de privilégio)', async () => {
    const from = jest.fn().mockReturnValueOnce({
      select: () => chainEq({ data: { id: 'f-admin', role: 'admin', ativo: true, organizacao_id: 'org-1' }, error: null }),
    });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .post('/api/admin/funcionarios')
      .set('Authorization', 'Bearer tok')
      .send({ nome: 'Novo', email: 'novo@dn.com', senha: '123456', organizacao_id: 'org-1', role: 'super_admin' });

    expect(res.status).toBe(403);
  });

  it('bloqueia um admin comum tentando criar funcionário em outra organização', async () => {
    const from = jest.fn().mockReturnValueOnce({
      select: () => chainEq({ data: { id: 'f-admin', role: 'admin', ativo: true, organizacao_id: 'org-1' }, error: null }),
    });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .post('/api/admin/funcionarios')
      .set('Authorization', 'Bearer tok')
      .send({ nome: 'Novo', email: 'novo@dn.com', senha: '123456', organizacao_id: 'org-2', role: 'operator' });

    expect(res.status).toBe(403);
  });

  it('super_admin cria funcionário de verdade: usuário no Supabase Auth + linha em funcionarios', async () => {
    const createUser = jest.fn().mockResolvedValue({ data: { user: { id: 'auth-novo' } }, error: null });
    const insert = jest.fn().mockReturnValue({
      select: () => ({
        single: async () => ({
          data: { id: 'f-novo', nome: 'Bruno', email: 'bruno@dn.com', cargo: 'Atendente', role: 'admin', ativo: true, organizacao_id: 'org-2' },
          error: null,
        }),
      }),
    });
    const from = jest
      .fn()
      .mockReturnValueOnce({
        select: () => chainEq({ data: { id: 'f-super', role: 'super_admin', ativo: true, organizacao_id: 'matriz-master' }, error: null }),
      })
      .mockReturnValueOnce({ insert });
    const supabaseMock = { auth: { getUser: authGetUserOk(), admin: { createUser } }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .post('/api/admin/funcionarios')
      .set('Authorization', 'Bearer tok')
      .send({ nome: 'Bruno', email: 'bruno@dn.com', senha: '123456', organizacao_id: 'org-2', role: 'admin' });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(createUser).toHaveBeenCalledWith(expect.objectContaining({ email: 'bruno@dn.com', password: '123456' }));
    expect(from).toHaveBeenNthCalledWith(2, 'funcionarios');
    // funcionarios.id não tem DEFAULT no banco — sem mandar um id aqui o
    // insert falha sempre com "null value in column id" (bug real, achado
    // ao criar o primeiro funcionário de verdade por essa rota).
    expect(insert).toHaveBeenCalledWith(expect.objectContaining({ id: expect.any(String) }));
    expect(insert.mock.calls[0][0].id).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('remove o usuário do Supabase Auth recém-criado se o insert em funcionarios falhar (evita conta órfã)', async () => {
    const createUser = jest.fn().mockResolvedValue({ data: { user: { id: 'auth-novo' } }, error: null });
    const deleteUser = jest.fn().mockResolvedValue({ error: null });
    const from = jest
      .fn()
      .mockReturnValueOnce({
        select: () => chainEq({ data: { id: 'f-super', role: 'super_admin', ativo: true, organizacao_id: 'matriz-master' }, error: null }),
      })
      .mockReturnValueOnce({
        insert: () => ({
          select: () => ({
            single: async () => ({ data: null, error: { message: 'email duplicado' } }),
          }),
        }),
      });
    const supabaseMock = { auth: { getUser: authGetUserOk(), admin: { createUser, deleteUser } }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .post('/api/admin/funcionarios')
      .set('Authorization', 'Bearer tok')
      .send({ nome: 'Bruno', email: 'bruno@dn.com', senha: '123456', organizacao_id: 'org-2', role: 'admin' });

    expect(res.status).toBe(400);
    expect(deleteUser).toHaveBeenCalledWith('auth-novo');
  });
});

describe('PATCH /api/admin/funcionarios/:id', () => {
  it('ativa/desativa de verdade: persiste o update e devolve o funcionário atualizado', async () => {
    const from = jest
      .fn()
      .mockReturnValueOnce({
        select: () => chainEq({ data: { id: 'f-admin', role: 'admin', ativo: true, organizacao_id: 'org-1' }, error: null }),
      })
      .mockReturnValueOnce({
        select: () => chainEq({ data: { id: 'f-alvo', role: 'operator', organizacao_id: 'org-1' }, error: null }),
      })
      .mockReturnValueOnce({
        update: (payload) => ({
          eq: () => ({
            select: () => ({
              single: async () => ({ data: { id: 'f-alvo', ativo: payload.ativo, organizacao_id: 'org-1' }, error: null }),
            }),
          }),
        }),
      });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .patch('/api/admin/funcionarios/f-alvo')
      .set('Authorization', 'Bearer tok')
      .send({ ativo: false });

    expect(res.status).toBe(200);
    expect(res.body.data.ativo).toBe(false);
  });

  it('bloqueia admin comum editando funcionário de outra organização', async () => {
    const from = jest
      .fn()
      .mockReturnValueOnce({
        select: () => chainEq({ data: { id: 'f-admin', role: 'admin', ativo: true, organizacao_id: 'org-1' }, error: null }),
      })
      .mockReturnValueOnce({
        select: () => chainEq({ data: { id: 'f-alvo', role: 'operator', organizacao_id: 'org-2' }, error: null }),
      });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .patch('/api/admin/funcionarios/f-alvo')
      .set('Authorization', 'Bearer tok')
      .send({ ativo: false });

    expect(res.status).toBe(403);
  });
});

describe('GET /api/admin/funcionarios/contagem-chamados', () => {
  it('ignora todas_filiais=true quando quem pede não é super_admin', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: [], error: null });
    const from = jest.fn().mockReturnValueOnce({
      select: () => chainEq({ data: { id: 'f-admin', role: 'admin', ativo: true, organizacao_id: 'org-1' }, error: null }),
    });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from, rpc };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .get('/api/admin/funcionarios/contagem-chamados?organizacao_id=org-1&todas_filiais=true')
      .set('Authorization', 'Bearer tok');

    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalledWith('contar_chamados_por_funcionario', { p_organizacao_id: 'org-1', p_todas_filiais: false });
  });

  it('honra todas_filiais=true quando quem pede é super_admin', async () => {
    const rpc = jest.fn().mockResolvedValue({
      data: [{ funcionario_id: 'f1', em_andamento: 2, finalizados: 5 }],
      error: null,
    });
    const from = jest.fn().mockReturnValueOnce({
      select: () => chainEq({ data: { id: 'f-super', role: 'super_admin', ativo: true, organizacao_id: 'matriz-master' }, error: null }),
    });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from, rpc };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .get('/api/admin/funcionarios/contagem-chamados?organizacao_id=matriz-master&todas_filiais=true')
      .set('Authorization', 'Bearer tok');

    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalledWith('contar_chamados_por_funcionario', { p_organizacao_id: 'matriz-master', p_todas_filiais: true });
    expect(res.body.contagem).toEqual({ f1: { em_andamento: 2, finalizados: 5 } });
  });
});

describe('POST /api/admin/funcionarios/marcar-login', () => {
  it('rejeita sem token', async () => {
    const app = appComAdminRouter({ auth: { getUser: authGetUserOk() }, from: jest.fn() });

    const res = await request(app).post('/api/admin/funcionarios/marcar-login');

    expect(res.status).toBe(401);
  });

  it('atualiza ultimo_login de quem está logado, qualquer role (nao usa verificarAdmin)', async () => {
    const update = jest.fn().mockReturnValue({ eq: () => ({ eq: async () => ({ error: null }) }) });
    const from = jest.fn().mockReturnValue({ update });
    const supabaseMock = { auth: { getUser: authGetUserOk('auth-operator') }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .post('/api/admin/funcionarios/marcar-login')
      .set('Authorization', 'Bearer tok');

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(update).toHaveBeenCalledWith({ ultimo_login: expect.any(String) });
  });

  it('500 quando o update falha', async () => {
    const update = jest.fn().mockReturnValue({ eq: () => ({ eq: async () => ({ error: { message: 'falhou' } } ) }) });
    const from = jest.fn().mockReturnValue({ update });
    const supabaseMock = { auth: { getUser: authGetUserOk() }, from };
    const app = appComAdminRouter(supabaseMock);

    const res = await request(app)
      .post('/api/admin/funcionarios/marcar-login')
      .set('Authorization', 'Bearer tok');

    expect(res.status).toBe(500);
  });
});

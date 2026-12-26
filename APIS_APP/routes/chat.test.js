jest.mock('@supabase/supabase-js');
jest.mock('firebase-admin', () => ({ messaging: () => ({ send: jest.fn() }) }));
jest.mock('../services/chatPush');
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

// As rotas de upload usam multer.diskStorage de verdade (não mockado), escrevendo
// em 'uploads/chat' — o MESMO diretório relativo usado em produção por chat.js
// (linha ~16) e servido estaticamente em src/server.js. Esse diretório pode já
// conter anexos reais de clientes (numa máquina de dev, por exemplo), então a
// limpeza NUNCA pode apagar o diretório inteiro — apenas os arquivos que este
// teste específico criou. Por isso: tira uma "foto" do que já existe antes de
// cada teste e, depois, apaga só o que apareceu de novo (diferença de conjuntos).
// O caminho é resolvido a partir de process.cwd() (igual ao caminho relativo
// 'uploads/chat' em chat.js), não de __dirname, para não divergir caso o Jest
// seja executado a partir de outro diretório de trabalho.
const UPLOAD_DIR = path.join(process.cwd(), 'uploads', 'chat');

function listarArquivosExistentes() {
  try {
    return new Set(fs.readdirSync(UPLOAD_DIR));
  } catch (err) {
    return new Set();
  }
}

let arquivosAntesDoTeste;

beforeEach(() => {
  arquivosAntesDoTeste = listarArquivosExistentes();
});

afterEach(() => {
  const arquivosDepoisDoTeste = listarArquivosExistentes();
  for (const arquivo of arquivosDepoisDoTeste) {
    if (!arquivosAntesDoTeste.has(arquivo)) {
      fs.rmSync(path.join(UPLOAD_DIR, arquivo), { recursive: true, force: true });
    }
  }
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

test('ao enviar mensagem do funcionario, dispara push pro cliente com o cnpj da conversa', async () => {
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return { select: () => ({ eq: () => ({ single: async () => ({ data: { cliente_cnpj: '123' }, error: null }) }) }) };
      }
      if (table === 'clientes') {
        return { select: () => ({ eq: () => ({ single: async () => ({ data: { fcm_token: 'TOKEN123' }, error: null }) }) }) };
      }
      return {};
    },
    rpc: async () => ({ data: 'msg-staff-1', error: null }),
  };
  const app = appComChatRouter(supabaseMock);
  const { enviarPushNovaMensagem } = require('../services/chatPush');
  enviarPushNovaMensagem.mockResolvedValue(true);

  const res = await request(app)
    .post('/api/chat/messages/send-staff')
    .field('conversa_id', 'conv-1')
    .field('funcionario_id', 'func-1')
    .field('funcionario_nome', 'Ana')
    .field('conteudo', 'Olá, tudo certo com sua nota!');

  expect(res.status).toBe(200);
  expect(res.body.success).toBe(true);
  expect(enviarPushNovaMensagem).toHaveBeenCalledWith(
    expect.anything(),
    expect.anything(),
    expect.objectContaining({
      cnpjDestino: '123',
      remetenteNome: 'Ana',
      conteudo: 'Olá, tudo certo com sua nota!',
      conversaId: 'conv-1'
    })
  );
});

test('envio do cliente repassa responde_mensagem_id para a RPC como p_responde_mensagem_id', async () => {
  const rpc = jest.fn(async () => ({ data: 'msg-2', error: null }));
  const supabaseMock = {
    from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { nome_empresa: 'Empresa X' }, error: null }) }) }) }),
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/messages/send')
    .field('conversa_id', 'conv-1')
    .field('cliente_cnpj', '123')
    .field('conteudo', 'respondendo')
    .field('responde_mensagem_id', 'msg-anterior-1');

  expect(res.status).toBe(200);
  expect(rpc).toHaveBeenCalledWith(
    'enviar_mensagem_chat',
    expect.objectContaining({ p_responde_mensagem_id: 'msg-anterior-1' })
  );
});

test('envio do cliente sem responde_mensagem_id manda p_responde_mensagem_id null para a RPC', async () => {
  const rpc = jest.fn(async () => ({ data: 'msg-3', error: null }));
  const supabaseMock = {
    from: () => ({ select: () => ({ eq: () => ({ single: async () => ({ data: { nome_empresa: 'Empresa X' }, error: null }) }) }) }),
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/messages/send')
    .field('conversa_id', 'conv-1')
    .field('cliente_cnpj', '123')
    .field('conteudo', 'sem resposta');

  expect(res.status).toBe(200);
  expect(rpc).toHaveBeenCalledWith(
    'enviar_mensagem_chat',
    expect.objectContaining({ p_responde_mensagem_id: null })
  );
});

test('envio do funcionario repassa responde_mensagem_id para a RPC como p_responde_mensagem_id', async () => {
  const rpc = jest.fn(async () => ({ data: 'msg-staff-2', error: null }));
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return { select: () => ({ eq: () => ({ single: async () => ({ data: { cliente_cnpj: '123' }, error: null }) }) }) };
      }
      if (table === 'clientes') {
        return { select: () => ({ eq: () => ({ single: async () => ({ data: { fcm_token: 'TOKEN123' }, error: null }) }) }) };
      }
      return {};
    },
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const { enviarPushNovaMensagem } = require('../services/chatPush');
  enviarPushNovaMensagem.mockResolvedValue(true);

  const res = await request(app)
    .post('/api/chat/messages/send-staff')
    .field('conversa_id', 'conv-1')
    .field('funcionario_id', 'func-1')
    .field('funcionario_nome', 'Ana')
    .field('conteudo', 'respondendo ao cliente')
    .field('responde_mensagem_id', 'msg-anterior-2');

  expect(res.status).toBe(200);
  expect(rpc).toHaveBeenCalledWith(
    'enviar_mensagem_chat',
    expect.objectContaining({ p_responde_mensagem_id: 'msg-anterior-2' })
  );
});

test('envio do funcionario sem responde_mensagem_id manda p_responde_mensagem_id null para a RPC', async () => {
  const rpc = jest.fn(async () => ({ data: 'msg-staff-3', error: null }));
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return { select: () => ({ eq: () => ({ single: async () => ({ data: { cliente_cnpj: '123' }, error: null }) }) }) };
      }
      if (table === 'clientes') {
        return { select: () => ({ eq: () => ({ single: async () => ({ data: { fcm_token: 'TOKEN123' }, error: null }) }) }) };
      }
      return {};
    },
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const { enviarPushNovaMensagem } = require('../services/chatPush');
  enviarPushNovaMensagem.mockResolvedValue(true);

  const res = await request(app)
    .post('/api/chat/messages/send-staff')
    .field('conversa_id', 'conv-1')
    .field('funcionario_id', 'func-1')
    .field('funcionario_nome', 'Ana')
    .field('conteudo', 'sem resposta');

  expect(res.status).toBe(200);
  expect(rpc).toHaveBeenCalledWith(
    'enviar_mensagem_chat',
    expect.objectContaining({ p_responde_mensagem_id: null })
  );
});

// Mock da checagem de conversa já aberta/em atendimento pro CNPJ, usada no
// início de POST /conversations/start. Por padrão simula "nenhuma encontrada"
// (data: null), pra não quebrar os testes que já existiam antes dessa checagem.
function chatConversationsSemConversaAberta() {
  return {
    select: () => ({
      eq: () => ({
        order: () => ({
          limit: () => ({
            maybeSingle: async () => ({ data: null, error: null }),
          }),
        }),
      }),
    }),
  };
}

function chatConversationsComConversaExistente(conversa) {
  return {
    select: () => ({
      eq: () => ({
        order: () => ({
          limit: () => ({
            maybeSingle: async () => ({ data: conversa, error: null }),
          }),
        }),
      }),
    }),
  };
}

test('cliente ja tem conversa aberta ou em atendimento: reaproveita em vez de criar outra (evita virar varios chamados)', async () => {
  const rpc = jest.fn();
  const clientesConsultado = jest.fn();
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return chatConversationsComConversaExistente({ id: 'conv-aberta-1', status: 'em_atendimento' });
      }
      clientesConsultado(table);
      return {};
    },
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/conversations/start')
    .send({ cliente_cnpj: '123', titulo: 'Suporte' });

  expect(res.status).toBe(200);
  expect(res.body.success).toBe(true);
  expect(res.body.data.conversa_id).toBe('conv-aberta-1');
  expect(res.body.data.status).toBe('em_atendimento');
  expect(rpc).not.toHaveBeenCalled();
  expect(clientesConsultado).not.toHaveBeenCalledWith('clientes');
});

test('cliente ja tem conversa finalizada: reaproveita a mesma tambem (um cliente so tem um chat, igual whatsapp)', async () => {
  const rpc = jest.fn();
  const clientesConsultado = jest.fn();
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return chatConversationsComConversaExistente({ id: 'conv-finalizada-1', status: 'finalizado' });
      }
      clientesConsultado(table);
      return {};
    },
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/conversations/start')
    .send({ cliente_cnpj: '123', titulo: 'Suporte' });

  expect(res.status).toBe(200);
  expect(res.body.success).toBe(true);
  expect(res.body.data.conversa_id).toBe('conv-finalizada-1');
  expect(res.body.data.status).toBe('finalizado');
  expect(rpc).not.toHaveBeenCalled();
  expect(clientesConsultado).not.toHaveBeenCalledWith('clientes');
});

test('inicia conversa com cliente ja existente e ativo, sem provisionar nada', async () => {
  const insert = jest.fn();
  const rpc = jest.fn(async () => ({ data: 'conv-existente-1', error: null }));
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return chatConversationsSemConversaAberta();
      }
      if (table === 'clientes') {
        return {
          select: () => ({
            eq: () => ({ maybeSingle: async () => ({ data: { cnpj: '123', nome_empresa: 'Empresa X', filial_id: 'f-1', is_active: true }, error: null }) }),
          }),
          insert,
        };
      }
      return {};
    },
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/conversations/start')
    .send({ cliente_cnpj: '123', titulo: 'Suporte' });

  expect(res.status).toBe(200);
  expect(res.body.success).toBe(true);
  expect(insert).not.toHaveBeenCalled();
  expect(rpc).toHaveBeenCalledWith('iniciar_conversa_suporte', expect.objectContaining({ p_cliente_cnpj: '123' }));
});

test('inicia conversa com cliente so cadastrado no marketplace (sem linha em clientes): provisiona automaticamente', async () => {
  const rpc = jest.fn(async () => ({ data: 'conv-nova-1', error: null }));
  const insert = jest.fn(() => ({
    select: () => ({
      single: async () => ({ data: { cnpj: '49804475000120', nome_empresa: 'Hortifruti X', filial_id: 'matriz-id' }, error: null }),
    }),
  }));
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return chatConversationsSemConversaAberta();
      }
      if (table === 'clientes') {
        return {
          select: () => ({
            eq: () => ({ maybeSingle: async () => ({ data: null, error: null }) }),
          }),
          insert,
        };
      }
      if (table === 'filiais') {
        return {
          select: () => ({
            eq: () => ({ maybeSingle: async () => ({ data: { id: 'matriz-id' }, error: null }) }),
          }),
        };
      }
      return {};
    },
    rpc,
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/conversations/start')
    .send({ cliente_cnpj: '49804475000120', titulo: 'Suporte', nome_empresa: 'Hortifruti X' });

  expect(res.status).toBe(200);
  expect(res.body.success).toBe(true);
  expect(insert).toHaveBeenCalledWith(
    expect.objectContaining({ cnpj: '49804475000120', nome_empresa: 'Hortifruti X', filial_id: 'matriz-id', is_active: true })
  );
  expect(rpc).toHaveBeenCalledWith('iniciar_conversa_suporte', expect.objectContaining({ p_cliente_cnpj: '49804475000120' }));

  // a senha provisionada nao pode ser derivavel do proprio CNPJ (publico) —
  // senao qualquer um que soubesse o CNPJ conseguiria logar pelo login antigo
  const chamada = insert.mock.calls[0][0];
  expect(chamada.senha).not.toBe('498044');
  expect(chamada.senha.length).toBeGreaterThanOrEqual(32);
});

test('cliente existe mas esta inativo: continua bloqueado, sem provisionar de novo', async () => {
  const insert = jest.fn();
  const supabaseMock = {
    from: (table) => {
      if (table === 'chat_conversations') {
        return chatConversationsSemConversaAberta();
      }
      if (table === 'clientes') {
        return {
          select: () => ({
            eq: () => ({ maybeSingle: async () => ({ data: { cnpj: '123', is_active: false }, error: null }) }),
          }),
          insert,
        };
      }
      return {};
    },
    rpc: jest.fn(),
  };
  const app = appComChatRouter(supabaseMock);
  const res = await request(app)
    .post('/api/chat/conversations/start')
    .send({ cliente_cnpj: '123', titulo: 'Suporte' });

  expect(res.status).toBe(404);
  expect(res.body.success).toBe(false);
  expect(insert).not.toHaveBeenCalled();
});

describe('GET /conversations/attendance/:filial_id - todas_filiais (dono vê tudo)', () => {
  it('sem todas_filiais, consulta normalmente só a filial da URL', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: [], error: null });
    const supabaseMock = { from: () => ({}), rpc, auth: { getUser: jest.fn() } };
    const app = appComChatRouter(supabaseMock);

    await request(app).get('/api/chat/conversations/attendance/f1');

    expect(rpc).toHaveBeenCalledWith('buscar_conversas_atendimento', expect.objectContaining({ p_filial_id: 'f1' }));
  });

  it('com todas_filiais=true mas sem token válido de super_admin, continua restrito à filial da URL', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: [], error: null });
    const getUser = jest.fn().mockResolvedValue({ data: { user: null }, error: { message: 'invalid' } });
    const supabaseMock = { from: () => ({}), rpc, auth: { getUser } };
    const app = appComChatRouter(supabaseMock);

    await request(app)
      .get('/api/chat/conversations/attendance/f1?todas_filiais=true')
      .set('Authorization', 'Bearer tok-invalido');

    expect(rpc).toHaveBeenCalledWith('buscar_conversas_atendimento', expect.objectContaining({ p_filial_id: 'f1' }));
  });

  it('com todas_filiais=true e token de super_admin de verdade, consulta todas as filiais (p_filial_id null)', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: [], error: null });
    const getUser = jest.fn().mockResolvedValue({ data: { user: { id: 'auth-super' } }, error: null });
    const chainEq = (resultado) => {
      const node = { eq: () => node, single: async () => resultado };
      return node;
    };
    const from = jest.fn().mockReturnValue({
      select: () => chainEq({ data: { id: 'f-super', role: 'super_admin', ativo: true, organizacao_id: 'matriz-master' }, error: null }),
    });
    const supabaseMock = { from, rpc, auth: { getUser } };
    const app = appComChatRouter(supabaseMock);

    await request(app)
      .get('/api/chat/conversations/attendance/f1?todas_filiais=true')
      .set('Authorization', 'Bearer tok-valido');

    expect(rpc).toHaveBeenCalledWith('buscar_conversas_atendimento', expect.objectContaining({ p_filial_id: null }));
  });
});

function chainEqSingle(resultado) {
  const node = { eq: () => node, single: async () => resultado };
  return node;
}

// Primeira chamada de .from() é sempre a de verificarFuncionario (busca o
// funcionário pelo token); a segunda é a de verificarAcessoConversa (busca
// o filial_id da conversa) — mockReturnValueOnce encadeado, na ordem certa.
function funcionarioLogadoMock(funcionario, conversa, authUserId = 'auth-1') {
  const getUser = jest.fn().mockResolvedValue({ data: { user: { id: authUserId } }, error: null });
  const from = jest
    .fn()
    .mockReturnValueOnce({ select: () => chainEqSingle({ data: funcionario, error: null }) })
    .mockReturnValueOnce({ select: () => chainEqSingle({ data: conversa, error: null }) });
  return { from, auth: { getUser } };
}

describe('POST /conversations/:conversa_id/assume', () => {
  it('rejeita sem token', async () => {
    const app = appComChatRouter({ from: jest.fn(), auth: { getUser: jest.fn() }, rpc: jest.fn() });

    const res = await request(app)
      .post('/api/chat/conversations/c1/assume')
      .send({ funcionario_id: 'qualquer-um', funcionario_nome: 'Invasor' });

    expect(res.status).toBe(401);
  });

  it('usa a identidade do token, ignorando funcionario_id/nome do corpo (evita se passar por outro funcionário)', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabaseMock = {
      ...funcionarioLogadoMock(
        { id: 'f-real', nome: 'Funcionário Real', role: 'operator', ativo: true, organizacao_id: 'org-1' },
        { filial_id: 'org-1' }
      ),
      rpc,
    };
    const app = appComChatRouter(supabaseMock);

    const res = await request(app)
      .post('/api/chat/conversations/c1/assume')
      .set('Authorization', 'Bearer tok-valido')
      .send({ funcionario_id: 'outro-funcionario-forjado', funcionario_nome: 'Invasor' });

    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalledWith('assumir_atendimento', {
      p_conversa_id: 'c1',
      p_funcionario_id: 'f-real',
      p_funcionario_nome: 'Funcionário Real',
    });
  });

  it('bloqueia (404) funcionário de uma filial tentando assumir conversa de outra filial', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabaseMock = {
      ...funcionarioLogadoMock(
        { id: 'f-filial-a', nome: 'Da Filial A', role: 'operator', ativo: true, organizacao_id: 'filial-a' },
        { filial_id: 'filial-b' }
      ),
      rpc,
    };
    const app = appComChatRouter(supabaseMock);

    const res = await request(app)
      .post('/api/chat/conversations/c1/assume')
      .set('Authorization', 'Bearer tok-valido')
      .send({});

    expect(res.status).toBe(404);
    expect(rpc).not.toHaveBeenCalled();
  });

  it('super_admin (dono) consegue assumir conversa de qualquer filial', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabaseMock = {
      ...funcionarioLogadoMock(
        { id: 'f-dono', nome: 'Dono', role: 'super_admin', ativo: true, organizacao_id: 'matriz-master' },
        { filial_id: 'filial-qualquer' }
      ),
      rpc,
    };
    const app = appComChatRouter(supabaseMock);

    const res = await request(app)
      .post('/api/chat/conversations/c1/assume')
      .set('Authorization', 'Bearer tok-valido')
      .send({});

    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalled();
  });
});

describe('POST /conversations/:conversa_id/finalize', () => {
  it('rejeita sem token', async () => {
    const app = appComChatRouter({ from: jest.fn(), auth: { getUser: jest.fn() }, rpc: jest.fn() });

    const res = await request(app)
      .post('/api/chat/conversations/c1/finalize')
      .send({ funcionario_id: 'qualquer-um' });

    expect(res.status).toBe(401);
  });

  it('usa a identidade do token, ignorando funcionario_id do corpo', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabaseMock = {
      ...funcionarioLogadoMock(
        { id: 'f-real', nome: 'Funcionário Real', role: 'operator', ativo: true, organizacao_id: 'org-1' },
        { filial_id: 'org-1' }
      ),
      rpc,
    };
    const app = appComChatRouter(supabaseMock);

    const res = await request(app)
      .post('/api/chat/conversations/c1/finalize')
      .set('Authorization', 'Bearer tok-valido')
      .send({ funcionario_id: 'outro-funcionario-forjado', mensagem_final: 'tchau' });

    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalledWith('finalizar_conversa', {
      p_conversa_id: 'c1',
      p_funcionario_id: 'f-real',
      p_mensagem_final: 'tchau',
    });
  });

  it('bloqueia (404) funcionário de uma filial tentando finalizar conversa de outra filial', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabaseMock = {
      ...funcionarioLogadoMock(
        { id: 'f-filial-a', nome: 'Da Filial A', role: 'operator', ativo: true, organizacao_id: 'filial-a' },
        { filial_id: 'filial-b' }
      ),
      rpc,
    };
    const app = appComChatRouter(supabaseMock);

    const res = await request(app)
      .post('/api/chat/conversations/c1/finalize')
      .set('Authorization', 'Bearer tok-valido')
      .send({});

    expect(res.status).toBe(404);
    expect(rpc).not.toHaveBeenCalled();
  });

  it('matriz (organizacao_id matriz-master) acessa conversa cujo filial_id é o fixo da matriz', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabaseMock = {
      ...funcionarioLogadoMock(
        { id: 'f-matriz', nome: 'Da Matriz', role: 'admin', ativo: true, organizacao_id: 'matriz-master' },
        { filial_id: '11111111-1111-1111-1111-111111111111' }
      ),
      rpc,
    };
    const app = appComChatRouter(supabaseMock);

    const res = await request(app)
      .post('/api/chat/conversations/c1/finalize')
      .set('Authorization', 'Bearer tok-valido')
      .send({});

    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalled();
  });
});

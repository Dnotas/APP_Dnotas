# Parte A1 — Backend, banco e SITE seguros — Plano de Implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fechar o APIS_APP (hoje nenhuma rota exige login), criar o login do app com bcrypt + JWT de acesso/refresh, mover os dados que o app lia direto do Supabase para endpoints autenticados, fazer o SITE enviar o token do funcionário e preparar a migração de banco (hash de senhas + RLS).

**Architecture:** O `src/server.js` atual (Express de 660 linhas que lê certificados `C:/` ao importar) é dividido em `src/app.js` (monta o app, testável) e `src/server.js` (só HTTPS). Autenticação em três middlewares: `requireAppAuth` (JWT próprio do app), `requireStaffAuth` (JWT do Supabase Auth do funcionário) e `requireAnyAuth` (aceita os dois). Acesso ao banco passa por pequenos repositórios em `src/repos/`, mockados nos testes. Senhas viram bcrypt por trigger no Postgres, então o SITE não precisa mudar para isso.

**Tech Stack:** Node 22, Express 4, `@supabase/supabase-js` 2 (service role), `jsonwebtoken`, `bcryptjs`, `express-rate-limit`, `helmet`, Jest 29 + `supertest`, Postgres via Docker para testar SQL, Vue 3 + Vite (SITE).

**Spec:** `docs/superpowers/specs/2026-10-09-dnotas-app-producao-marketplace-design.md` (§4 Parte A)

## Global Constraints

- Usuário e textos em **português do Brasil**.
- CNPJ sempre só dígitos (14) no banco e nos tokens.
- Toda rota de cliente filtra pelos CNPJs **do token** (`req.cliente.cnpjs`); um `cnpj` vindo do app só é aceito se estiver nessa lista, senão `403 {error:'Acesso negado a este CNPJ'}`.
- Toda rota de equipe filtra pela filial do funcionário (`req.funcionario.filialId`), exceto `role === 'super_admin'`.
- Mensagem de login inválido é sempre `401 {error:'CNPJ ou senha incorretos'}` (não revelar se o CNPJ existe).
- Access token: JWT HS256, `APP_JWT_SECRET`, validade `APP_JWT_TTL` (padrão 3600 s). Refresh: 30 dias (`APP_REFRESH_TTL_DAYS`), aleatório de 48 bytes, guardado só como SHA-256, rotativo.
- Nunca logar senha, token, chave Asaas, token FCM; CNPJ em log aparece mascarado (`38.344.***/****-61`).
- Supabase no servidor usa **`SUPABASE_SERVICE_ROLE_KEY`**; a anon key não é mais usada pelo APIS_APP.
- Não alterar contratos de resposta das rotas que o SITE já consome além de exigir o header `Authorization`.
- Nada de polling novo; nada de Supabase Realtime.

## Review Focus

1. **Token de outra pessoa / CNPJ de terceiro**: cliente A chamando `/api/app/relatorios?cnpj=<CNPJ do B>` ou `/api/chat/messages/<conversa do B>` deve receber 403 — testes nas Tasks 6, 7 e 9.
2. **Refresh reutilizado** (token roubado usado depois da rotação): segundo uso do mesmo refresh deve dar 401 e revogar todos os refresh do cliente — teste na Task 5.
3. **SITE editando cliente com senha vazia** ("deixe em branco para manter"): a senha antiga não pode virar hash de string vazia — teste SQL na Task 3.
4. **Funcionário de filial X pedindo dados da filial Y** (`/api/chat/conversations/attendance/<Y>`): 403 — teste na Task 10.
5. **Falha do Asaas / filial sem chave**: `/api/app/boletos` responde `200 {boletos:[], aviso:'...'}` e nunca usa chave de outra filial — teste na Task 8.

---

## Mapa de arquivos

| Arquivo | Responsabilidade |
|---|---|
| `APIS_APP/src/app.js` (novo) | Monta o Express: segurança, CORS, rotas. Exporta `createApp()`. |
| `APIS_APP/src/server.js` (reescrito) | Lê certificados, inicializa Firebase Admin, `https.createServer(createApp())`. |
| `APIS_APP/config/supabase.js` | Cliente Supabase com service role (único no projeto). |
| `APIS_APP/src/lib/log.js` | Log com máscara de CNPJ, silencia debug em produção. |
| `APIS_APP/src/lib/cnpj.js` | `limparCnpj`, `mascararCnpj`. |
| `APIS_APP/src/auth/tokens.js` | Assinar/verificar access token, gerar/hashear refresh. |
| `APIS_APP/src/repos/clientes.js` | Buscar cliente, CNPJs (matriz+filiais), último login. |
| `APIS_APP/src/repos/refreshTokens.js` | CRUD de `app_refresh_tokens`. |
| `APIS_APP/src/repos/deviceTokens.js` | CRUD de `app_device_tokens`. |
| `APIS_APP/src/repos/funcionarios.js` | Funcionário por `auth_user_id`. |
| `APIS_APP/src/middleware/auth.js` | `requireAppAuth`, `requireStaffAuth`, `requireAnyAuth`, `assertCnpj`. |
| `APIS_APP/src/middleware/apiKey.js` | `X-Api-Key` opcional com aviso. |
| `APIS_APP/src/push/push.js` | Envio FCM para todos os aparelhos de um CNPJ. |
| `APIS_APP/src/services/asaas.js` | Boletos via Asaas usando a chave da filial do cliente. |
| `APIS_APP/routes/auth-app.js` (reescrito) | login / refresh / logout. |
| `APIS_APP/routes/app.js` (novo) | `/api/app/*` (me, relatórios, solicitações, boletos, versão, device-token). |
| `APIS_APP/routes/relatorios.js` (novo) | Rotas antes inline no server.js (`/vendas_hoje`, `/api/relatorios`, `/api/solicitacoes`, `/api/admin`). |
| `APIS_APP/routes/fcm.js` (novo) | `/api/fcm/test` (equipe). |
| `APIS_APP/routes/chat.js`, `funcionarios.js`, `client-filiais.js`, `webhook.js` | Recebem middlewares de auth; usam o cliente Supabase central. |
| `APIS_APP/migrations/001_senhas_tokens.sql` | pgcrypto, trigger de hash, rehash, tabelas novas. |
| `APIS_APP/migrations/002_rls.sql` | RLS em todas as tabelas `public` (aplicar por último). |
| `APIS_APP/tests/**` | Jest + supertest. |
| `APIS_APP/tests/sql/run.sh` | Sobe Postgres no Docker e testa a migração 001. |
| `SITE/src/services/supabase.js` | Sessão persistida + auto refresh. |
| `SITE/src/services/http.ts` (novo) | `authFetch()` com `Authorization: Bearer <access_token do Supabase>`. |
| `SITE/src/stores/auth.ts`, `views/ChatView.vue`, `views/ReportsView.vue`, `views/MatrizDashboard.vue`, `services/client-filiais.ts`, `services/api.ts` | Passam a usar `authFetch`/token real. |
| `docs/RUNBOOK_SEGURANCA.md` (novo) | Ordem de deploy, variáveis, rotação de chaves. |

---

### Task 1: Separar app/servidor, cliente Supabase único e infraestrutura de testes

**Files:**
- Create: `APIS_APP/src/app.js`, `APIS_APP/routes/relatorios.js`, `APIS_APP/routes/fcm.js`, `APIS_APP/src/lib/log.js`, `APIS_APP/src/lib/cnpj.js`, `APIS_APP/jest.config.js`, `APIS_APP/tests/setup.js`, `APIS_APP/tests/app.test.js`, `APIS_APP/tests/lib/cnpj.test.js`
- Modify: `APIS_APP/src/server.js` (inteiro), `APIS_APP/config/supabase.js`, `APIS_APP/routes/chat.js:1-10`, `APIS_APP/routes/funcionarios.js:1-8`, `APIS_APP/routes/client-filiais.js` (topo), `APIS_APP/package.json`, `APIS_APP/.env.example`

**Interfaces:**
- Produces: `createApp(): express.Application` em `src/app.js`; `const { supabase } = require('../config/supabase')`; `log.info/warn/error/debug(msg, meta?)`; `limparCnpj(str): string`; `mascararCnpj(str): string`.

- [ ] **Step 1: Instalar dependências de teste**

```bash
cd APIS_APP && npm install --save-dev supertest@7 && npm pkg set scripts.test="jest --runInBand"
```

- [ ] **Step 2: Criar `jest.config.js` e `tests/setup.js`**

```js
// APIS_APP/jest.config.js
module.exports = {
  testEnvironment: 'node',
  setupFiles: ['<rootDir>/tests/setup.js'],
  testMatch: ['<rootDir>/tests/**/*.test.js'],
  clearMocks: true,
};
```

```js
// APIS_APP/tests/setup.js
process.env.NODE_ENV = 'test';
process.env.SUPABASE_URL = 'http://supabase.test';
process.env.SUPABASE_SERVICE_ROLE_KEY = 'service-role-test';
process.env.APP_JWT_SECRET = 'segredo-de-teste-com-32-caracteres!!';
process.env.APP_JWT_TTL = '3600';
process.env.APP_REFRESH_TTL_DAYS = '30';
process.env.CORS_ORIGINS = 'https://site.test';
```

- [ ] **Step 3: Escrever testes que falham (`cnpj` e app)**

```js
// APIS_APP/tests/lib/cnpj.test.js
const { limparCnpj, mascararCnpj } = require('../../src/lib/cnpj');

test('limparCnpj remove pontuação', () => {
  expect(limparCnpj('38.344.607/0001-61')).toBe('38344607000161');
  expect(limparCnpj(undefined)).toBe('');
});

test('mascararCnpj esconde o miolo', () => {
  expect(mascararCnpj('38344607000161')).toBe('38.344.***/****-61');
  expect(mascararCnpj('123')).toBe('***');
});
```

```js
// APIS_APP/tests/app.test.js
jest.mock('../config/supabase', () => ({ supabase: {} }));
const request = require('supertest');
const { createApp } = require('../src/app');

test('GET / responde online', async () => {
  const res = await request(createApp()).get('/');
  expect(res.status).toBe(200);
  expect(res.body.status).toBe('online');
});

test('CORS só libera origens configuradas', async () => {
  const ok = await request(createApp()).get('/').set('Origin', 'https://site.test');
  expect(ok.headers['access-control-allow-origin']).toBe('https://site.test');
  const bad = await request(createApp()).get('/').set('Origin', 'https://malicioso.test');
  expect(bad.headers['access-control-allow-origin']).toBeUndefined();
});
```

- [ ] **Step 4: Rodar e ver falhar**

Run: `cd APIS_APP && npx jest`
Expected: FAIL — `Cannot find module '../../src/lib/cnpj'` e `'../src/app'`.

- [ ] **Step 5: Implementar `cnpj.js` e `log.js`**

```js
// APIS_APP/src/lib/cnpj.js
function limparCnpj(valor) {
  return String(valor ?? '').replace(/\D/g, '');
}

function mascararCnpj(valor) {
  const c = limparCnpj(valor);
  if (c.length !== 14) return '***';
  return `${c.slice(0, 2)}.${c.slice(2, 5)}.***/****-${c.slice(12)}`;
}

module.exports = { limparCnpj, mascararCnpj };
```

```js
// APIS_APP/src/lib/log.js
const prod = process.env.NODE_ENV === 'production';
const silencioso = process.env.NODE_ENV === 'test';

function emitir(nivel, msg, meta) {
  if (silencioso) return;
  const linha = `${new Date().toISOString()} [${nivel}] ${msg}`;
  const fn = nivel === 'ERROR' ? console.error : nivel === 'WARN' ? console.warn : console.log;
  meta === undefined ? fn(linha) : fn(linha, meta);
}

module.exports = {
  debug: (msg, meta) => { if (!prod) emitir('DEBUG', msg, meta); },
  info: (msg, meta) => emitir('INFO', msg, meta),
  warn: (msg, meta) => emitir('WARN', msg, meta),
  error: (msg, meta) => emitir('ERROR', msg, meta),
};
```

- [ ] **Step 6: Cliente Supabase único com service role**

Substituir todo o conteúdo de `APIS_APP/config/supabase.js`:

```js
const { createClient } = require('@supabase/supabase-js');
require('dotenv').config();

const supabaseUrl = process.env.SUPABASE_URL;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !serviceKey) {
  throw new Error('SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY são obrigatórias no .env');
}

const supabase = createClient(supabaseUrl, serviceKey, {
  auth: { autoRefreshToken: false, persistSession: false, detectSessionInUrl: false },
});

module.exports = { supabase };
```

Em `routes/chat.js`, `routes/funcionarios.js` e `routes/client-filiais.js`, remover as linhas que fazem `createClient(supabaseUrl, supabaseKey)` (e as variáveis `supabaseUrl`/`supabaseKey`/import de `createClient`) e colocar no lugar:

```js
const { supabase } = require('../config/supabase');
```

(`routes/auth-app.js` e `routes/webhook.js` já importam de `../config/supabase` — conferir com `grep -n "createClient\|config/supabase" routes/*.js`; ao final, `createClient` só pode aparecer em `config/supabase.js`.)

- [ ] **Step 7: Mover rotas inline do `server.js` para `routes/relatorios.js` e `routes/fcm.js`**

Em `src/server.js`, as rotas inline são (conferir linhas com `grep -n "^app\.\(get\|post\)" src/server.js`):
`GET /`, `POST /vendas_hoje`, `GET /api/relatorios/vendas/:cnpj`, `POST /api/solicitacoes/relatorio`, `GET /api/solicitacoes/relatorio/:cnpj`, `GET /api/admin/solicitacoes/pendentes`, `POST /api/admin/relatorios/processar/:solicitacao_id`, `GET /api/relatorios/processado/:solicitacao_id`, `POST /api/fcm/register`, `POST /api/fcm/test`, a função `sendPushNotification` e o `Map fcmTokens`.

Criar `routes/relatorios.js` com:

```js
const express = require('express');
const { supabase } = require('../config/supabase');
const log = require('../src/lib/log');
const router = express.Router();

// (colar aqui, sem alterar a lógica, os handlers de:
//  POST /vendas_hoje, GET /api/relatorios/vendas/:cnpj,
//  POST /api/solicitacoes/relatorio, GET /api/solicitacoes/relatorio/:cnpj,
//  GET /api/admin/solicitacoes/pendentes, POST /api/admin/relatorios/processar/:solicitacao_id,
//  GET /api/relatorios/processado/:solicitacao_id
//  trocando `app.` por `router.` e `console.log` por `log.debug`, `console.error` por `log.error`)

module.exports = router;
```

Se algum handler chama `sendPushNotification(...)`, importar de `../src/push/push` (criado na Task 11). Até lá, criar `src/push/push.js` provisório que mantém a função antiga (copiar `sendPushNotification` e o `Map fcmTokens` do server.js) exportando `{ sendPushNotification }`.

Criar `routes/fcm.js` com o handler de `POST /api/fcm/test` (trocando `app.` por `router.` e o path para `/test`) e importando `sendPushNotification` de `../src/push/push`. **Não** migrar `POST /api/fcm/register` (removido — substituído por `/api/app/device-token` na Task 7).

- [ ] **Step 8: Criar `src/app.js`**

```js
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const path = require('path');
const log = require('./lib/log');

function createApp() {
  const app = express();
  app.set('trust proxy', 1);
  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));

  const origens = (process.env.CORS_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
  app.use(cors({
    origin(origin, cb) {
      if (!origin || origens.includes(origin)) return cb(null, true);
      return cb(null, false);
    },
  }));

  // mesma ordem do server.js original: json primeiro, depois webhook (o handler já espera isso)
  app.use(express.json({ limit: '1mb' }));
  app.use('/api/webhook', require('../routes/webhook'));
  app.use('/uploads', express.static(path.join(__dirname, '../uploads')));

  app.use((req, _res, next) => { log.debug(`${req.method} ${req.path}`); next(); });

  app.get('/', (_req, res) => {
    res.json({ message: 'API DNOTAS', status: 'online', timestamp: new Date().toISOString() });
  });

  app.use('/api/client-filiais', require('../routes/client-filiais'));
  app.use('/api/auth-app', require('../routes/auth-app'));
  app.use('/api/chat', require('../routes/chat'));
  app.use('/api/funcionarios', require('../routes/funcionarios'));
  app.use('/api/fcm', require('../routes/fcm'));
  app.use('/', require('../routes/relatorios'));

  app.use((err, _req, res, _next) => {
    log.error('Erro não tratado', err.message);
    res.status(500).json({ success: false, error: 'Erro interno do servidor' });
  });

  return app;
}

module.exports = { createApp };
```

Nota: no `server.js` original, `express.json()` vem antes de `/api/webhook` (o `express.raw` dentro da rota não tem efeito). Manter essa ordem para não mudar o que o handler do webhook recebe.

- [ ] **Step 9: Reescrever `src/server.js`**

```js
const https = require('https');
const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');
require('dotenv').config();
const log = require('./lib/log');
const { createApp } = require('./app');

const PORT = process.env.PORT || 9999;

if (process.env.FIREBASE_PRIVATE_KEY && process.env.FIREBASE_CLIENT_EMAIL) {
  admin.initializeApp({
    credential: admin.credential.cert({
      projectId: process.env.FIREBASE_PROJECT_ID || 'dnotas-app',
      privateKey: process.env.FIREBASE_PRIVATE_KEY.replace(/\\n/g, '\n'),
      clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
    }),
    projectId: process.env.FIREBASE_PROJECT_ID || 'dnotas-app',
  });
  log.info('Firebase Admin inicializado');
} else {
  log.warn('Firebase Admin NÃO inicializado — push desativado');
}

const certPath = process.env.SSL_CERT_PATH || 'C:/CERTIFICADOSTONE';
const sslOptions = {
  key: fs.readFileSync(path.join(certPath, 'api.dnotas.com.br-key.pem')),
  cert: fs.readFileSync(path.join(certPath, 'api.dnotas.com.br-crt.pem')),
  ca: fs.readFileSync(path.join(certPath, 'api.dnotas.com.br-chain.pem')),
};

https.createServer(sslOptions, createApp()).listen(PORT, () => {
  log.info(`API DNOTAS em HTTPS na porta ${PORT}`);
});
```

- [ ] **Step 10: Atualizar `.env.example`**

Acrescentar (sem valores reais):

```
SUPABASE_SERVICE_ROLE_KEY=
APP_JWT_SECRET=troque-por-64-caracteres-aleatorios
APP_JWT_TTL=3600
APP_REFRESH_TTL_DAYS=30
CORS_ORIGINS=https://site.dnotas.com.br,http://localhost:5173
VENDAS_API_KEY=
ASAAS_WEBHOOK_TOKEN=
SSL_CERT_PATH=C:/CERTIFICADOSTONE
```

- [ ] **Step 11: Rodar testes**

Run: `cd APIS_APP && npx jest`
Expected: PASS (3 testes). Também `node -e "require('./src/app').createApp()"` com um `.env` válido não pode lançar erro.

- [ ] **Step 12: Commit**

```bash
git add APIS_APP/src APIS_APP/routes APIS_APP/config APIS_APP/tests APIS_APP/jest.config.js APIS_APP/package.json APIS_APP/package-lock.json APIS_APP/.env.example
git commit -m "refactor(api): separa app/servidor, cliente supabase único e testes"
```

---

### Task 2: Tokens do app (access + refresh)

**Files:**
- Create: `APIS_APP/src/auth/tokens.js`, `APIS_APP/tests/auth/tokens.test.js`

**Interfaces:**
- Produces:
  - `assinarAccess({ clienteId, cnpj, cnpjs }): string`
  - `verificarAccess(token): { clienteId, cnpj, cnpjs }` (lança `Error` com `code = 'TOKEN_INVALIDO'`)
  - `novoRefresh(): { token: string, hash: string, expiraEm: Date }`
  - `hashRefresh(token): string`

- [ ] **Step 1: Teste que falha**

```js
// APIS_APP/tests/auth/tokens.test.js
const jwt = require('jsonwebtoken');
const t = require('../../src/auth/tokens');

test('access token ida e volta', () => {
  const tok = t.assinarAccess({ clienteId: 'u1', cnpj: '11111111000111', cnpjs: ['11111111000111', '22222222000122'] });
  expect(t.verificarAccess(tok)).toEqual({ clienteId: 'u1', cnpj: '11111111000111', cnpjs: ['11111111000111', '22222222000122'] });
});

test('access token de outro tipo é recusado', () => {
  const falso = jwt.sign({ sub: 'u1', typ: 'staff' }, process.env.APP_JWT_SECRET);
  expect(() => t.verificarAccess(falso)).toThrow(expect.objectContaining({ code: 'TOKEN_INVALIDO' }));
});

test('access token expirado é recusado', () => {
  const velho = jwt.sign({ sub: 'u1', typ: 'app', cnpj: 'x', cnpjs: [] }, process.env.APP_JWT_SECRET, { expiresIn: -10 });
  expect(() => t.verificarAccess(velho)).toThrow(expect.objectContaining({ code: 'TOKEN_INVALIDO' }));
});

test('refresh é aleatório e o hash é determinístico', () => {
  const a = t.novoRefresh();
  const b = t.novoRefresh();
  expect(a.token).not.toBe(b.token);
  expect(a.token.length).toBeGreaterThanOrEqual(64);
  expect(t.hashRefresh(a.token)).toBe(a.hash);
  expect(a.expiraEm.getTime()).toBeGreaterThan(Date.now() + 29 * 86400e3);
});
```

- [ ] **Step 2: Rodar e ver falhar**

Run: `npx jest tests/auth/tokens.test.js` — Expected: FAIL (`Cannot find module`).

- [ ] **Step 3: Implementar**

```js
// APIS_APP/src/auth/tokens.js
const crypto = require('crypto');
const jwt = require('jsonwebtoken');

function segredo() {
  const s = process.env.APP_JWT_SECRET;
  if (!s || s.length < 32) throw new Error('APP_JWT_SECRET ausente ou curto (mín. 32 caracteres)');
  return s;
}

function assinarAccess({ clienteId, cnpj, cnpjs }) {
  return jwt.sign({ sub: clienteId, typ: 'app', cnpj, cnpjs }, segredo(), {
    algorithm: 'HS256',
    expiresIn: Number(process.env.APP_JWT_TTL || 3600),
  });
}

function verificarAccess(token) {
  try {
    const p = jwt.verify(token, segredo(), { algorithms: ['HS256'] });
    if (p.typ !== 'app' || !p.sub || !Array.isArray(p.cnpjs)) throw new Error('payload');
    return { clienteId: p.sub, cnpj: p.cnpj, cnpjs: p.cnpjs };
  } catch (_e) {
    const err = new Error('Token inválido ou expirado');
    err.code = 'TOKEN_INVALIDO';
    throw err;
  }
}

function hashRefresh(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

function novoRefresh() {
  const token = crypto.randomBytes(48).toString('base64url');
  const dias = Number(process.env.APP_REFRESH_TTL_DAYS || 30);
  return { token, hash: hashRefresh(token), expiraEm: new Date(Date.now() + dias * 86400e3) };
}

module.exports = { assinarAccess, verificarAccess, novoRefresh, hashRefresh };
```

- [ ] **Step 4: Rodar** — `npx jest tests/auth` → PASS (4 testes).

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/src/auth APIS_APP/tests/auth
git commit -m "feat(api): tokens de acesso e refresh do app"
```

---

### Task 3: Migração 001 — hash de senhas e tabelas novas (testada em Postgres no Docker)

**Files:**
- Create: `APIS_APP/migrations/001_senhas_tokens.sql`, `APIS_APP/tests/sql/fixture.sql`, `APIS_APP/tests/sql/verifica_001.sql`, `APIS_APP/tests/sql/run.sh`

**Interfaces:**
- Produces: tabelas `app_refresh_tokens(id uuid, cliente_id uuid, token_hash text, expires_at timestamptz, revoked_at timestamptz, created_at timestamptz, user_agent text)` e `app_device_tokens(fcm_token text pk, cliente_id uuid, cnpj varchar(14), plataforma text, updated_at timestamptz)`; trigger `clientes_hash_senha` em `clientes`.

- [ ] **Step 1: Fixture mínima (imita o Supabase)**

```sql
-- APIS_APP/tests/sql/fixture.sql
create extension if not exists "uuid-ossp";
create table clientes (
  id uuid primary key default uuid_generate_v4(),
  cnpj varchar(14) unique not null,
  nome_empresa text,
  email text,
  senha text,
  filial_id uuid,
  fcm_token text,
  is_active boolean default true,
  last_login timestamptz,
  created_at timestamptz default now()
);
insert into clientes (cnpj, nome_empresa, senha) values
  ('11111111000111', 'Loja A', 'senha123'),
  ('22222222000122', 'Loja B', '$2a$10$abcdefghijklmnopqrstuuJ8mQe9xB1bYvJ1vY0nL5x5o0m3hJ0e');
```

- [ ] **Step 2: Verificações (falham antes da migração)**

```sql
-- APIS_APP/tests/sql/verifica_001.sql
\set ON_ERROR_STOP on
do $$
declare
  hash_a text;
  hash_b_antes text := '$2a$10$abcdefghijklmnopqrstuuJ8mQe9xB1bYvJ1vY0nL5x5o0m3hJ0e';
begin
  select senha into hash_a from clientes where cnpj = '11111111000111';
  if hash_a !~ '^\$2[ab]\$' then raise exception 'senha em texto puro não foi convertida'; end if;
  if crypt('senha123', hash_a) <> hash_a then raise exception 'hash não confere com a senha original'; end if;

  if (select senha from clientes where cnpj = '22222222000122') <> hash_b_antes then
    raise exception 'hash existente foi re-hasheado';
  end if;

  insert into clientes (cnpj, senha) values ('33333333000133', 'nova');
  if (select senha from clientes where cnpj = '33333333000133') !~ '^\$2[ab]\$' then
    raise exception 'INSERT não gerou hash';
  end if;

  update clientes set senha = '' where cnpj = '11111111000111';
  if (select senha from clientes where cnpj = '11111111000111') <> hash_a then
    raise exception 'UPDATE com senha vazia apagou a senha';
  end if;

  update clientes set senha = null where cnpj = '11111111000111';
  if (select senha from clientes where cnpj = '11111111000111') <> hash_a then
    raise exception 'UPDATE com senha nula apagou a senha';
  end if;

  update clientes set senha = 'trocada' where cnpj = '11111111000111';
  if crypt('trocada', (select senha from clientes where cnpj = '11111111000111'))
     <> (select senha from clientes where cnpj = '11111111000111') then
    raise exception 'troca de senha não gerou hash correto';
  end if;

  perform 1 from information_schema.tables where table_name = 'app_refresh_tokens';
  if not found then raise exception 'app_refresh_tokens ausente'; end if;
  perform 1 from information_schema.tables where table_name = 'app_device_tokens';
  if not found then raise exception 'app_device_tokens ausente'; end if;
  raise notice 'OK: migração 001 verificada';
end $$;
```

- [ ] **Step 3: Script de execução**

```bash
#!/usr/bin/env bash
# APIS_APP/tests/sql/run.sh — testa a migração 001 num Postgres descartável
set -euo pipefail
cd "$(dirname "$0")"
NOME=dnotas-sql-test
docker rm -f $NOME >/dev/null 2>&1 || true
docker run -d --name $NOME -e POSTGRES_PASSWORD=pg -p 55432:5432 postgres:15 >/dev/null
trap 'docker rm -f $NOME >/dev/null' EXIT
until docker exec $NOME pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done
run() { docker exec -i $NOME psql -v ON_ERROR_STOP=1 -q -U postgres -d postgres; }
run < fixture.sql
if [ "${1:-}" != "--sem-migracao" ]; then run < ../../migrations/001_senhas_tokens.sql; fi
run < verifica_001.sql
```

`chmod +x APIS_APP/tests/sql/run.sh`

- [ ] **Step 4: Rodar sem a migração e ver falhar**

Run: `APIS_APP/tests/sql/run.sh --sem-migracao`
Expected: FAIL com `senha em texto puro não foi convertida`.

- [ ] **Step 5: Escrever a migração**

```sql
-- APIS_APP/migrations/001_senhas_tokens.sql
-- Rodar no SQL Editor do Supabase. Idempotente.
begin;

create extension if not exists pgcrypto;

create or replace function clientes_hash_senha() returns trigger
language plpgsql as $$
begin
  if tg_op = 'UPDATE' and (new.senha is null or new.senha = '') then
    new.senha := old.senha;               -- SITE manda vazio para "manter a senha atual"
    return new;
  end if;
  if new.senha is not null and new.senha !~ '^\$2[aby]\$' then
    new.senha := crypt(new.senha, gen_salt('bf', 10));
  end if;
  return new;
end $$;

drop trigger if exists clientes_hash_senha on clientes;
create trigger clientes_hash_senha
  before insert or update of senha on clientes
  for each row execute function clientes_hash_senha();

-- converte todas as senhas atuais (o trigger faz o hash)
update clientes set senha = senha || '' where senha is not null and senha !~ '^\$2[aby]\$';

create table if not exists app_refresh_tokens (
  id uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references clientes(id) on delete cascade,
  token_hash text not null unique,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  user_agent text
);
create index if not exists app_refresh_tokens_cliente_idx on app_refresh_tokens(cliente_id);

create table if not exists app_device_tokens (
  fcm_token text primary key,
  cliente_id uuid not null references clientes(id) on delete cascade,
  cnpj varchar(14) not null,
  plataforma text check (plataforma in ('android','ios')),
  updated_at timestamptz not null default now()
);
create index if not exists app_device_tokens_cnpj_idx on app_device_tokens(cnpj);
create index if not exists app_device_tokens_cliente_idx on app_device_tokens(cliente_id);

commit;
```

Nota: `senha || ''` força o `UPDATE OF senha` a disparar o trigger sem mudar o valor; a cláusula vazia/nula do trigger não se aplica porque a senha não é vazia.

- [ ] **Step 6: Rodar com a migração**

Run: `APIS_APP/tests/sql/run.sh`
Expected: `NOTICE: OK: migração 001 verificada`, exit 0.

- [ ] **Step 7: Commit**

```bash
git add APIS_APP/migrations/001_senhas_tokens.sql APIS_APP/tests/sql
git commit -m "feat(db): hash bcrypt de senhas por trigger e tabelas de tokens do app"
```

---

### Task 4: Repositórios (clientes, refresh, device, funcionários)

**Files:**
- Create: `APIS_APP/src/repos/clientes.js`, `APIS_APP/src/repos/refreshTokens.js`, `APIS_APP/src/repos/deviceTokens.js`, `APIS_APP/src/repos/funcionarios.js`, `APIS_APP/tests/repos/clientes.test.js`

**Interfaces:**
- Produces:
  - `clientes.buscarPorCnpj(cnpj): Promise<{id,cnpj,nome_empresa,email,telefone,senha,filial_id,is_active}|null>`
  - `clientes.buscarPorId(id): Promise<objeto sem senha|null>`
  - `clientes.listarCnpjs(cnpjMatriz): Promise<Array<{cnpj,nome,tipo:'matriz'|'filial'}>>`
  - `clientes.registrarLogin(id): Promise<void>`
  - `refreshTokens.criar({clienteId, hash, expiraEm, userAgent}): Promise<void>`
  - `refreshTokens.buscarPorHash(hash): Promise<{id,cliente_id,expires_at,revoked_at}|null>`
  - `refreshTokens.revogar(id): Promise<void>`
  - `refreshTokens.revogarTodos(clienteId): Promise<void>`
  - `deviceTokens.salvar({fcmToken, clienteId, cnpj, plataforma}): Promise<void>`
  - `deviceTokens.remover(fcmToken): Promise<void>`
  - `deviceTokens.removerDoCliente(clienteId): Promise<void>`
  - `deviceTokens.listarPorCnpj(cnpj): Promise<string[]>`
  - `funcionarios.buscarPorAuthUserId(authUserId): Promise<{id,nome,role,organizacao_id}|null>`

- [ ] **Step 1: Teste que falha (com Supabase falso)**

```js
// APIS_APP/tests/repos/clientes.test.js
const chamadas = [];
function builder(resultado) {
  const b = {
    select: (...a) => (chamadas.push(['select', ...a]), b),
    eq: (...a) => (chamadas.push(['eq', ...a]), b),
    maybeSingle: async () => resultado,
    update: (...a) => (chamadas.push(['update', ...a]), b),
    then: (ok) => ok({ error: null }),
  };
  return b;
}
const fake = { from: jest.fn(), rpc: jest.fn() };
jest.mock('../../config/supabase', () => ({ supabase: fake }));
const repo = require('../../src/repos/clientes');

test('buscarPorCnpj filtra ativo e limpa cnpj', async () => {
  fake.from.mockReturnValue(builder({ data: { id: 'u1', cnpj: '11111111000111' }, error: null }));
  const c = await repo.buscarPorCnpj('11.111.111/0001-11');
  expect(c.id).toBe('u1');
  expect(fake.from).toHaveBeenCalledWith('clientes');
  expect(chamadas).toContainEqual(['eq', 'cnpj', '11111111000111']);
  expect(chamadas).toContainEqual(['eq', 'is_active', true]);
});

test('listarCnpjs usa get_all_client_cnpjs e descarta inativos', async () => {
  fake.rpc.mockResolvedValue({ data: [
    { cnpj: '11111111000111', nome: 'Matriz', tipo: 'matriz', ativo: true },
    { cnpj: '22222222000122', nome: 'Filial', tipo: 'filial', ativo: true },
    { cnpj: '33333333000133', nome: 'Velha', tipo: 'filial', ativo: false },
  ], error: null });
  const lista = await repo.listarCnpjs('11111111000111');
  expect(fake.rpc).toHaveBeenCalledWith('get_all_client_cnpjs', { p_matriz_cnpj: '11111111000111' });
  expect(lista.map((x) => x.cnpj)).toEqual(['11111111000111', '22222222000122']);
});

test('erro do banco vira exceção', async () => {
  fake.from.mockReturnValue(builder({ data: null, error: { message: 'boom' } }));
  await expect(repo.buscarPorCnpj('11111111000111')).rejects.toThrow('boom');
});
```

- [ ] **Step 2: Rodar e ver falhar** — `npx jest tests/repos` → FAIL.

- [ ] **Step 3: Implementar**

```js
// APIS_APP/src/repos/clientes.js
const { supabase } = require('../../config/supabase');
const { limparCnpj } = require('../lib/cnpj');

function ou(erro) { if (erro) throw new Error(erro.message); }

async function buscarPorCnpj(cnpj) {
  const { data, error } = await supabase.from('clientes')
    .select('id, cnpj, nome_empresa, email, telefone, senha, filial_id, is_active')
    .eq('cnpj', limparCnpj(cnpj)).eq('is_active', true).maybeSingle();
  ou(error);
  return data;
}

async function buscarPorId(id) {
  const { data, error } = await supabase.from('clientes')
    .select('id, cnpj, nome_empresa, email, telefone, filial_id, is_active')
    .eq('id', id).eq('is_active', true).maybeSingle();
  ou(error);
  return data;
}

async function listarCnpjs(cnpjMatriz) {
  const { data, error } = await supabase.rpc('get_all_client_cnpjs', { p_matriz_cnpj: limparCnpj(cnpjMatriz) });
  ou(error);
  return (data || []).filter((x) => x.ativo !== false).map(({ cnpj, nome, tipo }) => ({ cnpj, nome, tipo }));
}

async function registrarLogin(id) {
  const { error } = await supabase.from('clientes').update({ last_login: new Date().toISOString() }).eq('id', id);
  ou(error);
}

module.exports = { buscarPorCnpj, buscarPorId, listarCnpjs, registrarLogin };
```

```js
// APIS_APP/src/repos/refreshTokens.js
const { supabase } = require('../../config/supabase');
function ou(erro) { if (erro) throw new Error(erro.message); }

async function criar({ clienteId, hash, expiraEm, userAgent }) {
  const { error } = await supabase.from('app_refresh_tokens').insert({
    cliente_id: clienteId, token_hash: hash, expires_at: expiraEm.toISOString(), user_agent: userAgent ?? null,
  });
  ou(error);
}

async function buscarPorHash(hash) {
  const { data, error } = await supabase.from('app_refresh_tokens')
    .select('id, cliente_id, expires_at, revoked_at').eq('token_hash', hash).maybeSingle();
  ou(error);
  return data;
}

async function revogar(id) {
  const { error } = await supabase.from('app_refresh_tokens').update({ revoked_at: new Date().toISOString() }).eq('id', id);
  ou(error);
}

async function revogarTodos(clienteId) {
  const { error } = await supabase.from('app_refresh_tokens').update({ revoked_at: new Date().toISOString() })
    .eq('cliente_id', clienteId).is('revoked_at', null);
  ou(error);
}

module.exports = { criar, buscarPorHash, revogar, revogarTodos };
```

```js
// APIS_APP/src/repos/deviceTokens.js
const { supabase } = require('../../config/supabase');
function ou(erro) { if (erro) throw new Error(erro.message); }

async function salvar({ fcmToken, clienteId, cnpj, plataforma }) {
  const { error } = await supabase.from('app_device_tokens').upsert({
    fcm_token: fcmToken, cliente_id: clienteId, cnpj, plataforma, updated_at: new Date().toISOString(),
  });
  ou(error);
}

async function remover(fcmToken) {
  const { error } = await supabase.from('app_device_tokens').delete().eq('fcm_token', fcmToken);
  ou(error);
}

async function removerDoCliente(clienteId) {
  const { error } = await supabase.from('app_device_tokens').delete().eq('cliente_id', clienteId);
  ou(error);
}

async function listarPorCnpj(cnpj) {
  const { data, error } = await supabase.from('app_device_tokens').select('fcm_token').eq('cnpj', cnpj);
  ou(error);
  return (data || []).map((r) => r.fcm_token);
}

module.exports = { salvar, remover, removerDoCliente, listarPorCnpj };
```

```js
// APIS_APP/src/repos/funcionarios.js
const { supabase } = require('../../config/supabase');

async function buscarPorAuthUserId(authUserId) {
  const { data, error } = await supabase.from('funcionarios')
    .select('id, nome, role, organizacao_id').eq('auth_user_id', authUserId).eq('ativo', true).maybeSingle();
  if (error) throw new Error(error.message);
  return data;
}

module.exports = { buscarPorAuthUserId };
```

Nota sobre `listarCnpjs`: `get_all_client_cnpjs` já retorna só filiais ativas; o filtro `ativo !== false` também descarta uma matriz inativa.

- [ ] **Step 4: Rodar** — `npx jest tests/repos` → PASS.

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/src/repos APIS_APP/tests/repos
git commit -m "feat(api): repositórios de clientes, tokens e funcionários"
```

---

### Task 5: Middlewares de autenticação

**Files:**
- Create: `APIS_APP/src/middleware/auth.js`, `APIS_APP/src/middleware/apiKey.js`, `APIS_APP/tests/middleware/auth.test.js`, `APIS_APP/tests/middleware/apiKey.test.js`

**Interfaces:**
- Consumes: `verificarAccess` (Task 2), `funcionarios.buscarPorAuthUserId` (Task 4), `supabase.auth.getUser(jwt)`.
- Produces:
  - `requireAppAuth` → define `req.cliente = { clienteId, cnpj, cnpjs }`
  - `requireStaffAuth` → define `req.funcionario = { id, nome, role, organizacaoId, filialId }`
  - `requireAnyAuth` → define um dos dois
  - `assertCnpj(req, cnpj): string` → devolve CNPJ limpo ou lança `HttpError(403)`
  - `assertFilial(req, filialId): void` → lança `HttpError(403)` se o funcionário não for da filial (exceto `super_admin`)
  - `filialDaOrganizacao(organizacaoId): string` → `'matriz-master'` vira `'11111111-1111-1111-1111-111111111111'`
  - `class HttpError extends Error { status }`
  - `exigirApiKey(envVar)` → middleware: se `process.env[envVar]` vazio ou header ausente → `log.warn` com IP e segue; se header presente e errado → 401.

- [ ] **Step 1: Teste que falha**

```js
// APIS_APP/tests/middleware/auth.test.js
const express = require('express');
const request = require('supertest');
const getUser = jest.fn();
jest.mock('../../config/supabase', () => ({ supabase: { auth: { getUser: (...a) => getUser(...a) } } }));
jest.mock('../../src/repos/funcionarios', () => ({ buscarPorAuthUserId: jest.fn() }));
const funcionarios = require('../../src/repos/funcionarios');
const { assinarAccess } = require('../../src/auth/tokens');
const auth = require('../../src/middleware/auth');

function app(mw, handler) {
  const a = express();
  a.get('/x', mw, handler || ((req, res) => res.json({ cliente: req.cliente, funcionario: req.funcionario })));
  a.use((err, _req, res, _next) => res.status(err.status || 500).json({ error: err.message }));
  return a;
}
const tokApp = assinarAccess({ clienteId: 'u1', cnpj: '11111111000111', cnpjs: ['11111111000111', '22222222000122'] });

test('requireAppAuth sem header → 401', async () => {
  const r = await request(app(auth.requireAppAuth)).get('/x');
  expect(r.status).toBe(401);
});

test('requireAppAuth com token válido popula req.cliente', async () => {
  const r = await request(app(auth.requireAppAuth)).get('/x').set('Authorization', `Bearer ${tokApp}`);
  expect(r.status).toBe(200);
  expect(r.body.cliente.cnpjs).toHaveLength(2);
});

test('assertCnpj recusa CNPJ de terceiro', async () => {
  const handler = (req, res) => res.json({ c: auth.assertCnpj(req, req.query.cnpj) });
  const a = app(auth.requireAppAuth, handler);
  const ok = await request(a).get('/x?cnpj=22.222.222/0001-22').set('Authorization', `Bearer ${tokApp}`);
  expect(ok.body.c).toBe('22222222000122');
  const no = await request(a).get('/x?cnpj=99999999000199').set('Authorization', `Bearer ${tokApp}`);
  expect(no.status).toBe(403);
  expect(no.body.error).toBe('Acesso negado a este CNPJ');
});

test('assertCnpj sem cnpj usa o principal do token', async () => {
  const handler = (req, res) => res.json({ c: auth.assertCnpj(req, undefined) });
  const r = await request(app(auth.requireAppAuth, handler)).get('/x').set('Authorization', `Bearer ${tokApp}`);
  expect(r.body.c).toBe('11111111000111');
});

test('requireStaffAuth valida no Supabase e carrega funcionário', async () => {
  getUser.mockResolvedValue({ data: { user: { id: 'auth-1' } }, error: null });
  funcionarios.buscarPorAuthUserId.mockResolvedValue({ id: 'f1', nome: 'Ana', role: 'operator', organizacao_id: 'matriz-master' });
  const r = await request(app(auth.requireStaffAuth)).get('/x').set('Authorization', 'Bearer supa-jwt');
  expect(r.status).toBe(200);
  expect(r.body.funcionario.filialId).toBe('11111111-1111-1111-1111-111111111111');
});

test('requireStaffAuth com token inválido → 401', async () => {
  getUser.mockResolvedValue({ data: { user: null }, error: { message: 'invalid' } });
  const r = await request(app(auth.requireStaffAuth)).get('/x').set('Authorization', 'Bearer ruim');
  expect(r.status).toBe(401);
});

test('requireAnyAuth aceita token de app sem consultar Supabase', async () => {
  const r = await request(app(auth.requireAnyAuth)).get('/x').set('Authorization', `Bearer ${tokApp}`);
  expect(r.status).toBe(200);
  expect(getUser).not.toHaveBeenCalled();
});

test('assertFilial bloqueia outra filial e libera super_admin', async () => {
  const handler = (req, res) => { auth.assertFilial(req, req.query.f); res.json({ ok: true }); };
  getUser.mockResolvedValue({ data: { user: { id: 'auth-1' } }, error: null });
  funcionarios.buscarPorAuthUserId.mockResolvedValue({ id: 'f1', role: 'operator', organizacao_id: 'fil-1' });
  const a = app(auth.requireStaffAuth, handler);
  expect((await request(a).get('/x?f=fil-1').set('Authorization', 'Bearer t')).status).toBe(200);
  expect((await request(a).get('/x?f=fil-2').set('Authorization', 'Bearer t')).status).toBe(403);
  funcionarios.buscarPorAuthUserId.mockResolvedValue({ id: 'f2', role: 'super_admin', organizacao_id: 'fil-1' });
  expect((await request(a).get('/x?f=fil-2').set('Authorization', 'Bearer t2')).status).toBe(200);
});
```

```js
// APIS_APP/tests/middleware/apiKey.test.js
const express = require('express');
const request = require('supertest');
const { exigirApiKey } = require('../../src/middleware/apiKey');

function app() {
  const a = express();
  a.post('/v', exigirApiKey('VENDAS_API_KEY'), (_req, res) => res.json({ ok: true }));
  return a;
}

afterEach(() => { delete process.env.VENDAS_API_KEY; });

test('sem chave configurada: deixa passar', async () => {
  expect((await request(app()).post('/v')).status).toBe(200);
});

test('chave configurada e header ausente: deixa passar (modo transição)', async () => {
  process.env.VENDAS_API_KEY = 'k1';
  expect((await request(app()).post('/v')).status).toBe(200);
});

test('chave configurada e header errado: 401', async () => {
  process.env.VENDAS_API_KEY = 'k1';
  expect((await request(app()).post('/v').set('X-Api-Key', 'errada')).status).toBe(401);
});

test('chave certa: 200', async () => {
  process.env.VENDAS_API_KEY = 'k1';
  expect((await request(app()).post('/v').set('X-Api-Key', 'k1')).status).toBe(200);
});
```

- [ ] **Step 2: Rodar e ver falhar** — `npx jest tests/middleware` → FAIL.

- [ ] **Step 3: Implementar**

```js
// APIS_APP/src/middleware/auth.js
const { supabase } = require('../../config/supabase');
const { verificarAccess } = require('../auth/tokens');
const funcionarios = require('../repos/funcionarios');
const { limparCnpj } = require('../lib/cnpj');

class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

const MATRIZ_FILIAL_ID = '11111111-1111-1111-1111-111111111111';
function filialDaOrganizacao(organizacaoId) {
  return organizacaoId === 'matriz-master' ? MATRIZ_FILIAL_ID : organizacaoId;
}

function bearer(req) {
  const h = req.headers.authorization || '';
  return h.startsWith('Bearer ') ? h.slice(7).trim() : null;
}

function tentarApp(token) {
  try { return verificarAccess(token); } catch { return null; }
}

// cache curto para não chamar o Supabase Auth a cada requisição do SITE
const cacheStaff = new Map();
const CACHE_MS = 60_000;

async function carregarFuncionario(token) {
  const hit = cacheStaff.get(token);
  if (hit && hit.ate > Date.now()) return hit.funcionario;
  const { data, error } = await supabase.auth.getUser(token);
  if (error || !data?.user) return null;
  const f = await funcionarios.buscarPorAuthUserId(data.user.id);
  if (!f) return null;
  const funcionario = { id: f.id, nome: f.nome, role: f.role, organizacaoId: f.organizacao_id, filialId: filialDaOrganizacao(f.organizacao_id) };
  cacheStaff.set(token, { funcionario, ate: Date.now() + CACHE_MS });
  if (cacheStaff.size > 1000) cacheStaff.delete(cacheStaff.keys().next().value);
  return funcionario;
}

function requireAppAuth(req, _res, next) {
  const token = bearer(req);
  const cliente = token && tentarApp(token);
  if (!cliente) return next(new HttpError(401, 'Não autenticado'));
  req.cliente = cliente;
  next();
}

async function requireStaffAuth(req, _res, next) {
  try {
    const token = bearer(req);
    const funcionario = token && (await carregarFuncionario(token));
    if (!funcionario) return next(new HttpError(401, 'Não autenticado'));
    req.funcionario = funcionario;
    next();
  } catch (e) { next(e); }
}

async function requireAnyAuth(req, res, next) {
  const token = bearer(req);
  const cliente = token && tentarApp(token);
  if (cliente) { req.cliente = cliente; return next(); }
  return requireStaffAuth(req, res, next);
}

function assertCnpj(req, cnpj) {
  const alvo = cnpj ? limparCnpj(cnpj) : req.cliente.cnpj;
  if (!req.cliente.cnpjs.includes(alvo)) throw new HttpError(403, 'Acesso negado a este CNPJ');
  return alvo;
}

function assertFilial(req, filialId) {
  const f = req.funcionario;
  if (f.role === 'super_admin') return;
  if (filialDaOrganizacao(filialId) !== f.filialId) throw new HttpError(403, 'Acesso negado a esta filial');
}

module.exports = {
  HttpError, requireAppAuth, requireStaffAuth, requireAnyAuth,
  assertCnpj, assertFilial, filialDaOrganizacao, MATRIZ_FILIAL_ID,
};
```

```js
// APIS_APP/src/middleware/apiKey.js
const crypto = require('crypto');
const log = require('../lib/log');

function iguais(a, b) {
  const x = Buffer.from(String(a)); const y = Buffer.from(String(b));
  return x.length === y.length && crypto.timingSafeEqual(x, y);
}

function exigirApiKey(envVar) {
  return (req, res, next) => {
    const esperado = process.env[envVar];
    const recebido = req.headers['x-api-key'];
    if (!esperado) return next();
    if (!recebido) {
      log.warn(`Chamada sem X-Api-Key em ${req.method} ${req.path} vinda de ${req.ip} (${req.headers['user-agent'] || '-'})`);
      return next();
    }
    if (!iguais(recebido, esperado)) return res.status(401).json({ success: false, error: 'Chave de API inválida' });
    next();
  };
}

module.exports = { exigirApiKey };
```

- [ ] **Step 4: Rodar** — `npx jest tests/middleware` → PASS.

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/src/middleware APIS_APP/tests/middleware
git commit -m "feat(api): middlewares de autenticação de app, equipe e chave de API"
```

---

### Task 6: Login, refresh e logout do app

**Files:**
- Modify: `APIS_APP/routes/auth-app.js` (reescrever inteiro)
- Create: `APIS_APP/tests/routes/auth-app.test.js`

**Interfaces:**
- Consumes: Tasks 2, 4, 5.
- Produces (HTTP):
  - `POST /api/auth-app/login {cnpj, senha}` → `200 {accessToken, refreshToken, expiresIn, cliente:{id,cnpj,nome_empresa,email,telefone}, filiais:[{cnpj,nome,tipo}]}` | `400` | `401 {error:'CNPJ ou senha incorretos'}` | `429`
  - `POST /api/auth-app/refresh {refreshToken}` → `200 {accessToken, refreshToken, expiresIn}` | `401`
  - `POST /api/auth-app/logout {refreshToken, fcmToken?}` → `200 {ok:true}` (exige access token)
  - Removidas: `/register-fcm`, `/filiais/:cnpj`, `/profile/:cnpj`, `/debug/:cnpj`.

- [ ] **Step 1: Teste que falha**

```js
// APIS_APP/tests/routes/auth-app.test.js
jest.mock('../../config/supabase', () => ({ supabase: {} }));
jest.mock('../../src/repos/clientes');
jest.mock('../../src/repos/refreshTokens');
jest.mock('../../src/repos/deviceTokens');
const bcrypt = require('bcryptjs');
const request = require('supertest');
const clientes = require('../../src/repos/clientes');
const refresh = require('../../src/repos/refreshTokens');
const devices = require('../../src/repos/deviceTokens');
const { createApp } = require('../../src/app');
const { hashRefresh, verificarAccess } = require('../../src/auth/tokens');

const HASH = bcrypt.hashSync('senha123', 4);
const CLIENTE = { id: 'u1', cnpj: '11111111000111', nome_empresa: 'Loja A', email: 'a@a.com', telefone: null, senha: HASH, filial_id: 'f1', is_active: true };

beforeEach(() => {
  clientes.buscarPorCnpj.mockResolvedValue(CLIENTE);
  clientes.buscarPorId.mockResolvedValue({ ...CLIENTE, senha: undefined });
  clientes.listarCnpjs.mockResolvedValue([
    { cnpj: '11111111000111', nome: 'Loja A', tipo: 'matriz' },
    { cnpj: '22222222000122', nome: 'Loja A Filial', tipo: 'filial' },
  ]);
  clientes.registrarLogin.mockResolvedValue();
  refresh.criar.mockResolvedValue();
  refresh.revogar.mockResolvedValue();
  refresh.revogarTodos.mockResolvedValue();
  devices.remover.mockResolvedValue();
});

const app = () => createApp();

test('login correto devolve tokens, cliente sem senha e filiais', async () => {
  const r = await request(app()).post('/api/auth-app/login').send({ cnpj: '11.111.111/0001-11', senha: 'senha123' });
  expect(r.status).toBe(200);
  expect(r.body.cliente.senha).toBeUndefined();
  expect(r.body.filiais).toHaveLength(2);
  expect(verificarAccess(r.body.accessToken).cnpjs).toEqual(['11111111000111', '22222222000122']);
  expect(refresh.criar).toHaveBeenCalledWith(expect.objectContaining({ clienteId: 'u1', hash: hashRefresh(r.body.refreshToken) }));
});

test('senha errada e CNPJ inexistente dão a mesma resposta', async () => {
  const errada = await request(app()).post('/api/auth-app/login').send({ cnpj: '11111111000111', senha: 'x' });
  clientes.buscarPorCnpj.mockResolvedValue(null);
  const inexistente = await request(app()).post('/api/auth-app/login').send({ cnpj: '99999999000199', senha: 'x' });
  expect(errada.status).toBe(401);
  expect(inexistente.status).toBe(401);
  expect(errada.body).toEqual(inexistente.body);
  expect(errada.body.error).toBe('CNPJ ou senha incorretos');
});

test('senha ainda em texto puro no banco nunca loga', async () => {
  clientes.buscarPorCnpj.mockResolvedValue({ ...CLIENTE, senha: 'senha123' });
  const r = await request(app()).post('/api/auth-app/login').send({ cnpj: '11111111000111', senha: 'senha123' });
  expect(r.status).toBe(401);
});

test('campos faltando → 400', async () => {
  const r = await request(app()).post('/api/auth-app/login').send({ cnpj: '11111111000111' });
  expect(r.status).toBe(400);
});

test('refresh rotaciona: revoga o antigo e cria um novo', async () => {
  refresh.buscarPorHash.mockResolvedValue({ id: 'r1', cliente_id: 'u1', expires_at: new Date(Date.now() + 1e6).toISOString(), revoked_at: null });
  const r = await request(app()).post('/api/auth-app/refresh').send({ refreshToken: 'abc' });
  expect(r.status).toBe(200);
  expect(refresh.revogar).toHaveBeenCalledWith('r1');
  expect(refresh.criar).toHaveBeenCalled();
  expect(r.body.refreshToken).not.toBe('abc');
});

test('refresh reutilizado (já revogado) → 401 e revoga todos do cliente', async () => {
  refresh.buscarPorHash.mockResolvedValue({ id: 'r1', cliente_id: 'u1', expires_at: new Date(Date.now() + 1e6).toISOString(), revoked_at: new Date().toISOString() });
  const r = await request(app()).post('/api/auth-app/refresh').send({ refreshToken: 'abc' });
  expect(r.status).toBe(401);
  expect(refresh.revogarTodos).toHaveBeenCalledWith('u1');
});

test('refresh expirado ou desconhecido → 401', async () => {
  refresh.buscarPorHash.mockResolvedValue({ id: 'r1', cliente_id: 'u1', expires_at: new Date(Date.now() - 1000).toISOString(), revoked_at: null });
  expect((await request(app()).post('/api/auth-app/refresh').send({ refreshToken: 'a' })).status).toBe(401);
  refresh.buscarPorHash.mockResolvedValue(null);
  expect((await request(app()).post('/api/auth-app/refresh').send({ refreshToken: 'a' })).status).toBe(401);
});

test('refresh de cliente desativado → 401', async () => {
  refresh.buscarPorHash.mockResolvedValue({ id: 'r1', cliente_id: 'u1', expires_at: new Date(Date.now() + 1e6).toISOString(), revoked_at: null });
  clientes.buscarPorId.mockResolvedValue(null);
  expect((await request(app()).post('/api/auth-app/refresh').send({ refreshToken: 'a' })).status).toBe(401);
});

test('logout revoga refresh e remove token FCM', async () => {
  const login = await request(app()).post('/api/auth-app/login').send({ cnpj: '11111111000111', senha: 'senha123' });
  refresh.buscarPorHash.mockResolvedValue({ id: 'r9', cliente_id: 'u1', expires_at: new Date(Date.now() + 1e6).toISOString(), revoked_at: null });
  const r = await request(app()).post('/api/auth-app/logout')
    .set('Authorization', `Bearer ${login.body.accessToken}`)
    .send({ refreshToken: login.body.refreshToken, fcmToken: 'fcm-1' });
  expect(r.status).toBe(200);
  expect(refresh.revogar).toHaveBeenCalledWith('r9');
  expect(devices.remover).toHaveBeenCalledWith('fcm-1');
});

test('rotas antigas de debug não existem mais', async () => {
  expect((await request(app()).get('/api/auth-app/debug/11111111000111')).status).toBe(404);
});
```

- [ ] **Step 2: Rodar e ver falhar** — `npx jest tests/routes/auth-app.test.js` → FAIL.

- [ ] **Step 3: Implementar (substitui o arquivo inteiro)**

```js
// APIS_APP/routes/auth-app.js
const express = require('express');
const bcrypt = require('bcryptjs');
const rateLimit = require('express-rate-limit');
const clientes = require('../src/repos/clientes');
const refreshTokens = require('../src/repos/refreshTokens');
const deviceTokens = require('../src/repos/deviceTokens');
const { assinarAccess, novoRefresh, hashRefresh } = require('../src/auth/tokens');
const { requireAppAuth } = require('../src/middleware/auth');
const { limparCnpj, mascararCnpj } = require('../src/lib/cnpj');
const log = require('../src/lib/log');

const router = express.Router();
const INVALIDO = { error: 'CNPJ ou senha incorretos' };

const limiteLogin = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  keyGenerator: (req) => `${req.ip}|${limparCnpj(req.body?.cnpj)}`,
  message: { error: 'Muitas tentativas. Tente novamente em alguns minutos.' },
  skip: () => process.env.NODE_ENV === 'test',
});

async function emitirSessao(cliente, userAgent) {
  const filiais = await clientes.listarCnpjs(cliente.cnpj);
  const cnpjs = [...new Set([cliente.cnpj, ...filiais.map((f) => f.cnpj)])];
  const accessToken = assinarAccess({ clienteId: cliente.id, cnpj: cliente.cnpj, cnpjs });
  const r = novoRefresh();
  await refreshTokens.criar({ clienteId: cliente.id, hash: r.hash, expiraEm: r.expiraEm, userAgent });
  return {
    accessToken,
    refreshToken: r.token,
    expiresIn: Number(process.env.APP_JWT_TTL || 3600),
    cliente: { id: cliente.id, cnpj: cliente.cnpj, nome_empresa: cliente.nome_empresa, email: cliente.email, telefone: cliente.telefone },
    filiais,
  };
}

router.post('/login', limiteLogin, async (req, res, next) => {
  try {
    const cnpj = limparCnpj(req.body?.cnpj);
    const senha = req.body?.senha;
    if (cnpj.length !== 14 || typeof senha !== 'string' || !senha) {
      return res.status(400).json({ error: 'Informe CNPJ e senha' });
    }
    const cliente = await clientes.buscarPorCnpj(cnpj);
    const hashValido = cliente?.senha && /^\$2[aby]\$/.test(cliente.senha);
    const ok = hashValido && (await bcrypt.compare(senha, cliente.senha));
    if (!ok) {
      log.info(`Login recusado ${mascararCnpj(cnpj)}`);
      return res.status(401).json(INVALIDO);
    }
    await clientes.registrarLogin(cliente.id);
    res.json(await emitirSessao(cliente, req.headers['user-agent']));
  } catch (e) { next(e); }
});

router.post('/refresh', async (req, res, next) => {
  try {
    const token = req.body?.refreshToken;
    if (!token) return res.status(401).json({ error: 'Sessão expirada' });
    const registro = await refreshTokens.buscarPorHash(hashRefresh(token));
    if (!registro) return res.status(401).json({ error: 'Sessão expirada' });
    if (registro.revoked_at) {
      log.warn('Refresh reutilizado — revogando todas as sessões do cliente');
      await refreshTokens.revogarTodos(registro.cliente_id);
      return res.status(401).json({ error: 'Sessão expirada' });
    }
    if (new Date(registro.expires_at).getTime() < Date.now()) return res.status(401).json({ error: 'Sessão expirada' });
    const cliente = await clientes.buscarPorId(registro.cliente_id);
    if (!cliente) return res.status(401).json({ error: 'Sessão expirada' });
    await refreshTokens.revogar(registro.id);
    const s = await emitirSessao(cliente, req.headers['user-agent']);
    res.json({ accessToken: s.accessToken, refreshToken: s.refreshToken, expiresIn: s.expiresIn });
  } catch (e) { next(e); }
});

router.post('/logout', requireAppAuth, async (req, res, next) => {
  try {
    const { refreshToken, fcmToken } = req.body || {};
    if (refreshToken) {
      const registro = await refreshTokens.buscarPorHash(hashRefresh(refreshToken));
      if (registro && registro.cliente_id === req.cliente.clienteId) await refreshTokens.revogar(registro.id);
    }
    if (fcmToken) await deviceTokens.remover(fcmToken);
    res.json({ ok: true });
  } catch (e) { next(e); }
});

module.exports = router;
```

Também ajustar o handler de erro final em `src/app.js` para respeitar `err.status` (vindo de `HttpError`):

```js
  app.use((err, _req, res, _next) => {
    const status = err.status || 500;
    if (status >= 500) log.error('Erro não tratado', err.message);
    res.status(status).json({ success: false, error: status >= 500 ? 'Erro interno do servidor' : err.message });
  });
```

- [ ] **Step 4: Rodar** — `npx jest` → PASS (todos).

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/routes/auth-app.js APIS_APP/src/app.js APIS_APP/tests/routes/auth-app.test.js
git commit -m "feat(api): login bcrypt com access/refresh rotativo e logout"
```

---

### Task 7: Rotas `/api/app` (me, relatórios, solicitações, versão, device-token)

**Files:**
- Create: `APIS_APP/routes/app.js`, `APIS_APP/tests/routes/app.test.js`
- Modify: `APIS_APP/src/app.js` (montar `/api/app`)

**Interfaces:**
- Consumes: `requireAppAuth`, `assertCnpj`, repos `clientes`, `deviceTokens`, `supabase`.
- Produces (todas com `Authorization: Bearer <accessToken>`):
  - `GET /api/app/me` → `{cliente, filiais}`
  - `GET /api/app/relatorios/diario?cnpj&data=YYYY-MM-DD` → `{credito,debito,pix,vale,dinheiro,transferencia,total}` (números; zeros se não houver)
  - `POST /api/app/solicitacoes {cnpj?, data_inicio, data_fim, tipo_periodo, observacoes?}` → `201 {success:true, data}`
  - `GET /api/app/solicitacoes?cnpj` → `{data:[...]}`
  - `GET /api/app/versao?plataforma=android|ios` → `{version_name, version_number, build_number, is_required, store_url, notes}` ou `204`
  - `POST /api/app/device-token {fcmToken, plataforma}` → `{ok:true}` (grava uma linha por CNPJ do token? **Não**: grava `cnpj` = principal; o envio de push consulta por cliente — ver Task 11)
  - `DELETE /api/app/device-token {fcmToken}` → `{ok:true}`

- [ ] **Step 1: Conferir colunas reais das tabelas usadas**

Run no SQL Editor do Supabase (ou pedir ao responsável) e anotar no commit:
```sql
select table_name, column_name, data_type from information_schema.columns
where table_name in ('relatorios_vendas','solicitacoes_relatorios','updates') order by 1, ordinal_position;
```
O código abaixo assume: `relatorios_vendas(cliente_cnpj, data_relatorio, vendas_credito, vendas_debito, vendas_pix, vendas_vale, vendas_dinheiro, vendas_transferencia, total_vendas)` (confirmado em `APP/lib/services/api_service.dart:218-236`), a tabela de solicitações usada hoje por `POST /api/solicitacoes/relatorio` em `routes/relatorios.js` (copiar o nome e as colunas exatamente de lá) e `updates(platform, version_name, version_number, is_required, ...)` (de `APP/lib/services/update_service.dart:57-61`). Se o nome diferir, ajustar só as strings.

- [ ] **Step 2: Teste que falha**

```js
// APIS_APP/tests/routes/app.test.js
const tabela = {};
function q(nome) {
  const st = { filtros: [], payload: null };
  const b = {
    select: () => b, order: () => b, limit: () => b,
    eq: (c, v) => (st.filtros.push([c, v]), b),
    insert: (p) => ((st.payload = p), b),
    maybeSingle: async () => tabela[nome](st),
    single: async () => tabela[nome](st),
    then: (ok, err) => Promise.resolve(tabela[nome](st)).then(ok, err),
  };
  return b;
}
jest.mock('../../config/supabase', () => ({ supabase: { from: (n) => q(n) } }));
jest.mock('../../src/repos/clientes');
jest.mock('../../src/repos/deviceTokens');
const request = require('supertest');
const clientes = require('../../src/repos/clientes');
const devices = require('../../src/repos/deviceTokens');
const { createApp } = require('../../src/app');
const { assinarAccess } = require('../../src/auth/tokens');

const TOK = assinarAccess({ clienteId: 'u1', cnpj: '11111111000111', cnpjs: ['11111111000111', '22222222000122'] });
const auth = (r) => r.set('Authorization', `Bearer ${TOK}`);

test('sem token → 401 em todas', async () => {
  for (const p of ['/api/app/me', '/api/app/relatorios/diario', '/api/app/solicitacoes', '/api/app/versao?plataforma=android']) {
    expect((await request(createApp()).get(p)).status).toBe(401);
  }
});

test('me devolve cliente e filiais', async () => {
  clientes.buscarPorId.mockResolvedValue({ id: 'u1', cnpj: '11111111000111', nome_empresa: 'Loja A' });
  clientes.listarCnpjs.mockResolvedValue([{ cnpj: '11111111000111', nome: 'Loja A', tipo: 'matriz' }]);
  const r = await auth(request(createApp()).get('/api/app/me'));
  expect(r.status).toBe(200);
  expect(r.body.cliente.nome_empresa).toBe('Loja A');
});

test('relatório diário filtra pelo cnpj pedido e soma', async () => {
  let filtros;
  tabela.relatorios_vendas = (st) => { filtros = st.filtros; return { data: { vendas_credito: 10, vendas_debito: '5.5', vendas_pix: null, vendas_vale: 0, vendas_dinheiro: 1, vendas_transferencia: 0, total_vendas: 16.5 }, error: null }; };
  const r = await auth(request(createApp()).get('/api/app/relatorios/diario?cnpj=22222222000122&data=2026-10-09'));
  expect(r.status).toBe(200);
  expect(r.body).toEqual({ credito: 10, debito: 5.5, pix: 0, vale: 0, dinheiro: 1, transferencia: 0, total: 16.5 });
  expect(filtros).toContainEqual(['cliente_cnpj', '22222222000122']);
  expect(filtros).toContainEqual(['data_relatorio', '2026-10-09']);
});

test('relatório de CNPJ de terceiro → 403', async () => {
  const r = await auth(request(createApp()).get('/api/app/relatorios/diario?cnpj=99999999000199'));
  expect(r.status).toBe(403);
});

test('relatório sem dados → zeros', async () => {
  tabela.relatorios_vendas = () => ({ data: null, error: null });
  const r = await auth(request(createApp()).get('/api/app/relatorios/diario'));
  expect(r.body.total).toBe(0);
});

test('data inválida → 400', async () => {
  const r = await auth(request(createApp()).get('/api/app/relatorios/diario?data=ontem'));
  expect(r.status).toBe(400);
});

test('device-token salva com cliente e cnpj do token', async () => {
  devices.salvar.mockResolvedValue();
  const r = await auth(request(createApp()).post('/api/app/device-token')).send({ fcmToken: 'fcm-1', plataforma: 'android' });
  expect(r.status).toBe(200);
  expect(devices.salvar).toHaveBeenCalledWith({ fcmToken: 'fcm-1', clienteId: 'u1', cnpj: '11111111000111', plataforma: 'android' });
});

test('device-token com plataforma inválida → 400', async () => {
  const r = await auth(request(createApp()).post('/api/app/device-token')).send({ fcmToken: 'x', plataforma: 'windows' });
  expect(r.status).toBe(400);
});
```

- [ ] **Step 3: Rodar e ver falhar** — `npx jest tests/routes/app.test.js` → FAIL.

- [ ] **Step 4: Implementar**

```js
// APIS_APP/routes/app.js
const express = require('express');
const { supabase } = require('../config/supabase');
const clientes = require('../src/repos/clientes');
const deviceTokens = require('../src/repos/deviceTokens');
const { requireAppAuth, assertCnpj, HttpError } = require('../src/middleware/auth');

const router = express.Router();
router.use(requireAppAuth);

const DATA = /^\d{4}-\d{2}-\d{2}$/;
const num = (v) => Number(v ?? 0) || 0;
const hoje = () => new Date().toLocaleDateString('sv-SE', { timeZone: 'America/Sao_Paulo' });
function dataValida(v, padrao) {
  if (v === undefined) return padrao;
  if (!DATA.test(v)) throw new HttpError(400, 'Data inválida (use AAAA-MM-DD)');
  return v;
}

router.get('/me', async (req, res, next) => {
  try {
    const cliente = await clientes.buscarPorId(req.cliente.clienteId);
    if (!cliente) throw new HttpError(401, 'Não autenticado');
    const filiais = await clientes.listarCnpjs(cliente.cnpj);
    res.json({ cliente, filiais });
  } catch (e) { next(e); }
});

router.get('/relatorios/diario', async (req, res, next) => {
  try {
    const cnpj = assertCnpj(req, req.query.cnpj);
    const data = dataValida(req.query.data, hoje());
    const { data: r, error } = await supabase.from('relatorios_vendas').select('*')
      .eq('cliente_cnpj', cnpj).eq('data_relatorio', data).maybeSingle();
    if (error) throw new Error(error.message);
    const v = {
      credito: num(r?.vendas_credito), debito: num(r?.vendas_debito), pix: num(r?.vendas_pix),
      vale: num(r?.vendas_vale), dinheiro: num(r?.vendas_dinheiro), transferencia: num(r?.vendas_transferencia),
    };
    res.json({ ...v, total: r?.total_vendas != null ? num(r.total_vendas) : Object.values(v).reduce((a, b) => a + b, 0) });
  } catch (e) { next(e); }
});

// TABELA_SOLICITACOES: copiar o nome exato usado em routes/relatorios.js (POST /api/solicitacoes/relatorio)
const TABELA_SOLICITACOES = 'solicitacoes_relatorios';

router.post('/solicitacoes', async (req, res, next) => {
  try {
    const cnpj = assertCnpj(req, req.body?.cnpj);
    const { data_inicio, data_fim, tipo_periodo, observacoes } = req.body || {};
    if (!DATA.test(data_inicio || '') || !DATA.test(data_fim || '') || !tipo_periodo) {
      throw new HttpError(400, 'Informe data_inicio, data_fim (AAAA-MM-DD) e tipo_periodo');
    }
    const { data, error } = await supabase.from(TABELA_SOLICITACOES)
      .insert({ cliente_cnpj: cnpj, data_inicio, data_fim, tipo_periodo, observacoes: observacoes ?? null })
      .select().single();
    if (error) throw new Error(error.message);
    res.status(201).json({ success: true, data });
  } catch (e) { next(e); }
});

router.get('/solicitacoes', async (req, res, next) => {
  try {
    const cnpj = assertCnpj(req, req.query.cnpj);
    const { data, error } = await supabase.from(TABELA_SOLICITACOES).select('*')
      .eq('cliente_cnpj', cnpj).order('created_at', { ascending: false }).limit(50);
    if (error) throw new Error(error.message);
    res.json({ data: data || [] });
  } catch (e) { next(e); }
});

router.get('/versao', async (req, res, next) => {
  try {
    const plataforma = req.query.plataforma;
    if (!['android', 'ios'].includes(plataforma)) throw new HttpError(400, 'plataforma deve ser android ou ios');
    const { data, error } = await supabase.from('updates').select('*').eq('platform', plataforma).maybeSingle();
    if (error) throw new Error(error.message);
    if (!data) return res.status(204).end();
    res.json(data);
  } catch (e) { next(e); }
});

router.post('/device-token', async (req, res, next) => {
  try {
    const { fcmToken, plataforma } = req.body || {};
    if (!fcmToken || !['android', 'ios'].includes(plataforma)) throw new HttpError(400, 'fcmToken e plataforma (android|ios) obrigatórios');
    await deviceTokens.salvar({ fcmToken, clienteId: req.cliente.clienteId, cnpj: req.cliente.cnpj, plataforma });
    res.json({ ok: true });
  } catch (e) { next(e); }
});

router.delete('/device-token', async (req, res, next) => {
  try {
    if (!req.body?.fcmToken) throw new HttpError(400, 'fcmToken obrigatório');
    await deviceTokens.remover(req.body.fcmToken);
    res.json({ ok: true });
  } catch (e) { next(e); }
});

module.exports = router;
```

Em `src/app.js`, logo após `app.use('/api/auth-app', ...)`:
```js
  app.use('/api/app', require('../routes/app'));
```

- [ ] **Step 5: Rodar** — `npx jest` → PASS.

- [ ] **Step 6: Commit**

```bash
git add APIS_APP/routes/app.js APIS_APP/src/app.js APIS_APP/tests/routes/app.test.js
git commit -m "feat(api): rotas autenticadas /api/app para o aplicativo"
```

---

### Task 8: Boletos no servidor (Asaas)

**Files:**
- Create: `APIS_APP/src/services/asaas.js`, `APIS_APP/tests/services/asaas.test.js`
- Modify: `APIS_APP/routes/app.js` (rota `GET /boletos`)

**Interfaces:**
- Consumes: `supabase` (tabelas `clientes.filial_id`, `filiais.asaas_keys` — lista de `{key, ativo}`), `fetch` global (Node 22).
- Produces:
  - `asaas.boletosDoCnpj(cnpj): Promise<{boletos: object[], aviso?: string}>` — `boletos` são objetos de pagamento **crus do Asaas** (o app já tem `Boleto.fromAsaasJson`).
  - `GET /api/app/boletos?cnpj` → `200 {boletos:[...], aviso?}`

- [ ] **Step 1: Teste que falha**

```js
// APIS_APP/tests/services/asaas.test.js
const respostas = {};
jest.mock('../../config/supabase', () => ({
  supabase: { from: (t) => {
    const b = { select: () => b, eq: () => b, maybeSingle: async () => respostas[t] };
    return b;
  } },
}));
const asaas = require('../../src/services/asaas');

beforeEach(() => { global.fetch = jest.fn(); });

test('usa a chave ativa da filial do cliente e devolve pagamentos', async () => {
  respostas.clientes = { data: { filial_id: 'f1' }, error: null };
  respostas.filiais = { data: { asaas_keys: [{ key: 'inativa', ativo: false }, { key: 'k-ok', ativo: true }] }, error: null };
  fetch
    .mockResolvedValueOnce({ ok: true, json: async () => ({ data: [{ id: 'cus_1' }] }) })
    .mockResolvedValueOnce({ ok: true, json: async () => ({ data: [{ id: 'pay_1', value: 10 }] }) });
  const r = await asaas.boletosDoCnpj('11111111000111');
  expect(r.boletos).toEqual([{ id: 'pay_1', value: 10 }]);
  expect(fetch.mock.calls[0][0]).toContain('cpfCnpj=11111111000111');
  expect(fetch.mock.calls[0][1].headers.access_token).toBe('k-ok');
});

test('cliente sem filial: nenhum boleto e nunca usa chave da matriz', async () => {
  respostas.clientes = { data: { filial_id: null }, error: null };
  const r = await asaas.boletosDoCnpj('11111111000111');
  expect(r.boletos).toEqual([]);
  expect(r.aviso).toBeDefined();
  expect(fetch).not.toHaveBeenCalled();
});

test('CNPJ de filial do cliente resolve a filial pela matriz', async () => {
  respostas.clientes = { data: null, error: null };
  respostas.client_filiais = { data: { matriz_cnpj: '11111111000111' }, error: null };
  const r = await asaas.boletosDoCnpj('22222222000122');
  expect(r.boletos).toEqual([]);
});

test('Asaas fora do ar: lista vazia com aviso', async () => {
  respostas.clientes = { data: { filial_id: 'f1' }, error: null };
  respostas.filiais = { data: { asaas_keys: [{ key: 'k', ativo: true }] }, error: null };
  fetch.mockRejectedValue(new Error('ECONNRESET'));
  const r = await asaas.boletosDoCnpj('11111111000111');
  expect(r.boletos).toEqual([]);
  expect(r.aviso).toMatch(/indispon/i);
});
```

- [ ] **Step 2: Rodar e ver falhar** — FAIL.

- [ ] **Step 3: Implementar**

```js
// APIS_APP/src/services/asaas.js
const { supabase } = require('../../config/supabase');
const log = require('../lib/log');
const { mascararCnpj } = require('../lib/cnpj');

const BASE = 'https://api.asaas.com/v3';
const AVISO_SEM_CONFIG = 'Boletos ainda não configurados para sua empresa.';
const AVISO_FORA = 'Serviço de boletos indisponível no momento. Tente novamente mais tarde.';

async function filialDoCnpj(cnpj) {
  const { data: c } = await supabase.from('clientes').select('filial_id').eq('cnpj', cnpj).maybeSingle();
  if (c) return c.filial_id || null;
  // CNPJ pode ser uma filial do cliente → usa a filial (organização) da matriz
  const { data: cf } = await supabase.from('client_filiais').select('matriz_cnpj').eq('filial_cnpj', cnpj).maybeSingle();
  if (!cf?.matriz_cnpj) return null;
  const { data: m } = await supabase.from('clientes').select('filial_id').eq('cnpj', cf.matriz_cnpj).maybeSingle();
  return m?.filial_id || null;
}

async function chavesDaFilial(filialId) {
  const { data } = await supabase.from('filiais').select('asaas_keys').eq('id', filialId).maybeSingle();
  return (data?.asaas_keys || []).filter((k) => k?.ativo === true && k.key).map((k) => k.key);
}

async function get(caminho, chave) {
  const r = await fetch(`${BASE}${caminho}`, {
    headers: { accept: 'application/json', access_token: chave },
    signal: AbortSignal.timeout(15000),
  });
  if (!r.ok) throw new Error(`Asaas HTTP ${r.status}`);
  return r.json();
}

async function boletosDoCnpj(cnpj) {
  const filialId = await filialDoCnpj(cnpj);
  if (!filialId) return { boletos: [], aviso: AVISO_SEM_CONFIG };
  const chaves = await chavesDaFilial(filialId);
  if (!chaves.length) return { boletos: [], aviso: AVISO_SEM_CONFIG };
  try {
    for (const chave of chaves) {
      const clientesAsaas = await get(`/customers?cpfCnpj=${cnpj}`, chave);
      const customer = clientesAsaas?.data?.[0];
      if (!customer) continue;
      const pagamentos = await get(`/payments?customer=${customer.id}&limit=100`, chave);
      return { boletos: pagamentos?.data || [] };
    }
    return { boletos: [] };
  } catch (e) {
    log.warn(`Asaas falhou para ${mascararCnpj(cnpj)}: ${e.message}`);
    return { boletos: [], aviso: AVISO_FORA };
  }
}

module.exports = { boletosDoCnpj };
```

Em `routes/app.js` acrescentar:

```js
const asaas = require('../src/services/asaas');

router.get('/boletos', async (req, res, next) => {
  try {
    const cnpj = assertCnpj(req, req.query.cnpj);
    res.json(await asaas.boletosDoCnpj(cnpj));
  } catch (e) { next(e); }
});
```

E no `tests/routes/app.test.js` acrescentar:

```js
jest.mock('../../src/services/asaas', () => ({ boletosDoCnpj: jest.fn(async () => ({ boletos: [{ id: 'pay_1' }] })) }));

test('boletos de CNPJ de terceiro → 403; próprio → lista', async () => {
  expect((await auth(request(createApp()).get('/api/app/boletos?cnpj=99999999000199'))).status).toBe(403);
  const r = await auth(request(createApp()).get('/api/app/boletos?cnpj=22222222000122'));
  expect(r.body.boletos).toHaveLength(1);
});
```

- [ ] **Step 4: Rodar** — `npx jest` → PASS.

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/src/services APIS_APP/routes/app.js APIS_APP/tests
git commit -m "feat(api): boletos via Asaas no servidor, sem expor chaves ao app"
```

---

### Task 9: Proteger o chat (cliente e equipe)

**Files:**
- Modify: `APIS_APP/routes/chat.js`
- Create: `APIS_APP/tests/routes/chat.test.js`

**Interfaces:**
- Consumes: `requireAppAuth`, `requireStaffAuth`, `requireAnyAuth`, `assertCnpj`, `assertFilial`.
- Produces: mesmas rotas e respostas; agora:
  - Cliente (`requireAppAuth`): `POST /conversations/start`, `GET /conversations/client/:cnpj`, `POST /messages/send`, `POST /messages/read/:conversa_id`. O `cliente_cnpj` (body ou param) passa por `assertCnpj`. Para rotas por `conversa_id`, a conversa precisa pertencer a um CNPJ do token.
  - Equipe (`requireStaffAuth`): `GET /conversations/attendance/:filial_id` (+`assertFilial`), `POST /conversations/:conversa_id/assume`, `POST /messages/send-staff`, `POST /messages/read-staff/:conversa_id`, `POST /conversations/:conversa_id/finalize`, `GET /templates/:filial_id` (+`assertFilial`), `GET /stats/employee/:funcionario_id` (só o próprio, salvo `super_admin`/`admin`).
  - Ambos (`requireAnyAuth`): `GET /messages/:conversa_id`, `GET /conversations/:conversa_id/details`, `GET /files/:filename`.
  - Helper interno `async conversaPermitida(req, conversaId)`: busca `conversas` (nome da tabela/coluna: conferir no handler de `GET /conversations/:conversa_id/details`), e exige `req.cliente.cnpjs.includes(conversa.cliente_cnpj)` ou `assertFilial(req, conversa.filial_id)`.

- [ ] **Step 1: Conferir nomes de tabela/colunas usados nas rotas de conversa**

Run: `grep -n "from('" APIS_APP/routes/chat.js | sort -u` e anotar a tabela de conversas (ex.: `conversas`) e as colunas `cliente_cnpj` / `filial_id`. Usar esses nomes no helper.

- [ ] **Step 2: Teste que falha**

```js
// APIS_APP/tests/routes/chat.test.js
const conversas = { c1: { id: 'c1', cliente_cnpj: '11111111000111', filial_id: 'fil-1' }, c2: { id: 'c2', cliente_cnpj: '99999999000199', filial_id: 'fil-2' } };
function b(tabela) {
  let id;
  const q = {
    select: () => q, order: () => q, range: () => q, limit: () => q, update: () => q, insert: () => q,
    eq: (c, v) => { if (c === 'id') id = v; return q; },
    single: async () => (tabela === 'conversas' ? { data: conversas[id] || null, error: conversas[id] ? null : { code: 'PGRST116', message: 'no rows' } } : { data: {}, error: null }),
    maybeSingle: async () => ({ data: tabela === 'conversas' ? conversas[id] || null : {}, error: null }),
    then: (ok) => ok({ data: [], error: null }),
  };
  return q;
}
const getUser = jest.fn();
jest.mock('../../config/supabase', () => ({ supabase: { from: (t) => b(t), rpc: async () => ({ data: [], error: null }), auth: { getUser: (...a) => getUser(...a) } } }));
jest.mock('../../src/repos/funcionarios', () => ({ buscarPorAuthUserId: jest.fn(async () => ({ id: 'f1', role: 'operator', organizacao_id: 'fil-1' })) }));
const request = require('supertest');
const { createApp } = require('../../src/app');
const { assinarAccess } = require('../../src/auth/tokens');

const TOK = assinarAccess({ clienteId: 'u1', cnpj: '11111111000111', cnpjs: ['11111111000111'] });
beforeEach(() => getUser.mockResolvedValue({ data: { user: { id: 'auth-1' } }, error: null }));

test('sem token → 401', async () => {
  expect((await request(createApp()).get('/api/chat/conversations/client/11111111000111')).status).toBe(401);
  expect((await request(createApp()).get('/api/chat/messages/c1')).status).toBe(401);
});

test('cliente não lista conversas de outro CNPJ', async () => {
  const r = await request(createApp()).get('/api/chat/conversations/client/99999999000199').set('Authorization', `Bearer ${TOK}`);
  expect(r.status).toBe(403);
});

test('cliente lê mensagens só das próprias conversas', async () => {
  const ok = await request(createApp()).get('/api/chat/messages/c1').set('Authorization', `Bearer ${TOK}`);
  expect(ok.status).toBe(200);
  const no = await request(createApp()).get('/api/chat/messages/c2').set('Authorization', `Bearer ${TOK}`);
  expect(no.status).toBe(403);
});

test('cliente não usa rota de equipe', async () => {
  getUser.mockResolvedValue({ data: { user: null }, error: { message: 'bad' } });
  const r = await request(createApp()).post('/api/chat/messages/send-staff').set('Authorization', `Bearer ${TOK}`).send({});
  expect(r.status).toBe(401);
});

test('funcionário não vê atendimento de outra filial', async () => {
  const r = await request(createApp()).get('/api/chat/conversations/attendance/fil-2').set('Authorization', 'Bearer supa');
  expect(r.status).toBe(403);
  const ok = await request(createApp()).get('/api/chat/conversations/attendance/fil-1').set('Authorization', 'Bearer supa');
  expect(ok.status).toBe(200);
});

test('funcionário não lê conversa de outra filial', async () => {
  const r = await request(createApp()).get('/api/chat/messages/c2').set('Authorization', 'Bearer supa');
  expect(r.status).toBe(403);
});
```

Se os corpos atuais dos handlers usarem outros métodos do query builder (ex.: `.in`, `.is`, `.neq`, `.gte`), acrescentá-los ao objeto `q` do mock retornando `q`, para que os casos "permitidos" respondam 200 em vez de 500.

- [ ] **Step 3: Rodar e ver falhar** — FAIL (hoje responde 200 sem token).

- [ ] **Step 4: Implementar**

No topo de `routes/chat.js`:

```js
const { requireAppAuth, requireStaffAuth, requireAnyAuth, assertCnpj, assertFilial, HttpError } = require('../src/middleware/auth');

// TABELA_CONVERSAS: nome anotado no Step 1
const TABELA_CONVERSAS = 'conversas';

async function conversaPermitida(req, conversaId) {
  const { data: conversa } = await supabase.from(TABELA_CONVERSAS)
    .select('id, cliente_cnpj, filial_id').eq('id', conversaId).maybeSingle();
  if (!conversa) throw new HttpError(404, 'Conversa não encontrada');
  if (req.cliente) {
    if (!req.cliente.cnpjs.includes(conversa.cliente_cnpj)) throw new HttpError(403, 'Acesso negado a esta conversa');
  } else {
    assertFilial(req, conversa.filial_id);
  }
  return conversa;
}

// encaminha HttpError lançado dentro de handlers async
const permitir = (fn) => async (req, res, next) => { try { await fn(req); next(); } catch (e) { next(e); } };
```

Aplicar aos handlers existentes (mudando só a assinatura, sem tocar no corpo):

```js
router.post('/conversations/start', requireAppAuth, permitir((req) => { req.body.cliente_cnpj = assertCnpj(req, req.body.cliente_cnpj); }), async (req, res) => { /* corpo atual */ });
router.get('/conversations/client/:cnpj', requireAppAuth, permitir((req) => { req.params.cnpj = assertCnpj(req, req.params.cnpj); }), async (req, res) => { /* corpo atual */ });
router.post('/messages/send', requireAppAuth, upload.single('arquivo'), permitir(async (req) => { req.body.cliente_cnpj = assertCnpj(req, req.body.cliente_cnpj); await conversaPermitida(req, req.body.conversa_id); }), async (req, res) => { /* corpo atual */ });
router.post('/messages/read/:conversa_id', requireAppAuth, permitir((req) => conversaPermitida(req, req.params.conversa_id)), async (req, res) => { /* corpo atual */ });

router.get('/conversations/attendance/:filial_id', requireStaffAuth, permitir((req) => assertFilial(req, req.params.filial_id)), async (req, res) => { /* corpo atual */ });
router.post('/conversations/:conversa_id/assume', requireStaffAuth, permitir((req) => conversaPermitida(req, req.params.conversa_id)), async (req, res) => { /* corpo atual */ });
router.post('/messages/send-staff', requireStaffAuth, upload.single('arquivo'), permitir((req) => conversaPermitida(req, req.body.conversa_id)), async (req, res) => { /* corpo atual */ });
router.post('/messages/read-staff/:conversa_id', requireStaffAuth, permitir((req) => conversaPermitida(req, req.params.conversa_id)), async (req, res) => { /* corpo atual */ });
router.post('/conversations/:conversa_id/finalize', requireStaffAuth, permitir((req) => conversaPermitida(req, req.params.conversa_id)), async (req, res) => { /* corpo atual */ });
router.get('/templates/:filial_id', requireStaffAuth, permitir((req) => assertFilial(req, req.params.filial_id)), async (req, res) => { /* corpo atual */ });
router.get('/stats/employee/:funcionario_id', requireStaffAuth, permitir((req) => {
  const f = req.funcionario;
  if (f.id !== req.params.funcionario_id && !['super_admin', 'admin'].includes(f.role)) throw new HttpError(403, 'Acesso negado');
}), async (req, res) => { /* corpo atual */ });

router.get('/messages/:conversa_id', requireAnyAuth, permitir((req) => conversaPermitida(req, req.params.conversa_id)), async (req, res) => { /* corpo atual */ });
router.get('/conversations/:conversa_id/details', requireAnyAuth, permitir((req) => conversaPermitida(req, req.params.conversa_id)), async (req, res) => { /* corpo atual */ });
router.get('/files/:filename', requireAnyAuth, (req, res) => { /* corpo atual */ });
```

Atenção: em `messages/send` e `send-staff`, o `upload.single` precisa vir **antes** de `permitir`, porque `req.body` de multipart só existe depois do multer. O arquivo já gravado por uma requisição recusada deve ser apagado: dentro de `permitir`, em caso de erro, se `req.file?.path` existir, `fs.unlink(req.file.path, () => {})`. Ajustar `permitir` para:

```js
const permitir = (fn) => async (req, _res, next) => {
  try { await fn(req); next(); }
  catch (e) { if (req.file?.path) fs.unlink(req.file.path, () => {}); next(e); }
};
```

O `remetente`/`funcionario_id` usado em `send-staff` deve passar a vir de `req.funcionario.id` (não do body): no corpo do handler, trocar a leitura de `funcionario_id` do `req.body` por `const funcionario_id = req.funcionario.id;`.

- [ ] **Step 5: Rodar** — `npx jest` → PASS.

- [ ] **Step 6: Commit**

```bash
git add APIS_APP/routes/chat.js APIS_APP/tests/routes/chat.test.js
git commit -m "feat(api): chat exige login e isola conversas por cliente e filial"
```

---

### Task 10: Proteger funcionários, filiais de clientes, relatórios/admin, webhook e `/vendas_hoje`

**Files:**
- Modify: `APIS_APP/routes/funcionarios.js`, `APIS_APP/routes/client-filiais.js`, `APIS_APP/routes/relatorios.js`, `APIS_APP/routes/webhook.js`, `APIS_APP/routes/fcm.js`
- Create: `APIS_APP/tests/routes/protecao.test.js`

**Interfaces:**
- Produces:
  - `/api/funcionarios/*` → `requireStaffAuth`; rotas com `:filial_id` → `assertFilial`; `/:funcionario_id/*` → só o próprio ou `admin`/`super_admin`. `POST /api/funcionarios/login` é **removida** (o SITE loga pelo Supabase Auth; conferir com `grep -rn "funcionarios/login" SITE/src` — se houver uso, manter com rate limit).
  - `/api/client-filiais/*` → `requireStaffAuth`.
  - `/vendas_hoje` → `exigirApiKey('VENDAS_API_KEY')`.
  - `GET /api/relatorios/vendas/:cnpj`, `GET /api/relatorios/processado/:solicitacao_id` → `requireAnyAuth` (cliente: `assertCnpj` no `:cnpj`; para `processado`, conferir que a solicitação é de um CNPJ do token).
  - `POST /api/solicitacoes/relatorio`, `GET /api/solicitacoes/relatorio/:cnpj` → `requireAppAuth` + `assertCnpj` (o app novo usa `/api/app/solicitacoes`; estas ficam por compatibilidade).
  - `/api/admin/*` → `requireStaffAuth`.
  - `/api/fcm/test` → `requireStaffAuth` com `role` em `['admin','super_admin']`.
  - `POST /api/webhook/asaas` → se `ASAAS_WEBHOOK_TOKEN` definido, exige header `asaas-access-token` igual (401 se diferente; se ausente, `log.warn` e segue — mesmo modo transição do `exigirApiKey`). Reaproveitar `exigirApiKey` com um parâmetro de nome de header: mudar a assinatura para `exigirApiKey(envVar, header = 'x-api-key')`.

- [ ] **Step 1: Teste que falha**

```js
// APIS_APP/tests/routes/protecao.test.js
jest.mock('../../config/supabase', () => {
  const q = { select: () => q, eq: () => q, order: () => q, limit: () => q, single: async () => ({ data: {}, error: null }), maybeSingle: async () => ({ data: null, error: null }), then: (ok) => ok({ data: [], error: null }) };
  return { supabase: { from: () => q, rpc: async () => ({ data: [], error: null }), auth: { getUser: async () => ({ data: { user: null }, error: { message: 'x' } }) } } };
});
const request = require('supertest');
const { createApp } = require('../../src/app');
const { assinarAccess } = require('../../src/auth/tokens');
const TOK = assinarAccess({ clienteId: 'u1', cnpj: '11111111000111', cnpjs: ['11111111000111'] });

test.each([
  ['get', '/api/funcionarios/filial/fil-1'],
  ['get', '/api/funcionarios/stats/filial/fil-1'],
  ['post', '/api/funcionarios/f1/toggle-status'],
  ['get', '/api/client-filiais/11111111000111'],
  ['get', '/api/admin/solicitacoes/pendentes'],
  ['post', '/api/fcm/test'],
])('%s %s exige login de equipe', async (m, p) => {
  expect((await request(createApp())[m](p)).status).toBe(401);
  expect((await request(createApp())[m](p).set('Authorization', `Bearer ${TOK}`)).status).toBe(401);
});

test('relatório de vendas de outro CNPJ → 403 para cliente', async () => {
  const r = await request(createApp()).get('/api/relatorios/vendas/99999999000199').set('Authorization', `Bearer ${TOK}`);
  expect(r.status).toBe(403);
});

test('relatório de vendas sem token → 401', async () => {
  expect((await request(createApp()).get('/api/relatorios/vendas/11111111000111')).status).toBe(401);
});

test('vendas_hoje com chave errada → 401', async () => {
  process.env.VENDAS_API_KEY = 'k';
  const r = await request(createApp()).post('/vendas_hoje').set('X-Api-Key', 'errada').send({ cnpj: '11111111000111' });
  expect(r.status).toBe(401);
  delete process.env.VENDAS_API_KEY;
});
```

- [ ] **Step 2: Rodar e ver falhar** — FAIL.

- [ ] **Step 3: Implementar**

`src/middleware/apiKey.js` — trocar a assinatura:

```js
function exigirApiKey(envVar, header = 'x-api-key') {
  return (req, res, next) => {
    const esperado = process.env[envVar];
    const recebido = req.headers[header];
    if (!esperado) return next();
    if (!recebido) {
      log.warn(`Chamada sem ${header} em ${req.method} ${req.path} vinda de ${req.ip} (${req.headers['user-agent'] || '-'})`);
      return next();
    }
    if (!iguais(recebido, esperado)) return res.status(401).json({ success: false, error: 'Chave de API inválida' });
    next();
  };
}
```

`routes/funcionarios.js` — depois de remover `/login`, colocar logo após `const router = express.Router();`:

```js
const { requireStaffAuth, assertFilial, HttpError } = require('../src/middleware/auth');
router.use(requireStaffAuth);
const soProprioOuAdmin = (req, _res, next) => {
  const f = req.funcionario;
  if (f.id === req.params.funcionario_id || ['admin', 'super_admin'].includes(f.role)) return next();
  next(new HttpError(403, 'Acesso negado'));
};
const daFilial = (req, _res, next) => { try { assertFilial(req, req.params.filial_id); next(); } catch (e) { next(e); } };
```
e inserir `daFilial` nas rotas com `:filial_id` (`/filial/:filial_id`, `/stats/filial/:filial_id`) e `soProprioOuAdmin` nas rotas com `:funcionario_id` (`/:funcionario_id/toggle-status`, `PUT /:funcionario_id`, `/:funcionario_id/change-password`). `POST /` (criar funcionário) e `/templates*` exigem `role` `admin`/`super_admin`/`manager`:

```js
const gestor = (req, _res, next) => (['admin', 'super_admin', 'manager'].includes(req.funcionario.role) ? next() : next(new HttpError(403, 'Acesso negado')));
```

`routes/client-filiais.js`: após criar o router, `router.use(require('../src/middleware/auth').requireStaffAuth);`.

`routes/relatorios.js`:

```js
const { requireAnyAuth, requireAppAuth, requireStaffAuth, assertCnpj, HttpError } = require('../src/middleware/auth');
const { exigirApiKey } = require('../src/middleware/apiKey');
const soCnpjDoToken = (campo) => (req, _res, next) => {
  try { if (req.cliente) req.params[campo] = assertCnpj(req, req.params[campo]); next(); } catch (e) { next(e); }
};
```
- `router.post('/vendas_hoje', exigirApiKey('VENDAS_API_KEY'), ...)`
- `router.get('/api/relatorios/vendas/:cnpj', requireAnyAuth, soCnpjDoToken('cnpj'), ...)`
- `router.post('/api/solicitacoes/relatorio', requireAppAuth, (req, _res, next) => { try { req.body.cliente_cnpj = assertCnpj(req, req.body.cliente_cnpj); next(); } catch (e) { next(e); } }, ...)`
- `router.get('/api/solicitacoes/relatorio/:cnpj', requireAppAuth, soCnpjDoToken('cnpj'), ...)`
- `router.get('/api/admin/solicitacoes/pendentes', requireStaffAuth, ...)`, `router.post('/api/admin/relatorios/processar/:solicitacao_id', requireStaffAuth, ...)`
- `router.get('/api/relatorios/processado/:solicitacao_id', requireAnyAuth, ...)` e, no corpo, depois de buscar a solicitação: `if (req.cliente && !req.cliente.cnpjs.includes(solicitacao.cliente_cnpj)) return res.status(403).json({ error: 'Acesso negado a este CNPJ' });`

`routes/fcm.js`: `router.post('/test', requireStaffAuth, (req, _res, next) => (['admin', 'super_admin'].includes(req.funcionario.role) ? next() : next(new HttpError(403, 'Acesso negado'))), handler)`.

`routes/webhook.js`: `router.post('/asaas', exigirApiKey('ASAAS_WEBHOOK_TOKEN', 'asaas-access-token'), express.raw({ type: 'application/json' }), ...)`. Remover `router.post('/test', ...)` ou protegê-la com `requireStaffAuth` + admin (igual ao fcm).

- [ ] **Step 4: Rodar** — `npx jest` → PASS (todos os arquivos).

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/routes APIS_APP/src/middleware/apiKey.js APIS_APP/tests/routes/protecao.test.js
git commit -m "feat(api): exige login em rotas de equipe, admin e relatórios; chave em vendas e webhook"
```

---

### Task 11: Push com tokens persistidos e vários aparelhos

**Files:**
- Modify: `APIS_APP/src/push/push.js` (reescrever), chamadores de `sendPushNotification` (`grep -rn "sendPushNotification\|fcm_token" APIS_APP/routes APIS_APP/src`)
- Create: `APIS_APP/tests/push/push.test.js`

**Interfaces:**
- Consumes: `deviceTokens.listarPorCnpj`, `deviceTokens.remover`, `firebase-admin`.
- Produces: `enviarParaCnpj(cnpj, { titulo, corpo, data }): Promise<{enviados:number, removidos:number}>`; mantém `sendPushNotification(cnpj, title, body, data)` como alias para os chamadores antigos.

Regra de envio: cada aparelho é registrado com o CNPJ **principal** do cliente (Task 7). Um evento de um CNPJ de filial precisa achar os aparelhos do cliente dono dessa filial. `enviarParaCnpj` resolve: aparelhos com `cnpj = alvo` **mais** aparelhos dos clientes cuja lista `get_all_client_cnpjs` contém o alvo. Implementação simples e suficiente para 300 clientes: se `listarPorCnpj(alvo)` vier vazio, buscar `client_filiais.matriz_cnpj` onde `filial_cnpj = alvo` e listar pelos aparelhos da matriz.

- [ ] **Step 1: Teste que falha**

```js
// APIS_APP/tests/push/push.test.js
const send = jest.fn();
jest.mock('firebase-admin', () => ({ apps: [{}], messaging: () => ({ sendEachForMulticast: send }) }));
jest.mock('../../src/repos/deviceTokens');
jest.mock('../../config/supabase', () => {
  const q = { select: () => q, eq: () => q, maybeSingle: async () => ({ data: { matriz_cnpj: '11111111000111' }, error: null }) };
  return { supabase: { from: () => q } };
});
const devices = require('../../src/repos/deviceTokens');
const push = require('../../src/push/push');

test('envia para todos os aparelhos e remove tokens mortos', async () => {
  devices.listarPorCnpj.mockResolvedValue(['t1', 't2']);
  devices.remover.mockResolvedValue();
  send.mockResolvedValue({ responses: [{ success: true }, { success: false, error: { code: 'messaging/registration-token-not-registered' } }] });
  const r = await push.enviarParaCnpj('11111111000111', { titulo: 'Oi', corpo: 'Teste', data: { tipo: 'chat', n: 1 } });
  expect(r).toEqual({ enviados: 1, removidos: 1 });
  const msg = send.mock.calls[0][0];
  expect(msg.tokens).toEqual(['t1', 't2']);
  expect(msg.data).toEqual({ tipo: 'chat', n: '1', cnpj: '11111111000111' });
  expect(msg.android.notification.channelId).toBe('dnotas_notifications');
  expect(devices.remover).toHaveBeenCalledWith('t2');
});

test('CNPJ de filial cai nos aparelhos da matriz', async () => {
  devices.listarPorCnpj.mockImplementation(async (c) => (c === '11111111000111' ? ['tm'] : []));
  send.mockResolvedValue({ responses: [{ success: true }] });
  await push.enviarParaCnpj('22222222000122', { titulo: 'a', corpo: 'b' });
  expect(send.mock.calls.at(-1)[0].tokens).toEqual(['tm']);
});

test('sem aparelhos: não chama o Firebase', async () => {
  devices.listarPorCnpj.mockResolvedValue([]);
  send.mockClear();
  const q = require('../../config/supabase').supabase;
  const r = await push.enviarParaCnpj('55555555000155', { titulo: 'a', corpo: 'b' });
  expect(r.enviados).toBe(0);
});
```

(No terceiro teste o mock de `client_filiais` devolve uma matriz cujos aparelhos também estão vazios, então nada é enviado.)

- [ ] **Step 2: Rodar e ver falhar** — FAIL.

- [ ] **Step 3: Implementar**

```js
// APIS_APP/src/push/push.js
const admin = require('firebase-admin');
const { supabase } = require('../../config/supabase');
const deviceTokens = require('../repos/deviceTokens');
const log = require('../lib/log');
const { mascararCnpj } = require('../lib/cnpj');

const MORTOS = new Set(['messaging/registration-token-not-registered', 'messaging/invalid-registration-token']);

async function tokensDoCnpj(cnpj) {
  const diretos = await deviceTokens.listarPorCnpj(cnpj);
  if (diretos.length) return diretos;
  const { data } = await supabase.from('client_filiais').select('matriz_cnpj').eq('filial_cnpj', cnpj).maybeSingle();
  return data?.matriz_cnpj ? deviceTokens.listarPorCnpj(data.matriz_cnpj) : [];
}

async function enviarParaCnpj(cnpj, { titulo, corpo, data = {} }) {
  if (!admin.apps.length) { log.warn('Push ignorado: Firebase Admin não inicializado'); return { enviados: 0, removidos: 0 }; }
  const tokens = await tokensDoCnpj(cnpj);
  if (!tokens.length) return { enviados: 0, removidos: 0 };
  const dados = Object.fromEntries(Object.entries({ ...data, cnpj }).map(([k, v]) => [k, String(v)]));
  const resp = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: { title: titulo, body: corpo },
    data: dados,
    android: { priority: 'high', notification: { channelId: 'dnotas_notifications', sound: 'default' } },
    apns: { payload: { aps: { sound: 'default' } } },
  });
  let removidos = 0;
  await Promise.all(resp.responses.map(async (r, i) => {
    if (!r.success && MORTOS.has(r.error?.code)) { removidos += 1; await deviceTokens.remover(tokens[i]); }
  }));
  const enviados = resp.responses.filter((r) => r.success).length;
  log.info(`Push ${mascararCnpj(cnpj)}: ${enviados}/${tokens.length} enviados, ${removidos} removidos`);
  return { enviados, removidos };
}

// compatibilidade com chamadores antigos
function sendPushNotification(cnpj, title, body, data = {}) {
  return enviarParaCnpj(cnpj, { titulo: title, corpo: body, data }).then((r) => r.enviados > 0);
}

module.exports = { enviarParaCnpj, sendPushNotification };
```

O `cnpj` é sempre incluído no `data` para o app trocar para a filial certa antes de abrir a tela.

Em `routes/webhook.js`, o trecho que busca `fcm_token` do cliente (linhas ~326-340, `grep -n "fcm_token\|fcmToken" routes/webhook.js`) e envia com `admin.messaging().send({ token })` passa a chamar `enviarParaCnpj(cnpjDoCliente, { titulo, corpo, data })`, mantendo título/corpo/data atuais.

- [ ] **Step 4: Rodar** — `npx jest` → PASS. Conferir `grep -rn "fcmTokens\|fcm_token" APIS_APP/src APIS_APP/routes` → nenhum resultado.

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/src/push APIS_APP/routes APIS_APP/tests/push
git commit -m "feat(api): push para todos os aparelhos do cliente com tokens no banco"
```

---

### Task 12: SITE envia o token do funcionário

**Files:**
- Create: `SITE/src/services/http.ts`
- Modify: `SITE/src/services/supabase.js`, `SITE/src/stores/auth.ts`, `SITE/src/services/api.ts`, `SITE/src/services/client-filiais.ts`, `SITE/src/views/ChatView.vue`, `SITE/src/views/ReportsView.vue`, `SITE/src/views/MatrizDashboard.vue`

**Interfaces:**
- Produces: `authFetch(input: string, init?: RequestInit): Promise<Response>` — injeta `Authorization: Bearer <session.access_token>`; em 401 faz `supabase.auth.refreshSession()` uma vez e repete; se falhar de novo, chama `useAuthStore().logout()` e vai para `/login`.

- [ ] **Step 1: Sessão persistida no Supabase**

Em `SITE/src/services/supabase.js`, trocar as opções do `createClient`:

```js
export const supabase = createClient(supabaseUrl, supabaseAnonKey, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: false,
    storageKey: 'dnotas-site-auth',
  },
})
```

Remover a função `testarConexao` se não for usada (`grep -rn testarConexao SITE/src`); se for, remover o `console.log` da chave.

- [ ] **Step 2: `http.ts`**

```ts
// SITE/src/services/http.ts
import { supabase } from './supabase'

export const API_URL: string = import.meta.env.VITE_API_URL || 'https://api.dnotas.com.br:9999'

async function tokenAtual(): Promise<string | null> {
  const { data } = await supabase.auth.getSession()
  return data.session?.access_token ?? null
}

function comToken(init: RequestInit, token: string | null): RequestInit {
  const headers = new Headers(init.headers)
  if (token) headers.set('Authorization', `Bearer ${token}`)
  return { ...init, headers }
}

export async function authFetch(input: string, init: RequestInit = {}): Promise<Response> {
  const url = input.startsWith('http') ? input : `${API_URL}${input}`
  let resp = await fetch(url, comToken(init, await tokenAtual()))
  if (resp.status !== 401) return resp
  const { data, error } = await supabase.auth.refreshSession()
  if (!error && data.session) {
    resp = await fetch(url, comToken(init, data.session.access_token))
    if (resp.status !== 401) return resp
  }
  const { useAuthStore } = await import('@/stores/auth')
  await useAuthStore().logout()
  window.location.href = '/login'
  return resp
}
```

- [ ] **Step 3: Store sem token falso**

Em `SITE/src/stores/auth.ts`:
- trocar `token.value = response.token || 'mock-token'` por:
```ts
        const { data } = await supabase.auth.getSession()
        token.value = data.session?.access_token ?? null
```
  (importar `import { supabase } from '@/services/supabase'`), e **não** gravar mais `auth_token` no `localStorage` (o Supabase guarda a sessão). Remover `localStorage.setItem('auth_token', ...)` e o `getItem('auth_token')` de `initializeAuth`.
- em `initializeAuth`, se houver `auth_user` salvo mas `supabase.auth.getSession()` não tiver sessão, limpar o usuário (força novo login):
```ts
  const initializeAuth = async () => {
    const savedUser = localStorage.getItem('auth_user')
    const { data } = await supabase.auth.getSession()
    if (savedUser && data.session) {
      user.value = JSON.parse(savedUser)
      token.value = data.session.access_token
    } else {
      localStorage.removeItem('auth_user')
      user.value = null
    }
  }
```
  Conferir quem chama `initializeAuth` (`grep -rn initializeAuth SITE/src`) e fazer `await` (o guard do router precisa esperar).

- [ ] **Step 4: Trocar `fetch` por `authFetch`**

Run: `grep -rn "fetch(" SITE/src --include="*.vue" --include="*.ts" | grep -v "authFetch\|/debug/"`
Para cada ocorrência em `ChatView.vue`, `ReportsView.vue`, `MatrizDashboard.vue`, `client-filiais.ts`: importar `import { authFetch, API_URL } from '@/services/http'` e trocar `fetch(` por `authFetch(`. Remover as constantes locais `API_BASE_URL`/`API_BASE` usando `API_URL`. Em `ChatView.vue`, envios multipart (`FormData`) continuam funcionando — **não** definir `Content-Type` manualmente nessas chamadas.

Em `ChatView.vue`, `getFileUrl` aponta para `/api/chat/files/...` ou `/uploads/...` usado em `<img src>`/links. Como `/api/chat/files/:filename` agora exige token, trocar a abertura de arquivos por download autenticado:

```ts
const abrirArquivo = async (url: string) => {
  const resp = await authFetch(url)
  if (!resp.ok) return
  const blob = await resp.blob()
  window.open(URL.createObjectURL(blob), '_blank')
}
```
e usar `@click="abrirArquivo(msg.arquivo_url)"` nos links. Para miniaturas de imagem (`<img :src>`), carregar com `authFetch` + `URL.createObjectURL` num `ref` por mensagem; se ficar complexo, mostrar ícone + nome do arquivo com clique para abrir.

Em `SITE/src/services/api.ts` (axios), adicionar interceptor de requisição:

```ts
    this.api.interceptors.request.use(async (config) => {
      const { data } = await supabase.auth.getSession()
      const t = data.session?.access_token
      if (t) config.headers.Authorization = `Bearer ${t}`
      return config
    })
```
(importar `supabase`), e no interceptor de 401 trocar a limpeza manual por `useAuthStore().logout()`.

- [ ] **Step 5: Verificar compilação**

Run: `cd SITE && npm run type-check && npm run build`
Expected: sem erros de tipo; build gerado em `dist/`.

- [ ] **Step 6: Verificação manual (registrar resultado no commit)**

Com o APIS_APP local (`cd APIS_APP && SSL_CERT_PATH=... npm run dev`, ou apontando `VITE_API_URL` para o servidor de homologação com as Tasks 1–11 publicadas):
1. Login no SITE → abrir Chat → lista carrega (requisição com `Authorization` no DevTools).
2. Recarregar a página (F5) → continua logado e o chat carrega.
3. Abrir uma solicitação de relatório pendente.
4. Sair → voltar com o botão do navegador → redireciona para login.

- [ ] **Step 7: Commit**

```bash
git add SITE/src
git commit -m "feat(site): sessão persistida e token do funcionário em todas as chamadas à API"
```

---

### Task 13: Migração 002 (RLS) e runbook de deploy

**Files:**
- Create: `APIS_APP/migrations/002_rls.sql`, `APIS_APP/tests/sql/verifica_002.sql`, `docs/RUNBOOK_SEGURANCA.md`
- Modify: `APIS_APP/tests/sql/run.sh` (rodar 002 também)

**Interfaces:**
- Produces: RLS ligado em **todas** as tabelas do schema `public`; `anon` sem nenhuma política (nega tudo); `authenticated` com política `equipe_total` (acesso como hoje); `service_role` ignora RLS (padrão do Supabase). Revoga `execute` de funções sensíveis para `anon`.

- [ ] **Step 1: Verificação (falha antes)**

```sql
-- APIS_APP/tests/sql/verifica_002.sql
\set ON_ERROR_STOP on
do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    if not (select relrowsecurity from pg_class where oid = format('public.%I', t.tablename)::regclass) then
      raise exception 'RLS desligado em %', t.tablename;
    end if;
  end loop;
end $$;
set role anon;
do $$
begin
  if (select count(*) from clientes) <> 0 then raise exception 'anon ainda lê clientes'; end if;
  raise notice 'OK: anon não lê clientes';
end $$;
reset role;
set role authenticated;
do $$
begin
  if (select count(*) from clientes) = 0 then raise exception 'equipe (authenticated) perdeu acesso a clientes'; end if;
  raise notice 'OK: authenticated lê clientes';
end $$;
reset role;
```

Na fixture (`tests/sql/fixture.sql`), acrescentar no topo os papéis do Supabase:

```sql
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
end $$;
grant usage on schema public to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated;
```
(precisa vir **antes** do `create table clientes` para o grant valer).

Em `run.sh`, após a 001 e a `verifica_001.sql`, acrescentar:

```bash
if [ "${1:-}" != "--sem-migracao" ] && [ "${2:-}" != "--sem-002" ]; then run < ../../migrations/002_rls.sql; fi
run < verifica_002.sql
```

Run: `APIS_APP/tests/sql/run.sh "" --sem-002` → Expected: FAIL `RLS desligado em clientes`.

- [ ] **Step 2: Migração**

```sql
-- APIS_APP/migrations/002_rls.sql
-- APLICAR SÓ DEPOIS de: APIS_APP novo em produção, SITE novo publicado e testado,
-- e app novo publicado nas lojas (versão antiga do app acessa o banco direto e vai parar).
begin;

do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t.tablename);
    execute format('drop policy if exists equipe_total on public.%I', t.tablename);
    execute format(
      'create policy equipe_total on public.%I for all to authenticated using (true) with check (true)',
      t.tablename);
  end loop;
end $$;

-- funções que expõem chaves do Asaas ou dados de clientes
do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as assinatura
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('add_asaas_key','get_active_asaas_keys','deactivate_asaas_key',
                        'get_all_client_cnpjs','get_cliente_by_cnpj','buscar_conversas_cliente')
  loop
    execute format('revoke execute on function %s from anon, public', f.assinatura);
  end loop;
end $$;

-- a view users_api expõe senha: só o service_role usa
do $$ begin
  if exists (select 1 from pg_views where schemaname = 'public' and viewname = 'users_api') then
    execute 'revoke all on public.users_api from anon, authenticated';
  end if;
end $$;

commit;
```

- [ ] **Step 3: Rodar** — `APIS_APP/tests/sql/run.sh` → `OK` nas duas verificações.

- [ ] **Step 4: Runbook**

Criar `docs/RUNBOOK_SEGURANCA.md`:

```markdown
# Runbook — virada de segurança (Parte A)

## 0. Antes de tudo (responsável)
1. Supabase → Project Settings → API → **gerar nova service_role key** (a antiga está no histórico do git e dentro do app publicado).
2. Asaas → gerar novas chaves de API para cada filial e atualizar `filiais.asaas_keys` pelo SITE/SQL; desativar as antigas.
3. Gerar `APP_JWT_SECRET` com `node -e "console.log(require('crypto').randomBytes(48).toString('base64url'))"`.

## 1. Banco — migração 001 (pode rodar já)
- SQL Editor do Supabase → colar `APIS_APP/migrations/001_senhas_tokens.sql` → Run.
- Conferir: `select count(*) from clientes where senha !~ '^\$2[aby]\$';` → deve dar 0.
- O app antigo **para de logar** depois disso (ele compara texto puro). Fazer o passo 2 no mesmo dia.

## 2. APIS_APP (servidor Windows)
1. `git pull` na pasta do APIS_APP, `npm ci`.
2. `.env`: preencher `SUPABASE_SERVICE_ROLE_KEY` (nova), `APP_JWT_SECRET`, `APP_JWT_TTL=3600`, `APP_REFRESH_TTL_DAYS=30`, `CORS_ORIGINS=<url do SITE>`, `SSL_CERT_PATH=C:/CERTIFICADOSTONE`, `NODE_ENV=production`. Opcionais: `VENDAS_API_KEY`, `ASAAS_WEBHOOK_TOKEN` (mesmo valor configurado no painel do Asaas → Webhooks → Token de autenticação).
3. Reiniciar o serviço. Testar: `curl https://api.dnotas.com.br:9999/` → `online`; `curl https://api.dnotas.com.br:9999/api/chat/messages/x` → 401.

## 3. SITE
- `npm ci && npm run build`, publicar `dist/`. Logar, recarregar a página, abrir o chat.

## 4. App novo nas lojas (Parte A2/B/C/D)
- Publicar; no registro `updates` marcar a versão nova como obrigatória.

## 5. Banco — migração 002 (RLS) — por último
- Só depois de 2, 3 e 4. SQL Editor → `APIS_APP/migrations/002_rls.sql`.
- Testar o SITE de novo (login, chat, clientes, filiais, relatórios). Se algo quebrar: a tabela afetada aparece no console do navegador com erro 401/RLS; a política `equipe_total` cobre usuários logados — o problema quase sempre é tela usando o banco sem sessão.

## 6. Descobrir quem chama /vendas_hoje
- Procurar no log do APIS_APP: `Chamada sem x-api-key em POST /vendas_hoje vinda de <IP>`.
- Configurar `X-Api-Key: <VENDAS_API_KEY>` nesse sistema. Depois, tornar obrigatória (mudar o modo transição em `src/middleware/apiKey.js`).

## Fora deste runbook (registrado)
- Arquivos do chat em `/uploads` continuam públicos para quem souber o nome do arquivo (nome aleatório). Migrar para `/api/chat/files/:filename` autenticado é melhoria futura.
- Isolamento por filial dentro do banco (RLS por `organizacao_id`) para funcionários: hoje feito na API; levar para o banco é melhoria futura.
- Senha do portal NFE_MARKET = 6 dígitos do CNPJ (ver spec §9).
```

- [ ] **Step 5: Commit**

```bash
git add APIS_APP/migrations/002_rls.sql APIS_APP/tests/sql docs/RUNBOOK_SEGURANCA.md
git commit -m "feat(db): RLS em todas as tabelas e runbook da virada de segurança"
```

---

### Task 14: Limpeza de logs sensíveis e verificação final do backend

**Files:**
- Modify: `APIS_APP/routes/*.js`, `APIS_APP/src/**/*.js`

- [ ] **Step 1: Encontrar logs sensíveis**

Run: `grep -rnE "console\.(log|error|warn)" APIS_APP/routes APIS_APP/src APIS_APP/config | grep -iE "senha|token|key|cnpj|user|cliente|body"`

- [ ] **Step 2: Trocar**

Cada ocorrência: `console.log` → `log.debug`, `console.error` → `log.error` (só `error.message`, nunca o objeto inteiro com dados), e qualquer CNPJ interpolado passa por `mascararCnpj(...)`. Remover logs que imprimem `req.body`, linhas de cliente, tokens ou chaves. Respostas de erro 500 não devem mais incluir `details: error.message` — remover o campo `details` (o SITE só usa `error`; conferir com `grep -rn "\.details" SITE/src`).

- [ ] **Step 2b: Tirar segredos e dependências do git**

`APIS_APP/.env` e `APIS_APP/node_modules` (e possivelmente `SITE/.env`, `SITE/node_modules`) estão versionados. Sem apagar os arquivos do disco:

```bash
git rm -r -q --cached APIS_APP/.env APIS_APP/node_modules
git ls-files SITE/.env SITE/node_modules | head -1 && git rm -r -q --cached SITE/.env SITE/node_modules
printf "APIS_APP/.env\nAPIS_APP/node_modules/\nSITE/.env\nSITE/node_modules/\nnode_modules/\n.env\n" >> .gitignore
```
Remover de `APIS_APP/.env.example` qualquer valor real (a anon key) deixando só os nomes das variáveis. No `docs/RUNBOOK_SEGURANCA.md`, passo 0, acrescentar: "O `.env` do APIS_APP esteve no git: rotacionar **todas** as chaves dele (Supabase service role, Firebase private key, SMTP, JWT_SECRET)." e no passo 2: "**Não publicar** o APIS_APP deste branch antes de todas as tarefas da Parte A1 estarem concluídas — a Task 1 troca para a service role e a autenticação só fica completa na Task 10."

- [ ] **Step 3: Verificação completa**

Run:
```bash
cd APIS_APP && npx jest && tests/sql/run.sh
grep -rn "SUPABASE_ANON_KEY\|createClient" APIS_APP/routes APIS_APP/src   # esperado: nada
grep -rnE "details: (error|err)\.message" APIS_APP/routes APIS_APP/src     # esperado: nada
```
Expected: todos os testes passam; os dois `grep` não retornam nada.

- [ ] **Step 4: Commit**

```bash
git add APIS_APP
git commit -m "chore(api): remove logs sensíveis e detalhes de erro das respostas"
```

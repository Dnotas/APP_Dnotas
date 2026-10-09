# DNOTAS App → Produção com Marketplace — Design

**Data:** 2026-10-09
**Status:** aprovado em conversa, aguardando revisão do documento
**Projetos tocados:** `APP/` (Flutter), `APIS_APP/` (Node), banco Supabase/Postgres, `NFE_MARKET` (ajustes pequenos)

## 1. Objetivo

O app ficou parado ~1 ano. Esta atualização o coloca em produção (Google Play e App Store) com:

1. Nova aba **Marketplace** — substitui `market.dnotas.com.br/portal/#/aprovacao` dentro do app (ver `PLANO_APP_APROVACAO.md`).
2. Correção das falhas de segurança e estabilidade encontradas na auditoria.
3. Visual renovado, escuro, minimalista e monocromático.

**Critérios de sucesso**
- Nenhuma chave secreta dentro do app; nenhuma senha em texto puro no banco.
- Cliente faz login uma vez e continua logado ao reabrir o app.
- Push funciona em Android 13+ e iPhone real; tocar na notificação abre a tela certa.
- Cliente aprova pedidos (um ou vários), baixa Etiqueta+DANFE / DANFE / XML e escolhe PAC/SEDEX quando necessário.
- App aprovado nas duas lojas (sem placeholders, sem debug, permissões justificadas).
- Tudo cabe no **plano gratuito do Supabase** com 300+ clientes até o fim do ano.

## 2. Decisões tomadas

| Tema | Decisão |
|---|---|
| Banco | Continua **Supabase/Postgres**. Firebase só para push. |
| Acesso a dados | **APIS_APP é o único gateway** do app. App nunca mais acessa o Supabase direto. |
| Senhas de clientes | Hash **bcrypt via trigger no Postgres** (pgcrypto). Todas as senhas atuais são convertidas de uma vez; clientes continuam com a mesma senha. |
| Sessão do app | JWT de acesso (1h) + refresh token (30 dias, rotativo, revogável), guardados em `flutter_secure_storage`. |
| Estado no Flutter | Continua **Provider**; código reorganizado em `core/` + `features/`. |
| Navegação | 4 abas: **Chat · Marketplace · Relatórios · Boletos**. Ajustes vira avatar no topo. "Solicitar NF" (vazia) sai. |
| Downloads no Marketplace | Etiqueta + DANFE 10x15, Só DANFE, XML — via folha nativa de compartilhar/imprimir. Sem lote no celular. |
| Paleta | Monocromático puro; cor só com significado (verde/vermelho/âmbar). |
| Login NFE_MARKET | App usa o login atual (6 primeiros dígitos do CNPJ). **Fragilidade registrada para projeto futuro** (ver §9). |
| Ordem | A (fundação/segurança) → B (Marketplace) → C (visual) → D (lojas). |

## 3. Restrições do plano gratuito do Supabase

| Limite | Como respeitamos |
|---|---|
| Banco 500 MB | Só dados textuais; 300 clientes está muito abaixo. |
| Egress 5 GB/mês | **Proibido polling.** Hoje `reports_screen.dart` busca a cada 30s — removido. Atualização por pull-to-refresh, ao abrir a aba e ao receber push. Respostas paginadas. |
| Storage 1 GB | Arquivos do chat continuam no disco do APIS_APP (`/uploads`). |
| Realtime | Não usado. |
| Pausa por 7 dias sem uso | Não ocorre com uso normal; registrado. |

O Marketplace não toca no Supabase (100% NFE_MARKET).

---

## 4. Parte A — Fundação e segurança

### 4.1 Problemas a corrigir (confirmados no código)

| # | Problema | Onde |
|---|---|---|
| A1 | Chave `service_role` do Supabase embutida no app | `APP/lib/utils/supabase_config.dart:4` |
| A2 | Login compara senha em texto puro direto na tabela `clientes` via chave anon | `APP/lib/services/supabase_service.dart:37-43` |
| A3 | SITE grava senha de cliente em texto puro | `SITE/src/views/MatrizDashboard.vue:898`, `ClienteModal.vue` |
| A4 | Chaves Asaas da empresa baixadas para o celular; webhooks Asaas criados/apagados a cada login | `asaas_service.dart`, `webhook_service.dart`, `auth_provider.dart:97` |
| A5 | Fallback para a filial matriz `11111111-...` em caso de erro (vazamento entre filiais) | `asaas_service.dart:61` |
| A6 | Sessão não persiste (usuário logado só em memória) | `supabase_service.dart:20` |
| A7 | Push iOS desligado em todo iPhone (`isSimulator = Platform.isIOS`) e sem entitlement de Push | `notification_service.dart:24-28`, `ios/Runner` |
| A8 | Sem permissão `POST_NOTIFICATIONS` (Android 13+) | `AndroidManifest.xml` |
| A9 | Handler de push em background nunca registrado; toque na notificação não navega; token FCM não é renovado; token "DEV_TOKEN" falso enviado | `notification_service.dart` |
| A10 | Logout não limpa filial selecionada, token, caches nem token FCM | `auth_provider.dart:159-171` |
| A11 | Build quebrado: import de `new_chat_screen.dart` (apagado) | `chat_list_screen.dart:6,188` |
| A12 | `FutureBuilder(future: _initializeApp())` dentro do `build` re-executa inicialização a cada rebuild | `main.dart:52` |
| A13 | `setState` após `await` sem checar `mounted`; timer de 30s | `reports_screen.dart` e outras telas |
| A14 | Tokens de push do APIS_APP guardados só em memória (somem a cada reinício; um aparelho por CNPJ) | `APIS_APP/src/server.js:523` |
| A15 | `print` de senha, CNPJ, linha completa do cliente, chaves Asaas e token FCM em release | vários |

### 4.2 Banco (migração SQL em `APIS_APP/migrations/`)

1. `create extension if not exists pgcrypto;`
2. Trigger `clientes_hash_senha` (BEFORE INSERT OR UPDATE OF senha): se `NEW.senha` não começa com `$2a$`/`$2b$`, faz `NEW.senha := crypt(NEW.senha, gen_salt('bf', 10))`. Em UPDATE com senha vazia/nula, mantém a antiga (o SITE envia vazio para "manter a senha").
3. `UPDATE clientes SET senha = senha WHERE senha !~ '^\$2[ab]\$';` — dispara o trigger e converte todas.
4. Tabela `app_refresh_tokens (id uuid pk, cliente_id fk, token_hash text unique, expires_at, revoked_at, created_at, user_agent)` com índice em `cliente_id`.
5. Tabela `app_device_tokens (fcm_token text pk, cliente_id fk, plataforma, updated_at)` com índice em `cliente_id` (vários aparelhos por cliente). Substitui o `Map` em memória de `APIS_APP/src/server.js:523` (perdido a cada reinício, um aparelho por CNPJ) e a coluna `clientes.fcm_token` (rota `/api/auth-app/register-fcm`). Quem envia push no APIS_APP passa a ler desta tabela; as rotas `/api/fcm/register` e `/api/auth-app/register-fcm` são removidas.
6. **RLS**: habilitar em `clientes`, `client_filiais`, `filiais`, `users`, `relatorios_vendas`, `updates`, `app_refresh_tokens`, `app_device_tokens`. Política: `anon` sem acesso; `authenticated` (funcionários do SITE, que logam pelo Supabase Auth) com o acesso que o SITE já usa. RPCs de chaves Asaas (`add_asaas_key`, `get_active_asaas_keys`, `deactivate_asaas_key`) revogadas de `anon`.
7. **Verificação obrigatória antes de aplicar o RLS:** listar toda leitura/escrita do SITE feita sem sessão (ex.: `RegisterView.vue`). O que existir passa a usar endpoint do APIS_APP. A migração de RLS só é aplicada depois que o SITE for testado logado e deslogado.

### 4.3 APIS_APP

- Passa a usar `SUPABASE_SERVICE_ROLE_KEY` do `.env` (hoje usa a anon). Segredos novos no `.env`: `APP_JWT_SECRET`, `APP_JWT_TTL=3600`, `APP_REFRESH_TTL_DAYS=30`.
- Middleware `requireAppAuth`: valida o JWT, coloca `req.cliente = { id, cnpj, cnpjs: [matriz + filiais] }`. **Todo filtro usa os CNPJs do token**; um `cnpj` vindo do app só é aceito se estiver em `req.cliente.cnpjs`.
- Rate limit no login (ex.: 10 tentativas / 15 min por IP+CNPJ).
- Logs sem senha, sem token, CNPJ mascarado.

**Contratos**

| Método e rota | Entrada | Saída |
|---|---|---|
| `POST /api/auth-app/login` | `{cnpj, senha}` | `200 {accessToken, refreshToken, cliente:{id,cnpj,nome_empresa,email}, filiais:[{cnpj,nome}]}` · `401 {error:'CNPJ ou senha incorretos'}` (mesma mensagem para CNPJ inexistente) |
| `POST /api/auth-app/refresh` | `{refreshToken}` | `200 {accessToken, refreshToken}` (o antigo é revogado) · `401` |
| `POST /api/auth-app/logout` | `{refreshToken, fcmToken?}` | `200 {ok:true}` — revoga o refresh e apaga o device token |
| `GET /api/app/me` | — | `{cliente, filiais}` |
| `GET /api/app/relatorios?cnpj&de&ate&page` | — | substitui as leituras de `relatorios_vendas` |
| `GET /api/app/boletos?cnpj&status&page` | — | Asaas chamado no servidor com a chave da filial do cliente; nunca fallback para outra filial |
| `GET /api/app/versao?plataforma` | — | substitui a leitura de `updates` |
| `POST /api/app/device-token` | `{fcmToken, plataforma}` | `{ok:true}` |
| `DELETE /api/app/device-token` | `{fcmToken}` | `{ok:true}` |

As rotas de chat existentes (`/api/chat`) passam a exigir `requireAppAuth` para o lado do cliente.

**Ampliação aprovada em 2026-10-09:** a auditoria mostrou que **nenhuma** rota do APIS_APP exige login (chat, funcionários, filiais, admin, `/api/auth-app/debug/:cnpj`). Decisão: proteger tudo nesta Parte A.
- Rotas da equipe exigem o JWT do Supabase Auth do funcionário (`requireStaffAuth`), com isolamento por filial (`organizacao_id`; `matriz-master` = filial `1111…`).
- O SITE passa a persistir a sessão do Supabase (`persistSession: true`) e a enviar `Authorization` em todas as chamadas (`authFetch`).
- `/vendas_hoje` (origem externa desconhecida) ganha `X-Api-Key` em modo transição: sem chave passa com aviso no log; chave errada é recusada.
- Webhook do Asaas valida `asaas-access-token` no mesmo modo transição.
- Detalhamento: `docs/superpowers/plans/2026-10-09-parte-a1-backend-seguranca.md`.
A configuração de webhooks Asaas sai do app e vira uma ação de servidor por filial (idempotente), disparada pelo SITE/admin.

### 4.4 App (Flutter) — fundação

Nova estrutura:

```
lib/
  core/
    api/        api_client.dart (Dio + interceptors), api_exception.dart
    auth/       session_store.dart (flutter_secure_storage), auth_repository.dart
    push/       push_service.dart, deep_link_router.dart
    theme/      tokens.dart, app_theme.dart, typography.dart
    widgets/    dn_card, dn_button, status_badge, empty_state, skeleton, dn_logo
    log.dart    (no-op em release)
  features/
    auth/ chat/ marketplace/ reports/ boletos/ settings/
  app.dart main.dart
```

- **ApiClient** (Dio): base `https://api.dnotas.com.br:9999`, timeout 20s, interceptor que injeta `Authorization`, e em `401` tenta `refresh` uma única vez (com trava para chamadas concorrentes); se falhar, encerra a sessão e volta ao login.
- **AuthProvider**: estados `desconhecido → deslogado → logado`. No start, lê a sessão do secure storage e valida com `/api/app/me`. Login chama `/api/auth-app/login`. Logout: chama `/api/auth-app/logout`, apaga token FCM no NFE_MARKET e no APIS_APP, `FirebaseMessaging.deleteToken()`, limpa secure storage, caches e filial selecionada, cancela notificações locais.
- **Filial selecionada** persistida; trocar filial dispara recarga das abas e novo login no NFE_MARKET.
- **main.dart**: inicialização feita uma vez antes do `runApp` (Firebase, `onBackgroundMessage`, canal de notificação), sem `FutureBuilder` no `build`. A navegação raiz usa `navigatorKey` global.
- **Push**:
  - Android: permissão `POST_NOTIFICATIONS`, canal `dnotas_notifications` (o mesmo que o NFE_MARKET usa), importância alta.
  - iOS: `Runner.entitlements` com `aps-environment`, `requestPermission`, `setForegroundNotificationPresentationOptions`.
  - Token: registrado após login e a cada `onTokenRefresh` no APIS_APP e no NFE_MARKET (para cada CNPJ do cliente).
  - Toques: `getInitialMessage`, `onMessageOpenedApp` e toque em notificação local passam pelo `DeepLinkRouter`, que **espera a sessão estar restaurada** antes de navegar.
- **Remover do app**: `supabase_flutter`, `supabase_config.dart`, `supabase_service.dart`, `asaas_service.dart`, `webhook_service.dart`, `webhook_config.dart`; telas passam a usar repositórios sobre o `ApiClient`.
- Todo `setState` pós-`await` protegido por `mounted`; sem timers de polling.

---

## 5. Parte B — Aba Marketplace

### 5.1 Sessão NFE_MARKET

`MarketplaceSession`:
- `POST https://market.dnotas.com.br/portal/auth/login` com `{cnpj, senha: cnpj.substring(0,6)}` para o **CNPJ selecionado**, em segundo plano, sem UI.
- Token (8h) guardado no secure storage por CNPJ; `401` em qualquer chamada → refaz login uma vez.
- Resultado `401 "Empresa não cadastrada no sistema."` (ou `"Empresa não encontrada."`) → estado `indisponivel`.
- Depois do login: `POST /portal/app/device-token {fcmToken, plataforma}` para **cada CNPJ** do cliente (cada um com seu token NFE_MARKET), para receber push de qualquer filial.
- Logout / troca de conta: `DELETE /portal/app/device-token` (com body JSON) para cada CNPJ.

### 5.2 Contratos usados (verificados no código do NFE_MARKET — divergem do `PLANO_APP_APROVACAO.md` onde indicado)

| Uso | Chamada | Observações |
|---|---|---|
| Pendentes | `GET /portal/pedidos?nfe=pendente&aprovado=PENDENTE&page=N&limit=20&days=30` (ou `de`/`ate`) | **Sem os filtros, volta tudo** (inclusive já aprovados). Resposta `{total, pedidos[], erros[]}`. Lento: chama os marketplaces ao vivo → timeout 45s. |
| Aprovar/reprovar | `POST /portal/aprovacao {marketplace, idPedido, aprovado}` | `aprovado`: `APROVADO`/`REPROVADO`. |
| Lote | `POST /portal/aprovacao/lote {itens:[{marketplace,idPedido}], aprovado:'APROVADO'}` | Só aprovação em lote. |
| Emitidas | `GET /portal/aprovacao/emitidas?days=15` (ou `desde`/`ate`) | Chaves em MAIÚSCULAS + `etiquetaStatus`. Em erro volta `{pedidos:[]}` com 200. |
| Cotação | `GET /portal/notas/:id/cotacao-frete?peso=0.333&altura=10&largura=20&comprimento=30` | `{cotacoes:[{servico_id, nome, preco, prazo_dias}]}` |
| Etiqueta + DANFE | `POST /portal/notas/:id/documentos-envio {peso:0.333, altura:10, largura:20, comprimento:30, formato:'10x15', servico_id?}` | PDF. **Sempre enviar dimensões** (sem elas vira NaN). |
| Só DANFE | `GET /portal/notas/:id/danfe-oficial` | PDF |
| XML | `GET /portal/notas/:id/xml` | XML |

`:id` é sempre o campo **`ID`** de `/aprovacao/emitidas` (= `idNfe` do push), nunca `NNF` nem `ID_PEDIDO`.

**Modelo `Pedido`** (de `/pedidos`): `id`, `marketplace`, `buyer_nome ?? buyer`, `data` (ISO, pode ser nulo), `valor`, `frete`, `itens` (contagem), `itens_detalhe[{nome, sku, qty, preco}]`, `aprovado` (pode faltar). Parsing tolerante: número pode vir como string.

**Modelo `NotaEmitida`**: `ID`, `NNF`, `SERIE`, `DHEMI`, `MARKETPLACE`, `ID_PEDIDO`, `DESTINATARIO`, `VNF`, `VALOR_FRETE`, `SERVICO` (vem como `"Correios SEDEX"`), `BAIXADO_EM`, `etiquetaStatus` ∈ `pronta | gerando | aguardando_servico | nao_iniciada` (desconhecido → `nao_iniciada`).

Nomes de marketplace: `SHOPEE→Shopee, MERCADOLIVRE→Mercado Livre, NUVEMSHOP→Nuvemshop, TIKTOK→TikTok Shop, SHEIN→Shein, TEMU→Temu, YAMPI→Yampi`.

### 5.3 Telas

**Topo da aba:** controle segmentado `Pendentes (n) | Emitidas` + chip de período.

**Pendentes**
- Lista paginada (20) com rolagem infinita e pull-to-refresh; esqueleto no carregamento.
- Cartão: pílula do marketplace · nome do comprador · data/hora · **valor em monoespaçada** · até 3 chips de itens (`nome × qty`, `+N`) · botões **Aprovar** (branco) e **Reprovar** (contorno; confirma em bottom sheet).
- Aprovar: atualização otimista, vibração leve, cartão sai da lista animado; em erro volta ao lugar e mostra aviso.
- Seleção múltipla: toque longo entra no modo; barra inferior "Aprovar N selecionados" → lote.
- `erros[]` não vazio → faixa discreta "Não foi possível carregar {marketplace} agora"; o resto aparece.
- Vazio → "Nenhum pedido aguardando aprovação".

**Emitidas**
- Lista com pull-to-refresh; cartão: marketplace · destinatário · `NF {NNF} · Série {SERIE}` · data · valor · selo da etiqueta (`pronta` ✓ verde, `gerando` spinner, `aguardando_servico` âmbar "Escolha o serviço", `nao_iniciada` sem selo).
- Toque → bottom sheet: **Etiqueta + DANFE 10x15**, **Só DANFE**, **XML**.
- Se `aguardando_servico`: botão principal vira **Escolher serviço** → sheet com cotações (`Correios PAC · R$ 18,27 · 6 dias úteis`) → gera com `servico_id`.
- Se `documentos-envio` responder 409 `SERVICO_INDEFINIDO` → abre o mesmo seletor com as `cotacoes` recebidas.
- Arquivo salvo em diretório temporário e aberto com `share_plus` (imprimir, salvar, WhatsApp...).

**Indisponível:** ícone, "Recurso ainda não disponível para sua conta", botão **Falar com a contabilidade** (abre Chat).

### 5.4 Push → navegação

| `data.tipo` | Destino |
|---|---|
| `aprovado` | Marketplace › Pendentes (recarrega) |
| `etiqueta_pronta` | Marketplace › Emitidas, rola até `ID == idNfe`, destaca e abre o sheet de download |
| `escolher_servico` | Marketplace › Emitidas, abre direto o seletor PAC/SEDEX da nota `idNfe` |
| `lote_resumo` | Marketplace › Emitidas (recarrega) |

Se `data.cnpj` vier e for diferente da filial selecionada, troca a filial antes de navegar. Em primeiro plano, mostra notificação local no canal `dnotas_notifications` e recarrega a lista visível.

### 5.5 Ajustes no NFE_MARKET (pequenos)

1. `POST /notas/:id/documentos-envio`: responder **409 `{code:'SERVICO_INDEFINIDO', error, cotacoes}`** como já faz `/notas/:id/etiqueta` (hoje cai no 500).
2. Incluir `cnpj` no `data` de todos os pushes do app.
3. Texto do `etiqueta_pronta` para pedidos Shopee não dizer "Correios".

---

## 6. Parte C — Visual

**Tokens** (`core/theme/tokens.dart`)

| Token | Valor |
|---|---|
| bg | `#0A0A0A` |
| surface | `#141414` |
| surfaceRaised | `#1C1C1C` |
| border | `#262626` |
| textPrimary | `#FFFFFF` |
| textSecondary | `#8A8A8A` |
| action (fundo/texto) | `#FFFFFF` / `#0A0A0A` |
| success | `#3DDC84` |
| danger | `#FF5C5C` |
| warning | `#F5B94A` |
| raio | 12 (cartão), 10 (botão), 999 (pílula) |
| espaçamento | 4 · 8 · 12 · 16 · 24 · 32 |

**Tipografia:** Inter (texto) e JetBrains Mono (valores, CNPJ, nº de nota), embarcadas em `assets/fonts` (sem download em runtime). Rótulos de seção em maiúsculas com espaçamento 1.2.

**Logo:** o "D" da DNOTAS redesenhado em SVG (`assets/brand/dnotas_mark.svg`, `dnotas_wordmark.svg`) a partir de `REFERENCIAS/LOGO da empresa.png`. Usado em AppBar, splash (fade 300 ms), login e ícone do app (`flutter_launcher_icons`, Android adaptativo + iOS; `flutter_native_splash` com fundo `#0A0A0A`).

**Navegação:** `NavigationBar` com 4 destinos, ícones de contorno, ativo em branco com indicador pill sutil. AppBar: logo · nome da empresa / CNPJ em mono · seletor de filial · sino · avatar com iniciais (abre Ajustes).

**Movimento:** fade-through entre abas (200 ms), esqueletos pulsantes, cartão aprovado com slide+fade, haptic leve em aprovar, pull-to-refresh em todas as listas. Respeita "reduzir movimento" do sistema.

**Componentes:** `DnCard`, `DnButton` (primário/contorno/texto), `StatusBadge`, `MarketplacePill`, `EmptyState`, `Skeleton`, `MoneyText`. Telas existentes (Chat, Relatórios, Boletos, Login) migradas para eles.

## 7. Parte D — Pronto para as lojas

- Remover: `RequestNFScreen` placeholder, menu "debug" do `FilialSelector`, botão de debug de atualização, `UpdateDebugService`, `lib/examples/`, `financial_screen.dart` + `boleto_model.dart` duplicados (manter um modelo de boleto), pasta `ios/Runner 2025-11-07 15-29-14/`, `print`s (trocar por `log.dart`).
- **Ajustes:** Perfil (dados da empresa, só leitura), Notificações (liga/desliga por tipo, salvo localmente), Sobre (versão via `package_info_plus`), Sair.
- Versão: `package_info_plus`; comparação de versão por build number (corrige 12.10 < 12.9).
- Android: `targetSdk`/`compileSdk` 36, `minSdk` 24, Java 17, NDK r27+ e remover `useLegacyPackaging` (páginas de 16 KB), `minifyEnabled`/`shrinkResources` true com regras ProGuard de Firebase/Flutter, build falha com mensagem clara se faltar `key.properties`, `allowBackup=false`, remover permissões não usadas (`CAMERA`, `READ/WRITE_EXTERNAL_STORAGE`, `RECEIVE_BOOT_COMPLETED`) — o chat usa `FilePicker` com `FileType.custom` (seletor de documentos do sistema, sem permissão).
- iOS: remover textos de microfone, localização, contatos, calendário, câmera e fotos (mesmo motivo); travar em retrato; entitlements de Push.
- Remover `image_picker` (não é usado).
- Dependências: Flutter estável atual e versões atuais de Firebase, `flutter_local_notifications`, `dio`; adicionar `flutter_secure_storage`, `share_plus`, `path_provider`, `flutter_svg`; remover `supabase_flutter`, `http` (se não restar uso), `jwt_decoder` (se não restar uso).
- Build release com `--obfuscate --split-debug-info`.

## 8. Testes

- **APIS_APP:** testes de rota (login certo/errado, CNPJ inexistente com mesma mensagem, refresh rotativo, refresh revogado, logout, filtro por CNPJ do token, cnpj de terceiro recusado).
- **SQL:** script de verificação — nenhuma senha sem prefixo bcrypt; trigger mantém senha quando o SITE manda vazio; `anon` não lê `clientes`.
- **Flutter (unit):** parsing de `Pedido`/`NotaEmitida` com JSON real do NFE_MARKET; `MarketplaceController` (aprovar otimista + rollback, lote, 401 → relogin, indisponível); `DeepLinkRouter` para os 4 tipos; interceptor de refresh concorrente.
- **Flutter (widget):** estados do cartão de nota (4 `etiquetaStatus`), estado indisponível, modo seleção.
- **Manual em aparelho real (checklist):** Android 13+ e iPhone — permissão de push, push com app aberto/em segundo plano/fechado, toque abrindo a nota certa, download e impressão, logout parando os pushes, reabrir app continua logado. SITE: cadastrar/editar cliente e logar com a senha no app.

## 9. Fora do escopo (registrado)

- **Senha do NFE_MARKET = 6 primeiros dígitos do CNPJ.** CNPJ é público, então qualquer pessoa entra no portal de qualquer cliente. O app usa esse login nesta versão. Correção recomendada em projeto próprio: senha real por cliente no portal e, para o app, troca de token servidor-a-servidor via APIS_APP.
- Impressão em lote, etiqueta de troca e coleta reversa no app.
- Reprovação em lote.
- Aba "Solicitar NF" (volta quando existir).

## 10. Ações manuais do responsável (não automatizáveis)

1. **Rotacionar a chave `service_role` do Supabase** (ela está no histórico do git) e atualizar o `.env` do APIS_APP.
2. **Rotacionar as chaves Asaas** que eram expostas ao app.
3. Enviar a chave APNs (.p8) ao projeto Firebase e ligar a capability Push Notifications no Xcode.
4. Gerar/confirmar `key.properties` de assinatura Android.
5. Rodar o checklist manual do §8 em aparelhos reais antes de publicar.

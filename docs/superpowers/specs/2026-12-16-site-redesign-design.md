# Redesign completo do SITE (frontend) — design doc

## Intenção e porquê

O `SITE/` (Vue 3) é o painel interno onde a equipe da empresa (matriz e filiais)
atende clientes, gerencia cadastros e acompanha relatórios/financeiro. O visual
atual é uma colcha de retalhos de fases diferentes do projeto: a maior parte das
telas usa um tema escuro genérico (`bg-gray-950`, gradiente azul `#3b82f6`→roxo,
cards com sombra/blur), enquanto o chat — reconstruído nesta mesma sessão e já
mesclado em `main`/publicado em produção (`gestao.dnotas.com.br`) — já usa a
paleta clara e o preto-como-ação que também guiam o app Flutter
(`APP/lib/core/theme/tokens.dart`, classe `DnColors`). **Importante para quem for
construir em cima deste doc**: esse chat novo (tempo real via Supabase Realtime,
`useChatRealtime.ts`, `ChatBubble`/`ConversationListItem`/`ChatComposer`) só
existe em `main` — a branch `parte-a1` (segurança, parada há 10 semanas) não o
tem. Este projeto deve ser construído a partir de `main`
(worktree `.worktrees/site-redesign`), nunca a partir de `parte-a1`. O usuário classificou o
visual atual como "tenebrosamente ruim" e quer o frontend inteiro jogado fora e
reconstruído do zero, com uma identidade visual distintiva, mas com "cara de
SaaS profissional" — ou seja: sóbrio, confiável, pensado para uma equipe que
lida com notas fiscais e dinheiro todo dia, não um produto de consumo chamativo.

Além do visual, a tela de chat precisa de uma mudança de **fluxo**, não só de
cor: o usuário quer um modelo de fila de atendimento (referência: captura de
tela de uma ferramenta de atendimento com abas "Atendendo" / "Aguardando",
busca, filtro de fila) onde toda conversa nova cai em "Aguardando", um
atendente logado assume o chamado pra passar a "Atendendo", e qualquer evento
novo (chamado novo, cliente respondeu, qualquer pedido no site) toca um som e
dispara notificação — mesmo se o atendente estiver em outra tela do site.

## Goals

- Jogar fora o visual de **todas** as telas do SITE (login, dashboards, filiais,
  funcionários, clientes, relatórios, financeiro, chat) e reconstruir cada uma
  com um sistema de design coerente, derivado da paleta `DnColors` do app.
- Resolver a bagunça de IA (arquitetura de informação) encontrada na
  investigação: há 4 arquivos de "dashboard" (2 mortos, sem rota), e
  cadastro de clientes/funcionários duplicado dentro do `MatrizDashboard.vue`
  além de já existir em telas dedicadas.
- Reconstruir a tela de chat como fila de atendimento (Aguardando / Atendendo /
  Finalizados), com contador em tempo real e ação de "assumir" bem visível.
- Notificação sonora + do navegador para eventos de atendimento (chamado novo,
  resposta do cliente), disparando em **qualquer tela do site**, não só dentro
  do chat.
- Manter toda a stack, rotas, stores Pinia e contratos de API como estão —
  isso é uma reconstrução de camada de visual/UX, não de backend.

## Non-goals

- Mudar de framework/stack (continua Vue 3 + Vue Router + Pinia + Tailwind).
- Mudar contratos de API, RPCs do Supabase ou o schema do banco.
- Construir a funcionalidade financeira de verdade (boletos/cobranças) —
  `FinancialView.vue` hoje tem 17 linhas e é essencialmente um esqueleto; este
  projeto só lhe dá uma tela "em construção" visualmente coerente, não a
  funcionalidade completa (isso é a PARTE 6 do README, ainda não especificada).
- Inventar um conceito novo de "fila" no banco de dados — o dropdown "Filas" da
  referência vira um filtro de prioridade (`normal`/`alta`/`urgente`, campo que
  já existe em `chat_conversations.prioridade`), não uma tabela nova.
- Autenticação/autorização — fora de escopo, como já ficou combinado para o
  chat na sessão anterior.

## Anti-goals (o que seria falhar mesmo "funcionando")

- Parecer "kit de SaaS" genérico: cards idênticos com a mesma sombra cinza,
  rótulos em CAIXA ALTA acima de cada seção, emojis como ícone de navegação.
- Quebrar qualquer uma das 8 rotas existentes ou exigir que a equipe re-aprenda
  onde fica cada coisa sem necessidade.
- Notificação/som que só funciona com a aba de chat aberta (o pedido explícito
  foi "qualquer pedido no site").

## Constraints

- Stack: Vue 3 `<script setup>` + TypeScript, Vue Router (hash history, por
  causa do GitHub Pages), Pinia, Tailwind 3, `@heroicons/vue`, `chart.js` via
  `vue-chartjs`, `@supabase/supabase-js` para Realtime — tudo já instalado,
  nada novo a adicionar além de ícones/fontes se necessário.
- Paleta de origem (`APP/lib/core/theme/tokens.dart`, não commitada ainda no
  checkout principal, mas é a referência viva):
  ```
  bg            #F4F3F1   fundo da página
  surface       #FCFBFA   cards, barra superior
  surfaceRaised #EFEDEA   hover, chips, inputs
  border        #E3E0DC   bordas finas
  textPrimary   #000000
  textSecondary #6B7280
  action/onAction #000000 / #FFFFFF   (preto é a única cor "de marca")
  success #16A34A   danger #DC2626   warning #D97706
  radius: card 12px, button 8px, pill 12px
  spacing: 4 / 8 / 12 / 16 / 24 / 32
  ```
  O Tailwind do SITE já tem uma versão disso em `SITE/tailwind.config.js`
  (`primary.50..900` e `dn.bg/surface/border`) — o redesign normaliza todo
  tailwind.config.js pra bater exatamente com esses valores (hoje há pequenas
  diferenças, ex. `primary.500` é `#1A1A1A` em vez de preto puro).
- Som de notificação: já existe `SITE/public/notification.mp3` e um composable
  `useNotifications.ts` funcional (beep via Web Audio API + fallback pro mp3 +
  `Notification` do navegador) — reaproveitar, não recriar.
- `chat_conversations.status` já suporta `aberto` / `em_atendimento` /
  `aguardando_cliente` / `finalizado` — a fila de atendimento é só uma leitura
  nova desses valores, não precisa de migração.
- **Risco conhecido, não novo, não bloqueante**: a notificação global depende de
  assinar Realtime do Supabase fora da tela de chat — o mesmo mecanismo que o
  chat já em produção usa hoje (`useChatRealtime.ts`). Isso já funciona porque a
  migração `002_rls.sql` (que travaria esse acesso para o papel `authenticated`)
  **ainda não rodou em produção** — está deliberadamente represada até o app novo
  ser aprovado nas lojas (ver `docs/RUNBOOK_SEGURANCA.md` na branch `parte-a1`).
  O redesign não cria esse risco nem precisa resolvê-lo: só estende um mecanismo
  que já está em produção. Quando a 002 rodar (fora do escopo deste projeto),
  quem fizer o deploy daquela migração precisa reconferir que a notificação
  global continua recebendo eventos.

## Approaches (consideradas e decisão)

1. **Componentes Tailwind construídos à mão, tela por tela, com revisão a cada
   uma** — escolhida. Consistente com o app e com o chat que já ficou pronto
   nesta sessão; evita a cara de kit genérico; dá pra revisar incrementalmente
   do mesmo jeito que o chat (subagente + revisor por tarefa).
2. Biblioteca de componentes pronta (PrimeVue, shadcn-vue) por cima da paleta —
   descartada: tende a imprimir a cara visual da própria biblioteca por baixo
   de qualquer tema, o oposto de "distintivo".
3. Reescrever tudo num PR só, sem revisão por tela — descartada: alto risco,
   difícil isolar regressão numa reconstrução deste tamanho (10 telas).

O usuário confirmou a opção 1 e pediu "o mais bonito possível, escalável, com
cara de SaaS profissional".

## Decisões já tomadas (nesta conversa)

- **Limpeza de IA**: apagar `SITE/src/views/DashboardView.vue`,
  `SimpleDashboard.vue` e `RegisterView.vue` — nenhuma tem rota ativa
  (confirmado em `SITE/src/router/index.ts`), são sobra de fases anteriores.
- **Dashboard único**: substituir `MatrizDashboard.vue` (1385 linhas, hoje
  também reimplementa CRUD de clientes e um modal de "Novo Funcionário" que
  duplica `ClientsView`/`FuncionariosView`) e `AdminDashboardView.vue` por um
  único `DashboardView.vue` consciente de papel (`organizacao_tipo`/`role`),
  mostrando estatísticas e atalhos — sem reimplementar CRUD que já tem tela
  própria. As rotas `/dashboard` e `/admin/dashboard` continuam existindo (uma
  pode redirecionar pra outra, ver plano), só o componente deixa de duplicar
  cadastro.
- **Fila de atendimento no chat**: duas abas diretas no lugar do dropdown de
  status — "Aguardando" (`status = 'aberto'`) e "Atendendo"
  (`status = 'em_atendimento'`) — mais uma aba/filtro "Finalizados"
  (`status = 'finalizado'`) pra histórico. O dropdown "Filas" da referência
  mapeia pro campo `prioridade` já existente (Normal/Alta/Urgente), não cria
  conceito novo.
- **Notificação global**: a assinatura Realtime de "conversa nova" (hoje só
  vive dentro de `ChatView.vue`) sobe pra um nível global (composable
  inicializado uma vez, no layout, quando o funcionário loga), e dispara
  `useNotifications().showNotification(...)` (som + notificação do navegador)
  pra: conversa nova em `aberto`, mensagem nova em conversa que não está
  aberta na tela. O badge "Atendimento" da sidebar passa a refletir a contagem
  real de conversas aguardando, em vez do `ref(5)` fixo que existe hoje.
- **Financeiro**: fica com uma tela "em construção" visualmente coerente (não
  stub feio, mas também não a feature completa — ver Non-goals).

## O que fica com o builder

- Tailwind config final (ajustar `primary.*`/`dn.*` pra bater exatamente com os
  hex acima; decidir se mantém nomes `primary`/`dn` ou consolida em um só).
- Componentes de base a criar (botão, card, badge/pill de status, input, modal,
  tabs, avatar com iniciais) — nome exato e API de cada um.
- Layout exato de cada tela (grade de stats do dashboard, tabela de
  clientes/funcionários/filiais, lista de relatórios) — usar a skill
  `frontend-design` tela por tela, evitando os clichês que ela lista (cards
  idênticos com a mesma sombra, rótulos em caixa alta, emoji-como-ícone).
- Exato texto/cópia de cada tela (está tudo em português brasileiro hoje,
  manter o tom).
- Ordem de construção e divisão em tarefas (tela por tela) — assunto do plano,
  não deste doc.

### Esqueleto do layout (AppLayout) — referência de estrutura, não de pixel

```
┌───────────────┬──────────────────────────────────────────────┐
│ D  DNOTAS      │  [busca]                      🔔³  ● Online  │
│                ├──────────────────────────────────────────────┤
│ Dashboard      │                                              │
│ Atendimento ⑤  │              <conteúdo da tela>              │
│ Clientes       │                                              │
│ Relatórios     │                                              │
│ Financeiro     │                                              │
│ ──────────     │                                              │
│ ⚙ Filiais      │                                              │
│ ⚙ Funcionários │                                              │
│ ──────────     │                                              │
│ [JS] João Silva│                                              │
│      sair →    │                                              │
└───────────────┴──────────────────────────────────────────────┘
```
Fundo `#F4F3F1`, sidebar `#FCFBFA` com borda direita `#E3E0DC` (sem blur/glass
translúcido), badge de contagem real (não fixo), item ativo com fundo
`surfaceRaised` e texto preto (não mais gradiente azul).

### Esqueleto do chat (fila de atendimento)

```
┌─────────────────────────┬────────────────────────────────────┐
│ 🔍 Buscar cliente...    │                                      │
│ [Aguardando 2] [Atend.] │                                      │
│ [Finalizados]  Fila: ▾  │         <conversa selecionada>       │
├─────────────────────────┤      (ou "Selecione um atendimento") │
│ ● Cliente A      12:04  │                                      │
│   últ. msg...  [Assumir]│                                      │
├─────────────────────────┤                                      │
│ ● Cliente B      11:40  │                                      │
│   últ. msg...    alta   │                                      │
└─────────────────────────┴────────────────────────────────────┘
```

## Builder check

Revisado por um subagente fresco. Duas lacunas que ele levantou, ambas já
resolvidas acima sem precisar voltar pro usuário (a primeira eu já sabia da
própria conversa; a segunda é um risco pré-existente, não criado por este
projeto):
1. A base de trabalho é `main` (worktree `.worktrees/site-redesign`), não
   `parte-a1` — corrigido na Intenção/Constraints acima.
2. A dependência de Realtime pra notificação global já é a mesma que o chat em
   produção usa hoje; risco de ficar bloqueada pela migração 002 é
   pré-existente e está registrado nas Constraints, não é algo que este plano
   precisa resolver.

Nada mais ficou pendente de decisão.

# Chat novo (site + app) — design

## Intent e porquê

Hoje o chat entre a empresa e os clientes funciona, mas é limitado: sem
tempo real (só REST/polling — o próprio código do backend tem `// TODO:
Enviar notificação em tempo real` em duas rotas), sem áudio, sem
responder uma mensagem específica, e a interface tanto do site de gestão
quanto do app não passam a sensação de um chat de verdade, tipo
WhatsApp. O objetivo deste projeto é refazer a experiência de chat nos
dois lados (site da equipe + app do cliente) pra funcionar e parecer com
WhatsApp: mensagem chega na hora, dá pra mandar áudio, foto e imagem, e
responder uma mensagem específica — com o visual batendo com a
identidade nova do app (clara, preto como cor de ação).

## O que já existe (achado antes de desenhar isso)

- **Backend (APIS_APP)**: Express + Supabase (Postgres), chat via funções
  RPC (`iniciar_conversa_suporte`, `buscar_conversas_cliente`,
  `enviar_mensagem_chat`, `marcar_mensagens_lidas`,
  `buscar_conversas_atendimento`, `assumir_atendimento`,
  `finalizar_conversa`, `obter_stats_funcionario`). O SQL dessas funções
  só existe dentro do projeto Supabase (não está neste repo).
- **Upload de arquivo já funciona**: multer, disco em `uploads/chat/`,
  10MB, com rota de download. Tipos aceitos hoje: jpeg/jpg/png/gif/pdf/
  doc/docx/xls/xlsx/txt — **sem áudio**.
- **Atribuição de atendente já existe de verdade**: funcionário assume
  conversa, filtra por filial/funcionário, finaliza atendimento, tem
  estatísticas por funcionário, e `chat_templates` (respostas prontas
  por filial/funcionário/categoria).
- **Sem tempo real**: nenhuma dependência de socket.io/ws no backend.
- **App Flutter**: `ApiService` já bate 1:1 com essas rotas, e
  `sendMessage` já manda arquivo por multipart com um campo (`arquivo`)
  — ou seja, o cliente já sabe anexar um arquivo por mensagem.
- **SITE/**: Vue 3 + TypeScript + Vite + Pinia + Tailwind, com
  `socket.io-client` instalado (mas não usado dentro da `ChatView.vue`
  de 882 linhas que já existe — só em outras telas, aparentemente pra
  notificação). Login de funcionário já funciona (`stores/auth.ts` +
  `LoginView.vue`).

## Goals

- Mensagem chega em tempo real nos dois lados, sem precisar puxar/dar
  refresh — tanto na conversa aberta quanto na lista de conversas (fila
  de atendimento no site, lista de chat no app).
- Notificação chega mesmo com o app/site fechado ou em segundo plano
  (igual WhatsApp) — reaproveitando a base de push que o app já tem
  (`firebase_messaging` + `flutter_local_notifications`, hoje usada pra
  boletos) e os dois pontos já deixados de propósito no backend
  (`// TODO: Enviar notificação`, `APIS_APP/routes/chat.js:202,382`).
- Gravar e tocar áudio (enviar e receber) no site e no app.
- Enviar imagem e tirar foto na hora (app já tem câmera; site usa
  upload/captura do navegador).
- Responder uma mensagem específica (reply/quote), como no WhatsApp.
- Visual do chat (bolhas, cabeçalho, cores) batendo com o padrão novo do
  app — claro, preto como cor de ação — nos dois lados.
- Funcionário continua assumindo, respondendo e finalizando
  atendimentos exatamente como hoje.

## Non-goals (por agora)

- Chamada de voz ou vídeo.
- Grupos / mais de duas partes na mesma conversa (continua cliente + um
  funcionário por vez, como hoje).
- Reconstruir o modelo de dados de atendimento/atribuição — já funciona,
  só estende (nova coluna pra "responder mensagem", novo tipo de
  conteúdo "áudio").
- Redesenhar a fundo todas as outras páginas do site (Relatórios,
  Funcionários, Dashboard) — essas ganham a paleta/tipografia nova de
  forma leve, mas não são o foco deste projeto.
- **Corrigir a brecha de segurança já existente hoje** (ver "Risco de
  segurança aceito, por decisão" abaixo) — fica pra uma etapa separada,
  decidido em conversa.

## Anti-goals

- Perder a atribuição de atendente, os templates de resposta rápida, ou
  o upload de arquivo que já funcionam.
- Um chat que pareça "quase WhatsApp" por fora mas falhe em entregar
  mensagem na hora — tempo real é o ponto central, não decoração.

## Risco de segurança aceito, por decisão (Ruling)

A checagem do desenho achou uma brecha real, já existente hoje,
independente deste projeto: o login do cliente no app confere CNPJ/senha
direto numa tabela (sem criar uma sessão de verdade no Supabase), as
rotas de chat no backend não têm checagem de autenticação, e uma chave
que ignora toda trava de segurança do banco está embutida tanto no app
quanto no site. Sem isso corrigido, a única coisa impedindo alguém de
assinar o canal de tempo real de **outra** conversa é não saber/adivinhar
o `conversa_id` — ou seja, o mesmo nível de confiança que as rotas REST
de hoje já têm (não é uma regressão criada por este projeto, só não é
uma melhoria).

**Decisão:** por pedido explícito, este projeto liga o tempo real sem
corrigir essa brecha agora — fica para uma etapa de segurança separada,
depois. **Custo se der errado:** enquanto isso não for corrigido, alguém
com acesso ao `conversa_id` (ou à chave extraída do app/site) pode ler
mensagens de uma conversa que não é dele. Registrado aqui pra não ficar
esquecido.

## Constraints

- Backend é Supabase (Postgres) com funções RPC cujo SQL vive só no
  projeto Supabase — qualquer mudança de schema (nova coluna, novo tipo
  de conteúdo) precisa ser aplicada lá, não só no código deste repo.
- Upload aceita hoje até 10MB — áudios curtos (poucos segundos a
  ~1 minuto, como no WhatsApp) cabem numa boa; não é pensado pra áudios
  longos.
- App Flutter já manda arquivo por multipart com campo `arquivo` — a
  mesma rota serve pra áudio, só muda o tipo aceito no multer e quem
  grava/anexa do lado do cliente.
- Sem servidor de tempo real hoje — a escolha abaixo evita precisar
  criar e manter um.

## Approaches (tempo real) — decidido em conversa

1. **Supabase Realtime (escolhida)** — site e app assinam mudanças na
   tabela de mensagens via canal do Supabase (um canal por conversa);
   chega na hora, sem servidor novo pra manter, reaproveitando o banco
   que já existe.
2. Socket.IO próprio dentro do APIS_APP — daria mais controle (status
   online, "digitando..."), mas é bem mais trabalho pra montar e manter
   rodando um servidor de tempo real do zero. Descartada por ora.

## Decisões (minhas — a corrigir se alguma estiver errada)

- **Gravar áudio**: segura o botão de microfone pra gravar, solta pra
  enviar — igual WhatsApp, nos dois lados (site usa `MediaRecorder` do
  navegador; app usa um pacote de gravação de áudio no Flutter).
- **Responder mensagem**: nova coluna na tabela de mensagens (algo como
  `responde_mensagem_id`), mostrando um resumo da mensagem original
  acima da resposta — não quebra nada que já existe.
- **Visual do site**: a tela de chat recebe o redesenho completo (bolha,
  cabeçalho, cores do app); as outras telas do site (Relatórios,
  Funcionários, Dashboard, etc.) recebem os tokens de cor/tipografia
  novos sem reescrever o layout inteiro — ajuste leve, não reconstrução.
- **Visual do app**: as telas de chat (`chat_list_screen.dart` e a tela
  de conversa) são refeitas do zero, mesmo padrão visual (DnColors,
  ícones finos) já aplicado no resto do app esta sessão.
- Mantém a lógica de atendimento (assumir, finalizar, templates, filial)
  exatamente como está hoje — só estende o schema de mensagens.
- **Lista de conversas também em tempo real**: tanto a fila de
  atendimento do site quanto a lista de chat do app atualizam na hora
  (conversa nova aparecendo, contador de não lida mudando) — não só a
  conversa aberta. É o que o WhatsApp de verdade faz, e a lista do site
  hoje só atualiza via `setInterval` (polling).
- **Áudio entre plataformas**: o navegador tipicamente grava
  webm/opus e o Flutter tipicamente grava m4a/aac no iOS — ambos os
  formatos geralmente tocam nos players modernos de cada lado, mas o
  plano precisa testar de verdade a combinação (gravado no site, tocado
  no app, e vice-versa) em vez de presumir; não é escopo deste desenho
  pré-resolver com conversão de formato.

## O que fica pro plano/executor

- Desenho exato das telas de chat (site e app): bolhas, cabeçalho, barra
  de digitação/gravação, indicador de áudio tocando, preview de resposta
  (quote).
- Esquema exato da coluna/campo de "responder mensagem" e de "tipo
  áudio", e como aplicar isso nas funções RPC do Supabase (fora deste
  repo — precisa de acesso ao projeto Supabase pra rodar o SQL).
- Extensão do filtro de tipo de arquivo no multer (`APIS_APP`) pra
  aceitar áudio (webm/m4a/mp3/ogg).
- Como gravar áudio em cada lado: `MediaRecorder` no navegador (site);
  pacote de gravação de áudio no Flutter (app).
- Como site e app assinam os canais do Supabase Realtime (um canal por
  conversa, provavelmente scoped por `conversa_id`).

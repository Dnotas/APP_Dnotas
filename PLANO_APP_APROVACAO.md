# Plano: tela "Aprovação" no app mobile (APP_Dnotas)

> **Para quem vai implementar isso no projeto APP_Dnotas (Flutter):** este
> documento descreve tudo que o backend NFE_MARKET já disponibiliza pronto
> para uso. Você não precisa (e não deve) criar nenhuma API nova para esta
> funcionalidade — tudo listado abaixo já está em produção, testado contra
> dados reais. Seu trabalho é só consumir estes endpoints do lado Flutter.

## O que esta tela faz

Ela substitui `market.dnotas.com.br/portal/#/aprovacao` dentro do app. O
fluxo, do ponto de vista do cliente (dono da loja):

1. Vê a lista de **pedidos pendentes** de aprovação (vindos de marketplaces
   conectados: Shopee, Mercado Livre, Nuvemshop, TikTok Shop, Shein, Temu).
2. Aprova um pedido (ou vários de uma vez).
3. Recebe uma **notificação push** avisando que a nota está sendo emitida.
4. Quando a nota emite e a etiqueta Correios é gerada automaticamente
   (hoje só funciona de verdade para **Shopee** e **Nuvemshop** — ver seção
   "Marketplaces suportados" abaixo), recebe outra notificação: **"etiqueta
   pronta"** ou, quando o sistema não consegue decidir sozinho entre PAC e
   SEDEX, **"escolha o serviço"**.
5. Toca na notificação → abre o app já na nota certa → baixa a etiqueta (ou
   escolhe o serviço manualmente, se for o caso).

## Onde isso entra no app hoje

A aba **"Solicitar NF"** do bottom nav (`lib/screens/home_screen.dart`,
`RequestNFScreen`) está vazia hoje ("Em breve...") — é o lugar natural para
essa tela entrar.

## Autenticação — login em segundo plano (sem pedir senha de novo)

O NFE_MARKET tem seu próprio login, **independente** do login do
APIS_APP/Supabase: `POST /portal/auth/login`, senha = **6 primeiros
dígitos do CNPJ**, sempre (não é uma senha configurável por cliente).

```
POST https://market.dnotas.com.br/portal/auth/login
Body: { "cnpj": "38344607000161", "senha": "383446" }

200: {
  "token": "eyJhbGciOi...",
  "empresa": { "cnpj": "...", "razaoSocial": "...", "fantasia": "...", "email": "..." }
}
401: { "error": "CNPJ ou senha incorretos." }           // se a senha não bater
401: { "error": "Empresa não encontrada." }              // schema existe, mas sem dados
401: { "error": "Empresa não cadastrada no sistema." }   // esse CNPJ não tem schema no NFE_MARKET
```

**Fluxo recomendado no app:** logo depois do login normal (APIS_APP), já
com o CNPJ do cliente em mãos, chamar esse endpoint em segundo plano
(sem UI nenhuma pro usuário) e guardar o `token` recebido — ele é usado
como `Authorization: Bearer <token>` em todas as chamadas abaixo. Expira em
8h; se der 401 numa chamada, repetir esse login silenciosamente.

**Importante:** nem todo cliente do APIS_APP necessariamente tem uma
empresa cadastrada no NFE_MARKET ainda (são dois sistemas historicamente
separados). Se o login der 401 "Empresa não cadastrada no sistema", a aba
"Solicitar NF" deve mostrar um estado vazio tipo "Esse recurso ainda não
está disponível para sua conta" em vez de travar/crashar.

## Endpoints

Todos exigem `Authorization: Bearer <token>` (o token do login acima).
Base: `https://market.dnotas.com.br/portal`

### 1. Listar pedidos pendentes de aprovação

```
GET /pedidos
```
Retorna os pedidos ainda não aprovados/reprovados. (Endpoint já existente,
usado pela tela web — reaproveitado tal e qual.)

### 2. Aprovar um pedido

```
POST /aprovacao
Body: { "marketplace": "NUVEMSHOP", "idPedido": "2089948644", "aprovado": "APROVADO" }
200: { "ok": true }
```
`aprovado` pode ser `"APROVADO"` ou `"REPROVADO"`. Isso só marca a
aprovação — a emissão da nota acontece em background (se o cliente tiver
emissão automática ligada) e dispara as notificações push descritas abaixo.

### 3. Aprovar vários pedidos de uma vez (lote)

```
POST /aprovacao/lote
Body: { "itens": [{"marketplace":"NUVEMSHOP","idPedido":"123"}, {"marketplace":"SHOPEE","idPedido":"456"}], "aprovado": "APROVADO" }
200: { "ok": true, "total": 2 }
```
Use este endpoint quando o usuário selecionar múltiplos pedidos na tela
(checkbox + botão "Aprovar selecionados") — ele manda **uma notificação
só** para o lote inteiro, em vez de uma por pedido.

### 4. Listar notas já emitidas (com status da etiqueta)

```
GET /aprovacao/emitidas?days=15
GET /aprovacao/emitidas?desde=2026-10-01&ate=2026-10-09   (período customizado)
```
Resposta:
```json
{
  "pedidos": [
    {
      "ID": 447,
      "NNF": "447",
      "SERIE": "1",
      "DHEMI": "2026-10-09T16:03:00.000Z",
      "STATUS": "AUTORIZADO",
      "ID_PEDIDO": "2090500945",
      "MARKETPLACE": "NUVEMSHOP",
      "DESTINATARIO": "Nome do cliente final",
      "VNF": 189.90,
      "BAIXADO_EM": "2026-10-09T16:03:40.000Z",
      "VALOR_FRETE": 24.90,
      "SERVICO": "SEDEX",
      "etiquetaStatus": "pronta"
    }
  ]
}
```

**O campo que importa pra sua UI é `etiquetaStatus`** — já vem calculado,
não precisa reprocessar nada:

| Valor | O que significa | O que mostrar na tela |
|---|---|---|
| `"pronta"` | Etiqueta gerada, pode baixar | Botão "Baixar etiqueta" habilitado |
| `"gerando"` | Pré-postagem criada, baixando o PDF ainda | "Gerando etiqueta..." (desabilitado, ou com spinner) |
| `"aguardando_servico"` | Não deu pra saber PAC ou SEDEX sozinho | Botão "Escolher serviço" (ver endpoint #6) |
| `"nao_iniciada"` | Ainda não tentou gerar (ou marketplace sem geração automática — ver seção abaixo) | Botão "Baixar etiqueta" (vai tentar gerar na hora, mesmo endpoint #5) |

### 5. Baixar a etiqueta (PDF)

```
POST /notas/:id/etiqueta
Body: {}   // ou { "servico_id": "03220" } quando o usuário já escolheu manualmente (03220=SEDEX, 03298=PAC)
```
- **200**: devolve o PDF da etiqueta direto (`Content-Type: application/pdf`).
- **409** com `{ "code": "SERVICO_INDEFINIDO", "cotacoes": [...] }`: não dá
  pra saber o serviço sozinho. Mostra a tela de escolha manual (ver #6).

### 6. Escolher o serviço manualmente (quando `aguardando_servico`)

Repete a chamada do endpoint #5, mas agora passando `servico_id`
explicitamente (o usuário escolhe entre as opções de `cotacoes` que vieram
no 409):
```
POST /notas/:id/etiqueta
Body: { "servico_id": "03220" }   // ou "03298" para PAC
```
Isso gera a etiqueta de verdade com o serviço escolhido e já limpa o
estado `aguardando_servico` — na próxima vez que você buscar
`/aprovacao/emitidas`, essa nota vai aparecer como `"pronta"`.

### 7. Registrar o token de push (FCM) do aparelho

Chame **logo depois do login em segundo plano** (passo da seção
Autenticação acima), toda vez que o app abrir e tiver um token FCM válido:
```
POST /app/device-token
Body: { "fcmToken": "<token do Firebase Messaging>", "plataforma": "android" }
200: { "ok": true }
```
`plataforma` é `"android"` ou `"ios"`.

### 8. Remover o token no logout

**Importante fazer isso antes de logar com outro CNPJ no mesmo aparelho**
(senão o aparelho continua recebendo notificações da conta antiga):
```
DELETE /app/device-token
Body: { "fcmToken": "<o mesmo token usado no login>" }
200: { "ok": true }
```

## Notificações push — o que esperar e como tratar

O app precisa estar registrado no **mesmo projeto Firebase** que o
`APIS_APP` já usa (credenciais em `APP_Dnotas/APIS_APP/.env` —
`FIREBASE_PROJECT_ID` etc.) — nada muda do lado do app quanto a isso, é
literalmente o mesmo Firebase Cloud Messaging que vocês já têm configurado
pros outros tipos de notificação do app hoje.

Cada notificação chega com um `data` payload (além do título/corpo visível
na barra de notificação). Use `data.tipo` pra decidir o deep link:

| `data.tipo` | Quando chega | Outros campos em `data` | Pra onde navegar |
|---|---|---|---|
| `aprovado` | Logo após aprovar | `idPedido` | Aba "Solicitar NF", lista de pendentes (ou simplesmente abre a aba) |
| `etiqueta_pronta` | Etiqueta gerada com sucesso | `idNfe` | Aba "Solicitar NF" → aba "Emitidas", já no item com `ID == idNfe`, oferecendo baixar |
| `escolher_servico` | Não deu pra determinar PAC/SEDEX sozinho | `idNfe` | Mesma tela, mas abrindo direto a tela de escolha manual (endpoint #6) daquela nota |
| `lote_resumo` | Aprovação em lote com 2+ notas processadas | `idsPronta` (string, IDs separados por vírgula), `idsAguardando` (idem) | Aba "Emitidas" normal — não dá pra abrir uma nota específica, é um resumo |

**Exemplo de payload completo que chega no app:**
```json
{
  "notification": { "title": "Etiqueta pronta 📦", "body": "NF 447 — etiqueta Correios gerada. Toque para baixar." },
  "data": { "tipo": "etiqueta_pronta", "idNfe": "447" }
}
```

## Marketplaces suportados (importante!)

A geração automática de etiqueta (e as notificações `etiqueta_pronta` /
`escolher_servico`) **só acontece de verdade para pedidos Shopee e
Nuvemshop** hoje. Pedidos de Mercado Livre, TikTok Shop, Shein ou Temu são
aprovados e a nota é emitida normalmente, mas **nenhuma etiqueta
automática é tentada** para eles ainda (o backend simplesmente não tenta —
não é um erro, é uma limitação conhecida, documentada e testada).

**Na prática pra você:** uma nota desses outros marketplaces vai aparecer
em `/aprovacao/emitidas` com `etiquetaStatus: "nao_iniciada"` para sempre
(a não ser que alguém gere a etiqueta manualmente pelo site/app via
endpoint #5 — esse continua funcionando pra qualquer marketplace, só a
geração *automática* em background é que é restrita). Pode manter o botão
"Baixar etiqueta" normal nesse caso; só não espere a notificação push
automática pra essas notas.

## Um detalhe sobre Shopee especificamente

Pedidos Shopee usam a etiqueta nativa da própria Shopee (não é uma etiqueta
Correios) — o sistema já sabe fazer isso e a notificação `etiqueta_pronta`
funciona igual. Só que, internamente, esse tipo de etiqueta não grava os
mesmos campos que a Correios (`VALOR_FRETE`, `SERVICO`), então pode
aparecer `etiquetaStatus: "nao_iniciada"` mesmo depois da etiqueta Shopee
já ter sido gerada e baixada com sucesso uma vez. Se isso virar um
problema real de UX (cliente achando que falta gerar algo que já foi
gerado), é um ajuste pequeno a se pedir de volta pro NFE_MARKET depois —
por ora, o endpoint #5 (baixar etiqueta) sempre funciona certinho pra
Shopee independente desse campo.

## O que NÃO está pronto / fora do escopo deste documento

- Validação com um token FCM real + um celular de teste de verdade — isso
  só pode ser feito por quem tem acesso físico a um aparelho e ao projeto
  Firebase. Teste isso antes de liberar pra clientes reais.
- Nada do banco de dados do APP_Dnotas (Supabase) precisa mudar para essa
  funcionalidade — ela é 100% servida pelo NFE_MARKET.
- Design visual da tela — isso é com vocês, só a integração de dados está
  descrita aqui.

## Referências (pra quem quiser mais detalhes técnicos)

Se precisar entender o *porquê* de alguma decisão (ex: por que só
Shopee/Nuvemshop, por que o login é separado do APIS_APP), os documentos
completos estão no repositório NFE_MARKET:
- `docs/superpowers/specs/2026-10-09-aprovacao-app-mobile-design.md` (spec)
- `docs/superpowers/plans/2026-10-09-aprovacao-app-mobile.md` (plano de implementação)

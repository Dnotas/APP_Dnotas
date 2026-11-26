# Paridade Marketplace/Aprovação (Fase 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fechar os gaps entre a aba Marketplace do app Flutter e a tela web de aprovação (`market.dnotas.com.br/portal/#/aprovacao`) que mudou desde o plano original: erro de emissão, Devoluções e paridade da aba Emitidas (filtro, busca, paginação, impressão em lote) — mantendo o padrão visual já existente no app.

**Architecture:** Mesma arquitetura já usada em `APP/lib/features/marketplace/`: `NfeMarketApi` (HTTP) → `MarketplaceSession` (token/relogin) → `MarketplaceRepository` (uma chamada por operação) → `*Controller extends ChangeNotifier` (estado `CargaEstado`) → `*View` (Flutter). Devoluções é uma 3ª aba nova, análoga a Pendentes mas sem seleção em lote. Emitidas ganha paginação/filtro (análogo a Pendentes) e um modo de seleção em lote (análogo ao de Pendentes, mas pra impressão em vez de aprovação).

**Tech Stack:** Flutter, `dio` (HTTP), `provider` (estado), `flutter_secure_storage` (token), backend Node/Express + Oracle já existente em NFE_MARKET (nenhuma mudança de backend necessária nesta fase — todas as rotas já existem em produção).

**Spec:** Não há um doc de spec dedicado; os requisitos vêm do levantamento desta sessão comparando `NFE_MARKET/portal/assets/views/Aprovacao.js` (comportamento web atual), `NFE_MARKET/src/api/routes/portal.js` (contratos reais das rotas, lidos nesta sessão) e o código atual do app em `APP/lib/features/marketplace/`. Ver memória `project_marketplace_parte_b` para o histórico completo.

## Global Constraints

- Toda UI nova segue a skill `frontend-design` e os tokens já existentes em `APP/lib/core/theme/tokens.dart` (`DnColors`, `DnSpace`, `DnRadius`) e em `APP/lib/features/marketplace/ui/widgets/estilo.dart` (`MkTexto`, `estiloPrimario`, `estiloContorno`) — nunca um design system paralelo.
- Nomes de classes/métodos/variáveis em português, no padrão já usado no feature (`Pedido`, `decidir`, `aprovarLote`, `CargaEstado`).
- Toda chamada de rede passa por `MarketplaceSession.chamar` (relogin automático em 401) — nunca chamar `NfeMarketApi` fora de `MarketplaceRepository`.
- Convenção de chaves JSON já existente: `/pedidos` e `/aprovacao*` usam `snake_case` minúsculo (`ultimo_erro`, `buyer_nome`); `/aprovacao/emitidas` e `/devolucoes/pendentes` devolvem colunas Oracle cruas em `UPPERCASE` (`ID`, `NNF`, `MARKETPLACE`) — cada `fromJson` novo deve respeitar a convenção do endpoint que o alimenta, igual a `Pedido.fromJson` (minúsculo) vs `NotaEmitida.fromJson` (maiúsculo).
- Toda lista nova usa o enum `CargaEstado` (`carregando`/`pronto`/`vazio`/`indisponivel`/`erro`) já usado em `PendentesController`/`EmitidasController`, e descarta respostas antigas com o padrão `_geracao` (incrementa um contador a cada `carregar()`/mudança de filtro e ignora respostas cuja geração não é mais a atual).
- Erros de rede/4xx/5xx sempre chegam na UI como `NfeMarketException` (nunca mensagem crua do servidor) — reusar `mensagemDe(Object e)` de `pendentes_controller.dart`.
- Fora de escopo nesta fase (Fase 2, depois): Troca/Coleta Reversa e "empresas vinculadas".

## Review Focus

- **CNPJ sem cadastro no NFE_MARKET:** toda chamada nova (devoluções, emitidas paginada, lote) deve propagar `NfeMarketErro.indisponivel` do mesmo jeito que `pendentes()`/`emitidas()` já fazem, sem travar a tela quando `_pendentes`/`_emitidas`/`_devolucoes` ficam todos em `indisponivel`.
- **Push de outro CNPJ vinculado à mesma conta:** `erro_emissao` e `devolucao_detectada` devem respeitar a mesma checagem de dígitos do CNPJ já usada em `_aoReceberPush`/`_aplicarDestino` antes de recarregar ou navegar — nunca aplicar um destino de um CNPJ diferente do que está logado sem passar pela troca de filial existente.
- **Respostas fora de ordem ao trocar filtro rápido:** trocar marketplace/busca/página nas Emitidas repetidas vezes seguidas não pode fazer uma resposta antiga sobrescrever uma mais nova — usar `_geracao` como em `PendentesController.carregar`/`carregarMais`.
- **Schema Oracle do cliente sem a migração nova:** o backend já é tolerante (`ORA-00942` → lista vazia / colunas nulas) para `ULTIMO_ERRO`, `DEVOLUCAO_PENDENTE_V` e `BAIXADO_EM`/`NOTIFICADO_LOTE_EM` — os `fromJson` do app devem tratar esses campos como opcionais (`null`) e nunca lançar ao desserializar, igual a `_dOrNull`/`_iOrNull` já usados.
- **Lote de impressão parcialmente falho:** quando `POST /notas/etiquetas-bulk` devolve PDF só de parte das notas (header `X-Etiquetas-Falhas`) ou erro 500 com `{error, falhas}` quando nenhuma etiqueta saiu, o app precisa distinguir dos dois casos e avisar o usuário — nunca tratar "algumas falharam" como sucesso silencioso.

---

### Task 1: Fechar o retrabalho visual pendente na worktree

Estabilização do que já está em andamento (não commitado) antes de empilhar features novas em cima — não é TDD de feature nova, é garantir que o que já existe compila e passa os testes.

**Files:**
- Já modificados (não commitados): `APP/lib/core/theme/tokens.dart`, `APP/lib/screens/home_screen.dart`, e todos os arquivos em `APP/lib/features/marketplace/ui/**` listados em `git status`.
- Teste novo não rastreado: `APP/test/features/marketplace/screenshot_test.dart`.
- Teste modificado: `APP/test/features/marketplace/widgets_test.dart`.

- [ ] **Step 1:** Rodar `flutter test APP/test/features/marketplace/` (a partir de `APP/`) e `flutter analyze APP/lib/features/marketplace APP/lib/screens/home_screen.dart APP/lib/core/theme/tokens.dart` e listar toda falha.
- [ ] **Step 2:** Corrigir qualquer teste/análise quebrados pelo retrabalho visual (ex.: asserções de `FilledButton` que devem virar `ElevatedButton`, cores antigas ainda referenciadas).
- [ ] **Step 3:** Rodar os dois comandos do Step 1 de novo — esperado: tudo verde, zero issues.
- [ ] **Step 4:** Commit:
```bash
git add APP/lib/core/theme/tokens.dart APP/lib/screens/home_screen.dart APP/lib/features/marketplace APP/test/features/marketplace/widgets_test.dart APP/test/features/marketplace/screenshot_test.dart
git commit -m "style(marketplace): finaliza migração pro tema global do app"
```

---

### Task 2: Nome de exibição do marketplace "Amazon"

**Files:**
- Modify: `APP/lib/features/marketplace/data/marketplace_nomes.dart`
- Test: `APP/test/features/marketplace/models_test.dart`

- [ ] **Step 1: Escrever o teste**
```dart
expect(nomeMarketplace('AMAZON'), 'Amazon');
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/models_test.dart` — esperado: FAIL (`'AMAZON'` não mapeado, cai no fallback que devolve o próprio código).
- [ ] **Step 3:** Adicionar `'AMAZON': 'Amazon'` ao mapa `_nomes`.
- [ ] **Step 4:** Rodar o teste de novo — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/data/marketplace_nomes.dart APP/test/features/marketplace/models_test.dart
git commit -m "feat(marketplace): nome de exibicao do marketplace Amazon"
```

---

### Task 3: Erro de emissão — modelo, indicador visual e push

O backend já devolve `ultimo_erro`/`ultimo_erro_em` em cada pedido de `GET /pedidos` (ver `PEDIDO_APROVACAO_V`, tolerante a schemas sem a migração — vêm `null`). Falta o app ler, mostrar e reagir ao push `erro_emissao` (`data: {tipo: 'erro_emissao', idPedido, cnpj}`, sem navegação hoje).

**Files:**
- Modify: `APP/lib/features/marketplace/data/models.dart` (classe `Pedido`)
- Modify: `APP/lib/features/marketplace/ui/widgets/pedido_card.dart`
- Modify: `APP/lib/features/marketplace/push/marketplace_push.dart`
- Modify: `APP/lib/features/marketplace/ui/marketplace_screen.dart` (`_aoReceberPush`)
- Test: `APP/test/features/marketplace/models_test.dart`, `APP/test/features/marketplace/push_test.dart`, `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Produces: `Pedido.ultimoErro` (`String?`), `Pedido.ultimoErroEm` (`DateTime?`), lidos de `j['ultimo_erro']` / `j['ultimo_erro_em']`.

- [ ] **Step 1: Escrever o teste do modelo**
```dart
final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1,
  'ultimo_erro': 'CPF do destinatario invalido', 'ultimo_erro_em': '2026-11-20T10:00:00'});
expect(p.ultimoErro, 'CPF do destinatario invalido');
expect(p.ultimoErroEm, isNotNull);
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/models_test.dart` — esperado: FAIL (campos inexistentes).
- [ ] **Step 3:** Adicionar `ultimoErro`/`ultimoErroEm` ao construtor e ao `fromJson` de `Pedido`, usando os helpers `_s`/`_dt` já existentes no arquivo.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Escrever o teste de widget** (em `widgets_test.dart`, seguindo o padrão de `pumpWidget` com `PedidoCard` já usado no arquivo): com um `Pedido` cujo `ultimoErro` não é nulo, esperar encontrar o texto do erro na árvore (`find.textContaining('CPF do destinatario invalido')`); com `ultimoErro` nulo, esperar que esse texto não apareça.
- [ ] **Step 6:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 7:** Em `PedidoCard`, inserir um `FaixaAviso(pedido.ultimoErro!)` (já existe em `ui/widgets/faixa_aviso.dart`) entre o bloco de itens e os botões Aprovar/Reprovar, só quando `pedido.ultimoErro != null`. Aplicar a skill `frontend-design` para o espaçamento/posição exatos, mantendo consistência com o resto do card.
- [ ] **Step 8:** Rodar o teste de widget — esperado: PASS.
- [ ] **Step 9: Escrever o teste de push**
```dart
expect(destinoDoPush({'tipo': 'erro_emissao', 'idPedido': '42', 'cnpj': '38344607000161'}),
    const MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: '38344607000161'));
```
- [ ] **Step 10:** Rodar `flutter test APP/test/features/marketplace/push_test.dart` — esperado: FAIL (cai no `_ => null`).
- [ ] **Step 11:** Adicionar o case `'erro_emissao' => MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: cnpj),` em `destinoDoPush`.
- [ ] **Step 12:** Rodar o teste — esperado: PASS.
- [ ] **Step 13:** Em `marketplace_screen.dart`, no `switch (data['tipo'])` de `_aoReceberPush`, adicionar `'erro_emissao'` ao mesmo case de `'aprovado'` (recarrega `_pendentes` com a mesma guarda de `selecionando`/`aprovandoLote`).
- [ ] **Step 14:** Commit:
```bash
git add APP/lib/features/marketplace/data/models.dart APP/lib/features/marketplace/ui/widgets/pedido_card.dart APP/lib/features/marketplace/push/marketplace_push.dart APP/lib/features/marketplace/ui/marketplace_screen.dart APP/test/features/marketplace/models_test.dart APP/test/features/marketplace/push_test.dart APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): mostra erro de emissao no pedido e trata push erro_emissao"
```

---

### Task 4: Devoluções — modelo e repositório

Cobre `GET /devolucoes/pendentes`, `POST /devolucoes/:id/aprovar`, `POST /devolucoes/:id/rejeitar` (contratos lidos em `NFE_MARKET/src/api/routes/portal.js:1025-1114`).

**Files:**
- Modify: `APP/lib/features/marketplace/data/models.dart`
- Modify: `APP/lib/features/marketplace/data/marketplace_repository.dart`
- Test: `APP/test/features/marketplace/models_test.dart`, `APP/test/features/marketplace/repository_test.dart`

**Interfaces:**
- Produces:
  - `class DevolucaoPendente` com campos `id` (`int`), `idNfeOriginal` (`int`), `idPedido` (`String`), `marketplace` (`String`, upper), `motivo` (`String?`), `status` (`String`, `'AGUARDANDO'|'EM_ANDAMENTO'`), `detectadoEm` (`DateTime?`), `nnf`/`serie` (`String?`), `dhemi` (`DateTime?`); getter `bool get aguardando => status == 'AGUARDANDO'`. `fromJson` lê chaves `UPPERCASE` (`ID`, `ID_NFE_ORIGINAL`, `ID_PEDIDO`, `MARKETPLACE`, `MOTIVO`, `STATUS`, `DETECTADO_EM`, `NNF`, `SERIE`, `DHEMI`) — mesma convenção de `NotaEmitida.fromJson`.
  - `MarketplaceRepository.devolucoesPendentes(String cnpj) → Future<List<DevolucaoPendente>>` — `GET /devolucoes/pendentes`, lê a lista da chave `pendentes`.
  - `MarketplaceRepository.decidirDevolucao(String cnpj, int id, {required bool aprovar}) → Future<void>` — `POST /devolucoes/$id/aprovar` ou `/devolucoes/$id/rejeitar`, sem corpo.

- [ ] **Step 1: Escrever o teste do modelo**
```dart
final d = DevolucaoPendente.fromJson({'ID': 5, 'ID_NFE_ORIGINAL': 447, 'ID_PEDIDO': '900', 'MARKETPLACE': 'shopee',
  'MOTIVO': 'Produto com defeito', 'STATUS': 'AGUARDANDO', 'DETECTADO_EM': '2026-11-20T08:00:00',
  'NNF': '447', 'SERIE': '1', 'DHEMI': '2026-11-10T12:00:00'});
expect(d.marketplace, 'SHOPEE');
expect(d.aguardando, isTrue);
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/models_test.dart` — esperado: FAIL (classe inexistente).
- [ ] **Step 3:** Implementar `DevolucaoPendente` em `models.dart` conforme a interface acima, reusando os helpers `_i`/`_s`/`_dt` do topo do arquivo.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Escrever os testes do repositório** (seguindo o padrão `montar(Responder)` já usado em `repository_test.dart`):
```dart
test('devolucoesPendentes', () async {
  final (repo, a) = montar((r) => respJson(200, {'pendentes': [{'ID': 5, 'ID_NFE_ORIGINAL': 447, 'ID_PEDIDO': '900', 'MARKETPLACE': 'SHOPEE', 'STATUS': 'AGUARDANDO'}]}));
  final lista = await repo.devolucoesPendentes(cnpj);
  expect(a.chamadas.last.path, endsWith('/devolucoes/pendentes'));
  expect(lista.single.id, 5);
});

test('decidirDevolucao aprovar/rejeitar', () async {
  final (repo, a) = montar((r) => respJson(200, {'ok': true}));
  await repo.decidirDevolucao(cnpj, 5, aprovar: true);
  expect(a.chamadas.last.path, endsWith('/devolucoes/5/aprovar'));
  await repo.decidirDevolucao(cnpj, 5, aprovar: false);
  expect(a.chamadas.last.path, endsWith('/devolucoes/5/rejeitar'));
});
```
- [ ] **Step 6:** Rodar `flutter test APP/test/features/marketplace/repository_test.dart` — esperado: FAIL (métodos inexistentes).
- [ ] **Step 7:** Implementar os dois métodos em `MarketplaceRepository` conforme a interface acima.
- [ ] **Step 8:** Rodar o teste — esperado: PASS.
- [ ] **Step 9:** Commit:
```bash
git add APP/lib/features/marketplace/data/models.dart APP/lib/features/marketplace/data/marketplace_repository.dart APP/test/features/marketplace/models_test.dart APP/test/features/marketplace/repository_test.dart
git commit -m "feat(marketplace): modelo e repositorio de devolucoes pendentes"
```

---

### Task 5: Devoluções — controller

**Files:**
- Create: `APP/lib/features/marketplace/state/devolucoes_controller.dart`
- Test: `APP/test/features/marketplace/controllers_test.dart` (adicionar `FakeRepo` com overrides de `devolucoesPendentes`/`decidirDevolucao`, seguindo o padrão já usado no arquivo para `PendentesController`)

**Interfaces:**
- Consumes: `MarketplaceRepository.devolucoesPendentes`/`decidirDevolucao` (Task 4); `CargaEstado`, `mensagemDe` de `pendentes_controller.dart`.
- Produces: `class DevolucoesController extends ChangeNotifier` com: construtor `DevolucoesController(MarketplaceRepository repo, String cnpj, {DateTime Function()? agora})`; campos `estado` (`CargaEstado`), `pendentes` (`List<DevolucaoPendente>`), `mensagemErro` (`String?`), `ultimaCarga` (`DateTime?`); métodos `Future<void> carregar()` e `Future<String?> decidir(DevolucaoPendente d, {required bool aprovar})` (retorna mensagem de erro ou `null` em sucesso).

- [ ] **Step 1: Escrever os testes do controller** (no mesmo arquivo `controllers_test.dart`, mesmo estilo dos testes de `PendentesController`):
```dart
test('devolucoes: carrega e decide com remoção otimista', () async {
  final repo = FakeRepoDevolucoes()..lista = [dev(5), dev(6)];
  final c = DevolucoesController(repo, cnpj)..carregar();
  // ... esperar estado pronto com 2 itens
  final erro = await c.decidir(dev(5), aprovar: true);
  expect(erro, isNull);
  expect(c.pendentes.length, 1);
});

test('devolucoes: decidir desfaz remoção em erro', () async {
  final repo = FakeRepoDevolucoes()..lista = [dev(5)]..erroDecidir = Exception('falhou');
  final c = DevolucoesController(repo, cnpj)..carregar();
  final erro = await c.decidir(dev(5), aprovar: false);
  expect(erro, isNotNull);
  expect(c.pendentes.length, 1);
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/controllers_test.dart` — esperado: FAIL (classe inexistente).
- [ ] **Step 3:** Implementar `DevolucoesController` espelhando a estrutura de `PendentesController` (campos `_geracao`/`_descartado`, `notifyListeners` guardado, `dispose`), mas sem paginação/seleção: `carregar()` seta `carregando` → chama `repo.devolucoesPendentes` → `pronto`/`vazio`/`indisponivel`/`erro`; `decidir()` remove o item da lista otimisticamente, chama `repo.decidirDevolucao`, e reinsere + marca erro se falhar (mesmo padrão de `PendentesController.decidir`).
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/state/devolucoes_controller.dart APP/test/features/marketplace/controllers_test.dart
git commit -m "feat(marketplace): controller de devolucoes pendentes"
```

---

### Task 6: Devoluções — card, view e integração na tela (3ª aba)

**Files:**
- Create: `APP/lib/features/marketplace/ui/widgets/devolucao_card.dart`
- Create: `APP/lib/features/marketplace/ui/devolucoes_view.dart`
- Modify: `APP/lib/core/nav/app_navigation.dart` (`MarketplaceAba`)
- Modify: `APP/lib/features/marketplace/push/marketplace_push.dart`
- Modify: `APP/lib/features/marketplace/ui/marketplace_screen.dart`
- Test: `APP/test/features/marketplace/push_test.dart`, `APP/test/features/marketplace/widgets_test.dart`, `APP/test/features/marketplace/integracao_test.dart`

**Interfaces:**
- Consumes: `DevolucoesController` (Task 5); `MarketplaceAba` (estende com `devolucoes`); `FaixaAviso`, `MarketplacePill`, `estiloPrimario`/`estiloContorno` (existentes).
- Produces: `MarketplaceAba.devolucoes`; `destinoDoPush` trata `'devolucao_detectada' => MarketplaceDestino(aba: MarketplaceAba.devolucoes, cnpj: cnpj)`.

- [ ] **Step 1: Escrever o teste de push**
```dart
expect(destinoDoPush({'tipo': 'devolucao_detectada', 'idPedido': '7', 'cnpj': '38344607000161'}),
    const MarketplaceDestino(aba: MarketplaceAba.devolucoes, cnpj: '38344607000161'));
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/push_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Adicionar `devolucoes` a `enum MarketplaceAba` em `app_navigation.dart`; adicionar o case em `destinoDoPush`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Escrever o teste de widget do card:** `DevolucaoCard` com uma `DevolucaoPendente` `status: 'AGUARDANDO'` mostra botões "Aprovar e emitir"/"Rejeitar" e dispara os callbacks ao tocar; com `status: 'EM_ANDAMENTO'` não mostra nenhum botão, só um indicador de status (ex.: reusar o estilo de `FaixaAviso` ou um badge simples).
- [ ] **Step 6:** Rodar o teste de widget — esperado: FAIL (widget inexistente).
- [ ] **Step 7:** Implementar `DevolucaoCard` (props: `devolucao`, `onAprovar`, `onRejeitar`) espelhando a estrutura visual de `PedidoCard`/`estilo.dart`, e `DevolucoesView` espelhando `PendentesView` sem seleção em lote (estados `CargaEstado`, `RefreshIndicator`, `EstadoView` para vazio/erro — mensagem vazia: "Nenhuma devolução pendente"). Aplicar a skill `frontend-design` para o layout do card e da lista, consistente com o resto do Marketplace.
- [ ] **Step 8:** Rodar o teste de widget — esperado: PASS.
- [ ] **Step 9:** Em `marketplace_screen.dart`: criar `_devolucoes` em `_criarControllers`/`dispose`/`didUpdateWidget`; estender `_SeletorAbas` pra 3 segmentos (Pendentes/Emitidas/Devoluções); estender `_aoReceberPush` com `case 'devolucao_detectada': if (_devolucoes.estado != CargaEstado.carregando) _devolucoes.carregar();`; estender `_recarregarVisivelSeAntiga` e `_aplicarDestino` pro terceiro caso (`d.aba == MarketplaceAba.devolucoes` recarrega `_devolucoes`, sem ação adicional — devoluções não têm deep link pra item específico); registrar `ChangeNotifierProvider<DevolucoesController>` e incluir no `Listenable.merge`; trocar o `AnimatedSwitcher` de 2 pra 3 opções (`_aba == pendentes ? PendentesView : _aba == emitidas ? EmitidasView : DevolucoesView`).
- [ ] **Step 10:** Atualizar `integracao_test.dart` se ele fixar o número de abas/controllers (ajustar conforme o teste existente pedir).
- [ ] **Step 11:** Rodar `flutter test APP/test/features/marketplace/` inteiro — esperado: tudo PASS.
- [ ] **Step 12:** Commit:
```bash
git add APP/lib/core/nav/app_navigation.dart APP/lib/features/marketplace/push/marketplace_push.dart APP/lib/features/marketplace/ui/marketplace_screen.dart APP/lib/features/marketplace/ui/devolucoes_view.dart APP/lib/features/marketplace/ui/widgets/devolucao_card.dart APP/test/features/marketplace
git commit -m "feat(marketplace): aba de devolucoes pendentes com aprovar/rejeitar"
```

---

### Task 7: Emitidas — modelo de página paginada/filtrada e repositório

Troca o retorno de `MarketplaceRepository.emitidas` de `List<NotaEmitida>` pra um objeto de página (`PaginaEmitidas`), igual ao padrão já usado em `pendentes()`/`PaginaPedidos`, pra poder paginar e trazer a lista de marketplaces disponíveis pro filtro. Contrato real da rota em `NFE_MARKET/src/api/routes/portal.js:2546-2648`.

**Files:**
- Modify: `APP/lib/features/marketplace/data/models.dart`
- Modify: `APP/lib/features/marketplace/data/marketplace_repository.dart`
- Test: `APP/test/features/marketplace/models_test.dart`, `APP/test/features/marketplace/repository_test.dart`

**Interfaces:**
- Produces:
  - `class PaginaEmitidas` com `total` (`int`), `notas` (`List<NotaEmitida>`), `marketplaces` (`List<String>`); `fromJson` lê `total`, a lista de `pedidos` (mesmo nome de chave da resposta, apesar de conter notas) e `marketplaces`.
  - `MarketplaceRepository.emitidas(String cnpj, {int pagina = 1, int dias = 15, String? marketplace, String? busca}) → Future<PaginaEmitidas>` — `GET /aprovacao/emitidas` com query `{page: pagina, limit: 30, days: dias, if (marketplace != null) 'marketplace': marketplace, if (busca?.isNotEmpty ?? false) 'busca': busca}`.

- [ ] **Step 1: Escrever o teste do modelo**
```dart
final pg = PaginaEmitidas.fromJson({'total': 2, 'marketplaces': ['SHOPEE', 'SHEIN'],
  'pedidos': [{'ID': 447, 'NNF': '447', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'etiquetaStatus': 'pronta'}]});
expect(pg.total, 2);
expect(pg.marketplaces, ['SHOPEE', 'SHEIN']);
expect(pg.notas.single.id, 447);
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/models_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `PaginaEmitidas` reusando `NotaEmitida.fromJson` já existente.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Atualizar/escrever o teste do repositório** (substituir o teste `'emitidas'` existente em `repository_test.dart`):
```dart
test('emitidas usa paginacao, filtro e busca', () async {
  final (repo, a) = montar((r) => respJson(200, {'total': 1, 'marketplaces': ['SHOPEE'],
    'pedidos': [{'ID': 447, 'NNF': '447', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'etiquetaStatus': 'pronta'}]}));
  final pg = await repo.emitidas(cnpj, pagina: 2, dias: 30, marketplace: 'SHOPEE', busca: '447');
  expect(a.chamadas.last.queryParameters, {'page': 2, 'limit': 30, 'days': 30, 'marketplace': 'SHOPEE', 'busca': '447'});
  expect(pg.notas.single.etiquetaStatus, EtiquetaStatus.pronta);
});
```
- [ ] **Step 6:** Rodar o teste — esperado: FAIL (assinatura antiga).
- [ ] **Step 7:** Alterar a assinatura/implementação de `emitidas()` conforme a interface acima.
- [ ] **Step 8:** Rodar o teste — esperado: PASS. Rodar também `flutter test APP/test/features/marketplace/controllers_test.dart` — esperado: FAIL nos dois `FakeRepo.emitidas` com assinatura antiga (serão corrigidos na Task 8).
- [ ] **Step 9:** Commit:
```bash
git add APP/lib/features/marketplace/data/models.dart APP/lib/features/marketplace/data/marketplace_repository.dart APP/test/features/marketplace/models_test.dart APP/test/features/marketplace/repository_test.dart
git commit -m "feat(marketplace): emitidas paginada, com filtro por marketplace e busca"
```

---

### Task 8: Emitidas — controller com paginação, filtro e busca

**Files:**
- Modify: `APP/lib/features/marketplace/state/emitidas_controller.dart`
- Modify: `APP/test/features/marketplace/controllers_test.dart` (corrigir os 2 `FakeRepo.emitidas` pra nova assinatura; adicionar testes novos)

**Interfaces:**
- Consumes: `MarketplaceRepository.emitidas` (Task 7).
- Produces em `EmitidasController`: campos novos `total` (`int`), `marketplaces` (`List<String>`), `marketplaceSelecionado` (`String?`), `busca` (`String?`), `carregandoMais` (`bool`); getter `temMais`; métodos novos `Future<void> carregarMais()`, `Future<void> mudarMarketplace(String? m)`, `Future<void> mudarBusca(String texto)` — todos recarregando do zero (exceto `carregarMais`) e usando `_geracao` pra descartar respostas antigas, no mesmo padrão de `PendentesController`.

- [ ] **Step 1:** Corrigir as duas assinaturas de `FakeRepo.emitidas`/similar em `controllers_test.dart` pra retornar `Future<PaginaEmitidas>` com os novos parâmetros (`pagina`, `marketplace`, `busca`), guardando os argumentos recebidos nos campos de teste existentes (`notas`, `emit[dias]`) mais um novo campo pra capturar os filtros recebidos, se os testes novos precisarem checar isso.
- [ ] **Step 2: Escrever os testes novos do controller**
```dart
test('emitidas: carregarMais concatena sem duplicar', () async { /* 2 páginas de 1 nota cada, total=2 */ });
test('emitidas: mudarMarketplace recarrega do zero e reseta paginacao', () async { /* ... */ });
test('emitidas: mudarBusca recarrega do zero', () async { /* ... */ });
test('emitidas: resposta de carregarMais antiga é descartada ao mudar o filtro no meio', () async { /* ... */ });
```
- [ ] **Step 3:** Rodar `flutter test APP/test/features/marketplace/controllers_test.dart` — esperado: FAIL.
- [ ] **Step 4:** Implementar os métodos/campos novos em `EmitidasController`, espelhando `PendentesController.carregarMais`/`mudarDias` (controle de `_pagina`, `_geracao`, concatenar sem duplicar comparando `id`).
- [ ] **Step 5:** Rodar o teste — esperado: PASS.
- [ ] **Step 6:** Commit:
```bash
git add APP/lib/features/marketplace/state/emitidas_controller.dart APP/test/features/marketplace/controllers_test.dart
git commit -m "feat(marketplace): paginacao, filtro por marketplace e busca no controller de emitidas"
```

---

### Task 9: Emitidas — UI de filtro, busca e "carregar mais"

**Files:**
- Modify: `APP/lib/features/marketplace/ui/emitidas_view.dart`
- Modify: `APP/lib/features/marketplace/ui/marketplace_screen.dart` (se o campo de busca ficar no cabeçalho compartilhado — decisão de layout da skill `frontend-design`)
- Test: `APP/test/features/marketplace/widgets_test.dart`

- [ ] **Step 1: Escrever os testes de widget:** lista de Emitidas rola até perto do fim e chama `carregarMais()` (reusar o padrão `NotificationListener<ScrollNotification>` já testado em Pendentes, se houver teste equivalente — senão, escrever um novo seguindo o estilo dos testes de scroll já existentes no arquivo); selecionar um chip de marketplace chama `mudarMarketplace`; digitar na busca e esperar o debounce chama `mudarBusca` com o texto.
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar a UI: adicionar ao `EmitidasView` o `NotificationListener<ScrollNotification>` chamando `c.carregarMais()` quando `extentAfter < 300` (igual a `PendentesView`); adicionar fileira de chips de marketplace (`c.marketplaces` + opção "Todos") chamando `c.mudarMarketplace`; adicionar campo de busca com debounce de ~400ms (um `Timer` na própria `_EmitidasViewState`, cancelado/reiniciado a cada mudança) chamando `c.mudarBusca`; adicionar a linha de "carregando mais" ao final da lista igual à de `PendentesView`. Aplicar a skill `frontend-design` para decidir onde a busca/filtro ficam (cabeçalho fixo vs. dentro da lista) de forma consistente com o resto do app.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/ui/emitidas_view.dart APP/lib/features/marketplace/ui/marketplace_screen.dart APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): filtro por marketplace, busca e carregar mais em Emitidas"
```

---

### Task 10: Emitidas — seleção em lote e endpoint de impressão (repositório + controller)

Cobre `POST /notas/etiquetas-bulk` (contrato em `NFE_MARKET/src/api/routes/portal.js:4958-5042`): body `{ids, formato, peso, altura, largura, comprimento, servico_id?}`, resposta binária (PDF) com `X-Etiquetas-Falhas` opcional, ou JSON de erro se `pdfFinal.getPageCount() == 0`.

**Files:**
- Modify: `APP/lib/features/marketplace/data/marketplace_repository.dart`
- Modify: `APP/lib/features/marketplace/state/emitidas_controller.dart`
- Test: `APP/test/features/marketplace/repository_test.dart`, `APP/test/features/marketplace/controllers_test.dart`

**Interfaces:**
- Produces:
  - `Documento` (em `models.dart`) ganha um campo opcional `avisoFalhas` (`String?`, default `null`) — não afeta os usos atuais (danfe/xml/etiqueta individual sempre `null`).
  - `MarketplaceRepository.imprimirLote(String cnpj, List<int> idsNfe, {String formato = '10x15', Map<String,num>? pacote}) → Future<Documento>` — `POST /notas/etiquetas-bulk`, `ResponseType.bytes`; usa `MarketplaceRepository.pacote` como default quando `pacote` não é informado; lança `NfeMarketException.de(NfeMarketErro.servidor)` quando a resposta não é um PDF válido (reusar `_doc`, que já cobre o caso de erro 500 com `{error, falhas}` e nenhuma página gerada, via o tratamento genérico de status não-2xx que `NfeMarketApi.requisitar` já faz); quando a resposta é 200 e o header `x-etiquetas-falhas` vier presente, decodifica-o (`Uri.decodeComponent`) e preenche `Documento.avisoFalhas` com esse texto — sucesso parcial não pode virar exceção.
  - Em `EmitidasController`: `selecionados` (`Set<int>`, chave = `NotaEmitida.id`), getter `selecionando`, `alternarSelecao(NotaEmitida n)`, `sairSelecao()`, `imprimindoLote` (`bool`), `Future<String?> imprimirSelecionadas({String formato = '10x15', Map<String,num>? pacote})` — retorna a mensagem de erro ou `null`; em sucesso (parcial ou total), o `Documento` resultante fica disponível num campo `ultimoDocumentoGerado` (`Documento?`) pra a view compartilhar e, se `avisoFalhas != null`, avisar o usuário.

- [ ] **Step 1: Escrever os testes do repositório**
```dart
test('imprimirLote manda ids, formato e pacote padrao', () async {
  final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
  final d = await repo.imprimirLote(cnpj, [1, 2, 3]);
  expect(a.chamadas.last.path, endsWith('/notas/etiquetas-bulk'));
  expect(a.chamadas.last.data, {'ids': [1, 2, 3], 'formato': '10x15', 'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30});
  expect(d.nomeArquivo, 'etiquetas_lote.pdf');
  expect(d.avisoFalhas, isNull);
});

test('imprimirLote expõe falha parcial sem lançar exceção', () async {
  final (repo, a) = montar((r) => ResponseBody.fromBytes([37, 80, 68, 70], 200, headers: {
    Headers.contentTypeHeader: ['application/pdf'],
    'x-etiquetas-falhas': ['123: servico indisponivel'],
  }));
  final d = await repo.imprimirLote(cnpj, [1, 2, 3]);
  expect(d.avisoFalhas, contains('123'));
});

test('imprimirLote sem nenhuma etiqueta gerada lança NfeMarketException', () async {
  final (repo, a) = montar((r) => respJson(500, {'error': 'Nenhuma etiqueta pôde ser gerada.', 'falhas': ['1: erro']}));
  expect(() => repo.imprimirLote(cnpj, [1]), throwsA(isA<NfeMarketException>()));
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/repository_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Adicionar `avisoFalhas` a `Documento` em `models.dart`; implementar `imprimirLote` em `MarketplaceRepository` lendo o header de falhas da resposta antes de validar/retornar o `Documento`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Escrever os testes do controller**
```dart
test('emitidas: alternarSelecao e imprimirSelecionadas chamam o repo com os ids certos', () async { /* ... */ });
test('emitidas: imprimirSelecionadas propaga erro sem perder a selecao', () async { /* ... */ });
```
- [ ] **Step 6:** Rodar `flutter test APP/test/features/marketplace/controllers_test.dart` — esperado: FAIL.
- [ ] **Step 7:** Implementar seleção/`imprimirSelecionadas` em `EmitidasController`, espelhando `PendentesController.alternarSelecao`/`aprovarSelecionados`.
- [ ] **Step 8:** Rodar o teste — esperado: PASS.
- [ ] **Step 9:** Commit:
```bash
git add APP/lib/features/marketplace/data/marketplace_repository.dart APP/lib/features/marketplace/state/emitidas_controller.dart APP/test/features/marketplace/repository_test.dart APP/test/features/marketplace/controllers_test.dart
git commit -m "feat(marketplace): selecao em lote e impressao em lote de etiquetas nas emitidas"
```

---

### Task 11: Emitidas — sheet de pacote e fluxo de impressão em lote (UI)

**Files:**
- Create: `APP/lib/features/marketplace/ui/sheets/pacote_sheet.dart`
- Modify: `APP/lib/features/marketplace/ui/widgets/barra_selecao.dart` (generalizar o rótulo/ação em vez de "Aprovar selecionados" fixo)
- Modify: `APP/lib/features/marketplace/ui/pendentes_view.dart` (ajustar o uso de `BarraSelecao` após a generalização)
- Modify: `APP/lib/features/marketplace/ui/emitidas_view.dart`
- Modify: `APP/lib/features/marketplace/ui/widgets/nota_card.dart` (suportar `selecionado`/`modoSelecao`/`onToqueLongo`, igual a `PedidoCard`)
- Test: `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Consumes: `EmitidasController.selecionados/selecionando/alternarSelecao/sairSelecao/imprimirSelecionadas` (Task 10); `MarketplaceRepository.pacote` (default); `compartilharDocumento` (existente).
- Produces: `BarraSelecao` com parâmetros novos `rotuloAcao` (`String`, default `'Aprovar selecionados'` pra não quebrar o uso em Pendentes) e `onAcao` (renomeando `onAprovar` ou mantendo-o como alias) — decisão de nomes fica com quem implementa, desde que `PendentesView` continue chamando com o texto atual.

- [ ] **Step 1: Escrever o teste de widget do `NotaCard` em seleção:** toque longo entra em modo seleção e marca o item; toque num cartão selecionado remove a marca.
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Adicionar a `NotaCard` os parâmetros `selecionado`/`modoSelecao`/`onToqueLongo` e o indicador visual de seleção, espelhando `PedidoCard`.
- [ ] **Step 4:** Generalizar `BarraSelecao` (rótulo/ação configuráveis) e ajustar a chamada em `pendentes_view.dart` pra manter o texto "Aprovar selecionados".
- [ ] **Step 5:** Em `EmitidasView`: toque longo entra em modo seleção (mesmo padrão de `PendentesView`); com seleção ativa, mostrar `BarraSelecao` com rótulo "Imprimir selecionadas" chamando um novo método local `_imprimirSelecionadas` que abre o `PacoteSheet`.
- [ ] **Step 6: Escrever o teste do `PacoteSheet`:** abre com os 4 campos numéricos preenchidos com o pacote padrão (`MarketplaceRepository.pacote`) e 3 opções de formato; ao confirmar, chama `controller.imprimirSelecionadas` com os valores digitados e, em sucesso, compartilha o documento resultante (usar o hook de teste `compartilharParaTeste` já existente em `compartilhar.dart`); quando `controller.ultimoDocumentoGerado?.avisoFalhas` não é nulo, mostra esse aviso (ex.: `SnackBar`) depois de compartilhar, em vez de fechar silenciosamente como se tudo tivesse dado certo.
- [ ] **Step 7:** Rodar o teste — esperado: FAIL.
- [ ] **Step 8:** Implementar `PacoteSheet` seguindo o padrão visual de `downloads_sheet.dart`/`sheet_base.dart` (`abrirSheet`, `SheetCabecalho`). Aplicar a skill `frontend-design` para o layout do formulário (campos numéricos + seleção de formato), mantendo os componentes/tokens já usados no Marketplace. Persistir os últimos valores digitados via `MarketplaceSession.store` (chave fixa, ex. `'nfe_market_pacote_lote'`, JSON-encoded) e usá-los como valor inicial da próxima vez que o sheet abrir, em vez do pacote padrão fixo, replicando o comportamento de "lembrar o último pacote" que a web guarda em localStorage.
- [ ] **Step 9:** Rodar o teste — esperado: PASS.
- [ ] **Step 10:** Rodar `flutter test APP/test/features/marketplace/` inteiro — esperado: tudo PASS.
- [ ] **Step 11:** Commit:
```bash
git add APP/lib/features/marketplace/ui APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): fluxo de impressao em lote de etiquetas nas emitidas"
```

---

## Depois desta fase

Fase 2 (planejar à parte quando esta terminar, por pedido explícito do usuário): Troca/Coleta Reversa e "empresas vinculadas" (ver pedidos de CNPJs vinculados juntos na aba Pendentes). Ambas são operação de loja, não aprovação de notas — ficam de fora do escopo deste plano.

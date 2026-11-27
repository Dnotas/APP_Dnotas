# Fase 2: Troca/Coleta Reversa e Empresas Vinculadas Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fechar as duas funcionalidades que ficaram de fora da Fase 1 por serem "operação de loja" em vez de "aprovação de notas": (A) ver/aprovar pedidos de CNPJs vinculados junto com os do CNPJ logado, na aba Pendentes; (B) gerar etiqueta de troca e coleta reversa (avulsa ou vinculada a um envio já feito) a partir da aba Emitidas, com os resultados aparecendo na mesma lista das notas emitidas.

**Architecture:** Mesma arquitetura das fases anteriores (`NfeMarketApi` → `MarketplaceSession` → `MarketplaceRepository` → `*Controller` → `*View`). Empresas vinculadas é um parâmetro a mais nas chamadas já existentes de Pendentes (`todasEmpresas`) e um campo a mais no corpo de `/aprovacao`/`/aprovacao/lote` (`cnpj` do pedido, quando é de uma vinculada) — não cria tela nova. Troca/Reversa cria um modelo novo (`TrocaEnvio`), mescla com `NotaEmitida` numa lista única ordenada por data (`ItemEmitido`) dentro de `EmitidasController`, e adiciona um fluxo de geração de etiqueta (formulário + espera assíncrona de até 60s quando os Correios não devolvem o PDF na hora) acessível por dois botões fixos na aba Emitidas.

**Tech Stack:** Flutter, `dio`, `provider` — mesmas dependências já usadas no app. Busca de CEP via ViaCEP (`https://viacep.com.br`), chamada direta do app (sem passar pelo NFE_MARKET), igual a web faz hoje.

**Spec:** Não há doc de spec dedicado; os contratos vêm de um levantamento desta sessão lendo `NFE_MARKET/portal/assets/views/Aprovacao.js`, `NFE_MARKET/portal/assets/views/Trocas.js`, `NFE_MARKET/src/api/routes/portal.js` e `NFE_MARKET/src/marketplaces/correios/shipping.js`. Ver memória `project_marketplace_parte_b` para o histórico da Fase 1 e as convenções já estabelecidas no app (`CargaEstado`, `_geracao`, `MarketplaceSession.chamar`, chaves JSON por endpoint).

## Global Constraints

- Toda chamada ao NFE_MARKET passa por `MarketplaceSession.chamar` — exceção única e deliberada: a busca de CEP, que vai direto no ViaCEP (API pública, sem autenticação, sem relação com a sessão NFE_MARKET).
- Convenção de chaves JSON por endpoint, como já estabelecido: `/trocas`, `/trocas/envios-busca` devolvem colunas Oracle cruas em `UPPERCASE`; `/empresas-vinculadas` devolve `camelCase` (`cnpj`, `razaoSocial`, `fantasia`); `/pedidos` com `todasEmpresas=1` anota `empresa_cnpj`/`empresa_nome` em `snake_case` minúsculo, igual ao resto desse endpoint.
- As validações de peso (≤30kg) e medidas (≤105cm) do formulário de troca/reversa **não existem no backend** — só no front web. O app precisa impor as duas por conta própria.
- `POST /trocas/etiqueta-reversa-vinculada` **nunca** devolve 202/pendente (sempre 200 PDF ou erro) — não implementar espera/polling para esse endpoint. Os outros dois (`/trocas/etiqueta`, `/trocas/etiqueta-reversa`) podem devolver 202 com `idTroca`, exigindo espera de até 10 tentativas de 6s (60s).
- O campo `servico_id` escolhido na UI de reversa vinculada é descartado pelo backend hoje (limitação documentada no levantamento) — a tela deixa escolher porque a web também deixa, mas isso não é um bug do app: é um gap do backend, fora de escopo consertar aqui.
- `GET /trocas` não é paginado nem aceita filtro de período/marketplace/busca — sempre os últimos 50 registros. Ele é recarregado junto de `EmitidasController.carregar()`, mas nunca em `carregarMais()`, `mudarMarketplace()` ou `mudarBusca()` isolados (essas continuam paginando só `notas`).
- "Ver empresas vinculadas" nunca troca de sessão/token — é só um parâmetro a mais nas chamadas existentes. Não confundir com nem reaproveitar o mecanismo de troca de filial (`AuthDestino`) já existente no app.

## Review Focus

- **Peso/medida fora do limite dos Correios:** o app precisa bloquear o envio (não só avisar) quando peso > 30kg ou qualquer medida > 105cm, já que o backend aceita sem reclamar e o erro só apareceria depois, vindo cru dos Correios.
- **Reversa vinculada com PDF perdido:** o PATCH nos Correios já é uma ação real (atualiza a logística reversa de uma pré-postagem existente) antes do PDF ser baixado; se o download falhar depois do PATCH ter sido aplicado, o app não pode deixar parecer que "nada aconteceu" — precisa de uma mensagem que deixe claro que a etiqueta pode ter sido processada e sugerir tentar de novo (idempotente do lado dos Correios).
- **Espera de etiqueta esgotada (60s):** se as 10 tentativas de 6s se esgotarem sem o PDF ficar pronto, a tela não pode travar nem perder o `idTroca` — precisa guardar a troca na lista mesclada (ela já existe em `GET /trocas` com `STATUS='AGUARDANDO'`) para o usuário tentar baixar de novo depois pelo card, igual a web faz.
- **CNPJ vinculado removido no meio da sessão:** se `POST /aprovacao`/`POST /aprovacao/lote` devolver 403 "CNPJ não vinculado à empresa logada" (vínculo desfeito por outra sessão enquanto a tela estava aberta), a mensagem de erro não pode ser o genérico de servidor — precisa dizer que o vínculo não existe mais.
- **ViaCEP fora do ar ou CEP inexistente:** a busca de CEP falha silenciosamente na web (try/catch vazio) — o app deve fazer o mesmo (nunca travar o formulário nem apagar o que a pessoa já digitou), mas sem mascarar erros de rede genéricos como se fossem "CEP não encontrado".

---

### Task 1: Empresas vinculadas — modelo e repositório

**Files:**
- Modify: `APP/lib/features/marketplace/data/models.dart`
- Modify: `APP/lib/features/marketplace/data/marketplace_repository.dart`
- Test: `APP/test/features/marketplace/models_test.dart`, `APP/test/features/marketplace/repository_test.dart`

**Interfaces:**
- Produces:
  - `class EmpresaVinculada` com `cnpj` (`String`), `razaoSocial` (`String?`), `fantasia` (`String?`); getter `String get nome` (fantasia não-vazio, senão razaoSocial, senão cnpj). `fromJson` lê chaves camelCase (`cnpj`, `razaoSocial`, `fantasia`).
  - `Pedido` ganha `empresaCnpj` (`String?`) e `empresaNome` (`String?`), lidos de `j['empresa_cnpj']`/`j['empresa_nome']`.
  - `MarketplaceRepository.empresasVinculadas(String cnpj) → Future<List<EmpresaVinculada>>` — `GET /empresas-vinculadas`, lê a lista da chave `empresas`.
  - `MarketplaceRepository.pendentes(...)` ganha o parâmetro `{bool todasEmpresas = false}`, mandando `'todasEmpresas': 1` na query só quando `true`.
  - `MarketplaceRepository.decidir(...)` manda `'cnpj': p.empresaCnpj` no corpo quando `p.empresaCnpj != null`.
  - `MarketplaceRepository.aprovarLote(...)` manda `'cnpj': p.empresaCnpj` em cada item da lista `itens` quando presente.
  - `NfeMarketErro` ganha o valor `vinculoRevogado` (mensagem: `'O vínculo com essa empresa não existe mais.'`); `NfeMarketApi.requisitar` trata `status == 403` lançando `NfeMarketException.de(NfeMarketErro.vinculoRevogado)` (cobre o 403 `'CNPJ não vinculado à empresa logada.'` que `POST /aprovacao`/`POST /aprovacao/lote` devolvem quando o vínculo foi desfeito por outra sessão enquanto a tela estava aberta — Review Focus).

- [ ] **Step 1: Escrever o teste do modelo**
```dart
test('EmpresaVinculada usa fantasia, senão razao social, senão o cnpj', () {
  expect(EmpresaVinculada.fromJson({'cnpj': '1', 'razaoSocial': 'A LTDA', 'fantasia': 'Loja A'}).nome, 'Loja A');
  expect(EmpresaVinculada.fromJson({'cnpj': '1', 'razaoSocial': 'A LTDA', 'fantasia': null}).nome, 'A LTDA');
  expect(EmpresaVinculada.fromJson({'cnpj': '1'}).nome, '1');
});

test('Pedido lê empresa_cnpj/empresa_nome quando vem de uma vinculada', () {
  final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1,
    'empresa_cnpj': '22222222000122', 'empresa_nome': 'Outra Loja'});
  expect(p.empresaCnpj, '22222222000122');
  expect(p.empresaNome, 'Outra Loja');
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/models_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `EmpresaVinculada` e os dois campos novos de `Pedido`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Escrever os testes do repositório**
```dart
test('empresasVinculadas', () async {
  final (repo, a) = montar((r) => respJson(200, {'empresas': [{'cnpj': '2', 'razaoSocial': 'B', 'fantasia': null}]}));
  final lista = await repo.empresasVinculadas(cnpj);
  expect(a.chamadas.last.path, endsWith('/empresas-vinculadas'));
  expect(lista.single.cnpj, '2');
});

test('pendentes manda todasEmpresas só quando true', () async {
  final (repo, a) = montar((r) => respJson(200, {'total': 0, 'pedidos': []}));
  await repo.pendentes(cnpj, todasEmpresas: true);
  expect(a.chamadas.last.queryParameters['todasEmpresas'], 1);
  await repo.pendentes(cnpj);
  expect(a.chamadas.last.queryParameters.containsKey('todasEmpresas'), isFalse);
});

test('decidir e aprovarLote mandam cnpj da empresa vinculada no corpo', () async {
  final (repo, a) = montar((r) => respJson(200, {'ok': true}));
  final p = Pedido.fromJson({'id': '9', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1, 'empresa_cnpj': '22222222000122'});
  await repo.decidir(cnpj, p, aprovar: true);
  expect(a.chamadas.last.data, {'marketplace': 'SHOPEE', 'idPedido': '9', 'aprovado': 'APROVADO', 'cnpj': '22222222000122'});
  await repo.aprovarLote(cnpj, [p]);
  expect(a.chamadas.last.data, {
    'itens': [{'marketplace': 'SHOPEE', 'idPedido': '9', 'cnpj': '22222222000122'}],
    'aprovado': 'APROVADO',
  });
});

test('403 vira mensagem especifica de vinculo desfeito', () async {
  final (repo, a) = montar((r) => respJson(403, {'error': 'CNPJ não vinculado à empresa logada.'}));
  final p = Pedido.fromJson({'id': '9', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1, 'empresa_cnpj': '22222222000122'});
  await expectLater(
    repo.decidir(cnpj, p, aprovar: true),
    throwsA(isA<NfeMarketException>().having((e) => e.tipo, 'tipo', NfeMarketErro.vinculoRevogado)),
  );
});
```
- [ ] **Step 6:** Rodar `flutter test APP/test/features/marketplace/repository_test.dart` — esperado: FAIL.
- [ ] **Step 7:** Implementar as mudanças no repositório, incluindo o novo `NfeMarketErro.vinculoRevogado` e o tratamento do status 403 em `NfeMarketApi.requisitar`.
- [ ] **Step 8:** Rodar o teste — esperado: PASS.
- [ ] **Step 9:** Commit:
```bash
git add APP/lib/features/marketplace/data APP/test/features/marketplace/models_test.dart APP/test/features/marketplace/repository_test.dart
git commit -m "feat(marketplace): modelo e repositorio de empresas vinculadas"
```

---

### Task 2: Empresas vinculadas — controller

**Files:**
- Modify: `APP/lib/features/marketplace/state/pendentes_controller.dart`
- Test: `APP/test/features/marketplace/controllers_test.dart`

**Interfaces:**
- Consumes: `MarketplaceRepository.empresasVinculadas`/`pendentes(todasEmpresas:)` (Task 1).
- Produces em `PendentesController`: `vinculadas` (`List<EmpresaVinculada>`), `verTodasEmpresas` (`bool`, default `true`); método `Future<void> alternarTodasEmpresas(bool v)` (recarrega do zero). `carregar()` busca `vinculadas` só na primeira vez (campo privado `_vinculadasCarregadas`) e passa `todasEmpresas: verTodasEmpresas && vinculadas.isNotEmpty` para `repo.pendentes`.

- [ ] **Step 1: Escrever os testes**
```dart
test('carrega vinculadas uma vez e manda todasEmpresas quando ligado', () async {
  final r = FakeRepo()..paginas = [pg(['1'])]..vinculadas = [EmpresaVinculada(cnpj: '2')];
  final c = PendentesController(r, '1');
  await c.carregar();
  expect(c.vinculadas.single.cnpj, '2');
  expect(r.ultimoTodasEmpresas, isTrue);
  await c.carregar();
  expect(r.chamadasVinculadas, 1); // não busca de novo
});

test('alternarTodasEmpresas desliga e recarrega sem o parametro', () async {
  final r = FakeRepo()..paginas = [pg(['1']), pg(['1'])]..vinculadas = [EmpresaVinculada(cnpj: '2')];
  final c = PendentesController(r, '1');
  await c.carregar();
  await c.alternarTodasEmpresas(false);
  expect(c.verTodasEmpresas, isFalse);
  expect(r.ultimoTodasEmpresas, isFalse);
});

test('sem vinculadas, nunca manda todasEmpresas mesmo com verTodasEmpresas true', () async {
  final r = FakeRepo()..paginas = [pg(['1'])];
  final c = PendentesController(r, '1');
  await c.carregar();
  expect(r.ultimoTodasEmpresas, isFalse);
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/controllers_test.dart` — esperado: FAIL (adicionar antes `vinculadas`/`ultimoTodasEmpresas`/`chamadasVinculadas` ao `FakeRepo`, com overrides de `empresasVinculadas`/`pendentes` capturando o parâmetro).
- [ ] **Step 3:** Implementar os campos/método em `PendentesController`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/state/pendentes_controller.dart APP/test/features/marketplace/controllers_test.dart
git commit -m "feat(marketplace): controller de pendentes passa a conhecer empresas vinculadas"
```

---

### Task 3: Empresas vinculadas — UI

**Files:**
- Modify: `APP/lib/features/marketplace/ui/marketplace_screen.dart` (switch de "ver todas" no cabeçalho da aba Pendentes)
- Modify: `APP/lib/features/marketplace/ui/widgets/pedido_card.dart` (selo com o nome da empresa)
- Test: `APP/test/features/marketplace/widgets_test.dart`

- [ ] **Step 1: Escrever o teste de widget:** `PedidoCard` com `pedido.empresaNome` não nulo mostra esse texto; sem ele, não mostra nada extra. `MarketplaceScreen` na aba Pendentes com `vinculadas` não-vazio mostra um switch/checkbox "Ver pedidos das empresas vinculadas juntos"; com `vinculadas` vazio, não mostra nada.
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar: em `PedidoCard`, um selo pequeno (texto discreto, estilo `MkTexto.secundario`, reaproveitando o padrão visual já usado no card) com `pedido.empresaNome` logo abaixo da fileira do `MarketplacePill`/`#id`, só quando não nulo. Em `marketplace_screen.dart`, um `Switch`/`CheckboxListTile` compacto no cabeçalho da aba Pendentes (só quando `_pendentes.vinculadas.isNotEmpty`), ligado a `alternarTodasEmpresas`. Aplicar a skill `frontend-design` para o posicionamento exato, mantendo os tokens já usados no Marketplace.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Rodar `flutter test APP/test/features/marketplace/` inteiro — esperado: tudo PASS.
- [ ] **Step 6:** Commit:
```bash
git add APP/lib/features/marketplace/ui APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): ver pedidos das empresas vinculadas juntos, na aba pendentes"
```

---

### Task 4: Troca/Reversa — modelos de leitura e repositório

**Files:**
- Modify: `APP/lib/features/marketplace/data/models.dart`
- Modify: `APP/lib/features/marketplace/data/marketplace_repository.dart`
- Test: `APP/test/features/marketplace/models_test.dart`, `APP/test/features/marketplace/repository_test.dart`

**Interfaces:**
- Produces:
  - `class TrocaEnvio` com `id` (`int`), `nomeCliente` (`String`), `cep`/`cidade`/`uf` (`String?`), `servico` (`String?`), `valorFrete` (`double?`), `codRastreio` (`String?`), `observacao` (`String?`), `status` (`String`), `criadoEm` (`DateTime?`); getters `bool get gerada => status == 'GERADO'` e `bool get reversa => RegExp('revers', caseSensitive: false).hasMatch(servico ?? '')`. `fromJson` lê colunas `UPPERCASE` (`ID`, `NOME_CLIENTE`, `CEP`, `CIDADE`, `UF`, `SERVICO`, `VALOR_FRETE`, `COD_RASTREIO`, `OBSERVACAO`, `STATUS`, `DT_CRIACAO`).
  - `class EnvioParaReversa` com `idEnvio` (`int`), `codRastreio` (`String?`), `servico` (`String?`), `criadoEm` (`DateTime?`), `nnf` (`String?`), `destinatario` (`String?`). `fromJson` lê `ID_ENVIO`, `COD_RASTREIO`, `SERVICO`, `DT_CRIACAO`, `NNF_B08`, `XNOME_E04`.
  - `sealed class ItemEmitido { DateTime? get data; }`, com `ItemNota(NotaEmitida nota)` (`data => nota.emissao`) e `ItemTroca(TrocaEnvio troca)` (`data => troca.criadoEm`).
  - `MarketplaceRepository.trocas(String cnpj) → Future<List<TrocaEnvio>>` — `GET /trocas`, lê a chave `trocas`.
  - `MarketplaceRepository.buscarEnviosParaReversa(String cnpj, String busca) → Future<List<EnvioParaReversa>>` — `GET /trocas/envios-busca` com query `{'busca': busca}`, lê a chave `envios`.

- [ ] **Step 1: Escrever os testes do modelo**
```dart
test('TrocaEnvio distingue reversa de troca normal pelo texto do servico', () {
  final normal = TrocaEnvio.fromJson({'ID': 1, 'NOME_CLIENTE': 'Ana', 'SERVICO': 'Correios PAC', 'STATUS': 'GERADO'});
  final reversa = TrocaEnvio.fromJson({'ID': 2, 'NOME_CLIENTE': 'Bia', 'SERVICO': 'PAC Reverso', 'STATUS': 'AGUARDANDO'});
  expect(normal.reversa, isFalse);
  expect(normal.gerada, isTrue);
  expect(reversa.reversa, isTrue);
  expect(reversa.gerada, isFalse);
});

test('EnvioParaReversa le colunas do join com NFE_IDENTIF_V/NFE_DEST_V', () {
  final e = EnvioParaReversa.fromJson({'ID_ENVIO': 5, 'COD_RASTREIO': 'AB123', 'SERVICO': 'Correios SEDEX', 'NNF_B08': '447', 'XNOME_E04': 'Carlos'});
  expect(e.idEnvio, 5);
  expect(e.destinatario, 'Carlos');
});

test('ItemEmitido.data vem da nota ou da troca', () {
  final nota = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'DHEMI': '2026-11-01T10:00:00'});
  final troca = TrocaEnvio.fromJson({'ID': 2, 'NOME_CLIENTE': 'Ana', 'STATUS': 'GERADO', 'DT_CRIACAO': '2026-11-02T10:00:00'});
  expect(ItemNota(nota).data, nota.emissao);
  expect(ItemTroca(troca).data, troca.criadoEm);
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/models_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `TrocaEnvio`, `EnvioParaReversa` e `ItemEmitido`/`ItemNota`/`ItemTroca` em `models.dart`, reusando os helpers `_i`/`_s`/`_d`/`_dt` já existentes no arquivo.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5: Escrever os testes do repositório**
```dart
test('trocas', () async {
  final (repo, a) = montar((r) => respJson(200, {'trocas': [{'ID': 1, 'NOME_CLIENTE': 'Ana', 'STATUS': 'GERADO'}]}));
  final lista = await repo.trocas(cnpj);
  expect(a.chamadas.last.path, endsWith('/trocas'));
  expect(lista.single.id, 1);
});

test('buscarEnviosParaReversa manda a busca na query', () async {
  final (repo, a) = montar((r) => respJson(200, {'envios': [{'ID_ENVIO': 5, 'COD_RASTREIO': 'AB123'}]}));
  final lista = await repo.buscarEnviosParaReversa(cnpj, 'Carlos');
  expect(a.chamadas.last.path, endsWith('/trocas/envios-busca'));
  expect(a.chamadas.last.queryParameters, {'busca': 'Carlos'});
  expect(lista.single.idEnvio, 5);
});
```
- [ ] **Step 6:** Rodar o teste — esperado: FAIL.
- [ ] **Step 7:** Implementar os dois métodos no repositório.
- [ ] **Step 8:** Rodar o teste — esperado: PASS.
- [ ] **Step 9:** Commit:
```bash
git add APP/lib/features/marketplace/data APP/test/features/marketplace/models_test.dart APP/test/features/marketplace/repository_test.dart
git commit -m "feat(marketplace): modelos de troca/reversa e leitura do historico"
```

---

### Task 5: Troca/Reversa — geração de etiqueta e espera assíncrona

Cobre `POST /trocas/etiqueta`, `POST /trocas/etiqueta-reversa`, `POST /trocas/etiqueta-reversa-vinculada` e `GET /trocas/:id/etiqueta` (contratos no levantamento desta sessão sobre `portal.js:4693-4909` e `shipping.js`).

**Files:**
- Modify: `APP/lib/features/marketplace/data/marketplace_repository.dart`
- Test: `APP/test/features/marketplace/repository_test.dart`

**Interfaces:**
- Produces:
  - `MarketplaceRepository.etiquetaTroca(String cnpj, int idTroca) → Future<Documento>` — `GET /trocas/$idTroca/etiqueta`, `ResponseType.bytes`; único tiro (sem espera), usado tanto pelo polling interno quanto por um retry manual futuro (Task 7).
  - `MarketplaceRepository.aguardarEtiquetaTroca(String cnpj, int idTroca, {int tentativas = 10, Duration intervalo = const Duration(seconds: 6), Future<void> Function(Duration)? esperar}) → Future<Documento>` — chama `etiquetaTroca` até `tentativas` vezes, esperando `intervalo` entre elas (via `esperar ?? Future.delayed`, parâmetro só pra testar sem esperar de verdade); relança a última `NfeMarketException` se esgotar.
  - `MarketplaceRepository.gerarEtiquetaTroca(String cnpj, {required Map<String,dynamic> destinatario, required Map<String,num> pacote, String? observacao}) → Future<Documento>` — `POST /trocas/etiqueta`, `ResponseType.bytes`, timeout 60s; se a resposta vier com `content-type` `application/pdf`, devolve o `Documento` na hora (lendo `X-Cod-Rastreio` do header, se quiser expor); se vier `application/json` com `pendente: true` e `idTroca`, chama `aguardarEtiquetaTroca` e devolve o resultado dela.
  - `MarketplaceRepository.gerarEtiquetaReversaAvulsa(String cnpj, {required Map<String,dynamic> remetente, required Map<String,num> pacote, String? observacao}) → Future<Documento>` — mesmo padrão de `gerarEtiquetaTroca`, em `POST /trocas/etiqueta-reversa`.
  - `MarketplaceRepository.gerarEtiquetaReversaVinculada(String cnpj, {required int idEnvio, required String servicoId}) → Future<Documento>` — `POST /trocas/etiqueta-reversa-vinculada` com body `{idEnvio, servico_id: servicoId}`; **nunca** chama `aguardarEtiquetaTroca` (esse endpoint não devolve 202, conforme Global Constraints).

- [ ] **Step 1: Escrever os testes**
```dart
test('etiquetaTroca busca o pdf de uma troca existente', () async {
  final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
  final d = await repo.etiquetaTroca(cnpj, 7);
  expect(a.chamadas.last.path, endsWith('/trocas/7/etiqueta'));
  expect(d.nomeArquivo, isNotEmpty);
});

test('aguardarEtiquetaTroca tenta de novo até funcionar, sem esperar de verdade no teste', () async {
  var chamadas = 0;
  final (repo, a) = montar((r) {
    chamadas++;
    return chamadas < 3 ? respJson(500, {'error': 'ainda processando'}) : respBytes(200, [37, 80, 68, 70], 'application/pdf');
  });
  final d = await repo.aguardarEtiquetaTroca(cnpj, 7, esperar: (_) async {});
  expect(chamadas, 3);
  expect(d.bytes, isNotEmpty);
});

test('aguardarEtiquetaTroca esgota as tentativas e relança o erro', () async {
  final (repo, a) = montar((r) => respJson(500, {'error': 'nunca fica pronta'}));
  await expectLater(
    repo.aguardarEtiquetaTroca(cnpj, 7, tentativas: 2, esperar: (_) async {}),
    throwsA(isA<NfeMarketException>()),
  );
});

test('gerarEtiquetaTroca: pdf direto não aciona espera', () async {
  final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
  await repo.gerarEtiquetaTroca(cnpj, destinatario: {'nome': 'Ana', 'cep': '01001000'}, pacote: {'altura': 10, 'largura': 10, 'comprimento': 10});
  expect(a.chamadas.last.path, endsWith('/trocas/etiqueta'));
});

test('gerarEtiquetaTroca: pendente aciona aguardarEtiquetaTroca', () async {
  var chamadas = 0;
  final (repo, a) = montar((r) {
    chamadas++;
    if (r.path.endsWith('/trocas/etiqueta')) {
      return ResponseBody.fromString(jsonEncode({'error': 'pendente', 'idTroca': 9, 'pendente': true}), 200,
          headers: {Headers.contentTypeHeader: ['application/json']});
    }
    return respBytes(200, [37, 80, 68, 70], 'application/pdf');
  });
  final d = await repo.gerarEtiquetaTroca(cnpj, destinatario: {'nome': 'Ana', 'cep': '01001000'}, pacote: {'altura': 10, 'largura': 10, 'comprimento': 10});
  expect(d.bytes, isNotEmpty);
  expect(chamadas, greaterThan(1));
});

test('gerarEtiquetaReversaVinculada manda idEnvio e servico_id, nunca espera', () async {
  final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
  await repo.gerarEtiquetaReversaVinculada(cnpj, idEnvio: 5, servicoId: '03301');
  expect(a.chamadas.last.path, endsWith('/trocas/etiqueta-reversa-vinculada'));
  expect(a.chamadas.last.data, {'idEnvio': 5, 'servico_id': '03301'});
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/repository_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar os 5 métodos. Para distinguir PDF de JSON na resposta, ler `r.headers.value('content-type')`; para decodificar o corpo JSON de uma resposta pedida com `ResponseType.bytes`, escrever um helper privado `_jsonDeBytes(List<int>? bytes)` no próprio arquivo (mesma necessidade que `NfeMarketApi._corpoDeErro` já resolve, mas privada à classe — duplicar as ~6 linhas é mais simples que expor API interna de outra classe).
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/data/marketplace_repository.dart APP/test/features/marketplace/repository_test.dart
git commit -m "feat(marketplace): geracao de etiqueta de troca e reversa, com espera do pdf"
```

---

### Task 6: Troca/Reversa — mesclar na lista de Emitidas

**Files:**
- Modify: `APP/lib/features/marketplace/state/emitidas_controller.dart`
- Test: `APP/test/features/marketplace/controllers_test.dart`

**Interfaces:**
- Consumes: `MarketplaceRepository.trocas` (Task 4); `ItemEmitido`/`ItemNota`/`ItemTroca` (Task 4).
- Produces em `EmitidasController`: campo `trocas` (`List<TrocaEnvio>`); getter `List<ItemEmitido> get itens` — concatena `notas.map(ItemNota.new)` e `trocas.map(ItemTroca.new)`, ordenado por `data` desc (nulos por último). `carregar()` busca `notas` (via `repo.emitidas`) e `trocas` (via `repo.trocas`) em paralelo (`Future.wait`); `carregarMais()`/`mudarMarketplace()`/`mudarBusca()` continuam mexendo só em `notas` (não tocam `trocas`).

- [ ] **Step 1: Escrever os testes**
```dart
test('itens mescla notas e trocas ordenado por data, mais recente primeiro', () async {
  final r = FakeRepo()
    ..notas = [nt(1)..da/*nota com DHEMI 2026-11-01*/]
    ..trocasFake = [troca(2, dataIso: '2026-11-03T00:00:00')];
  final c = EmitidasController(r, '1');
  await c.carregar();
  expect(c.itens.first, isA<ItemTroca>());
  expect(c.itens.last, isA<ItemNota>());
});

test('carregarMais não refaz a busca de trocas', () async {
  final r = FakeRepo()..paginasEmitidas = [pge([1], total: 2), pge([2], total: 2)]..trocasFake = [troca(9)];
  final c = EmitidasController(r, '1');
  await c.carregar();
  final chamadasAntes = r.chamadasTrocas;
  await c.carregarMais();
  expect(r.chamadasTrocas, chamadasAntes); // não incrementou
  expect(c.trocas.single.id, 9); // ainda lá, intacta
});
```
(Ajustar `FakeRepo` com `trocasFake`/`chamadasTrocas` e override de `trocas()`; usar um helper `troca(int id, {String? dataIso, String status = 'GERADO'})` análogo a `nt()`/`ped()` já existentes em `controllers_test.dart`.)
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/controllers_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `trocas`/`itens` e o `Future.wait` em `carregar()`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/state/emitidas_controller.dart APP/test/features/marketplace/controllers_test.dart
git commit -m "feat(marketplace): mescla trocas e notas numa lista so em emitidas"
```

---

### Task 7: Troca/Reversa — `TrocaCard` e integração na lista mesclada

**Files:**
- Create: `APP/lib/features/marketplace/ui/widgets/troca_card.dart`
- Modify: `APP/lib/features/marketplace/ui/emitidas_view.dart`
- Test: `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Consumes: `TrocaEnvio`/`ItemEmitido` (Task 4); `EmitidasController.itens` (Task 6); `MarketplaceRepository.etiquetaTroca` (Task 5, para o retry manual).
- Produces: `TrocaCard` (props: `troca`, `onBaixar`) — mostra nome do cliente, código de rastreio, serviço, valor do frete (se houver), selo "Gerada"/"Aguardando rótulo"; quando `troca.reversa`, mostra o código de rastreio copiável (`Clipboard.setData`) e um botão secundário discreto "Baixar PDF (opcional)"; quando não é reversa, mostra só um botão primário "Baixar Etiqueta".

- [ ] **Step 1: Escrever o teste de widget:** `TrocaCard` com `reversa: false` mostra "Baixar Etiqueta" como botão primário e não mostra código copiável separado; com uma troca cujo `servico` contém "Reverso", mostra o código de rastreio e um botão secundário "Baixar PDF (opcional)", e tocar no ícone de copiar chama `Clipboard.setData` (verificável via `TestWidgetsFlutterBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler` no canal de clipboard, ou verificando que o toque não lança exceção e dispara um `SnackBar` de confirmação, o que for mais simples de testar no harness atual). Badge mostra "Gerada" quando `STATUS=GERADO`, "Aguardando rótulo" caso contrário.
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `TrocaCard`, espelhando a estrutura visual de `NotaCard` (mesmos tokens, `MarketplacePill` não se aplica aqui pois troca não tem marketplace — usar um rótulo fixo tipo "Troca"/"Reversa" no lugar do pill, ou omitir). Em `EmitidasView`, trocar `itemBuilder` pra iterar `c.itens` em vez de `c.notas`, usando um `switch` exaustivo (`ItemNota` → `NotaCard` como hoje, com seleção/toque longo; `ItemTroca` → `TrocaCard`, sem seleção) — a contagem de paginação (`total`, spinner de carregando mais) continua calculada sobre `c.notas.length`/`c.carregandoMais`, não sobre `c.itens.length`, já que só as notas paginam. Aplicar a skill `frontend-design` para o layout do `TrocaCard`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/ui/widgets/troca_card.dart APP/lib/features/marketplace/ui/emitidas_view.dart APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): card de troca/reversa na lista de emitidas"
```

---

### Task 8: Serviço de CEP (ViaCEP)

**Files:**
- Create: `APP/lib/features/marketplace/data/cep_service.dart`
- Test: `APP/test/features/marketplace/cep_service_test.dart`

**Interfaces:**
- Produces: `class Endereco { Endereco({required this.logradouro, this.complemento, required this.bairro, required this.cidade, required this.uf}); ... }`; `class CepService { CepService({Dio? dio}); Future<Endereco?> buscar(String cep); }` — `GET https://viacep.com.br/ws/$cepSoDigitos/json/`; devolve `null` em qualquer falha (CEP com formato inválido, erro de rede, timeout, ou resposta com `{"erro": true}`) — nunca lança exceção, espelhando o try/catch vazio da web.

- [ ] **Step 1: Escrever os testes**
```dart
test('buscar devolve o endereco quando o cep existe', () async {
  final a = FakeAdapter((r) => respJson(200, {'logradouro': 'Praça da Sé', 'bairro': 'Sé', 'localidade': 'São Paulo', 'uf': 'SP', 'complemento': ''}));
  final servico = CepService(dio: Dio()..httpClientAdapter = a);
  final e = await servico.buscar('01001-000');
  expect(e!.cidade, 'São Paulo');
  expect(a.chamadas.single.path, contains('01001000'));
});

test('buscar devolve null quando o cep nao existe ou a api falha', () async {
  final servico1 = CepService(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(200, {'erro': true})));
  expect(await servico1.buscar('00000000'), isNull);
  final servico2 = CepService(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(500, {})));
  expect(await servico2.buscar('01001000'), isNull);
});
```
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/cep_service_test.dart` — esperado: FAIL (arquivo inexistente).
- [ ] **Step 3:** Implementar `CepService`/`Endereco`.
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/data/cep_service.dart APP/test/features/marketplace/cep_service_test.dart
git commit -m "feat(marketplace): busca de endereco por cep via viacep"
```

---

### Task 9: Formulário de Troca / Reversa Avulsa (sheet compartilhada)

**Files:**
- Create: `APP/lib/features/marketplace/ui/sheets/troca_sheet.dart`
- Test: `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Consumes: `CepService` (Task 8); `MarketplaceRepository.gerarEtiquetaTroca`/`gerarEtiquetaReversaAvulsa` (Task 5); `compartilharDocumento` (existente).
- Produces: `Future<void> abrirTrocaSheet(BuildContext context, EmitidasController controller, {required bool modoReversa})`; `TrocaSheet` (StatefulWidget, props `controller`, `modoReversa`) — formulário com `nome`, `cpfCnpj` (obrigatório só quando `modoReversa`), `email` (idem), `cep` (com busca automática via `CepService` ao perder o foco, preenchendo `logradouro`/`bairro`/`cidade`/`uf`, e preenchendo `complemento` só se estiver vazio — nunca `numero`), `numero`, `complemento`, `bairro`, `cidade`, `uf`, `peso` (opcional), `altura`/`largura`/`comprimento` (obrigatórios), `observacao` (opcional). Botão "Gerar etiqueta" valida localmente (nome+cep obrigatórios; se `modoReversa`, cpfCnpj+email obrigatórios; peso ≤30 quando informado; altura/largura/comprimento ≤105) antes de chamar o repositório; em sucesso, compartilha o PDF e fecha a sheet; em erro, mostra a mensagem (mesmo padrão de `_SaidaPacote`/`PacoteSheet`: captura em `try/catch`, nunca deixa o spinner preso).

- [ ] **Step 1: Escrever os testes de widget:** abrir em modo troca normal não exige cpfCnpj/email; abrir em modo reversa exige os dois (mostra erro inline/snackbar e não chama o repositório se faltarem); preencher um peso de 35 ou uma altura de 110 bloqueia o envio com uma mensagem especificando o limite; preencher os campos válidos e confirmar chama `gerarEtiquetaTroca` (ou `gerarEtiquetaReversaAvulsa`, no modo reversa) com os campos esperados, compartilha o documento resultante e fecha a sheet; um `CepService` que devolve `null` (CEP não encontrado ou falha de rede) não trava a sheet nem apaga o que já foi digitado nos outros campos — o formulário continua preenchível e o botão de confirmar continua funcionando normalmente (Review Focus).
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `TrocaSheet`, seguindo o padrão visual de `PacoteSheet` (`SingleChildScrollView` + `MediaQuery.viewInsetsOf` pro teclado, `SheetCabecalho`, `TextField`s com o mesmo estilo). Aplicar a skill `frontend-design` para o layout do formulário (é o maior formulário do Marketplace até aqui — pensar em agrupamento visual claro entre "destinatário/remetente" e "pacote").
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/ui/sheets/troca_sheet.dart APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): formulario de etiqueta de troca e reversa avulsa"
```

---

### Task 10: Fluxo de Reversa Vinculada (busca de envio + confirmação)

**Files:**
- Create: `APP/lib/features/marketplace/ui/sheets/reversa_vinculada_sheet.dart`
- Test: `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Consumes: `MarketplaceRepository.buscarEnviosParaReversa`/`gerarEtiquetaReversaVinculada` (Tasks 4-5).
- Produces: `Future<void> abrirReversaVinculadaSheet(BuildContext context, EmitidasController controller)`; `ReversaVinculadaSheet` — campo de busca (debounce 400ms, mínimo 2 caracteres) listando `EnvioParaReversa` (nome do destinatário, NNF, código de rastreio, serviço); ao tocar num resultado, mostra o seletor de serviço reverso (PAC `03301` / SEDEX `03247`, PAC como padrão) e um botão "Confirmar". Em sucesso, compartilha o PDF e fecha; em erro, mostra a mensagem sem fechar a sheet (mesmo padrão de try/catch da Task 9) — **e, se o erro vier depois de já ter confirmado**, a mensagem deixa claro que a coleta reversa pode já ter sido registrada nos Correios e sugere tentar de novo (Review Focus #2).

- [ ] **Step 1: Escrever os testes de widget:** digitar menos de 2 caracteres não busca; digitar 2+ caracteres e esperar o debounce chama `buscarEnviosParaReversa` e lista os resultados; escolher um resultado e confirmar chama `gerarEtiquetaReversaVinculada` com `idEnvio` e o `servico_id` selecionado, compartilha o documento e fecha a sheet; uma falha do repositório mostra a mensagem de aviso descrita acima sem fechar a sheet.
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `ReversaVinculadaSheet`. Aplicar a skill `frontend-design` para o layout de busca+lista+confirmação (três passos numa sheet só).
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Commit:
```bash
git add APP/lib/features/marketplace/ui/sheets/reversa_vinculada_sheet.dart APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): coleta reversa vinculada a um envio ja feito"
```

---

### Task 11: Entradas na tela — botões "Etiqueta de Troca" / "Coleta Reversa"

**Files:**
- Create: `APP/lib/features/marketplace/ui/sheets/escolher_modelo_reversa_sheet.dart`
- Modify: `APP/lib/features/marketplace/ui/emitidas_view.dart`
- Test: `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Consumes: `abrirTrocaSheet` (Task 9), `abrirReversaVinculadaSheet` (Task 10).
- Produces: `Future<bool?> escolherModeloReversa(BuildContext context)` — sheet simples com 2 opções ("Reversa avulsa" / "Vincular a um envio já enviado"), devolve `true` pra avulsa, `false` pra vinculada, `null` se fechou sem escolher.

- [ ] **Step 1: Escrever o teste de widget:** com `c.selecionando == false`, a aba Emitidas mostra uma fileira fixa com os botões "🔄 Etiqueta de Troca" e "🔁 Coleta Reversa"; com `c.selecionando == true` (modo de seleção pra impressão em lote, da Fase 1), essa fileira some e dá lugar à `BarraSelecao` já existente — os dois nunca aparecem ao mesmo tempo. Tocar em "Etiqueta de Troca" abre a `TrocaSheet` com `modoReversa: false`. Tocar em "Coleta Reversa" abre o seletor de modelo; escolher "avulsa" abre `TrocaSheet(modoReversa: true)`; escolher "vincular a um envio" abre `ReversaVinculadaSheet`.
- [ ] **Step 2:** Rodar `flutter test APP/test/features/marketplace/widgets_test.dart` — esperado: FAIL.
- [ ] **Step 3:** Implementar `escolherModeloReversa` (sheet com 2 itens, no mesmo estilo de opção usada em `PacoteSheet`/`PeriodoChip`). Em `EmitidasView`, adicionar a fileira fixa de botões condicionada a `!c.selecionando`, no mesmo lugar onde `BarraSelecao` já é renderizada condicionalmente (mutuamente exclusivas). Aplicar a skill `frontend-design` para o estilo dos dois botões (consistente com os botões já existentes no Marketplace, sem introduzir um terceiro estilo de botão).
- [ ] **Step 4:** Rodar o teste — esperado: PASS.
- [ ] **Step 5:** Rodar `flutter test APP/test/features/marketplace/` inteiro — esperado: tudo PASS.
- [ ] **Step 6:** Commit:
```bash
git add APP/lib/features/marketplace/ui APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): botoes de etiqueta de troca e coleta reversa na aba emitidas"
```

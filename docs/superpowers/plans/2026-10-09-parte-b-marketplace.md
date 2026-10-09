# Parte B — Aba Marketplace — Plano de Implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Entregar a aba **Marketplace** no app Flutter: pedidos pendentes (aprovar, reprovar, aprovar em lote), notas emitidas (Etiqueta+DANFE 10x15, Só DANFE, XML, escolha PAC/SEDEX) e abertura direta pela notificação push — consumindo o NFE_MARKET.

**Architecture:** Feature isolada em `APP/lib/features/marketplace/` em camadas: `data/` (modelos, cliente HTTP Dio do NFE_MARKET, sessão com token por CNPJ, repositório), `state/` (controllers `ChangeNotifier`), `ui/` (telas e widgets) e `push/` (tradução do payload em destino). A navegação vinda de push passa por `core/nav/app_navigation.dart` (um `ChangeNotifier` global). Esta parte também corrige o mínimo de push que o Marketplace precisa (iOS desligado, Android 13, canal, toque). Tokens de cor em `core/theme/tokens.dart` (a Parte C expande).

**Tech Stack:** Flutter 3.24 / Dart 3.5, `provider`, `dio`, `flutter_secure_storage`, `share_plus`, `path_provider`, `firebase_messaging`, `flutter_local_notifications`, `flutter_test`. NFE_MARKET: Node 22 + `node:test`.

**Spec:** `docs/superpowers/specs/2026-10-09-dnotas-app-producao-marketplace-design.md` (§5 Parte B, §6 tokens)

## Global Constraints

- Textos de UI em **português do Brasil**.
- Base NFE_MARKET: `https://market.dnotas.com.br/portal`. Login: `POST /auth/login {cnpj, senha: cnpj.substring(0,6)}`; token Bearer de 8 h; em 401 refazer login **uma** vez.
- `401` com `"Empresa não cadastrada no sistema."` ou `"Empresa não encontrada."` → estado **indisponível**, nunca erro/crash.
- Pendentes: `GET /pedidos?nfe=pendente&aprovado=PENDENTE&page=N&limit=20&days=D` (D ∈ 7/15/30/90, padrão 30). Timeout 45 s.
- Emitidas: `GET /aprovacao/emitidas?days=D` (padrão 15). Em erro o backend devolve `{pedidos:[]}`.
- Ações: `POST /aprovacao {marketplace,idPedido,aprovado:'APROVADO'|'REPROVADO'}`; `POST /aprovacao/lote {itens:[{marketplace,idPedido}],aprovado:'APROVADO'}`.
- Documentos: `POST /notas/:id/documentos-envio {peso:0.333, altura:10, largura:20, comprimento:30, formato:'10x15', servico_id?}` (PDF); `GET /notas/:id/danfe-oficial` (PDF); `GET /notas/:id/xml` (XML). **Sempre enviar as dimensões.**
- Cotação: `GET /notas/:id/cotacao-frete?peso=0.333&altura=10&largura=20&comprimento=30` → `{cotacoes:[{servico_id,nome,preco,prazo_dias}]}`. 409 `{code:'SERVICO_INDEFINIDO', cotacoes}` em qualquer download abre o seletor.
- `:id` das notas é sempre o campo **`ID`** de `/aprovacao/emitidas` (= `idNfe` do push).
- `etiquetaStatus` ∈ `pronta | gerando | aguardando_servico | nao_iniciada`; desconhecido → `nao_iniciada`.
- Nomes: `SHOPEE→Shopee, MERCADOLIVRE→Mercado Livre, NUVEMSHOP→Nuvemshop, TIKTOK→TikTok Shop, SHEIN→Shein, TEMU→Temu, YAMPI→Yampi` (desconhecido: o próprio código).
- Device token: `POST /app/device-token {fcmToken, plataforma}` para **cada** CNPJ do cliente (cada um com seu token NFE_MARKET); `DELETE /app/device-token {fcmToken}` (com body) no logout.
- Push `data.tipo`: `aprovado`→Pendentes; `etiqueta_pronta`→Emitidas + destacar `idNfe` + abrir downloads; `escolher_servico`→Emitidas + abrir seletor PAC/SEDEX de `idNfe`; `lote_resumo`→Emitidas. Se `data.cnpj` diferir da filial atual, trocar a filial antes.
- Canal Android: `dnotas_notifications`, importância alta.
- Cores (tokens): bg `#0A0A0A`, surface `#141414`, surfaceRaised `#1C1C1C`, border `#262626`, textPrimary `#FFFFFF`, textSecondary `#8A8A8A`, action `#FFFFFF`/onAction `#0A0A0A`, success `#3DDC84`, danger `#FF5C5C`, warning `#F5B94A`. Raios: cartão 12, botão 10, pílula 999.
- Navegação inferior: 4 abas **Chat · Marketplace · Relatórios · Boletos**; Ajustes abre pelo avatar no AppBar.
- Sem polling. Atualização: abrir a aba, pull-to-refresh, push recebido.
- Nada de `print` novo; usar `debugPrint` só dentro de `if (kDebugMode)`.

## Review Focus

1. **NFE_MARKET devolve número como string** (`"valor":"189.90"`, Nuvemshop) ou campo nulo (`data`, `buyer_nome`, `aprovado` ausente) — parsing não pode lançar; teste na Task 2.
2. **Token expirado no meio do uso** (8 h): primeira chamada dá 401, relogin silencioso, repete uma vez; segundo 401 → erro amigável, sem loop — teste na Task 3.
3. **Aprovar sem rede / backend 500**: cartão volta para a lista e aparece aviso — teste na Task 5.
4. **Push chega com o app fechado e antes do login ser restaurado**: destino fica pendente e é aplicado quando a Home monta — teste na Task 8.
5. **Cliente com filiais e push de outra filial** (`data.cnpj` ≠ atual): troca a filial antes de abrir — teste na Task 8.

---

## Mapa de arquivos

| Arquivo | Responsabilidade |
|---|---|
| **NFE_MARKET** (`/Users/williammartins/Downloads/ERP_SISTEMAS/NFE_MARKET`, repositório próprio) | |
| `src/integrations/pushNotification.js` | incluir `cnpj` no `data` (função pura `montarMensagem`) |
| `src/nfe/etiquetaAutomaticaApp.js` | `servico: 'Shopee'` para pedidos Shopee |
| `src/api/routes/portal.js` (`/notas/:id/documentos-envio`) | 409 `SERVICO_INDEFINIDO` |
| `test/*.test.js` | `node --test` |
| **APP** | |
| `lib/core/theme/tokens.dart` | `DnColors`, `DnRadius`, `DnSpace` |
| `lib/core/nav/app_navigation.dart` | `AppNavigation` (aba atual + destino pendente vindo de push) |
| `lib/core/storage/key_value_store.dart` | interface + `SecureKeyValueStore` + `MemoryKeyValueStore` |
| `lib/features/marketplace/data/models.dart` | `Pedido`, `ItemPedido`, `PaginaPedidos`, `ErroMarketplace`, `NotaEmitida`, `EtiquetaStatus`, `Cotacao`, `DocumentoTipo`, `Documento` |
| `lib/features/marketplace/data/marketplace_nomes.dart` | `nomeMarketplace(codigo)` |
| `lib/features/marketplace/data/nfe_market_api.dart` | chamadas HTTP cruas + `NfeMarketException` |
| `lib/features/marketplace/data/marketplace_session.dart` | token por CNPJ, login silencioso, retry em 401 |
| `lib/features/marketplace/data/marketplace_repository.dart` | API de alto nível usada pelos controllers |
| `lib/features/marketplace/state/pendentes_controller.dart` | lista, paginação, aprovar/reprovar, seleção, lote |
| `lib/features/marketplace/state/emitidas_controller.dart` | lista, período, destaque, downloads |
| `lib/features/marketplace/push/marketplace_push.dart` | `destinoDoPush(data)` |
| `lib/features/marketplace/ui/*.dart` | telas e widgets |
| `lib/services/notification_service.dart` | iOS ligado, canal, background handler, toque → `AppNavigation` |
| `lib/screens/home_screen.dart` | 4 abas + avatar + escuta `AppNavigation` |
| `lib/main.dart` | providers novos, `onBackgroundMessage` |
| `android/app/src/main/AndroidManifest.xml` | `POST_NOTIFICATIONS` |
| `ios/Runner/Runner.entitlements` + `project.pbxproj` | `aps-environment` |
| `test/features/marketplace/**` | testes |

---

### Task 1: Ajustes no NFE_MARKET (409 nos documentos, `cnpj` no push, texto Shopee)

**Files (repo NFE_MARKET):**
- Modify: `src/integrations/pushNotification.js:111-136`, `src/nfe/etiquetaAutomaticaApp.js:116`, `src/api/routes/portal.js` (handler `POST /notas/:id/documentos-envio`, catch), `package.json` (script `test`)
- Create: `test/pushNotification.test.js`, `test/etiquetaAutomaticaApp.test.js`

**Interfaces:**
- Produces: `montarMensagem(cnpj, tokens, {titulo, corpo, dados}) → objeto multicast` exportado de `pushNotification.js`; push sempre com `data.cnpj`.

- [ ] **Step 1: Branch no NFE_MARKET**

```bash
cd /Users/williammartins/Downloads/ERP_SISTEMAS/NFE_MARKET && git checkout -b app-marketplace-ajustes && npm pkg set scripts.test="node --test test/"
```

- [ ] **Step 2: Testes que falham**

```js
// test/pushNotification.test.js
const test = require('node:test');
const assert = require('node:assert');
const { montarMensagem } = require('../src/integrations/pushNotification');

test('montarMensagem inclui cnpj no data e o canal do app', () => {
  const m = montarMensagem('38344607000161', ['t1'], { titulo: 'T', corpo: 'C', dados: { tipo: 'etiqueta_pronta', idNfe: '447' } });
  assert.deepStrictEqual(m.data, { tipo: 'etiqueta_pronta', idNfe: '447', cnpj: '38344607000161' });
  assert.deepStrictEqual(m.tokens, ['t1']);
  assert.strictEqual(m.android.notification.channelId, 'dnotas_notifications');
  assert.strictEqual(m.notification.title, 'T');
});
```

Para o Shopee: abrir `src/nfe/etiquetaAutomaticaApp.js` e localizar os pontos de injeção já existentes (`marketplaceDoNfeFn`, `gerarEtiquetaFn`, `buscarNnf` e a função que marca `AGUARDANDO_SERVICO`) — `grep -n "Fn\b\|_set\|module.exports" src/nfe/etiquetaAutomaticaApp.js`. Se houver setters de teste (`_set...`), usá-los; se não houver, adicionar **um** `_setDependencias({ marketplaceDoNfe, gerarEtiquetaRoteada, buscarNnf, marcarAguardandoServico })` exportado só para teste. Teste:

```js
// test/etiquetaAutomaticaApp.test.js
const test = require('node:test');
const assert = require('node:assert');
const mod = require('../src/nfe/etiquetaAutomaticaApp');

function preparar(marketplace) {
  mod._setDependencias({
    marketplaceDoNfe: async () => marketplace,
    gerarEtiquetaRoteada: async () => ({ buffer: Buffer.from(''), content_type: 'application/pdf' }),
    buscarNnf: async () => '447',
    marcarAguardandoServico: async () => {},
  });
}

test('Shopee pronta informa servico Shopee', async () => {
  preparar('SHOPEE');
  const r = await mod.tentarEtiquetaAutomatica('38344607000161', 447);
  assert.strictEqual(r.status, 'pronta');
  assert.strictEqual(r.servico, 'Shopee');
});

test('Nuvemshop pronta informa servico Correios', async () => {
  preparar('NUVEMSHOP');
  const r = await mod.tentarEtiquetaAutomatica('38344607000161', 447);
  assert.strictEqual(r.servico, 'Correios');
});
```

(Ajustar os nomes das chaves de `_setDependencias` aos nomes reais das variáveis do módulo.)

- [ ] **Step 3: Rodar e ver falhar** — `npm test` → FAIL (`montarMensagem is not a function`; `servico` = `'Correios'` para Shopee).

- [ ] **Step 4: Implementar**

`pushNotification.js`: extrair o objeto enviado para

```js
function montarMensagem(cnpj, tokens, { titulo, corpo, dados = {} }) {
  return {
    tokens,
    notification: { title: titulo, body: corpo },
    data: { ...dados, cnpj: String(cnpj) },
    android: { notification: { channelId: 'dnotas_notifications', priority: 'high' }, priority: 'high' },
    apns: { payload: { aps: { sound: 'default', alert: { title: titulo, body: corpo } } } },
  };
}
```
e em `enviarPush` usar `messaging.sendEachForMulticast(montarMensagem(cnpj, tokens, { titulo, corpo, dados }))`. Exportar `montarMensagem`.

`etiquetaAutomaticaApp.js:116`: `return { idNfe, status: 'pronta', servico: marketplace === 'SHOPEE' ? 'Shopee' : 'Correios', nnf };`

`portal.js` — no `catch` de `POST /notas/:id/documentos-envio`, antes do `res.status(500)`:

```js
    if (err.code === 'SERVICO_INDEFINIDO') {
      return res.status(409).json({ code: err.code, error: err.message, cotacoes: err.cotacoes });
    }
```

- [ ] **Step 5: Rodar** — `npm test` → PASS. Também `node -e "require('./src/api/routes/portal')"` não pode lançar.

- [ ] **Step 6: Commit (no repo NFE_MARKET)**

```bash
git add package.json src/integrations/pushNotification.js src/nfe/etiquetaAutomaticaApp.js src/api/routes/portal.js test/
git commit -m "feat(app): 409 em documentos-envio, cnpj no push e texto Shopee"
```

**Deploy:** não publicar; o responsável faz o deploy do NFE_MARKET depois de testar (registrar no relatório).

---

### Task 2: Base do app — tokens, armazenamento, modelos e nomes

**Files:**
- Modify: `APP/pubspec.yaml` (dependências)
- Create: `APP/lib/core/theme/tokens.dart`, `APP/lib/core/storage/key_value_store.dart`, `APP/lib/features/marketplace/data/models.dart`, `APP/lib/features/marketplace/data/marketplace_nomes.dart`, `APP/test/features/marketplace/models_test.dart`
- Fix: `APP/lib/screens/chat_list_screen.dart:6,188` (import de `new_chat_screen.dart` apagado — o projeto não compila)

**Interfaces:**
- Produces:
  - `class DnColors { static const bg, surface, surfaceRaised, border, textPrimary, textSecondary, action, onAction, success, danger, warning }`, `class DnRadius { static const card = 12.0, button = 10.0, pill = 999.0 }`, `class DnSpace { xs=4, sm=8, md=12, lg=16, xl=24, xxl=32 }`
  - `abstract class KeyValueStore { Future<String?> read(String k); Future<void> write(String k, String v); Future<void> delete(String k); }`, `SecureKeyValueStore`, `MemoryKeyValueStore`
  - `String nomeMarketplace(String codigo)`
  - Modelos (todos com `factory X.fromJson(Map<String, dynamic>)`):
    - `ItemPedido { String nome; String? sku; int qty; double preco; }`
    - `Pedido { String id; String marketplace; String comprador; DateTime? data; double valor; double frete; int itens; List<ItemPedido> itensDetalhe; String? aprovado; String get chave => '$marketplace|$id'; }` (`comprador` = `buyer_nome ?? buyer ?? ''`)
    - `ErroMarketplace { String marketplace; String mensagem; }`
    - `PaginaPedidos { int total; List<Pedido> pedidos; List<ErroMarketplace> erros; }`
    - `enum EtiquetaStatus { pronta, gerando, aguardandoServico, naoIniciada }` + `EtiquetaStatus etiquetaStatusDe(String? v)`
    - `NotaEmitida { int id; String numero; String serie; DateTime? emissao; String marketplace; String? idPedido; String destinatario; double valor; double? valorFrete; String? servico; DateTime? baixadoEm; EtiquetaStatus etiquetaStatus; }`
    - `Cotacao { String servicoId; String nome; double preco; int? prazoDias; }`
    - `enum DocumentoTipo { etiquetaDanfe, danfe, xml }`
    - `Documento { List<int> bytes; String nomeArquivo; String mimeType; }`

- [ ] **Step 1: Corrigir o build quebrado**

Em `lib/screens/chat_list_screen.dart`, remover o `import 'new_chat_screen.dart';` (linha 6) e o trecho que navega para `NewChatScreen` (linha ~188). Ler o contexto: se for um botão "nova conversa", trocar a navegação por chamada a `ApiService.createConversation` já existente com um `showDialog` de título simples **ou** remover o botão se não houver como criar conversa sem a tela. Preferir remover o botão e deixar `// nova conversa: tela removida no commit anterior` fora — **sem comentário**, só remover. Run: `cd APP && flutter analyze 2>&1 | grep -c " error "` → `0`.

- [ ] **Step 2: Dependências**

```bash
cd APP && flutter pub add flutter_secure_storage share_plus path_provider
```
Se o resolvedor recusar por causa do Flutter 3.24, fixar a maior versão compatível que ele sugerir. Run: `flutter pub get` sem erro.

- [ ] **Step 3: Teste dos modelos (falha)**

```dart
// APP/test/features/marketplace/models_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_nomes.dart';

void main() {
  test('Pedido aceita números como string e campos nulos', () {
    final p = Pedido.fromJson({
      'id': 2089948644, 'marketplace': 'NUVEMSHOP', 'buyer': 'joao', 'buyer_nome': null,
      'data': null, 'valor': '189.90', 'frete': null, 'itens': '2',
      'itens_detalhe': [{'nome': 'Camisa', 'sku': null, 'qty': '2', 'preco': 94.95}],
    });
    expect(p.id, '2089948644');
    expect(p.comprador, 'joao');
    expect(p.valor, 189.90);
    expect(p.frete, 0);
    expect(p.itens, 2);
    expect(p.itensDetalhe.single.qty, 2);
    expect(p.data, isNull);
    expect(p.aprovado, isNull);
    expect(p.chave, 'NUVEMSHOP|2089948644');
  });

  test('Pedido usa buyer_nome quando existe', () {
    final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'buyer': 'nick', 'buyer_nome': 'Maria', 'valor': 10, 'itens': 1, 'data': '2026-10-08T14:22:10.000Z'});
    expect(p.comprador, 'Maria');
    expect(p.data, DateTime.utc(2026, 10, 8, 14, 22, 10));
    expect(p.itensDetalhe, isEmpty);
  });

  test('PaginaPedidos lê erros por marketplace', () {
    final pg = PaginaPedidos.fromJson({'total': 3, 'pedidos': [], 'erros': [{'_erro': true, 'marketplace': 'SHOPEE', 'mensagem': 'timeout'}]});
    expect(pg.total, 3);
    expect(pg.erros.single.marketplace, 'SHOPEE');
  });

  test('NotaEmitida lê chaves maiúsculas e etiquetaStatus', () {
    final n = NotaEmitida.fromJson({
      'ID': 447, 'NNF': '447', 'SERIE': '1', 'DHEMI': '2026-10-09T16:03:00.000Z', 'STATUS': 'AUTORIZADO',
      'ID_PEDIDO': '2090500945', 'MARKETPLACE': 'NUVEMSHOP', 'DESTINATARIO': 'Fulano', 'VNF': 189.9,
      'BAIXADO_EM': null, 'VALOR_FRETE': '24.90', 'SERVICO': 'Correios SEDEX', 'etiquetaStatus': 'aguardando_servico',
    });
    expect(n.id, 447);
    expect(n.numero, '447');
    expect(n.valorFrete, 24.90);
    expect(n.etiquetaStatus, EtiquetaStatus.aguardandoServico);
  });

  test('etiquetaStatus desconhecido vira naoIniciada', () {
    expect(etiquetaStatusDe('qualquer'), EtiquetaStatus.naoIniciada);
    expect(etiquetaStatusDe(null), EtiquetaStatus.naoIniciada);
    expect(etiquetaStatusDe('pronta'), EtiquetaStatus.pronta);
    expect(etiquetaStatusDe('gerando'), EtiquetaStatus.gerando);
  });

  test('Cotacao', () {
    final c = Cotacao.fromJson({'servico_id': '03298', 'nome': 'Correios PAC', 'preco': 18.27, 'prazo_dias': null});
    expect(c.servicoId, '03298');
    expect(c.prazoDias, isNull);
  });

  test('nomes de marketplace', () {
    expect(nomeMarketplace('MERCADOLIVRE'), 'Mercado Livre');
    expect(nomeMarketplace('TIKTOK'), 'TikTok Shop');
    expect(nomeMarketplace('NOVO'), 'NOVO');
  });
}
```

Run: `cd APP && flutter test test/features/marketplace/models_test.dart` → FAIL (arquivos não existem).

- [ ] **Step 4: Implementar**

```dart
// APP/lib/core/theme/tokens.dart
import 'package:flutter/material.dart';

class DnColors {
  static const bg = Color(0xFF0A0A0A);
  static const surface = Color(0xFF141414);
  static const surfaceRaised = Color(0xFF1C1C1C);
  static const border = Color(0xFF262626);
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFF8A8A8A);
  static const action = Color(0xFFFFFFFF);
  static const onAction = Color(0xFF0A0A0A);
  static const success = Color(0xFF3DDC84);
  static const danger = Color(0xFFFF5C5C);
  static const warning = Color(0xFFF5B94A);
}

class DnRadius {
  static const card = 12.0;
  static const button = 10.0;
  static const pill = 999.0;
}

class DnSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}
```

```dart
// APP/lib/core/storage/key_value_store.dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureKeyValueStore implements KeyValueStore {
  SecureKeyValueStore([FlutterSecureStorage? storage])
      : _s = storage ?? const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
  final FlutterSecureStorage _s;

  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _s.delete(key: key);
}

class MemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> dados = {};
  @override
  Future<String?> read(String key) async => dados[key];
  @override
  Future<void> write(String key, String value) async => dados[key] = value;
  @override
  Future<void> delete(String key) async => dados.remove(key);
}
```

```dart
// APP/lib/features/marketplace/data/marketplace_nomes.dart
const _nomes = {
  'SHOPEE': 'Shopee',
  'MERCADOLIVRE': 'Mercado Livre',
  'NUVEMSHOP': 'Nuvemshop',
  'TIKTOK': 'TikTok Shop',
  'SHEIN': 'Shein',
  'TEMU': 'Temu',
  'YAMPI': 'Yampi',
};

String nomeMarketplace(String codigo) => _nomes[codigo.toUpperCase()] ?? codigo;
```

```dart
// APP/lib/features/marketplace/data/models.dart
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.replaceAll(',', '.')) ?? 0;
double? _dOrNull(Object? v) => v == null ? null : _d(v);
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
int? _iOrNull(Object? v) => v == null ? null : _i(v);
String? _s(Object? v) => v == null ? null : '$v';
DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse('$v');

class ItemPedido {
  ItemPedido({required this.nome, this.sku, required this.qty, required this.preco});
  final String nome;
  final String? sku;
  final int qty;
  final double preco;

  factory ItemPedido.fromJson(Map<String, dynamic> j) =>
      ItemPedido(nome: _s(j['nome']) ?? '', sku: _s(j['sku']), qty: _i(j['qty']), preco: _d(j['preco']));
}

class Pedido {
  Pedido({
    required this.id, required this.marketplace, required this.comprador, this.data,
    required this.valor, required this.frete, required this.itens, required this.itensDetalhe, this.aprovado,
  });
  final String id;
  final String marketplace;
  final String comprador;
  final DateTime? data;
  final double valor;
  final double frete;
  final int itens;
  final List<ItemPedido> itensDetalhe;
  final String? aprovado;

  String get chave => '$marketplace|$id';

  factory Pedido.fromJson(Map<String, dynamic> j) {
    final nome = _s(j['buyer_nome']);
    return Pedido(
      id: _s(j['id']) ?? '',
      marketplace: (_s(j['marketplace']) ?? '').toUpperCase(),
      comprador: (nome != null && nome.isNotEmpty) ? nome : (_s(j['buyer']) ?? ''),
      data: _dt(j['data']),
      valor: _d(j['valor']),
      frete: _d(j['frete']),
      itens: _i(j['itens']),
      itensDetalhe: ((j['itens_detalhe'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ItemPedido.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      aprovado: _s(j['aprovado']),
    );
  }
}

class ErroMarketplace {
  ErroMarketplace(this.marketplace, this.mensagem);
  final String marketplace;
  final String mensagem;
  factory ErroMarketplace.fromJson(Map<String, dynamic> j) =>
      ErroMarketplace(_s(j['marketplace']) ?? '', _s(j['mensagem']) ?? '');
}

class PaginaPedidos {
  PaginaPedidos({required this.total, required this.pedidos, required this.erros});
  final int total;
  final List<Pedido> pedidos;
  final List<ErroMarketplace> erros;

  factory PaginaPedidos.fromJson(Map<String, dynamic> j) => PaginaPedidos(
        total: _i(j['total']),
        pedidos: ((j['pedidos'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Pedido.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        erros: ((j['erros'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ErroMarketplace.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

enum EtiquetaStatus { pronta, gerando, aguardandoServico, naoIniciada }

EtiquetaStatus etiquetaStatusDe(String? v) => switch (v) {
      'pronta' => EtiquetaStatus.pronta,
      'gerando' => EtiquetaStatus.gerando,
      'aguardando_servico' => EtiquetaStatus.aguardandoServico,
      _ => EtiquetaStatus.naoIniciada,
    };

class NotaEmitida {
  NotaEmitida({
    required this.id, required this.numero, required this.serie, this.emissao, required this.marketplace,
    this.idPedido, required this.destinatario, required this.valor, this.valorFrete, this.servico,
    this.baixadoEm, required this.etiquetaStatus,
  });
  final int id;
  final String numero;
  final String serie;
  final DateTime? emissao;
  final String marketplace;
  final String? idPedido;
  final String destinatario;
  final double valor;
  final double? valorFrete;
  final String? servico;
  final DateTime? baixadoEm;
  final EtiquetaStatus etiquetaStatus;

  factory NotaEmitida.fromJson(Map<String, dynamic> j) => NotaEmitida(
        id: _i(j['ID']),
        numero: _s(j['NNF']) ?? '',
        serie: _s(j['SERIE']) ?? '',
        emissao: _dt(j['DHEMI']),
        marketplace: (_s(j['MARKETPLACE']) ?? '').toUpperCase(),
        idPedido: _s(j['ID_PEDIDO']),
        destinatario: _s(j['DESTINATARIO']) ?? '',
        valor: _d(j['VNF']),
        valorFrete: _dOrNull(j['VALOR_FRETE']),
        servico: _s(j['SERVICO']),
        baixadoEm: _dt(j['BAIXADO_EM']),
        etiquetaStatus: etiquetaStatusDe(_s(j['etiquetaStatus'])),
      );
}

class Cotacao {
  Cotacao({required this.servicoId, required this.nome, required this.preco, this.prazoDias});
  final String servicoId;
  final String nome;
  final double preco;
  final int? prazoDias;

  factory Cotacao.fromJson(Map<String, dynamic> j) => Cotacao(
        servicoId: _s(j['servico_id']) ?? '',
        nome: _s(j['nome']) ?? '',
        preco: _d(j['preco']),
        prazoDias: _iOrNull(j['prazo_dias']),
      );
}

enum DocumentoTipo { etiquetaDanfe, danfe, xml }

class Documento {
  Documento({required this.bytes, required this.nomeArquivo, required this.mimeType});
  final List<int> bytes;
  final String nomeArquivo;
  final String mimeType;
}
```

- [ ] **Step 5: Rodar** — `flutter test test/features/marketplace/models_test.dart` → PASS; `flutter analyze lib/features lib/core` → sem erros.

- [ ] **Step 6: Commit**

```bash
git add APP/pubspec.yaml APP/pubspec.lock APP/lib/core APP/lib/features APP/lib/screens/chat_list_screen.dart APP/test/features APP/ios/Podfile.lock APP/macos
git commit -m "feat(marketplace): modelos, tokens de cor e armazenamento seguro; corrige build"
```

---

### Task 3: Cliente HTTP do NFE_MARKET e sessão com relogin

**Files:**
- Create: `APP/lib/features/marketplace/data/nfe_market_api.dart`, `APP/lib/features/marketplace/data/marketplace_session.dart`, `APP/test/features/marketplace/fake_adapter.dart`, `APP/test/features/marketplace/session_test.dart`

**Interfaces:**
- Consumes: `KeyValueStore`, modelos (Task 2).
- Produces:
  - `enum NfeMarketErro { indisponivel, naoAutorizado, servicoIndefinido, rede, servidor }`
  - `class NfeMarketException implements Exception { NfeMarketErro tipo; String mensagem; List<Cotacao> cotacoes; }`
  - `class NfeMarketApi { NfeMarketApi({Dio? dio}); Future<String> login(String cnpj); Future<Response<T>> requisitar<T>(String token, String metodo, String caminho, {Map<String,dynamic>? query, Object? body, ResponseType tipo = ResponseType.json, Duration? timeout}); }` — `requisitar` lança `NfeMarketException` (401→`naoAutorizado`, 409 com `SERVICO_INDEFINIDO`→`servicoIndefinido`, timeout/conexão→`rede`, demais ≥400→`servidor`).
  - `class MarketplaceSession { MarketplaceSession(this.api, this.store); Future<Response<T>> chamar<T>(String cnpj, String metodo, String caminho, {...mesmos opcionais}); Future<void> esquecer(String cnpj); }` — usa token salvo em `store` (chave `nfe_market_token_<cnpj>`), faz login se não houver, e em `naoAutorizado` refaz login uma vez e repete.

Mensagens amigáveis (`mensagem`): `rede` → "Sem conexão com o servidor. Tente novamente."; `servidor` → "Não foi possível concluir agora. Tente novamente em instantes."; `indisponivel` → "Recurso ainda não disponível para sua conta."; `naoAutorizado` → "Sua sessão expirou. Tente novamente.".

- [ ] **Step 1: Adaptador falso para Dio**

```dart
// APP/test/features/marketplace/fake_adapter.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';

typedef Responder = ResponseBody Function(RequestOptions req);

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.responder);
  final Responder responder;
  final List<RequestOptions> chamadas = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    chamadas.add(options);
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );

ResponseBody bytes(int status, List<int> data, String contentType) => ResponseBody.fromBytes(
      data, status,
      headers: {Headers.contentTypeHeader: [contentType]},
    );
```

- [ ] **Step 2: Testes (falham)**

```dart
// APP/test/features/marketplace/session_test.dart
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'fake_adapter.dart';

const cnpj = '38344607000161';

void main() {
  test('login envia os 6 primeiros dígitos e devolve token', () async {
    final a = FakeAdapter((r) => json(200, {'token': 'tk1', 'empresa': {}}));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    expect(await api.login(cnpj), 'tk1');
    expect(a.chamadas.single.path, endsWith('/auth/login'));
    expect(a.chamadas.single.data, {'cnpj': cnpj, 'senha': '383446'});
  });

  test('empresa não cadastrada vira indisponivel', () async {
    final a = FakeAdapter((r) => json(401, {'error': 'Empresa não cadastrada no sistema.'}));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    expect(() => api.login(cnpj), throwsA(isA<NfeMarketException>().having((e) => e.tipo, 'tipo', NfeMarketErro.indisponivel)));
  });

  test('sessão faz login, guarda token e reusa', () async {
    var logins = 0;
    final a = FakeAdapter((r) {
      if (r.path.endsWith('/auth/login')) { logins++; return json(200, {'token': 'tk$logins'}); }
      expect(r.headers['Authorization'], 'Bearer tk1');
      return json(200, {'ok': true});
    });
    final store = MemoryKeyValueStore();
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), store);
    await s.chamar(cnpj, 'GET', '/pedidos');
    await s.chamar(cnpj, 'GET', '/pedidos');
    expect(logins, 1);
    expect(store.dados['nfe_market_token_$cnpj'], 'tk1');
  });

  test('401 com token salvo: relogin uma vez e repete', () async {
    var chamadasPedidos = 0;
    final a = FakeAdapter((r) {
      if (r.path.endsWith('/auth/login')) return json(200, {'token': 'novo'});
      chamadasPedidos++;
      return r.headers['Authorization'] == 'Bearer novo' ? json(200, {'ok': true}) : json(401, {'error': 'Token inválido ou expirado.'});
    });
    final store = MemoryKeyValueStore()..dados['nfe_market_token_$cnpj'] = 'velho';
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), store);
    final r = await s.chamar(cnpj, 'GET', '/pedidos');
    expect(r.statusCode, 200);
    expect(chamadasPedidos, 2);
    expect(store.dados['nfe_market_token_$cnpj'], 'novo');
  });

  test('401 depois do relogin: erro sem loop', () async {
    var n = 0;
    final a = FakeAdapter((r) {
      if (r.path.endsWith('/auth/login')) return json(200, {'token': 't'});
      n++;
      return json(401, {'error': 'Token inválido ou expirado.'});
    });
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(s.chamar(cnpj, 'GET', '/pedidos'), throwsA(isA<NfeMarketException>().having((e) => e.tipo, 't', NfeMarketErro.naoAutorizado)));
    expect(n, 2);
  });

  test('409 SERVICO_INDEFINIDO traz cotações', () async {
    final a = FakeAdapter((r) => r.path.endsWith('/auth/login')
        ? json(200, {'token': 't'})
        : json(409, {'code': 'SERVICO_INDEFINIDO', 'error': 'x', 'cotacoes': [{'servico_id': '03298', 'nome': 'Correios PAC', 'preco': 18.27, 'prazo_dias': 6}]}));
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(
      s.chamar(cnpj, 'POST', '/notas/447/documentos-envio', body: {}),
      throwsA(isA<NfeMarketException>()
          .having((e) => e.tipo, 'tipo', NfeMarketErro.servicoIndefinido)
          .having((e) => e.cotacoes.single.prazoDias, 'prazo', 6)),
    );
  });

  test('500 vira servidor com mensagem amigável', () async {
    final a = FakeAdapter((r) => r.path.endsWith('/auth/login') ? json(200, {'token': 't'}) : json(500, {'error': 'ORA-00942'}));
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(s.chamar(cnpj, 'GET', '/pedidos'),
        throwsA(isA<NfeMarketException>().having((e) => e.mensagem, 'msg', isNot(contains('ORA')))));
  });
}
```

Run: `flutter test test/features/marketplace/session_test.dart` → FAIL.

- [ ] **Step 3: Implementar**

```dart
// APP/lib/features/marketplace/data/nfe_market_api.dart
import 'package:dio/dio.dart';
import 'models.dart';

enum NfeMarketErro { indisponivel, naoAutorizado, servicoIndefinido, rede, servidor }

class NfeMarketException implements Exception {
  NfeMarketException(this.tipo, this.mensagem, {this.cotacoes = const []});
  final NfeMarketErro tipo;
  final String mensagem;
  final List<Cotacao> cotacoes;

  static const _msgs = {
    NfeMarketErro.indisponivel: 'Recurso ainda não disponível para sua conta.',
    NfeMarketErro.naoAutorizado: 'Sua sessão expirou. Tente novamente.',
    NfeMarketErro.servicoIndefinido: 'Escolha o serviço de envio.',
    NfeMarketErro.rede: 'Sem conexão com o servidor. Tente novamente.',
    NfeMarketErro.servidor: 'Não foi possível concluir agora. Tente novamente em instantes.',
  };

  factory NfeMarketException.de(NfeMarketErro tipo, {List<Cotacao> cotacoes = const []}) =>
      NfeMarketException(tipo, _msgs[tipo]!, cotacoes: cotacoes);

  @override
  String toString() => mensagem;
}

class NfeMarketApi {
  NfeMarketApi({Dio? dio, this.baseUrl = 'https://market.dnotas.com.br/portal'})
      : _dio = dio ?? Dio() {
    _dio.options
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 45)
      ..validateStatus = (_) => true;
  }

  final Dio _dio;
  final String baseUrl;

  static const _semCadastro = {'Empresa não cadastrada no sistema.', 'Empresa não encontrada.'};

  Future<String> login(String cnpj) async {
    final r = await _enviar<dynamic>('POST', '/auth/login', body: {'cnpj': cnpj, 'senha': cnpj.substring(0, 6)});
    final corpo = r.data is Map ? r.data as Map : const {};
    if (r.statusCode == 200 && corpo['token'] is String) return corpo['token'] as String;
    if (r.statusCode == 401 && _semCadastro.contains(corpo['error'])) {
      throw NfeMarketException.de(NfeMarketErro.indisponivel);
    }
    if (r.statusCode == 401 || r.statusCode == 400) throw NfeMarketException.de(NfeMarketErro.indisponivel);
    throw NfeMarketException.de(NfeMarketErro.servidor);
  }

  Future<Response<T>> requisitar<T>(
    String token,
    String metodo,
    String caminho, {
    Map<String, dynamic>? query,
    Object? body,
    ResponseType tipo = ResponseType.json,
    Duration? timeout,
  }) async {
    final r = await _enviar<T>(metodo, caminho, token: token, query: query, body: body, tipo: tipo, timeout: timeout);
    final status = r.statusCode ?? 0;
    if (status >= 200 && status < 300) return r;
    if (status == 401) throw NfeMarketException.de(NfeMarketErro.naoAutorizado);
    final corpo = r.data is Map ? r.data as Map : const {};
    if (status == 409 && corpo['code'] == 'SERVICO_INDEFINIDO') {
      final cot = ((corpo['cotacoes'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Cotacao.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      throw NfeMarketException.de(NfeMarketErro.servicoIndefinido, cotacoes: cot);
    }
    throw NfeMarketException.de(NfeMarketErro.servidor);
  }

  Future<Response<T>> _enviar<T>(
    String metodo,
    String caminho, {
    String? token,
    Map<String, dynamic>? query,
    Object? body,
    ResponseType tipo = ResponseType.json,
    Duration? timeout,
  }) async {
    try {
      return await _dio.request<T>(
        '$baseUrl$caminho',
        data: body,
        queryParameters: query,
        options: Options(
          method: metodo,
          responseType: tipo,
          receiveTimeout: timeout,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
          contentType: body == null ? null : Headers.jsonContentType,
        ),
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse && e.response != null) return e.response! as Response<T>;
      throw NfeMarketException.de(NfeMarketErro.rede);
    }
  }
}
```

Nota: com `responseType: bytes` o corpo de erro (401/409) vem como bytes; em `requisitar`, se `tipo != ResponseType.json` e `status >= 400`, decodificar `utf8.decode(r.data as List<int>)` com `jsonDecode` dentro de `try` antes de ler `code`/`cotacoes`. Implementar essa decodificação (import `dart:convert`) — o teste de 409 usa JSON, mas o download real usa bytes.

```dart
// APP/lib/features/marketplace/data/marketplace_session.dart
import 'package:dio/dio.dart';
import '../../../core/storage/key_value_store.dart';
import 'nfe_market_api.dart';

class MarketplaceSession {
  MarketplaceSession(this.api, this.store);
  final NfeMarketApi api;
  final KeyValueStore store;
  final Map<String, Future<String>> _loginsEmAndamento = {};

  String _chave(String cnpj) => 'nfe_market_token_$cnpj';

  Future<String> _novoToken(String cnpj) {
    return _loginsEmAndamento.putIfAbsent(cnpj, () async {
      try {
        final t = await api.login(cnpj);
        await store.write(_chave(cnpj), t);
        return t;
      } finally {
        _loginsEmAndamento.remove(cnpj);
      }
    });
  }

  Future<Response<T>> chamar<T>(
    String cnpj,
    String metodo,
    String caminho, {
    Map<String, dynamic>? query,
    Object? body,
    ResponseType tipo = ResponseType.json,
    Duration? timeout,
  }) async {
    var token = await store.read(_chave(cnpj)) ?? await _novoToken(cnpj);
    try {
      return await api.requisitar<T>(token, metodo, caminho, query: query, body: body, tipo: tipo, timeout: timeout);
    } on NfeMarketException catch (e) {
      if (e.tipo != NfeMarketErro.naoAutorizado) rethrow;
      await store.delete(_chave(cnpj));
      token = await _novoToken(cnpj);
      return api.requisitar<T>(token, metodo, caminho, query: query, body: body, tipo: tipo, timeout: timeout);
    }
  }

  Future<void> esquecer(String cnpj) => store.delete(_chave(cnpj));
}
```

- [ ] **Step 4: Rodar** — `flutter test test/features/marketplace/session_test.dart` → PASS.

- [ ] **Step 5: Commit**

```bash
git add APP/lib/features/marketplace/data APP/test/features/marketplace
git commit -m "feat(marketplace): cliente NFE_MARKET com sessão e relogin silencioso"
```

---

### Task 4: Repositório do Marketplace

**Files:**
- Create: `APP/lib/features/marketplace/data/marketplace_repository.dart`, `APP/test/features/marketplace/repository_test.dart`

**Interfaces:**
- Consumes: `MarketplaceSession`, modelos.
- Produces: `class MarketplaceRepository`:
  - `Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30})`
  - `Future<void> decidir(String cnpj, Pedido p, {required bool aprovar})`
  - `Future<void> aprovarLote(String cnpj, List<Pedido> pedidos)`
  - `Future<List<NotaEmitida>> emitidas(String cnpj, {int dias = 15})`
  - `Future<List<Cotacao>> cotacoes(String cnpj, int idNfe)`
  - `Future<Documento> documento(String cnpj, int idNfe, DocumentoTipo tipo, {String? servicoId})`
  - `Future<void> registrarDispositivo(List<String> cnpjs, String fcmToken, String plataforma)` (falha em um CNPJ não impede os outros; `indisponivel` é ignorado)
  - `Future<void> removerDispositivo(List<String> cnpjs, String fcmToken)` (best effort, nunca lança)
  - `Future<void> sair(List<String> cnpjs)` → `session.esquecer` de cada um
  - `static const pacote = {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30}`

- [ ] **Step 1: Testes (falham)**

```dart
// APP/test/features/marketplace/repository_test.dart
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'fake_adapter.dart';

const cnpj = '38344607000161';

(MarketplaceRepository, FakeAdapter) montar(Responder resp) {
  final a = FakeAdapter((r) => r.path.endsWith('/auth/login') ? json(200, {'token': 't'}) : resp(r));
  return (MarketplaceRepository(MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore())), a);
}

void main() {
  test('pendentes usa filtros obrigatórios', () async {
    final (repo, a) = montar((r) => json(200, {'total': 1, 'pedidos': [{'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1}], 'erros': []}));
    final pg = await repo.pendentes(cnpj, pagina: 2, dias: 7);
    final q = a.chamadas.last.queryParameters;
    expect(q, {'nfe': 'pendente', 'aprovado': 'PENDENTE', 'page': 2, 'limit': 20, 'days': 7});
    expect(pg.pedidos.single.id, '1');
  });

  test('decidir envia APROVADO/REPROVADO', () async {
    final (repo, a) = montar((r) => json(200, {'ok': true}));
    final p = Pedido.fromJson({'id': '9', 'marketplace': 'NUVEMSHOP', 'valor': 1, 'itens': 1});
    await repo.decidir(cnpj, p, aprovar: false);
    expect(a.chamadas.last.path, endsWith('/aprovacao'));
    expect(a.chamadas.last.data, {'marketplace': 'NUVEMSHOP', 'idPedido': '9', 'aprovado': 'REPROVADO'});
  });

  test('lote', () async {
    final (repo, a) = montar((r) => json(200, {'ok': true, 'total': 2}));
    final ps = [
      Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1}),
      Pedido.fromJson({'id': '2', 'marketplace': 'NUVEMSHOP', 'valor': 1, 'itens': 1}),
    ];
    await repo.aprovarLote(cnpj, ps);
    expect(a.chamadas.last.data, {
      'itens': [{'marketplace': 'SHOPEE', 'idPedido': '1'}, {'marketplace': 'NUVEMSHOP', 'idPedido': '2'}],
      'aprovado': 'APROVADO',
    });
  });

  test('emitidas', () async {
    final (repo, a) = montar((r) => json(200, {'pedidos': [{'ID': 447, 'NNF': '447', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'etiquetaStatus': 'pronta'}]}));
    final ns = await repo.emitidas(cnpj, dias: 30);
    expect(a.chamadas.last.queryParameters, {'days': 30});
    expect(ns.single.etiquetaStatus, EtiquetaStatus.pronta);
  });

  test('documento etiqueta+danfe manda pacote padrão, formato 10x15 e serviço', () async {
    final (repo, a) = montar((r) => bytes(200, [37, 80, 68, 70], 'application/pdf'));
    final d = await repo.documento(cnpj, 447, DocumentoTipo.etiquetaDanfe, servicoId: '03220');
    expect(a.chamadas.last.path, endsWith('/notas/447/documentos-envio'));
    expect(a.chamadas.last.data, {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30, 'formato': '10x15', 'servico_id': '03220'});
    expect(d.nomeArquivo, 'etiqueta_danfe_447.pdf');
    expect(d.mimeType, 'application/pdf');
    expect(d.bytes, [37, 80, 68, 70]);
  });

  test('danfe e xml', () async {
    final (repo, a) = montar((r) => bytes(200, [60], r.path.endsWith('/xml') ? 'application/xml' : 'application/pdf'));
    expect((await repo.documento(cnpj, 5, DocumentoTipo.danfe)).nomeArquivo, 'danfe_5.pdf');
    expect(a.chamadas.last.path, endsWith('/notas/5/danfe-oficial'));
    final x = await repo.documento(cnpj, 5, DocumentoTipo.xml);
    expect(x.nomeArquivo, 'nfe_5.xml');
    expect(x.mimeType, 'application/xml');
  });

  test('cotações usam o pacote padrão', () async {
    final (repo, a) = montar((r) => json(200, {'cotacoes': [{'servico_id': '03220', 'nome': 'Correios SEDEX', 'preco': 30.1, 'prazo_dias': 2}]}));
    final c = await repo.cotacoes(cnpj, 447);
    expect(a.chamadas.last.queryParameters, {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30});
    expect(c.single.nome, 'Correios SEDEX');
  });

  test('registrarDispositivo segue mesmo se um CNPJ for indisponível', () async {
    final a = FakeAdapter((r) {
      if (r.path.endsWith('/auth/login')) {
        return (r.data as Map)['cnpj'] == '11111111000111'
            ? json(401, {'error': 'Empresa não cadastrada no sistema.'})
            : json(200, {'token': 't'});
      }
      return json(200, {'ok': true});
    });
    final repo = MarketplaceRepository(MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore()));
    await repo.registrarDispositivo(['11111111000111', cnpj], 'fcm', 'android');
    final registros = a.chamadas.where((c) => c.path.endsWith('/app/device-token')).toList();
    expect(registros, hasLength(1));
    expect(registros.single.data, {'fcmToken': 'fcm', 'plataforma': 'android'});
  });

  test('removerDispositivo nunca lança', () async {
    final (repo, _) = montar((r) => json(500, {'error': 'x'}));
    await repo.removerDispositivo([cnpj], 'fcm');
  });
}
```

Run → FAIL.

- [ ] **Step 2: Implementar**

```dart
// APP/lib/features/marketplace/data/marketplace_repository.dart
import 'package:dio/dio.dart';
import 'marketplace_session.dart';
import 'models.dart';
import 'nfe_market_api.dart';

class MarketplaceRepository {
  MarketplaceRepository(this.session);
  final MarketplaceSession session;

  static const pacote = {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30};
  static const _timeoutLista = Duration(seconds: 45);

  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30}) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/pedidos',
        query: {'nfe': 'pendente', 'aprovado': 'PENDENTE', 'page': pagina, 'limit': 20, 'days': dias},
        timeout: _timeoutLista);
    return PaginaPedidos.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) => session.chamar<dynamic>(
        cnpj, 'POST', '/aprovacao',
        body: {'marketplace': p.marketplace, 'idPedido': p.id, 'aprovado': aprovar ? 'APROVADO' : 'REPROVADO'},
      );

  Future<void> aprovarLote(String cnpj, List<Pedido> pedidos) => session.chamar<dynamic>(
        cnpj, 'POST', '/aprovacao/lote',
        body: {
          'itens': [for (final p in pedidos) {'marketplace': p.marketplace, 'idPedido': p.id}],
          'aprovado': 'APROVADO',
        },
      );

  Future<List<NotaEmitida>> emitidas(String cnpj, {int dias = 15}) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/aprovacao/emitidas', query: {'days': dias}, timeout: _timeoutLista);
    final lista = (r.data is Map ? (r.data as Map)['pedidos'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => NotaEmitida.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<Cotacao>> cotacoes(String cnpj, int idNfe) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/notas/$idNfe/cotacao-frete', query: pacote);
    final lista = (r.data is Map ? (r.data as Map)['cotacoes'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => Cotacao.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<Documento> documento(String cnpj, int idNfe, DocumentoTipo tipo, {String? servicoId}) async {
    final Response<List<int>> r;
    switch (tipo) {
      case DocumentoTipo.etiquetaDanfe:
        r = await session.chamar<List<int>>(cnpj, 'POST', '/notas/$idNfe/documentos-envio',
            body: {...pacote, 'formato': '10x15', if (servicoId != null) 'servico_id': servicoId},
            tipo: ResponseType.bytes, timeout: const Duration(seconds: 60));
        return Documento(bytes: r.data ?? const [], nomeArquivo: 'etiqueta_danfe_$idNfe.pdf', mimeType: 'application/pdf');
      case DocumentoTipo.danfe:
        r = await session.chamar<List<int>>(cnpj, 'GET', '/notas/$idNfe/danfe-oficial', tipo: ResponseType.bytes);
        return Documento(bytes: r.data ?? const [], nomeArquivo: 'danfe_$idNfe.pdf', mimeType: 'application/pdf');
      case DocumentoTipo.xml:
        r = await session.chamar<List<int>>(cnpj, 'GET', '/notas/$idNfe/xml', tipo: ResponseType.bytes);
        return Documento(bytes: r.data ?? const [], nomeArquivo: 'nfe_$idNfe.xml', mimeType: 'application/xml');
    }
  }

  Future<void> registrarDispositivo(List<String> cnpjs, String fcmToken, String plataforma) async {
    for (final c in cnpjs) {
      try {
        await session.chamar<dynamic>(c, 'POST', '/app/device-token', body: {'fcmToken': fcmToken, 'plataforma': plataforma});
      } on NfeMarketException {
        // CNPJ sem cadastro no NFE_MARKET ou falha pontual: segue para os demais
      }
    }
  }

  Future<void> removerDispositivo(List<String> cnpjs, String fcmToken) async {
    for (final c in cnpjs) {
      try {
        await session.chamar<dynamic>(c, 'DELETE', '/app/device-token', body: {'fcmToken': fcmToken});
      } catch (_) {}
    }
  }

  Future<void> sair(List<String> cnpjs) async {
    for (final c in cnpjs) {
      await session.esquecer(c);
    }
  }
}
```

- [ ] **Step 3: Rodar** — PASS.

- [ ] **Step 4: Commit**

```bash
git add APP/lib/features/marketplace/data/marketplace_repository.dart APP/test/features/marketplace/repository_test.dart
git commit -m "feat(marketplace): repositório de pedidos, notas, documentos e dispositivos"
```

---

### Task 5: Controllers (pendentes e emitidas)

**Files:**
- Create: `APP/lib/features/marketplace/state/pendentes_controller.dart`, `APP/lib/features/marketplace/state/emitidas_controller.dart`, `APP/test/features/marketplace/controllers_test.dart`

**Interfaces:**
- Consumes: `MarketplaceRepository` (via construtor; nos testes, subclasse fake que sobrescreve os métodos).
- Produces:
  - `enum CargaEstado { carregando, pronto, vazio, indisponivel, erro }`
  - `class PendentesController extends ChangeNotifier`:
    `PendentesController(this.repo, this.cnpj)`; `CargaEstado estado`; `List<Pedido> pedidos`; `int total`; `List<ErroMarketplace> errosMarketplace`; `String? mensagemErro`; `int dias` (padrão 30); `bool carregandoMais`; `bool get temMais`; `bool selecionando`; `Set<String> selecionados` (chaves); `Future<void> carregar()`; `Future<void> carregarMais()`; `Future<void> mudarDias(int d)`; `Future<String?> decidir(Pedido p, {required bool aprovar})` (otimista; devolve mensagem de erro ou null); `void alternarSelecao(Pedido p)`; `void sairSelecao()`; `Future<String?> aprovarSelecionados()`.
  - `class EmitidasController extends ChangeNotifier`:
    `EmitidasController(this.repo, this.cnpj)`; `CargaEstado estado`; `List<NotaEmitida> notas`; `int dias` (padrão 15); `int? destaque`; `String? mensagemErro`; `Future<void> carregar()`; `Future<void> mudarDias(int d)`; `void destacar(int? idNfe)`; `NotaEmitida? nota(int idNfe)`; `Future<Documento> baixar(int idNfe, DocumentoTipo tipo, {String? servicoId})` (propaga `NfeMarketException`, inclusive `servicoIndefinido`); `Future<List<Cotacao>> cotacoes(int idNfe)`.

- [ ] **Step 1: Testes (falham)**

```dart
// APP/test/features/marketplace/controllers_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'package:dnotas_app/features/marketplace/state/pendentes_controller.dart';
import 'package:dnotas_app/features/marketplace/state/emitidas_controller.dart';

Pedido ped(String id) => Pedido.fromJson({'id': id, 'marketplace': 'SHOPEE', 'valor': 10, 'itens': 1});

class FakeRepo extends MarketplaceRepository {
  FakeRepo() : super(MarketplaceSession(NfeMarketApi(), MemoryKeyValueStore()));
  List<PaginaPedidos> paginas = [];
  Object? erroPendentes;
  Object? erroDecidir;
  final decisoes = <String>[];
  List<Pedido>? lote;
  List<NotaEmitida> notas = [];

  @override
  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30}) async {
    if (erroPendentes != null) throw erroPendentes!;
    return paginas[pagina - 1];
  }

  @override
  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) async {
    if (erroDecidir != null) throw erroDecidir!;
    decisoes.add('${p.id}:$aprovar');
  }

  @override
  Future<void> aprovarLote(String cnpj, List<Pedido> pedidos) async => lote = pedidos;

  @override
  Future<List<NotaEmitida>> emitidas(String cnpj, {int dias = 15}) async => notas;
}

void main() {
  test('carrega, pagina e sabe se tem mais', () async {
    final r = FakeRepo()..paginas = [
      PaginaPedidos(total: 3, pedidos: [ped('1'), ped('2')], erros: [ErroMarketplace('TEMU', 'x')]),
      PaginaPedidos(total: 3, pedidos: [ped('3')], erros: []),
    ];
    final c = PendentesController(r, '1');
    await c.carregar();
    expect(c.estado, CargaEstado.pronto);
    expect(c.errosMarketplace.single.marketplace, 'TEMU');
    expect(c.temMais, isTrue);
    await c.carregarMais();
    expect(c.pedidos.map((p) => p.id), ['1', '2', '3']);
    expect(c.temMais, isFalse);
  });

  test('lista vazia → vazio', () async {
    final c = PendentesController(FakeRepo()..paginas = [PaginaPedidos(total: 0, pedidos: [], erros: [])], '1');
    await c.carregar();
    expect(c.estado, CargaEstado.vazio);
  });

  test('indisponível', () async {
    final c = PendentesController(FakeRepo()..erroPendentes = NfeMarketException.de(NfeMarketErro.indisponivel), '1');
    await c.carregar();
    expect(c.estado, CargaEstado.indisponivel);
  });

  test('erro de rede → erro com mensagem amigável', () async {
    final c = PendentesController(FakeRepo()..erroPendentes = NfeMarketException.de(NfeMarketErro.rede), '1');
    await c.carregar();
    expect(c.estado, CargaEstado.erro);
    expect(c.mensagemErro, contains('conexão'));
  });

  test('aprovar remove na hora; falha devolve na mesma posição', () async {
    final r = FakeRepo()..paginas = [PaginaPedidos(total: 3, pedidos: [ped('1'), ped('2'), ped('3')], erros: [])];
    final c = PendentesController(r, '1');
    await c.carregar();
    expect(await c.decidir(c.pedidos[1], aprovar: true), isNull);
    expect(c.pedidos.map((p) => p.id), ['1', '3']);
    expect(c.total, 2);
    r.erroDecidir = NfeMarketException.de(NfeMarketErro.rede);
    final msg = await c.decidir(c.pedidos[0], aprovar: false);
    expect(msg, isNotNull);
    expect(c.pedidos.map((p) => p.id), ['1', '3']);
    expect(c.total, 2);
  });

  test('seleção e lote', () async {
    final r = FakeRepo()..paginas = [PaginaPedidos(total: 3, pedidos: [ped('1'), ped('2'), ped('3')], erros: [])];
    final c = PendentesController(r, '1');
    await c.carregar();
    c.alternarSelecao(c.pedidos[0]);
    c.alternarSelecao(c.pedidos[2]);
    expect(c.selecionando, isTrue);
    expect(await c.aprovarSelecionados(), isNull);
    expect(r.lote!.map((p) => p.id), ['1', '3']);
    expect(c.pedidos.map((p) => p.id), ['2']);
    expect(c.selecionando, isFalse);
    c.alternarSelecao(c.pedidos[0]);
    c.alternarSelecao(c.pedidos[0]);
    expect(c.selecionando, isFalse);
  });

  test('emitidas: destaque e busca por id', () async {
    final r = FakeRepo()..notas = [NotaEmitida.fromJson({'ID': 447, 'NNF': '447', 'VNF': 1, 'MARKETPLACE': 'SHOPEE'})];
    final c = EmitidasController(r, '1');
    await c.carregar();
    c.destacar(447);
    expect(c.destaque, 447);
    expect(c.nota(447)!.numero, '447');
    expect(c.nota(1), isNull);
  });
}
```

Run → FAIL.

- [ ] **Step 2: Implementar**

```dart
// APP/lib/features/marketplace/state/pendentes_controller.dart
import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../data/models.dart';
import '../data/nfe_market_api.dart';

enum CargaEstado { carregando, pronto, vazio, indisponivel, erro }

String mensagemDe(Object e) =>
    e is NfeMarketException ? e.mensagem : 'Não foi possível concluir agora. Tente novamente em instantes.';

class PendentesController extends ChangeNotifier {
  PendentesController(this.repo, this.cnpj);
  final MarketplaceRepository repo;
  final String cnpj;

  CargaEstado estado = CargaEstado.carregando;
  List<Pedido> pedidos = [];
  int total = 0;
  List<ErroMarketplace> errosMarketplace = [];
  String? mensagemErro;
  int dias = 30;
  bool carregandoMais = false;
  int _pagina = 1;
  final Set<String> selecionados = {};

  bool get temMais => pedidos.length < total;
  bool get selecionando => selecionados.isNotEmpty;

  Future<void> carregar() async {
    estado = CargaEstado.carregando;
    mensagemErro = null;
    notifyListeners();
    try {
      final pg = await repo.pendentes(cnpj, pagina: 1, dias: dias);
      _pagina = 1;
      pedidos = pg.pedidos;
      total = pg.total;
      errosMarketplace = pg.erros;
      selecionados.clear();
      estado = pedidos.isEmpty ? CargaEstado.vazio : CargaEstado.pronto;
    } on NfeMarketException catch (e) {
      estado = e.tipo == NfeMarketErro.indisponivel ? CargaEstado.indisponivel : CargaEstado.erro;
      mensagemErro = e.mensagem;
    } catch (e) {
      estado = CargaEstado.erro;
      mensagemErro = mensagemDe(e);
    }
    notifyListeners();
  }

  Future<void> carregarMais() async {
    if (carregandoMais || !temMais) return;
    carregandoMais = true;
    notifyListeners();
    try {
      final pg = await repo.pendentes(cnpj, pagina: _pagina + 1, dias: dias);
      _pagina += 1;
      final existentes = pedidos.map((p) => p.chave).toSet();
      pedidos = [...pedidos, ...pg.pedidos.where((p) => !existentes.contains(p.chave))];
      total = pg.total;
    } catch (_) {
      // mantém o que já está na tela; o usuário pode rolar de novo
    } finally {
      carregandoMais = false;
      notifyListeners();
    }
  }

  Future<void> mudarDias(int d) async {
    if (d == dias) return;
    dias = d;
    await carregar();
  }

  Future<String?> decidir(Pedido p, {required bool aprovar}) async {
    final i = pedidos.indexWhere((x) => x.chave == p.chave);
    if (i < 0) return null;
    pedidos = [...pedidos]..removeAt(i);
    total = total > 0 ? total - 1 : 0;
    if (pedidos.isEmpty) estado = CargaEstado.vazio;
    notifyListeners();
    try {
      await repo.decidir(cnpj, p, aprovar: aprovar);
      return null;
    } catch (e) {
      pedidos = [...pedidos]..insert(i.clamp(0, pedidos.length), p);
      total += 1;
      estado = CargaEstado.pronto;
      notifyListeners();
      return mensagemDe(e);
    }
  }

  void alternarSelecao(Pedido p) {
    selecionados.contains(p.chave) ? selecionados.remove(p.chave) : selecionados.add(p.chave);
    notifyListeners();
  }

  void sairSelecao() {
    selecionados.clear();
    notifyListeners();
  }

  Future<String?> aprovarSelecionados() async {
    final escolhidos = pedidos.where((p) => selecionados.contains(p.chave)).toList();
    if (escolhidos.isEmpty) return null;
    try {
      await repo.aprovarLote(cnpj, escolhidos);
      pedidos = pedidos.where((p) => !selecionados.contains(p.chave)).toList();
      total = (total - escolhidos.length).clamp(0, 1 << 30);
      selecionados.clear();
      if (pedidos.isEmpty) estado = CargaEstado.vazio;
      notifyListeners();
      return null;
    } catch (e) {
      return mensagemDe(e);
    }
  }
}
```

```dart
// APP/lib/features/marketplace/state/emitidas_controller.dart
import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../data/models.dart';
import '../data/nfe_market_api.dart';
import 'pendentes_controller.dart' show CargaEstado, mensagemDe;

class EmitidasController extends ChangeNotifier {
  EmitidasController(this.repo, this.cnpj);
  final MarketplaceRepository repo;
  final String cnpj;

  CargaEstado estado = CargaEstado.carregando;
  List<NotaEmitida> notas = [];
  int dias = 15;
  int? destaque;
  String? mensagemErro;

  Future<void> carregar() async {
    estado = CargaEstado.carregando;
    mensagemErro = null;
    notifyListeners();
    try {
      notas = await repo.emitidas(cnpj, dias: dias);
      estado = notas.isEmpty ? CargaEstado.vazio : CargaEstado.pronto;
    } on NfeMarketException catch (e) {
      estado = e.tipo == NfeMarketErro.indisponivel ? CargaEstado.indisponivel : CargaEstado.erro;
      mensagemErro = e.mensagem;
    } catch (e) {
      estado = CargaEstado.erro;
      mensagemErro = mensagemDe(e);
    }
    notifyListeners();
  }

  Future<void> mudarDias(int d) async {
    if (d == dias) return;
    dias = d;
    await carregar();
  }

  void destacar(int? idNfe) {
    destaque = idNfe;
    notifyListeners();
  }

  NotaEmitida? nota(int idNfe) {
    for (final n in notas) {
      if (n.id == idNfe) return n;
    }
    return null;
  }

  Future<Documento> baixar(int idNfe, DocumentoTipo tipo, {String? servicoId}) =>
      repo.documento(cnpj, idNfe, tipo, servicoId: servicoId);

  Future<List<Cotacao>> cotacoes(int idNfe) => repo.cotacoes(cnpj, idNfe);
}
```

- [ ] **Step 3: Rodar** — PASS.

- [ ] **Step 4: Commit**

```bash
git add APP/lib/features/marketplace/state APP/test/features/marketplace/controllers_test.dart
git commit -m "feat(marketplace): controllers de pendentes e emitidas"
```

---

### Task 6: Navegação por push (`AppNavigation` + `destinoDoPush`)

**Files:**
- Create: `APP/lib/core/nav/app_navigation.dart`, `APP/lib/features/marketplace/push/marketplace_push.dart`, `APP/test/features/marketplace/push_test.dart`

**Interfaces:**
- Produces:
  - `enum AbaApp { chat, marketplace, relatorios, boletos }`
  - `enum MarketplaceAba { pendentes, emitidas }`
  - `enum AcaoNota { nenhuma, downloads, escolherServico }`
  - `class MarketplaceDestino { MarketplaceAba aba; int? idNfe; AcaoNota acao; String? cnpj; }` (com `==`/`hashCode`)
  - `MarketplaceDestino? destinoDoPush(Map<String, dynamic> data)`
  - `class AppNavigation extends ChangeNotifier { AbaApp aba; MarketplaceDestino? destinoPendente; void irPara(AbaApp a); void abrirMarketplace(MarketplaceDestino d); MarketplaceDestino? consumirDestino(); }` — `abrirMarketplace` muda a aba para `marketplace` e guarda o destino até alguém consumir (o destino sobrevive enquanto a Home não existe).

- [ ] **Step 1: Testes (falham)**

```dart
// APP/test/features/marketplace/push_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/features/marketplace/push/marketplace_push.dart';

void main() {
  test('aprovado → pendentes', () {
    expect(destinoDoPush({'tipo': 'aprovado', 'idPedido': '1'}), MarketplaceDestino(aba: MarketplaceAba.pendentes));
  });

  test('etiqueta_pronta → emitidas + downloads da nota', () {
    expect(destinoDoPush({'tipo': 'etiqueta_pronta', 'idNfe': '447', 'cnpj': '38344607000161'}),
        MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 447, acao: AcaoNota.downloads, cnpj: '38344607000161'));
  });

  test('escolher_servico → seletor da nota', () {
    final d = destinoDoPush({'tipo': 'escolher_servico', 'idNfe': '12'})!;
    expect(d.acao, AcaoNota.escolherServico);
    expect(d.idNfe, 12);
  });

  test('lote_resumo → emitidas sem nota', () {
    expect(destinoDoPush({'tipo': 'lote_resumo', 'idsPronta': '1,2', 'idsAguardando': ''}),
        MarketplaceDestino(aba: MarketplaceAba.emitidas));
  });

  test('tipos de outras áreas ou idNfe inválido', () {
    expect(destinoDoPush({'tipo': 'relatorio_pronto'}), isNull);
    expect(destinoDoPush({}), isNull);
    expect(destinoDoPush({'tipo': 'etiqueta_pronta', 'idNfe': 'abc'})!.idNfe, isNull);
  });

  test('destino pendente sobrevive até ser consumido', () {
    final nav = AppNavigation();
    var avisos = 0;
    nav.addListener(() => avisos++);
    nav.abrirMarketplace(MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 1, acao: AcaoNota.downloads));
    expect(nav.aba, AbaApp.marketplace);
    expect(avisos, 1);
    expect(nav.consumirDestino()!.idNfe, 1);
    expect(nav.consumirDestino(), isNull);
  });
}
```

Run → FAIL.

- [ ] **Step 2: Implementar**

```dart
// APP/lib/core/nav/app_navigation.dart
import 'package:flutter/foundation.dart';

enum AbaApp { chat, marketplace, relatorios, boletos }

enum MarketplaceAba { pendentes, emitidas }

enum AcaoNota { nenhuma, downloads, escolherServico }

@immutable
class MarketplaceDestino {
  const MarketplaceDestino({required this.aba, this.idNfe, this.acao = AcaoNota.nenhuma, this.cnpj});
  final MarketplaceAba aba;
  final int? idNfe;
  final AcaoNota acao;
  final String? cnpj;

  @override
  bool operator ==(Object o) =>
      o is MarketplaceDestino && o.aba == aba && o.idNfe == idNfe && o.acao == acao && o.cnpj == cnpj;

  @override
  int get hashCode => Object.hash(aba, idNfe, acao, cnpj);
}

class AppNavigation extends ChangeNotifier {
  AbaApp aba = AbaApp.marketplace;
  MarketplaceDestino? destinoPendente;

  void irPara(AbaApp a) {
    if (a == aba) return;
    aba = a;
    notifyListeners();
  }

  void abrirMarketplace(MarketplaceDestino d) {
    aba = AbaApp.marketplace;
    destinoPendente = d;
    notifyListeners();
  }

  MarketplaceDestino? consumirDestino() {
    final d = destinoPendente;
    destinoPendente = null;
    return d;
  }
}
```

(A aba inicial do app passa a ser **Marketplace** — ver ledger/ruling da Task 7.)

```dart
// APP/lib/features/marketplace/push/marketplace_push.dart
import '../../../core/nav/app_navigation.dart';

MarketplaceDestino? destinoDoPush(Map<String, dynamic> data) {
  final cnpj = data['cnpj']?.toString();
  final idNfe = int.tryParse('${data['idNfe'] ?? ''}');
  return switch (data['tipo']) {
    'aprovado' => MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: cnpj),
    'etiqueta_pronta' => MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: idNfe, acao: idNfe == null ? AcaoNota.nenhuma : AcaoNota.downloads, cnpj: cnpj),
    'escolher_servico' => MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: idNfe, acao: idNfe == null ? AcaoNota.nenhuma : AcaoNota.escolherServico, cnpj: cnpj),
    'lote_resumo' => MarketplaceDestino(aba: MarketplaceAba.emitidas, cnpj: cnpj),
    _ => null,
  };
}
```

Atenção: o teste `aprovado` compara com `MarketplaceDestino(aba: pendentes)` sem `cnpj` porque o payload do teste não tem `cnpj` — ok. O teste `lote_resumo` idem.

- [ ] **Step 3: Rodar** — PASS.

- [ ] **Step 4: Commit**

```bash
git add APP/lib/core/nav APP/lib/features/marketplace/push APP/test/features/marketplace/push_test.dart
git commit -m "feat(marketplace): destino de navegação a partir do push"
```

---

### Task 7: Telas do Marketplace

**Files:**
- Create: `APP/lib/features/marketplace/ui/marketplace_screen.dart`, `ui/pendentes_view.dart`, `ui/emitidas_view.dart`, `ui/widgets/pedido_card.dart`, `ui/widgets/nota_card.dart`, `ui/widgets/marketplace_pill.dart`, `ui/widgets/status_badge.dart`, `ui/widgets/skeleton_list.dart`, `ui/widgets/periodo_chip.dart`, `ui/widgets/indisponivel_view.dart`, `ui/sheets/confirmar_reprovar_sheet.dart`, `ui/sheets/downloads_sheet.dart`, `ui/sheets/servico_sheet.dart`, `ui/compartilhar.dart`, `APP/test/features/marketplace/widgets_test.dart`

**Interfaces:**
- Consumes: controllers (Task 5), `AppNavigation`/`MarketplaceDestino` (Task 6), tokens (Task 2).
- Produces:
  - `class MarketplaceScreen extends StatefulWidget { const MarketplaceScreen({required this.cnpj, required this.repo, required this.onFalarComContabilidade}); }` — cria `PendentesController` e `EmitidasController` para o `cnpj` (recria se `cnpj` mudar, via `didUpdateWidget`), escuta `context.watch<AppNavigation>()` e consome `destinoPendente` (`addPostFrameCallback`): troca de aba interna, `destacar(idNfe)`, rola até a nota e abre `DownloadsSheet` ou `ServicoSheet`.
  - `Future<void> compartilharDocumento(Documento d)` em `ui/compartilhar.dart` (grava em `getTemporaryDirectory()` e chama `Share.shareXFiles([XFile(path, mimeType: d.mimeType)])`).
  - Widgets puros e testáveis: `PedidoCard({pedido, selecionado, modoSelecao, onAprovar, onReprovar, onToque, onToqueLongo})`, `NotaCard({nota, destacada, onToque})`, `StatusBadge.deEtiqueta(EtiquetaStatus)`, `IndisponivelView({onFalarComContabilidade})`.

**Layout e comportamento (seguir à risca):**

- `MarketplaceScreen`: `Scaffold` sem AppBar (a Home já tem); topo com `SegmentedButton<MarketplaceAba>` (“Pendentes (n)” | “Emitidas”) estilizado: fundo `DnColors.surface`, selecionado `DnColors.action` com texto `DnColors.onAction`, borda `DnColors.border`, raio pílula; à direita `PeriodoChip` (opções 7/15/30/90 dias, label “Últimos N dias”, abre `showModalBottomSheet` com as opções). Conteúdo em `AnimatedSwitcher` (200 ms, fade).
  - Se **qualquer** controller estiver `indisponivel`, a tela inteira mostra `IndisponivelView`.
- `PendentesView`:
  - `carregando` → `SkeletonList` (6 retângulos `DnColors.surface` com opacidade pulsando 0.4↔1.0 em 900 ms).
  - `erro` → ícone `Icons.cloud_off_outlined`, `mensagemErro`, botão contorno “Tentar novamente” → `carregar()`.
  - `vazio` → ícone `Icons.inbox_outlined`, “Nenhum pedido aguardando aprovação”.
  - `pronto` → `RefreshIndicator` + `ListView.separated` (espaço 12, padding 16). Se `errosMarketplace` não vazio, primeira linha é uma faixa (`DnColors.surfaceRaised`, borda `warning` 1px, ícone `warning_amber`) “Não foi possível carregar {nomes} agora.” Ao chegar a 300 px do fim chama `carregarMais()`; mostra `CircularProgressIndicator` pequeno no rodapé quando `carregandoMais`.
  - Remoção animada: usar `AnimatedList` **ou** `AnimatedSize`+`AnimatedOpacity` por item; requisito mínimo: o cartão aprovado some com fade+slide de 250 ms.
  - `onAprovar` → `HapticFeedback.lightImpact()` e `controller.decidir(p, aprovar: true)`; se voltar mensagem → `SnackBar` com a mensagem.
  - `onReprovar` → `ConfirmarReprovarSheet` (“Reprovar pedido #{id}?” / “O pedido não será faturado.” / botões “Cancelar” e “Reprovar” em `danger`) → se confirmar, `decidir(aprovar: false)`.
  - Seleção: `onToqueLongo` → `alternarSelecao`; com `selecionando`, toque também alterna e os botões do cartão somem (checkbox circular à esquerda). Barra inferior fixa (`DnColors.surfaceRaised`, borda superior `border`) com “{n} selecionados”, botão texto “Cancelar” (`sairSelecao`) e botão primário “Aprovar selecionados” → `aprovarSelecionados()`; erro → SnackBar.
- `PedidoCard`: container `DnColors.surface`, raio 12, borda `DnColors.border` (ou `DnColors.action` 1.5px quando selecionado), padding 16.
  - Linha 1: `MarketplacePill` + id em fonte monoespaçada (`fontFamily: 'monospace'` até a Parte C) cinza.
  - Linha 2: comprador (16, w600, branco).
  - Linha 3: data `dd/MM HH:mm` (cinza, 13) — omitida se nula.
  - Linha 4: valor `NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$')` (20, w700, monoespaçada) + “· N item/itens”.
  - Chips: até 3 `nome × qty` (fundo `surfaceRaised`, raio pílula, 12px, ellipsis com largura máx. 160) + chip “+N”.
  - Botões: `Row` com `Expanded(FilledButton “Aprovar”)` (fundo `action`, texto `onAction`) e `Expanded(OutlinedButton “Reprovar”)` (borda `border`, texto `textSecondary`).
- `EmitidasView`: mesmos estados; vazio = “Nenhuma nota emitida no período”. Lista com `ScrollController`; quando `destaque` muda, rolar até o índice (`Scrollable.ensureVisible` com `GlobalKey` por item) e o `NotaCard` destacado pisca a borda em `action` por 1,5 s.
- `NotaCard`: pílula + `StatusBadge` à direita; destinatário (16 w600); “NF {numero} · Série {serie} · dd/MM/yyyy HH:mm” (cinza 13); se `servico` ou `valorFrete`: “Etiqueta {servico ?? 'Correios'} · R$ frete” (cinza 13); valor (18 w700 mono). Toque → `DownloadsSheet`.
- `StatusBadge.deEtiqueta`: `pronta` → ponto verde + “Etiqueta pronta”; `gerando` → `SizedBox(12)` com `CircularProgressIndicator(strokeWidth: 2)` + “Gerando etiqueta…”; `aguardandoServico` → ponto âmbar + “Escolha o serviço”; `naoIniciada` → `SizedBox.shrink()`.
- `DownloadsSheet(nota, controller)`: título “NF {numero}”, subtítulo destinatário. Se `aguardandoServico`, primeiro item destacado “Escolher serviço (PAC/SEDEX)” → `ServicoSheet`. Itens: `Icons.local_shipping_outlined` “Etiqueta + DANFE (10x15)”, `Icons.description_outlined` “Só DANFE”, `Icons.code` “XML”. Ao tocar: item mostra spinner, chama `controller.baixar`, depois `compartilharDocumento` e fecha o sheet. `NfeMarketException.servicoIndefinido` → fecha e abre `ServicoSheet` com as `cotacoes` da exceção. Outros erros → SnackBar.
- `ServicoSheet(nota, controller, {List<Cotacao>? cotacoesIniciais})`: se `cotacoesIniciais` vazio/nulo, busca `controller.cotacoes(nota.id)` (spinner). Lista de opções: `nome` (w600), “R$ preco · N dias úteis” (prazo omitido se nulo), radio. Se lista vazia: oferecer as duas opções fixas “Correios PAC” (`03298`) e “Correios SEDEX” (`03220`) sem preço. Botão primário “Gerar etiqueta” → `controller.baixar(nota.id, DocumentoTipo.etiquetaDanfe, servicoId: escolhido)` → `compartilharDocumento` → fecha → `emitidas.carregar()` para atualizar o selo.
- `IndisponivelView`: ícone `Icons.storefront_outlined` 48 cinza, “Recurso ainda não disponível para sua conta” (18 w600), “Fale com a contabilidade para ativar o Marketplace.” (cinza), `FilledButton` “Falar com a contabilidade” → `onFalarComContabilidade`.

- [ ] **Step 1: Testes de widget (falham)**

```dart
// APP/test/features/marketplace/widgets_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/pedido_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/nota_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/indisponivel_view.dart';

Widget wrap(Widget w) => MaterialApp(theme: ThemeData.dark(), home: Scaffold(body: SingleChildScrollView(child: w)));

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final pedido = Pedido.fromJson({
    'id': '2089948644', 'marketplace': 'NUVEMSHOP', 'buyer_nome': 'Maria Silva', 'valor': 189.9, 'itens': 5,
    'data': '2026-10-08T14:22:10.000Z',
    'itens_detalhe': [
      {'nome': 'Camisa', 'qty': 1, 'preco': 1}, {'nome': 'Calça', 'qty': 2, 'preco': 1},
      {'nome': 'Meia', 'qty': 1, 'preco': 1}, {'nome': 'Boné', 'qty': 1, 'preco': 1},
    ],
  });

  testWidgets('PedidoCard mostra dados, chips e ações', (t) async {
    var aprovou = false, reprovou = false;
    await t.pumpWidget(wrap(PedidoCard(
      pedido: pedido, selecionado: false, modoSelecao: false,
      onAprovar: () => aprovou = true, onReprovar: () => reprovou = true, onToque: () {}, onToqueLongo: () {},
    )));
    expect(find.text('Nuvemshop'), findsOneWidget);
    expect(find.text('Maria Silva'), findsOneWidget);
    expect(find.textContaining('189,90'), findsOneWidget);
    expect(find.text('Camisa × 1'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget);
    await t.tap(find.text('Aprovar'));
    await t.tap(find.text('Reprovar'));
    expect(aprovou && reprovou, isTrue);
  });

  testWidgets('PedidoCard em modo seleção esconde botões', (t) async {
    await t.pumpWidget(wrap(PedidoCard(
      pedido: pedido, selecionado: true, modoSelecao: true,
      onAprovar: () {}, onReprovar: () {}, onToque: () {}, onToqueLongo: () {},
    )));
    expect(find.text('Aprovar'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  NotaEmitida nota(String status) => NotaEmitida.fromJson({
        'ID': 447, 'NNF': '447', 'SERIE': '1', 'DHEMI': '2026-10-09T16:03:00.000Z', 'MARKETPLACE': 'SHOPEE',
        'DESTINATARIO': 'Fulano', 'VNF': 50, 'SERVICO': 'Correios SEDEX', 'VALOR_FRETE': 24.9, 'etiquetaStatus': status,
      });

  testWidgets('NotaCard: selos por status', (t) async {
    await t.pumpWidget(wrap(NotaCard(nota: nota('pronta'), destacada: false, onToque: () {})));
    expect(find.text('Etiqueta pronta'), findsOneWidget);
    await t.pumpWidget(wrap(NotaCard(nota: nota('aguardando_servico'), destacada: false, onToque: () {})));
    expect(find.text('Escolha o serviço'), findsOneWidget);
    await t.pumpWidget(wrap(NotaCard(nota: nota('gerando'), destacada: false, onToque: () {})));
    expect(find.text('Gerando etiqueta…'), findsOneWidget);
    await t.pumpWidget(wrap(NotaCard(nota: nota('nao_iniciada'), destacada: false, onToque: () {})));
    expect(find.text('Etiqueta pronta'), findsNothing);
    expect(find.textContaining('NF 447 · Série 1'), findsOneWidget);
    expect(find.textContaining('Correios SEDEX'), findsOneWidget);
  });

  testWidgets('IndisponivelView chama a contabilidade', (t) async {
    var chamou = false;
    await t.pumpWidget(wrap(IndisponivelView(onFalarComContabilidade: () => chamou = true)));
    expect(find.text('Recurso ainda não disponível para sua conta'), findsOneWidget);
    await t.tap(find.text('Falar com a contabilidade'));
    expect(chamou, isTrue);
  });
}
```

Run → FAIL.

- [ ] **Step 2: Implementar os widgets e telas** conforme o layout acima. `MarketplaceScreen` usa `ChangeNotifierProvider.value` para expor os dois controllers às views. Carregar `pendentes.carregar()` e `emitidas.carregar()` no `initState` (e de novo em `didUpdateWidget` quando o `cnpj` muda, descartando os controllers antigos).

`ui/compartilhar.dart`:

```dart
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/models.dart';

Future<void> compartilharDocumento(Documento d) async {
  final dir = await getTemporaryDirectory();
  final arquivo = File('${dir.path}/${d.nomeArquivo}');
  await arquivo.writeAsBytes(d.bytes, flush: true);
  await Share.shareXFiles([XFile(arquivo.path, mimeType: d.mimeType)], subject: d.nomeArquivo);
}
```

- [ ] **Step 3: Rodar** — `flutter test test/features/marketplace` → PASS; `flutter analyze lib/features` → sem erros/avisos.

- [ ] **Step 4: Commit**

```bash
git add APP/lib/features/marketplace/ui APP/test/features/marketplace/widgets_test.dart
git commit -m "feat(marketplace): telas de pendentes, emitidas, downloads e escolha de serviço"
```

---

### Task 8: Integração — Home com 4 abas, providers, push e dispositivo

**Files:**
- Modify: `APP/lib/main.dart`, `APP/lib/screens/home_screen.dart`, `APP/lib/services/notification_service.dart`, `APP/lib/providers/auth_provider.dart` (só `selectFilialPorCnpj` + lista de CNPJs), `APP/android/app/src/main/AndroidManifest.xml`, `APP/ios/Runner.xcodeproj/project.pbxproj`
- Create: `APP/ios/Runner/Runner.entitlements`, `APP/lib/features/marketplace/marketplace_dispositivo.dart`, `APP/test/features/marketplace/integracao_test.dart`

**Interfaces:**
- Consumes: tudo acima.
- Produces:
  - `AuthProvider.todosCnpjs → List<String>` (matriz + `currentUser.filiais[*].cnpj`, sem duplicar).
  - `AuthProvider.selecionarPorCnpj(String cnpj)` → seleciona a filial cujo `cnpj` bate, ou a matriz se for o CNPJ do usuário; ignora CNPJ desconhecido.
  - `aplicarDestino(AppNavigation nav, AuthProvider auth, MarketplaceDestino d)` em `marketplace_dispositivo.dart`: se `d.cnpj` != `auth.currentCnpj` e está em `auth.todosCnpjs`, chama `selecionarPorCnpj`; depois `nav.abrirMarketplace(d)`.
  - `MarketplaceDispositivo.registrar(repo, cnpjs)` / `.remover(repo, cnpjs)` usando `FirebaseMessaging.instance.getToken()` e `Platform.isIOS ? 'ios' : 'android'` (no-op se token nulo).
  - `NotificationService.onAbrirPayload` — `static void Function(Map<String, dynamic> data)?` chamado no toque (FCM `onMessageOpenedApp`, `getInitialMessage` e toque em notificação local com payload JSON). Se ainda não houver ouvinte, guarda em `static Map<String,dynamic>? payloadPendente` e entrega quando `onAbrirPayload` for definido.

- [ ] **Step 1: Teste de integração (falha)**

```dart
// APP/test/features/marketplace/integracao_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/features/marketplace/marketplace_dispositivo.dart';

class AuthFake implements AuthDestino {
  AuthFake(this.currentCnpj, this.todosCnpjs);
  @override
  String? currentCnpj;
  @override
  final List<String> todosCnpjs;
  final trocas = <String>[];
  @override
  void selecionarPorCnpj(String cnpj) {
    trocas.add(cnpj);
    currentCnpj = cnpj;
  }
}

void main() {
  test('push de outra filial troca a filial antes de abrir', () {
    final nav = AppNavigation()..aba = AbaApp.chat;
    final auth = AuthFake('11111111000111', ['11111111000111', '22222222000122']);
    aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 9, acao: AcaoNota.downloads, cnpj: '22222222000122'));
    expect(auth.trocas, ['22222222000122']);
    expect(nav.aba, AbaApp.marketplace);
    expect(nav.destinoPendente!.idNfe, 9);
  });

  test('CNPJ desconhecido não troca filial mas abre a aba', () {
    final nav = AppNavigation();
    final auth = AuthFake('11111111000111', ['11111111000111']);
    aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: '99999999000199'));
    expect(auth.trocas, isEmpty);
    expect(nav.destinoPendente, isNotNull);
  });
}
```

Para o teste não depender do `AuthProvider` real (que importa Supabase), `marketplace_dispositivo.dart` define:

```dart
abstract class AuthDestino {
  String? get currentCnpj;
  List<String> get todosCnpjs;
  void selecionarPorCnpj(String cnpj);
}
```
e `AuthProvider` passa a `implements AuthDestino`.

Run → FAIL.

- [ ] **Step 2: `marketplace_dispositivo.dart`**

```dart
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../core/nav/app_navigation.dart';
import 'data/marketplace_repository.dart';

abstract class AuthDestino {
  String? get currentCnpj;
  List<String> get todosCnpjs;
  void selecionarPorCnpj(String cnpj);
}

void aplicarDestino(AppNavigation nav, AuthDestino auth, MarketplaceDestino d) {
  final alvo = d.cnpj;
  if (alvo != null && alvo != auth.currentCnpj && auth.todosCnpjs.contains(alvo)) {
    auth.selecionarPorCnpj(alvo);
  }
  nav.abrirMarketplace(d);
}

class MarketplaceDispositivo {
  static String get _plataforma => Platform.isIOS ? 'ios' : 'android';

  static Future<void> registrar(MarketplaceRepository repo, List<String> cnpjs) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await repo.registrarDispositivo(cnpjs, token, _plataforma);
    } catch (_) {}
  }

  static Future<void> remover(MarketplaceRepository repo, List<String> cnpjs) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await repo.removerDispositivo(cnpjs, token);
      await repo.sair(cnpjs);
    } catch (_) {}
  }
}
```

- [ ] **Step 3: `AuthProvider`**

Acrescentar `implements AuthDestino` e:

```dart
  @override
  List<String> get todosCnpjs {
    final u = _currentUser;
    if (u == null) return const [];
    final lista = <String>[u.cnpj, ...?u.filiais?.map((f) => '${f['cnpj']}')];
    return lista.toSet().toList();
  }

  @override
  void selecionarPorCnpj(String cnpj) {
    final u = _currentUser;
    if (u == null) return;
    if (cnpj == u.cnpj) return selectFilial(null);
    for (final f in u.filiais ?? const <Map<String, dynamic>>[]) {
      if ('${f['cnpj']}' == cnpj) return selectFilial(f);
    }
  }
```

- [ ] **Step 4: `NotificationService` (mínimo para o Marketplace funcionar)**

Em `lib/services/notification_service.dart`:
1. Remover o bloco `bool isSimulator = Platform.isIOS && !kIsWeb; if (isSimulator) { return; }` (desligava push em todo iPhone).
2. Remover a criação de `DEV_TOKEN_iOS_...` (se `getToken()` vier nulo, apenas não registrar).
3. Se a permissão não for concedida, **ainda assim** chamar `_setupFCMHandlers()` (toques continuam funcionando).
4. Criar o canal Android de alta importância antes de mostrar notificações:
```dart
    const canal = AndroidNotificationChannel(
      'dnotas_notifications', 'Notificações DNOTAS',
      description: 'Pedidos, etiquetas e mensagens', importance: Importance.high,
    );
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(canal);
```
   e em `showNotification` usar `AndroidNotificationDetails('dnotas_notifications', 'Notificações DNOTAS', importance: Importance.high, priority: Priority.high)`.
5. iOS em primeiro plano: `await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);` — e então, em `onMessage`, **não** mostrar notificação local no iOS (evita duplicar); no Android continuar mostrando.
6. Ponte de navegação:
```dart
  static void Function(Map<String, dynamic> data)? _onAbrirPayload;
  static Map<String, dynamic>? _payloadPendente;

  static set onAbrirPayload(void Function(Map<String, dynamic> data)? fn) {
    _onAbrirPayload = fn;
    final p = _payloadPendente;
    if (fn != null && p != null) {
      _payloadPendente = null;
      fn(p);
    }
  }

  static void _entregar(Map<String, dynamic> data) {
    final fn = _onAbrirPayload;
    fn == null ? _payloadPendente = data : fn(data);
  }
```
   `_handleFCMNavigation(data)` passa a chamar `_entregar(data)`; `_onNotificationTapped` faz `jsonDecode(response.payload)` (try/catch) e chama `_entregar`.
7. Background handler: garantir que exista no arquivo
```dart
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}
```
   e em `main.dart`, logo após `Firebase.initializeApp`: `FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);`.
8. Remover todos os `print(` deste arquivo (substituir por nada ou `if (kDebugMode) debugPrint(...)` sem token/CNPJ).

- [ ] **Step 5: Plataformas**

`AndroidManifest.xml`, junto das outras `uses-permission`:
```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

`ios/Runner/Runner.entitlements`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>aps-environment</key>
	<string>production</string>
</dict>
</plist>
```
Em `project.pbxproj`: (a) adicionar `PBXFileReference` para `Runner.entitlements` no grupo `Runner` (copiar o padrão da entrada do `GoogleService-Info.plist`, com novo ID de 24 hex único e `lastKnownFileType = text.plist.entitlements`); (b) em **cada** `XCBuildConfiguration` do target Runner (Debug, Release, Profile — as que têm `INFOPLIST_FILE = Runner/Info.plist`), adicionar `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;`. Validar com `plutil -lint ios/Runner.xcodeproj/project.pbxproj` → `OK`. Se `xcodebuild` estiver disponível: `xcodebuild -project ios/Runner.xcodeproj -list` não pode falhar.

- [ ] **Step 6: `main.dart` e Home**

`main.dart`:
- Registrar `FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);` após `Firebase.initializeApp`.
- Providers novos no `MultiProvider`:
```dart
        ChangeNotifierProvider(create: (_) => AppNavigation()),
        Provider(create: (_) => MarketplaceRepository(MarketplaceSession(NfeMarketApi(), SecureKeyValueStore()))),
```
- Corrigir o `FutureBuilder(future: _initializeApp())` dentro do `build`: guardar o future numa variável estática/top-level criada uma vez (`final _inicializacao = _initializeApp();` no topo do arquivo, ou converter `DNotasApp` em `StatefulWidget` e criar em `initState`).

`home_screen.dart`:
- Abas (ordem fixa): `Chat` (`Icons.chat_bubble_outline`), `Marketplace` (`Icons.storefront_outlined`), `Relatórios` (`Icons.bar_chart_outlined`), `Boletos` (`Icons.receipt_long_outlined`). Usar `NavigationBar` (Material 3) com `backgroundColor: DnColors.surface`, `indicatorColor: DnColors.surfaceRaised`, ícone/rótulo selecionado branco, não selecionado `textSecondary`. O índice vem de `context.watch<AppNavigation>().aba` e `onDestinationSelected` chama `nav.irPara(AbaApp.values[i])`.
- Corpo: `IndexedStack` com `ChatScreen`, `MarketplaceScreen(cnpj: auth.currentCnpj!, repo: context.read<MarketplaceRepository>(), onFalarComContabilidade: () => nav.irPara(AbaApp.chat))`, `ReportsScreen`, `BoletosScreen`.
- AppBar `actions`: `FilialSelector`, sino (sem TODO: abre a aba Marketplace › Emitidas — `nav.abrirMarketplace(const MarketplaceDestino(aba: MarketplaceAba.emitidas))`) e avatar `CircleAvatar` (raio 16, fundo `surfaceRaised`, iniciais da empresa em branco 12 w600) que faz `Navigator.push(MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text('Ajustes')), body: SettingsScreen())))`.
- Remover a classe `RequestNFScreen`.
- `initState` da Home:
```dart
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final nav = context.read<AppNavigation>();
      final repo = context.read<MarketplaceRepository>();
      NotificationService.onAbrirPayload = (data) {
        final d = destinoDoPush(data);
        if (d != null) aplicarDestino(nav, auth, d);
      };
      MarketplaceDispositivo.registrar(repo, auth.todosCnpjs);
    });
```
  e no `dispose`: `NotificationService.onAbrirPayload = null;`.
- Logout em `SettingsScreen`: antes de `authProvider.signOut()`, `await MarketplaceDispositivo.remover(context.read<MarketplaceRepository>(), authProvider.todosCnpjs);`. Remover o `Navigator.pushReplacementNamed(context, '/login')` depois do logout se a raiz já troca para `LoginScreen` via `isAuthenticated` (fazer `Navigator.of(context).popUntil((r) => r.isFirst)` para fechar a tela de Ajustes empilhada).

**Ruling já tomado (não perguntar):** a aba inicial passa a ser **Marketplace** (funcionalidade principal desta versão) em vez de Relatórios.

- [ ] **Step 7: Rodar**

```bash
cd APP && flutter test && flutter analyze 2>&1 | grep -E " error | warning " | grep -v "^.*info" ; flutter build apk --debug
```
Expected: todos os testes passam (o antigo `test/widget_test.dart` que monta `DNotasApp` inteiro depende de Firebase/Supabase reais — se falhar por isso, **apagar** esse teste e registrar no relatório); nenhum `error` no analyze; APK debug gerado.

- [ ] **Step 8: Commit**

```bash
git add APP
git commit -m "feat(marketplace): aba no app com 4 abas, push com deep link e registro do aparelho"
```

---

### Task 9: Verificação final e roteiro de teste manual

**Files:**
- Create: `docs/TESTE_MARKETPLACE.md`

- [ ] **Step 1: Verificação automática**

```bash
cd APP && flutter test && flutter analyze lib/features lib/core && flutter build apk --debug
cd ../../NFE_MARKET && npm test
```
Expected: tudo verde.

- [ ] **Step 2: Roteiro de teste manual**

Criar `docs/TESTE_MARKETPLACE.md`:

```markdown
# Teste manual — Marketplace

Pré-requisitos: NFE_MARKET com o branch `app-marketplace-ajustes` publicado; APNs (.p8) cadastrado no Firebase; capability Push no Xcode; aparelho Android 13+ e iPhone reais.

1. Login com um CNPJ que tem empresa no NFE_MARKET → aba Marketplace abre por padrão, lista “Pendentes” carrega (esqueleto → cartões).
2. Login com CNPJ sem empresa no NFE_MARKET → “Recurso ainda não disponível para sua conta”; botão abre o Chat.
3. Aprovar um pedido → vibra, some da lista; no portal web ele aparece como aprovado.
4. Reprovar → pede confirmação; some da lista.
5. Modo avião → Aprovar → cartão volta e aparece aviso.
6. Segurar um cartão → seleção; marcar 2 → “Aprovar selecionados” → somem; chega 1 notificação de resumo.
7. Aba Emitidas → tocar numa nota → “Etiqueta + DANFE (10x15)” → abre compartilhar → imprimir/salvar.
8. “Só DANFE” e “XML” idem.
9. Nota com “Escolha o serviço” → lista PAC/SEDEX com preço/prazo → “Gerar etiqueta” → PDF; ao voltar o selo vira “Etiqueta pronta”.
10. Push “Etiqueta pronta” com app **fechado** → tocar → app abre na nota com o menu de downloads.
11. Push “Escolha o serviço” com app em **segundo plano** → abre direto o seletor.
12. Cliente com filiais: push de uma filial diferente da selecionada → app troca a filial e abre a nota.
13. Período: trocar para 7 e 90 dias nas duas abas.
14. Sair da conta → nenhum push chega mais nesse aparelho para aquele CNPJ.
```

- [ ] **Step 3: Commit**

```bash
git add docs/TESTE_MARKETPLACE.md
git commit -m "docs: roteiro de teste manual do Marketplace"
```

// APP/test/features/marketplace/controllers_test.dart
import 'dart:async';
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


class _SlowRepo extends FakeRepo {
  _SlowRepo(this.gate);
  final Completer<void> gate;
  bool primeira = true;
  @override
  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) async {
    if (primeira) { primeira = false; await gate.future; return; }
  }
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

  test('rollback reinsere no índice original mesmo com lista alterada, e restaura total', () async {
    final gate = Completer<void>();
    final r = _SlowRepo(gate)..paginas = [PaginaPedidos(total: 5, pedidos: [ped('1'), ped('2'), ped('3'), ped('4'), ped('5')], erros: [])];
    final c = PendentesController(r, '1');
    await c.carregar();
    final alvo = c.pedidos[3]; // '4'
    final f = c.decidir(alvo, aprovar: true);
    expect(c.pedidos.map((p) => p.id), ['1', '2', '3', '5']);
    expect(c.total, 4);
    // lista encolhe enquanto a chamada está pendente
    await c.decidir(c.pedidos[0], aprovar: true).then((_) {}, onError: (_) {});
    r.erroDecidir = NfeMarketException.de(NfeMarketErro.rede);
    gate.completeError(NfeMarketException.de(NfeMarketErro.rede));
    final msg = await f;
    expect(msg, isNotNull);
    expect(c.pedidos.map((p) => p.id).contains('4'), isTrue);
    expect(c.pedidos.length, 4);
  });

  test('rollback com lista vazia volta a pronto e clampa índice', () async {
    final gate = Completer<void>();
    final r = _SlowRepo(gate)..paginas = [PaginaPedidos(total: 1, pedidos: [ped('1')], erros: [])];
    final c = PendentesController(r, '1');
    await c.carregar();
    final f = c.decidir(c.pedidos[0], aprovar: true);
    expect(c.estado, CargaEstado.vazio);
    gate.completeError(NfeMarketException.de(NfeMarketErro.rede));
    await f;
    expect(c.pedidos.map((p) => p.id), ['1']);
    expect(c.total, 1);
    expect(c.estado, CargaEstado.pronto);
  });
}

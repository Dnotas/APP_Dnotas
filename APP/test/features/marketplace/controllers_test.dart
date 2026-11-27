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
import 'package:dnotas_app/features/marketplace/state/devolucoes_controller.dart';

Pedido ped(String id) => Pedido.fromJson({'id': id, 'marketplace': 'SHOPEE', 'valor': 10, 'itens': 1});
DevolucaoPendente dev(int id) =>
    DevolucaoPendente.fromJson({'ID': id, 'ID_NFE_ORIGINAL': id, 'ID_PEDIDO': '$id', 'MARKETPLACE': 'SHOPEE', 'STATUS': 'AGUARDANDO'});

class FakeRepo extends MarketplaceRepository {
  FakeRepo() : super(MarketplaceSession(NfeMarketApi(), MemoryKeyValueStore()));
  List<PaginaPedidos> paginas = [];
  Object? erroPendentes;
  Object? erroDecidir;
  final decisoes = <String>[];
  List<Pedido>? lote;
  List<NotaEmitida> notas = [];
  List<PaginaEmitidas>? paginasEmitidas;
  String? ultimoMarketplaceEmitidas;
  String? ultimaBuscaEmitidas;
  int? ultimaPaginaEmitidas;
  List<int>? ultimoLote;
  Object? erroImprimirLote;
  Documento documentoLote = Documento(bytes: const [37, 80, 68, 70], nomeArquivo: 'etiquetas_lote.pdf', mimeType: 'application/pdf');
  List<DevolucaoPendente> devolucoes = [];
  Object? erroDevolucoes;
  Object? erroDecidirDevolucao;
  final decisoesDevolucao = <String>[];
  ResultadoDevolucao resultadoDevolucao = ResultadoDevolucao();
  List<EmpresaVinculada> vinculadas = [];
  bool? ultimoTodasEmpresas;
  int chamadasVinculadas = 0;

  @override
  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30, bool todasEmpresas = false}) async {
    if (erroPendentes != null) throw erroPendentes!;
    ultimoTodasEmpresas = todasEmpresas;
    return paginas[pagina - 1];
  }

  @override
  Future<List<EmpresaVinculada>> empresasVinculadas(String cnpj) async {
    chamadasVinculadas++;
    return vinculadas;
  }

  @override
  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) async {
    if (erroDecidir != null) throw erroDecidir!;
    decisoes.add('${p.id}:$aprovar');
  }

  @override
  Future<void> aprovarLote(String cnpj, List<Pedido> pedidos) async => lote = pedidos;

  @override
  Future<PaginaEmitidas> emitidas(String cnpj, {int pagina = 1, int dias = 15, String? marketplace, String? busca}) async {
    ultimaPaginaEmitidas = pagina;
    ultimoMarketplaceEmitidas = marketplace;
    ultimaBuscaEmitidas = busca;
    if (paginasEmitidas != null) return paginasEmitidas![pagina - 1];
    return PaginaEmitidas(total: notas.length, notas: notas, marketplaces: const []);
  }

  List<TrocaEnvio> trocasFake = [];
  int chamadasTrocas = 0;

  @override
  Future<List<TrocaEnvio>> trocas(String cnpj) async {
    chamadasTrocas++;
    return trocasFake;
  }

  @override
  Future<List<DevolucaoPendente>> devolucoesPendentes(String cnpj) async {
    if (erroDevolucoes != null) throw erroDevolucoes!;
    return devolucoes;
  }

  @override
  Future<ResultadoDevolucao> decidirDevolucao(String cnpj, int id, {required bool aprovar}) async {
    if (erroDecidirDevolucao != null) throw erroDecidirDevolucao!;
    decisoesDevolucao.add('$id:$aprovar');
    return resultadoDevolucao;
  }

  @override
  Future<Documento> imprimirLote(String cnpj, List<int> idsNfe, {String formato = '10x15', Map<String, num>? pacote}) async {
    if (erroImprimirLote != null) throw erroImprimirLote!;
    ultimoLote = idsNfe;
    return documentoLote;
  }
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

class _GateRepo extends FakeRepo {
  final pend = <int, Completer<PaginaPedidos>>{}; // chave: dias*100+pagina
  final emit = <int, Completer<PaginaEmitidas>>{}; // chave: dias*100+pagina
  Completer<void>? loteGate;
  Completer<void>? dec;
  @override
  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30, bool todasEmpresas = false}) =>
      (pend[dias * 100 + pagina] = Completer()).future;
  @override
  Future<PaginaEmitidas> emitidas(String cnpj, {int pagina = 1, int dias = 15, String? marketplace, String? busca}) =>
      (emit[dias * 100 + pagina] = Completer()).future;
  @override
  Future<void> aprovarLote(String cnpj, List<Pedido> pedidos) => loteGate!.future;
  @override
  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) => dec!.future;
}

NotaEmitida nt(int id) => NotaEmitida.fromJson({'ID': id, 'NNF': '$id', 'VNF': 1, 'MARKETPLACE': 'SHOPEE'});
PaginaPedidos pg(List<String> ids, {int? total}) =>
    PaginaPedidos(total: total ?? ids.length, pedidos: ids.map(ped).toList(), erros: []);
PaginaEmitidas pge(List<int> ids, {int? total, List<String> marketplaces = const []}) =>
    PaginaEmitidas(total: total ?? ids.length, notas: ids.map(nt).toList(), marketplaces: marketplaces);
TrocaEnvio troca(int id, {String? dataIso, String status = 'GERADO'}) => TrocaEnvio.fromJson(
      {'ID': id, 'NOME_CLIENTE': 'Cliente $id', 'STATUS': status, if (dataIso != null) 'DT_CRIACAO': dataIso},
    );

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

  test('carrega vinculadas uma vez e manda todasEmpresas quando ligado', () async {
    final r = FakeRepo()
      ..paginas = [pg(['1'])]
      ..vinculadas = [EmpresaVinculada(cnpj: '2')];
    final c = PendentesController(r, '1');
    await c.carregar();
    expect(c.vinculadas.single.cnpj, '2');
    expect(r.ultimoTodasEmpresas, isTrue);
    await c.carregar();
    expect(r.chamadasVinculadas, 1);
  });

  test('alternarTodasEmpresas desliga e recarrega sem o parametro', () async {
    final r = FakeRepo()
      ..paginas = [pg(['1']), pg(['1'])]
      ..vinculadas = [EmpresaVinculada(cnpj: '2')];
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

  test('emitidas: destaque e busca por id', () async {
    final r = FakeRepo()..notas = [NotaEmitida.fromJson({'ID': 447, 'NNF': '447', 'VNF': 1, 'MARKETPLACE': 'SHOPEE'})];
    final c = EmitidasController(r, '1');
    await c.carregar();
    c.destacar(447);
    expect(c.destaque, 447);
    expect(c.nota(447)!.numero, '447');
    expect(c.nota(1), isNull);
  });

  test('itens mescla notas e trocas ordenado por data, mais recente primeiro', () async {
    final r = FakeRepo()
      ..notas = [NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'VNF': 1, 'MARKETPLACE': 'SHOPEE', 'DHEMI': '2026-11-01T00:00:00'})]
      ..trocasFake = [troca(2, dataIso: '2026-11-03T00:00:00')];
    final c = EmitidasController(r, '1');
    await c.carregar();
    expect(c.itens.first, isA<ItemTroca>());
    expect(c.itens.last, isA<ItemNota>());
  });

  test('emitidas: sem notas mas com trocas fica pronto, não vazio', () async {
    final r = FakeRepo()..trocasFake = [troca(9)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    expect(c.estado, CargaEstado.pronto);
    expect(c.itens.single, isA<ItemTroca>());
  });

  test('emitidas: sem notas e sem trocas fica vazio', () async {
    final c = EmitidasController(FakeRepo(), '1');
    await c.carregar();
    expect(c.estado, CargaEstado.vazio);
  });

  test('carregarMais não refaz a busca de trocas', () async {
    final r = FakeRepo()
      ..paginasEmitidas = [pge([1], total: 2), pge([2], total: 2)]
      ..trocasFake = [troca(9)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    final chamadasAntes = r.chamadasTrocas;
    await c.carregarMais();
    expect(r.chamadasTrocas, chamadasAntes);
    expect(c.trocas.single.id, 9);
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

  test('pendentes: resposta antiga de mudarDias é descartada', () async {
    final r = _GateRepo();
    final c = PendentesController(r, '1');
    final f7 = c.mudarDias(7);
    final f90 = c.mudarDias(90);
    await Future<void>.delayed(Duration.zero);
    r.pend[9001]!.complete(pg(['90']));
    await f90;
    r.pend[701]!.complete(pg(['7']));
    await f7;
    expect(c.pedidos.map((p) => p.id), ['90']);
    expect(c.dias, 90);
  });

  test('emitidas: resposta antiga de mudarDias é descartada', () async {
    final r = _GateRepo();
    final c = EmitidasController(r, '1');
    final f7 = c.mudarDias(7);
    final f90 = c.mudarDias(90);
    r.emit[9001]!.complete(pge([90]));
    await f90;
    r.emit[701]!.complete(pge([7]));
    await f7;
    expect(c.notas.map((n) => n.id), [90]);
  });

  test('emitidas: carregarMais concatena sem duplicar', () async {
    final r = FakeRepo()..paginasEmitidas = [pge([1], total: 2), pge([2], total: 2)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    expect(c.temMais, isTrue);
    await c.carregarMais();
    expect(c.notas.map((n) => n.id), [1, 2]);
    expect(c.temMais, isFalse);
  });

  test('emitidas: mudarMarketplace recarrega do zero e reseta paginacao', () async {
    final r = FakeRepo()..notas = [nt(1)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    await c.mudarMarketplace('SHOPEE');
    expect(c.marketplaceSelecionado, 'SHOPEE');
    expect(r.ultimoMarketplaceEmitidas, 'SHOPEE');
    expect(r.ultimaPaginaEmitidas, 1);
  });

  test('emitidas: carregar limpa a seleção (evita imprimir notas fora da tela)', () async {
    final r = FakeRepo()..notas = [nt(1), nt(2)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    c.alternarSelecao(c.notas[0]);
    expect(c.selecionando, isTrue);
    await c.mudarMarketplace('SHOPEE');
    expect(c.selecionando, isFalse);
    expect(c.selecionados, isEmpty);
  });

  test('emitidas: mudarBusca recarrega do zero', () async {
    final r = FakeRepo()..notas = [nt(1)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    await c.mudarBusca('447');
    expect(c.busca, '447');
    expect(r.ultimaBuscaEmitidas, '447');
    expect(r.ultimaPaginaEmitidas, 1);
  });

  test('emitidas: alternarSelecao e imprimirSelecionadas chamam o repo com os ids certos', () async {
    final r = FakeRepo()..notas = [nt(1), nt(2), nt(3)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    c.alternarSelecao(c.notas[0]);
    c.alternarSelecao(c.notas[2]);
    expect(c.selecionando, isTrue);
    final erro = await c.imprimirSelecionadas();
    expect(erro, isNull);
    expect(r.ultimoLote, [1, 3]);
    expect(c.ultimoDocumentoGerado, r.documentoLote);
    expect(c.selecionando, isFalse);
    expect(c.imprimindoLote, isFalse);
  });

  test('emitidas: imprimirSelecionadas propaga erro sem perder a selecao', () async {
    final r = FakeRepo()
      ..notas = [nt(1), nt(2)]
      ..erroImprimirLote = NfeMarketException.de(NfeMarketErro.rede);
    final c = EmitidasController(r, '1');
    await c.carregar();
    c.alternarSelecao(c.notas[0]);
    final erro = await c.imprimirSelecionadas();
    expect(erro, isNotNull);
    expect(c.selecionando, isTrue);
    expect(c.selecionados, {c.notas[0].id});
  });

  test('emitidas: imprimirSelecionadas zera o documento anterior quando nada é feito', () async {
    final r = FakeRepo()..notas = [nt(1)];
    final c = EmitidasController(r, '1');
    await c.carregar();
    c.alternarSelecao(c.notas[0]);
    await c.imprimirSelecionadas();
    expect(c.ultimoDocumentoGerado, isNotNull);
    // sem seleção: a guarda de "nada selecionado" não deve deixar o documento antigo passando por novo
    final erro = await c.imprimirSelecionadas();
    expect(erro, isNull);
    expect(c.ultimoDocumentoGerado, isNull);
  });

  test('emitidas: resposta de carregarMais antiga é descartada ao mudar o filtro no meio', () async {
    final r = _GateRepo();
    final c = EmitidasController(r, '1');
    var f = c.carregar();
    r.emit[1501]!.complete(pge([1], total: 3));
    await f;
    final fm = c.carregarMais();
    final fc = c.mudarMarketplace('SHOPEE');
    r.emit[1501]!.complete(pge([9], total: 3));
    await fc;
    r.emit[1502]!.complete(pge([2], total: 3));
    await fm;
    expect(c.notas.map((n) => n.id), [9]);
  });

  test('carregarMais em voo e depois carregar: página antiga não é anexada', () async {
    final r = _GateRepo();
    final c = PendentesController(r, '1');
    var f = c.carregar();
    await Future<void>.delayed(Duration.zero);
    r.pend[3001]!.complete(pg(['1'], total: 3));
    await f;
    final fm = c.carregarMais();
    expect(c.carregandoMais, isTrue);
    final fc = c.carregar();
    expect(c.carregandoMais, isFalse);
    r.pend[3001]!.complete(pg(['9'], total: 3));
    await fc;
    r.pend[3002]!.complete(pg(['2'], total: 3));
    await fm;
    expect(c.pedidos.map((p) => p.id), ['9']);
    expect(c.carregandoMais, isFalse);
  });

  test('dispose durante carregar não lança', () async {
    final r = _GateRepo();
    final c = PendentesController(r, '1');
    final f = c.carregar();
    c.dispose();
    await Future<void>.delayed(Duration.zero);
    r.pend[3001]!.complete(pg(['1']));
    await f;
    final e = EmitidasController(r, '1');
    final fe = e.carregar();
    e.dispose();
    r.emit[1501]!.complete(pge([1]));
    await fe;
  });

  test('lote usa seleção capturada; seleção feita durante a chamada permanece', () async {
    final r = _GateRepo()..loteGate = Completer();
    final c = PendentesController(r, '1');
    final f = c.carregar();
    await Future<void>.delayed(Duration.zero);
    r.pend[3001]!.complete(pg(['1', '2', '3']));
    await f;
    c.alternarSelecao(c.pedidos[0]);
    final fl = c.aprovarSelecionados();
    expect(c.aprovandoLote, isTrue);
    expect(await c.aprovarSelecionados(), isNull); // reentrada ignorada
    c.alternarSelecao(c.pedidos[1]); // '2' durante a chamada
    r.loteGate!.complete();
    expect(await fl, isNull);
    expect(c.aprovandoLote, isFalse);
    expect(c.pedidos.map((p) => p.id), ['2', '3']);
    expect(c.total, 2);
    expect(c.selecionados, {c.pedidos[0].chave});
  });

  test('rollback de decidir é ignorado após recarga', () async {
    final r = _GateRepo()..dec = Completer();
    final c = PendentesController(r, '1');
    var f = c.carregar();
    await Future<void>.delayed(Duration.zero);
    r.pend[3001]!.complete(pg(['1', '2']));
    await f;
    final fd = c.decidir(c.pedidos[0], aprovar: true);
    f = c.carregar();
    r.pend[3001]!.complete(pg(['2', '5']));
    await f;
    r.dec!.completeError(NfeMarketException.de(NfeMarketErro.rede));
    expect(await fd, isNotNull);
    expect(c.pedidos.map((p) => p.id), ['2', '5']);
    expect(c.total, 2);
  });

  test('devolucoes: carrega e decide com remoção otimista', () async {
    final r = FakeRepo()..devolucoes = [dev(5), dev(6)];
    final c = DevolucoesController(r, '1');
    await c.carregar();
    expect(c.estado, CargaEstado.pronto);
    expect(c.pendentes.map((d) => d.id), [5, 6]);
    final erro = await c.decidir(dev(5), aprovar: true);
    expect(erro, isNull);
    expect(c.pendentes.map((d) => d.id), [6]);
    expect(r.decisoesDevolucao, ['5:true']);
  });

  test('devolucoes: aprovar expõe o nnf/serie da nota emitida', () async {
    final r = FakeRepo()
      ..devolucoes = [dev(5)]
      ..resultadoDevolucao = ResultadoDevolucao(nnf: '900', serie: '1');
    final c = DevolucoesController(r, '1');
    await c.carregar();
    await c.decidir(dev(5), aprovar: true);
    expect(c.ultimoResultado?.nnf, '900');
    expect(c.ultimoResultado?.serie, '1');
  });

  test('devolucoes: rejeitar não expõe nnf/serie', () async {
    final r = FakeRepo()..devolucoes = [dev(5)];
    final c = DevolucoesController(r, '1');
    await c.carregar();
    await c.decidir(dev(5), aprovar: false);
    expect(c.ultimoResultado, isNull);
  });

  test('devolucoes: lista vazia → vazio', () async {
    final c = DevolucoesController(FakeRepo(), '1');
    await c.carregar();
    expect(c.estado, CargaEstado.vazio);
  });

  test('devolucoes: indisponível', () async {
    final c = DevolucoesController(FakeRepo()..erroDevolucoes = NfeMarketException.de(NfeMarketErro.indisponivel), '1');
    await c.carregar();
    expect(c.estado, CargaEstado.indisponivel);
  });

  test('devolucoes: decidir desfaz remoção em erro', () async {
    final r = FakeRepo()..devolucoes = [dev(5)];
    final c = DevolucoesController(r, '1');
    await c.carregar();
    r.erroDecidirDevolucao = NfeMarketException.de(NfeMarketErro.rede);
    final erro = await c.decidir(dev(5), aprovar: false);
    expect(erro, isNotNull);
    expect(c.pendentes.map((d) => d.id), [5]);
    expect(c.estado, CargaEstado.pronto);
  });
}

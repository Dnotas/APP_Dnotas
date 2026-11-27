// APP/test/features/marketplace/widgets_test.dart
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/cep_service.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'fake_adapter.dart';
import 'package:dnotas_app/features/marketplace/ui/compartilhar.dart';
import 'package:dnotas_app/features/marketplace/ui/marketplace_screen.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/barra_selecao.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/estado_view.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/pedido_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/nota_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/troca_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/devolucao_card.dart';
import 'package:dnotas_app/features/marketplace/ui/sheets/confirmar_devolucao_sheet.dart';
import 'package:dnotas_app/features/marketplace/ui/sheets/reversa_vinculada_sheet.dart';
import 'package:dnotas_app/features/marketplace/ui/sheets/troca_sheet.dart';
import 'package:dnotas_app/features/marketplace/state/emitidas_controller.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/estilo.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/indisponivel_view.dart';

Widget wrap(Widget w) => MaterialApp(theme: ThemeData.dark(), home: Scaffold(body: SingleChildScrollView(child: w)));

class _RepoFalso extends MarketplaceRepository {
  _RepoFalso({this.indisponivel = false}) : super(MarketplaceSession(NfeMarketApi(), MemoryKeyValueStore()));
  bool indisponivel;
  final decisoes = <String>[];
  int cargasPendentes = 0;
  int cargasEmitidas = 0;

  @override
  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) async =>
      decisoes.add('${p.id}:${aprovar ? 'APROVADO' : 'REPROVADO'}');

  @override
  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30, bool todasEmpresas = false}) async {
    cargasPendentes++;
    ultimoTodasEmpresas = todasEmpresas;
    if (indisponivel) throw NfeMarketException.de(NfeMarketErro.indisponivel);
    return PaginaPedidos.fromJson({
      'total': 1,
      'pedidos': [
        {'id': '555', 'marketplace': 'SHOPEE', 'buyer_nome': 'João Souza', 'valor': 42, 'itens': 1},
      ],
    });
  }

  List<NotaEmitida> notas = [];
  List<PaginaEmitidas>? paginasEmitidas;
  String? ultimoMarketplaceEmitidas;
  String? ultimaBuscaEmitidas;
  int? ultimaPaginaEmitidas;
  List<int>? ultimoLote;
  Map<String, num>? ultimoPacoteLote;
  Documento documentoLote =
      Documento(bytes: const [37, 80, 68, 70], nomeArquivo: 'etiquetas_lote.pdf', mimeType: 'application/pdf');

  bool soEm90Dias = false;
  final servicosPedidos = <String?>[];
  Object? erroEmitidas;

  @override
  Future<PaginaEmitidas> emitidas(String cnpj,
      {int pagina = 1, int dias = 15, String? marketplace, String? busca}) async {
    cargasEmitidas++;
    ultimoMarketplaceEmitidas = marketplace;
    ultimaBuscaEmitidas = busca;
    ultimaPaginaEmitidas = pagina;
    final erro = erroEmitidas;
    if (erro != null) throw erro;
    if (paginasEmitidas != null) return paginasEmitidas![pagina - 1];
    final lista = soEm90Dias && dias != 90 ? <NotaEmitida>[] : notas;
    return PaginaEmitidas(total: lista.length, notas: lista, marketplaces: const ['SHOPEE', 'SHEIN']);
  }

  @override
  Future<Documento> documento(String cnpj, int idNfe, DocumentoTipo tipo, {String? servicoId}) async {
    servicosPedidos.add(servicoId);
    return Documento(bytes: [37, 80, 68, 70], nomeArquivo: 'etiqueta_danfe_$idNfe.pdf', mimeType: 'application/pdf');
  }

  @override
  Future<List<Cotacao>> cotacoes(String cnpj, int idNfe) async => [];

  List<DevolucaoPendente> devolucoes = [];
  ResultadoDevolucao resultadoDevolucao = ResultadoDevolucao();
  final decisoesDevolucao = <String>[];
  List<EmpresaVinculada> vinculadas = [];
  bool? ultimoTodasEmpresas;
  List<TrocaEnvio> trocasFake = [];
  int? ultimaTrocaBaixada;
  Documento documentoTroca =
      Documento(bytes: const [37, 80, 68, 70], nomeArquivo: 'etiqueta_troca.pdf', mimeType: 'application/pdf');

  @override
  Future<List<TrocaEnvio>> trocas(String cnpj) async => trocasFake;

  @override
  Future<Documento> etiquetaTroca(String cnpj, int idTroca, {Duration? timeout}) async {
    ultimaTrocaBaixada = idTroca;
    return documentoTroca;
  }

  Object? erroGerarTroca;
  Map<String, dynamic>? ultimoDestinatarioTroca;
  Map<String, dynamic>? ultimoRemetenteReversa;
  Map<String, num>? ultimoPacoteTroca;

  @override
  Future<Documento> gerarEtiquetaTroca(String cnpj,
      {required Map<String, dynamic> destinatario, required Map<String, num> pacote, String? observacao}) async {
    ultimoDestinatarioTroca = destinatario;
    ultimoPacoteTroca = pacote;
    final erro = erroGerarTroca;
    if (erro != null) throw erro;
    return documentoTroca;
  }

  @override
  Future<Documento> gerarEtiquetaReversaAvulsa(String cnpj,
      {required Map<String, dynamic> remetente, required Map<String, num> pacote, String? observacao}) async {
    ultimoRemetenteReversa = remetente;
    ultimoPacoteTroca = pacote;
    final erro = erroGerarTroca;
    if (erro != null) throw erro;
    return documentoTroca;
  }

  @override
  Future<List<DevolucaoPendente>> devolucoesPendentes(String cnpj) async {
    if (indisponivel) throw NfeMarketException.de(NfeMarketErro.indisponivel);
    return devolucoes;
  }

  @override
  Future<List<EmpresaVinculada>> empresasVinculadas(String cnpj) async => vinculadas;

  @override
  Future<ResultadoDevolucao> decidirDevolucao(String cnpj, int id, {required bool aprovar}) async {
    decisoesDevolucao.add('$id:$aprovar');
    return resultadoDevolucao;
  }

  @override
  Future<Documento> imprimirLote(String cnpj, List<int> idsNfe, {String formato = '10x15', Map<String, num>? pacote}) async {
    ultimoLote = idsNfe;
    ultimoPacoteLote = pacote;
    return documentoLote;
  }

  List<EnvioParaReversa> enviosReversaFake = [];
  String? ultimaBuscaReversa;
  int? ultimoIdEnvioReversaVinculada;
  String? ultimoServicoIdReversaVinculada;
  Object? erroReversaVinculada;

  @override
  Future<List<EnvioParaReversa>> buscarEnviosParaReversa(String cnpj, String busca) async {
    ultimaBuscaReversa = busca;
    return enviosReversaFake;
  }

  @override
  Future<Documento> gerarEtiquetaReversaVinculada(String cnpj, {required int idEnvio, required String servicoId}) async {
    ultimoIdEnvioReversaVinculada = idEnvio;
    ultimoServicoIdReversaVinculada = servicoId;
    final erro = erroReversaVinculada;
    if (erro != null) throw erro;
    return documentoTroca;
  }
}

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

  testWidgets('PedidoCard mostra aviso quando a emissão falhou', (t) async {
    final comErro = Pedido.fromJson({
      'id': '1', 'marketplace': 'SHOPEE', 'valor': 10, 'itens': 1, 'ultimo_erro': 'CPF do destinatario invalido',
    });
    await t.pumpWidget(wrap(PedidoCard(
      pedido: comErro, selecionado: false, modoSelecao: false,
      onAprovar: () {}, onReprovar: () {}, onToque: () {}, onToqueLongo: () {},
    )));
    expect(find.textContaining('CPF do destinatario invalido'), findsOneWidget);
  });

  testWidgets('PedidoCard sem erro de emissão não mostra aviso', (t) async {
    await t.pumpWidget(wrap(PedidoCard(
      pedido: pedido, selecionado: false, modoSelecao: false,
      onAprovar: () {}, onReprovar: () {}, onToque: () {}, onToqueLongo: () {},
    )));
    expect(find.byIcon(Icons.warning_amber), findsNothing);
  });

  testWidgets('PedidoCard mostra o nome da empresa vinculada quando o pedido é dela', (t) async {
    final deVinculada = Pedido.fromJson({
      'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1,
      'empresa_cnpj': '22222222000122', 'empresa_nome': 'Outra Loja',
    });
    await t.pumpWidget(wrap(PedidoCard(
      pedido: deVinculada, selecionado: false, modoSelecao: false,
      onAprovar: () {}, onReprovar: () {}, onToque: () {}, onToqueLongo: () {},
    )));
    expect(find.text('Outra Loja'), findsOneWidget);

    await t.pumpWidget(wrap(PedidoCard(
      pedido: pedido, selecionado: false, modoSelecao: false,
      onAprovar: () {}, onReprovar: () {}, onToque: () {}, onToqueLongo: () {},
    )));
    expect(find.text('Outra Loja'), findsNothing);
  });

  testWidgets('DevolucaoCard aguardando mostra ações; em andamento não mostra', (t) async {
    final aguardando = DevolucaoPendente.fromJson({
      'ID': 5, 'ID_NFE_ORIGINAL': 447, 'ID_PEDIDO': '900', 'MARKETPLACE': 'SHOPEE',
      'MOTIVO': 'Produto com defeito', 'STATUS': 'AGUARDANDO', 'NNF': '447', 'SERIE': '1',
    });
    var aprovou = false, rejeitou = false;
    await t.pumpWidget(wrap(DevolucaoCard(
      devolucao: aguardando, onAprovar: () => aprovou = true, onRejeitar: () => rejeitou = true,
    )));
    expect(find.text('Aprovar e emitir'), findsOneWidget);
    expect(find.text('Rejeitar'), findsOneWidget);
    await t.tap(find.text('Aprovar e emitir'));
    await t.tap(find.text('Rejeitar'));
    expect(aprovou && rejeitou, isTrue);

    final emAndamento = DevolucaoPendente.fromJson({
      'ID': 6, 'ID_NFE_ORIGINAL': 448, 'ID_PEDIDO': '901', 'MARKETPLACE': 'SHEIN', 'STATUS': 'EM_ANDAMENTO',
    });
    await t.pumpWidget(wrap(DevolucaoCard(devolucao: emAndamento, onAprovar: () {}, onRejeitar: () {})));
    expect(find.text('Aprovar e emitir'), findsNothing);
    expect(find.text('Rejeitar'), findsNothing);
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

  testWidgets('NotaCard: toque longo entra em seleção; toque alterna a marca', (t) async {
    var toqueLongo = false, toque = false;
    await t.pumpWidget(wrap(NotaCard(
      nota: nota('pronta'), destacada: false, onToque: () => toque = true, onToqueLongo: () => toqueLongo = true,
    )));
    await t.longPress(find.byType(NotaCard));
    expect(toqueLongo, isTrue);

    await t.pumpWidget(wrap(NotaCard(
      nota: nota('pronta'), destacada: false, selecionado: true, modoSelecao: true,
      onToque: () => toque = true, onToqueLongo: () {},
    )));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await t.tap(find.byType(NotaCard));
    expect(toque, isTrue);
  });

  testWidgets('TrocaCard: troca normal mostra botão único; reversa mostra rastreio copiável', (t) async {
    var baixouNormal = false, baixouReversa = false;
    final normal = TrocaEnvio.fromJson({
      'ID': 1, 'NOME_CLIENTE': 'Ana', 'SERVICO': 'Correios PAC', 'STATUS': 'GERADO', 'COD_RASTREIO': 'AB111',
    });
    await t.pumpWidget(wrap(TrocaCard(troca: normal, onBaixar: () => baixouNormal = true)));
    expect(find.text('Baixar Etiqueta'), findsOneWidget);
    expect(find.text('Baixar PDF (opcional)'), findsNothing);
    expect(find.text('Gerada'), findsOneWidget);
    await t.tap(find.text('Baixar Etiqueta'));
    expect(baixouNormal, isTrue);

    final reversa = TrocaEnvio.fromJson({
      'ID': 2, 'NOME_CLIENTE': 'Bia', 'SERVICO': 'PAC Reverso', 'STATUS': 'AGUARDANDO', 'COD_RASTREIO': 'CD222',
    });
    await t.pumpWidget(wrap(TrocaCard(troca: reversa, onBaixar: () => baixouReversa = true)));
    expect(find.text('CD222'), findsOneWidget);
    expect(find.text('Baixar PDF (opcional)'), findsOneWidget);
    expect(find.text('Aguardando rótulo'), findsOneWidget);
    await t.tap(find.text('Baixar PDF (opcional)'));
    expect(baixouReversa, isTrue);
  });

  testWidgets('IndisponivelView chama a contabilidade', (t) async {
    var chamou = false;
    await t.pumpWidget(wrap(IndisponivelView(onFalarComContabilidade: () => chamou = true)));
    expect(find.text('Recurso ainda não disponível para sua conta'), findsOneWidget);
    await t.tap(find.text('Falar com a contabilidade'));
    expect(chamou, isTrue);
    expect(find.text('Tentar novamente'), findsNothing);
  });

  testWidgets('IndisponivelView oferece Tentar novamente', (t) async {
    var tentou = false;
    await t.pumpWidget(wrap(IndisponivelView(onFalarComContabilidade: () {}, onTentarNovamente: () => tentou = true)));
    await t.tap(find.text('Tentar novamente'));
    expect(tentou, isTrue);
  });

  Widget tela(MarketplaceRepository repo, [AppNavigation? nav]) => ChangeNotifierProvider<AppNavigation>.value(
        value: nav ?? AppNavigation(),
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: MarketplaceScreen(cnpj: '12345678000199', repo: repo, onFalarComContabilidade: () {}),
        ),
      );

  testWidgets('MarketplaceScreen mostra a lista de pendentes', (t) async {
    await t.pumpWidget(tela(_RepoFalso()));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('João Souza'), findsOneWidget);
    expect(find.text('Pendentes (1)'), findsOneWidget);
    expect(find.text('Shopee'), findsOneWidget);
  });

  testWidgets('sem empresas vinculadas, não mostra o switch de ver todas juntas', (t) async {
    await t.pumpWidget(tela(_RepoFalso()));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Ver pedidos das empresas vinculadas juntos'), findsNothing);
  });

  testWidgets('com empresas vinculadas, o switch aparece e alterna todasEmpresas', (t) async {
    final repo = _RepoFalso()..vinculadas = [EmpresaVinculada(cnpj: '2', fantasia: 'Loja B')];
    await t.pumpWidget(tela(repo));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Ver pedidos das empresas vinculadas juntos'), findsOneWidget);
    expect(repo.ultimoTodasEmpresas, isTrue);

    await t.tap(find.byType(Switch));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(repo.ultimoTodasEmpresas, isFalse);
  });

  testWidgets('MarketplaceScreen mostra Indisponível quando a conta não tem acesso', (t) async {
    await t.pumpWidget(tela(_RepoFalso(indisponivel: true)));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Recurso ainda não disponível para sua conta'), findsOneWidget);
  });

  testWidgets('MarketplaceScreen em tela estreita: aprovar some o cartão e seleção mostra a barra', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = _RepoFalso();
    await t.pumpWidget(tela(repo));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('AGUARDANDO APROVAÇÃO'), findsOneWidget);
    expect(find.text('Últimos 30 dias'), findsOneWidget);

    await t.longPress(find.text('João Souza'));
    await t.pump();
    expect(find.text('Aprovar selecionados'), findsOneWidget);
    expect(find.text('Aprovar'), findsNothing);
    await t.tap(find.text('Cancelar'));
    await t.pump();
    expect(find.text('Aprovar selecionados'), findsNothing);

    await t.tap(find.text('Aprovar'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(repo.decisoes, ['555:APROVADO']);
    expect(find.text('João Souza'), findsNothing);
    expect(find.text('Nenhum pedido aguardando aprovação'), findsOneWidget);
  });

  Future<void> _irParaEmitidas(WidgetTester t, _RepoFalso repo) async {
    final nav = AppNavigation()..abrirMarketplace(const MarketplaceDestino(aba: MarketplaceAba.emitidas));
    await t.pumpWidget(tela(repo, nav));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> _irParaDevolucoes(WidgetTester t, _RepoFalso repo) async {
    final nav = AppNavigation()..abrirMarketplace(const MarketplaceDestino(aba: MarketplaceAba.devolucoes));
    await t.pumpWidget(tela(repo, nav));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Devoluções: pede confirmação antes de decidir e avisa o nnf/serie ao aprovar', (t) async {
    final d = DevolucaoPendente.fromJson({
      'ID': 5, 'ID_NFE_ORIGINAL': 447, 'ID_PEDIDO': '900', 'MARKETPLACE': 'SHOPEE', 'STATUS': 'AGUARDANDO',
      'NNF': '447', 'SERIE': '1',
    });
    final repo = _RepoFalso()
      ..devolucoes = [d]
      ..resultadoDevolucao = ResultadoDevolucao(nnf: '900', serie: '1');
    await _irParaDevolucoes(t, repo);

    await t.tap(find.text('Aprovar e emitir'));
    await t.pumpAndSettle();
    expect(find.text('Aprovar e emitir a devolução?'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
    expect(repo.decisoesDevolucao, isEmpty);
    expect(find.byType(ConfirmarDevolucaoSheet), findsNothing);

    await t.tap(find.text('Aprovar e emitir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Aprovar e emitir').last);
    await t.pumpAndSettle();

    expect(repo.decisoesDevolucao, ['5:true']);
    expect(find.textContaining('900/1'), findsOneWidget);
  });

  testWidgets('Emitidas: filtro por marketplace chama mudarMarketplace', (t) async {
    final repo = _RepoFalso()..notas = [nota('pronta')];
    await _irParaEmitidas(t, repo);
    expect(find.text('Todos'), findsOneWidget);

    await t.tap(find.text('Todos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Shein'));
    await t.pumpAndSettle();

    expect(repo.ultimoMarketplaceEmitidas, 'SHEIN');
    expect(find.text('Shein'), findsOneWidget);
  });

  testWidgets('Emitidas: busca com debounce chama mudarBusca', (t) async {
    final repo = _RepoFalso()..notas = [nota('pronta')];
    await _irParaEmitidas(t, repo);

    await t.enterText(find.byType(TextField), '447');
    await t.pump(const Duration(milliseconds: 500));

    expect(repo.ultimaBuscaEmitidas, '447');
  });

  testWidgets('Emitidas: rola até o fim e carrega mais', (t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final n1 = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Um', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final n2 = NotaEmitida.fromJson({'ID': 2, 'NNF': '2', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Dois', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final repo = _RepoFalso()
      ..paginasEmitidas = [
        PaginaEmitidas(total: 2, notas: [n1], marketplaces: const []),
        PaginaEmitidas(total: 2, notas: [n2], marketplaces: const []),
      ];
    await _irParaEmitidas(t, repo);
    expect(find.text('Um'), findsOneWidget);
    expect(find.text('Dois'), findsNothing);

    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await t.pumpAndSettle();

    expect(repo.ultimaPaginaEmitidas, 2);
    expect(find.text('Dois'), findsOneWidget);
  });

  testWidgets('Emitidas: mostra trocas junto das notas e baixa a etiqueta pelo card', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final n1 = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Um', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final repo = _RepoFalso()
      ..notas = [n1]
      ..trocasFake = [TrocaEnvio.fromJson({'ID': 2, 'NOME_CLIENTE': 'Bia', 'STATUS': 'GERADO', 'DT_CRIACAO': '2026-11-03T00:00:00'})];
    await _irParaEmitidas(t, repo);

    expect(find.byType(TrocaCard), findsOneWidget);
    await t.tap(find.text('Baixar Etiqueta'));
    await t.pumpAndSettle();
    expect(repo.ultimaTrocaBaixada, 2);
  });

  Future<_RepoFalso> abrirTrocaSheetDeTeste(WidgetTester t, {required bool modoReversa}) async {
    // Formulário é o maior do Marketplace: dá uma viewport alta para que tudo
    // (inclusive o botão "Gerar etiqueta") caiba sem precisar de scroll no teste.
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final repo = _RepoFalso();
    final controller = EmitidasController(repo, '12345678000199');
    await t.pumpWidget(wrap(Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => abrirTrocaSheet(context, controller,
            modoReversa: modoReversa, cepService: CepService(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(500, {})))),
        child: const Text('abrir'),
      ),
    )));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    return repo;
  }

  Future<void> _preencherCampo(WidgetTester t, String campo, String valor) async {
    await t.enterText(find.byKey(ValueKey('campo_$campo')), valor);
  }

  Future<void> _preencherPacoteBasico(WidgetTester t) async {
    await _preencherCampo(t, 'nome', 'Ana');
    await _preencherCampo(t, 'cep', '01001000');
    await _preencherCampo(t, 'altura', '10');
    await _preencherCampo(t, 'largura', '10');
    await _preencherCampo(t, 'comprimento', '10');
  }

  Future<void> _tocarGerarEtiqueta(WidgetTester t) async {
    await t.tap(find.text('Gerar etiqueta'));
  }

  testWidgets('TrocaSheet troca normal: não exige cpfCnpj/email, gera e compartilha', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final repo = await abrirTrocaSheetDeTeste(t, modoReversa: false);

    await _preencherPacoteBasico(t);
    await _tocarGerarEtiqueta(t);
    await t.pumpAndSettle();

    expect(repo.ultimoDestinatarioTroca?['nome'], 'Ana');
    expect(repo.ultimoPacoteTroca, {'altura': 10, 'largura': 10, 'comprimento': 10});
    expect(find.text('Gerar etiqueta'), findsNothing);
  });

  testWidgets('TrocaSheet reversa: exige cpfCnpj e email antes de chamar o repositório', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final repo = await abrirTrocaSheetDeTeste(t, modoReversa: true);

    await _preencherPacoteBasico(t);
    await _tocarGerarEtiqueta(t);
    await t.pump();

    expect(repo.ultimoRemetenteReversa, isNull);
    expect(find.textContaining('CPF/CNPJ'), findsWidgets);

    await _preencherCampo(t, 'cpfCnpj', '12345678900');
    await _preencherCampo(t, 'email', 'ana@exemplo.com');
    await _tocarGerarEtiqueta(t);
    await t.pumpAndSettle();

    expect(repo.ultimoRemetenteReversa?['cpfCnpj'], '12345678900');
  });

  testWidgets('TrocaSheet bloqueia peso acima de 30kg e medida acima de 105cm', (t) async {
    final repo = await abrirTrocaSheetDeTeste(t, modoReversa: false);
    await _preencherPacoteBasico(t);
    await _preencherCampo(t, 'peso', '35');

    await _tocarGerarEtiqueta(t);
    await t.pump();
    expect(repo.ultimoDestinatarioTroca, isNull);
    expect(find.textContaining('30kg'), findsOneWidget);

    await _preencherCampo(t, 'peso', '');
    await _preencherCampo(t, 'altura', '110');
    await _tocarGerarEtiqueta(t);
    await t.pump();
    expect(repo.ultimoDestinatarioTroca, isNull);
    expect(find.textContaining('105cm'), findsOneWidget);
  });

  testWidgets('TrocaSheet: CEP que não resolve não trava o formulário', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final repo = await abrirTrocaSheetDeTeste(t, modoReversa: false);

    await _preencherCampo(t, 'cep', '00000000');
    await t.tap(find.byKey(const ValueKey('campo_nome'))); // tira o foco do CEP
    await t.pumpAndSettle();

    await _preencherPacoteBasico(t);
    await _tocarGerarEtiqueta(t);
    await t.pumpAndSettle();

    expect(repo.ultimoDestinatarioTroca?['nome'], 'Ana');
  });

  testWidgets('TrocaSheet: etiqueta pendente (espera esgotada) fecha a sheet, avisa e recarrega — não convida a reenviar', (t) async {
    final repo = await abrirTrocaSheetDeTeste(t, modoReversa: false);
    repo.erroGerarTroca = NfeMarketException.de(NfeMarketErro.etiquetaPendente);
    final cargasAntes = repo.cargasEmitidas;

    await _preencherPacoteBasico(t);
    await _tocarGerarEtiqueta(t);
    await t.pumpAndSettle();

    expect(find.text('Gerar etiqueta'), findsNothing);
    expect(find.textContaining('Aguardando rótulo'), findsOneWidget);
    expect(repo.cargasEmitidas, greaterThan(cargasAntes));
  });

  Future<_RepoFalso> abrirReversaVinculadaSheetDeTeste(WidgetTester t) async {
    final repo = _RepoFalso();
    final controller = EmitidasController(repo, '12345678000199');
    await t.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(wrap(Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => abrirReversaVinculadaSheet(context, controller),
        child: const Text('abrir'),
      ),
    )));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    return repo;
  }

  testWidgets('ReversaVinculadaSheet: menos de 2 caracteres não busca', (t) async {
    final repo = await abrirReversaVinculadaSheetDeTeste(t);
    await t.enterText(find.byKey(const ValueKey('campo_busca_envio')), 'a');
    await t.pump(const Duration(milliseconds: 500));
    expect(repo.ultimaBuscaReversa, isNull);
  });

  testWidgets('ReversaVinculadaSheet: busca com debounce lista os resultados', (t) async {
    final repo = await abrirReversaVinculadaSheetDeTeste(t);
    repo.enviosReversaFake = [
      EnvioParaReversa(idEnvio: 9, destinatario: 'Ana Souza', nnf: '447', codRastreio: 'BR123', servico: 'PAC'),
    ];
    await t.enterText(find.byKey(const ValueKey('campo_busca_envio')), 'Ana');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();

    expect(repo.ultimaBuscaReversa, 'Ana');
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.textContaining('447'), findsOneWidget);
  });

  testWidgets('ReversaVinculadaSheet: escolhe envio e serviço, confirma, compartilha e fecha', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final repo = await abrirReversaVinculadaSheetDeTeste(t);
    repo.enviosReversaFake = [
      EnvioParaReversa(idEnvio: 9, destinatario: 'Ana Souza', nnf: '447', codRastreio: 'BR123', servico: 'PAC'),
    ];
    await t.enterText(find.byKey(const ValueKey('campo_busca_envio')), 'Ana');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();

    await t.tap(find.text('Ana Souza'));
    await t.pumpAndSettle();
    await t.tap(find.text('Correios SEDEX'));
    await t.pumpAndSettle();

    await t.tap(find.text('Confirmar coleta reversa'));
    await t.pumpAndSettle();

    expect(repo.ultimoIdEnvioReversaVinculada, 9);
    expect(repo.ultimoServicoIdReversaVinculada, '03247');
    expect(find.text('Confirmar coleta reversa'), findsNothing);
  });

  testWidgets('ReversaVinculadaSheet: falha ao confirmar avisa que pode já ter sido registrada', (t) async {
    final repo = await abrirReversaVinculadaSheetDeTeste(t);
    repo.enviosReversaFake = [EnvioParaReversa(idEnvio: 9, destinatario: 'Ana Souza')];
    repo.erroReversaVinculada = NfeMarketException.de(NfeMarketErro.servidor);
    await t.enterText(find.byKey(const ValueKey('campo_busca_envio')), 'Ana');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();

    await t.tap(find.text('Ana Souza'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmar coleta reversa'));
    await t.pumpAndSettle();

    expect(find.textContaining('já ter sido registrada'), findsOneWidget);
    expect(find.textContaining('Tentar de novo é seguro'), findsOneWidget);
    expect(find.text('Confirmar coleta reversa'), findsOneWidget);
  });

  testWidgets('Emitidas: botões de troca/reversa somem quando entra em modo de seleção', (t) async {
    final n1 = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Um', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final repo = _RepoFalso()..notas = [n1];
    await _irParaEmitidas(t, repo);

    expect(find.text('🔄 Etiqueta de Troca'), findsOneWidget);
    expect(find.text('🔁 Coleta Reversa'), findsOneWidget);
    expect(find.byType(BarraSelecao), findsNothing);

    await t.longPress(find.text('Um'));
    await t.pump();

    expect(find.text('🔄 Etiqueta de Troca'), findsNothing);
    expect(find.text('🔁 Coleta Reversa'), findsNothing);
    expect(find.byType(BarraSelecao), findsOneWidget);
  });

  testWidgets('Emitidas: botões de troca/reversa continuam visíveis sem notas no período (lista vazia)', (t) async {
    final repo = _RepoFalso();
    await _irParaEmitidas(t, repo);

    expect(find.text('Nenhuma nota emitida no período'), findsOneWidget);
    expect(find.text('🔄 Etiqueta de Troca'), findsOneWidget);
    expect(find.text('🔁 Coleta Reversa'), findsOneWidget);
  });

  testWidgets('Emitidas: botões de troca/reversa continuam visíveis com erro no carregamento', (t) async {
    final repo = _RepoFalso()..erroEmitidas = NfeMarketException.de(NfeMarketErro.rede);
    await _irParaEmitidas(t, repo);

    expect(find.byType(EstadoView), findsOneWidget);
    expect(find.text('🔄 Etiqueta de Troca'), findsOneWidget);
    expect(find.text('🔁 Coleta Reversa'), findsOneWidget);
  });

  testWidgets('Emitidas: sem notas mas com trocas, mostra a lista de trocas (não a mensagem de vazio)', (t) async {
    final repo = _RepoFalso()..trocasFake = [TrocaEnvio.fromJson({'ID': 9, 'NOME_CLIENTE': 'Ana', 'STATUS': 'GERADO'})];
    await _irParaEmitidas(t, repo);

    expect(find.text('Nenhuma nota emitida no período'), findsNothing);
    expect(find.byType(TrocaCard), findsOneWidget);
  });

  testWidgets('Emitidas: "Etiqueta de Troca" abre a TrocaSheet sem exigir cpfCnpj/email', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final repo = _RepoFalso()..notas = [nota('pronta')];
    await _irParaEmitidas(t, repo);

    await t.tap(find.text('🔄 Etiqueta de Troca'));
    await t.pumpAndSettle();

    expect(find.text('Etiqueta de troca'), findsOneWidget);
    expect(find.byKey(const ValueKey('campo_cpfCnpj')), findsOneWidget);
  });

  testWidgets('Emitidas: "Coleta Reversa" oferece avulsa ou vinculada a um envio', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final repo = _RepoFalso()..notas = [nota('pronta')];
    await _irParaEmitidas(t, repo);

    await t.tap(find.text('🔁 Coleta Reversa'));
    await t.pumpAndSettle();
    expect(find.text('Reversa avulsa'), findsOneWidget);
    expect(find.text('Vincular a um envio já enviado'), findsOneWidget);

    await t.tap(find.text('Reversa avulsa'));
    await t.pumpAndSettle();
    expect(find.text('Coleta reversa avulsa'), findsOneWidget);
  });

  testWidgets('Emitidas: "Coleta Reversa" → vincular a um envio abre a busca', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final repo = _RepoFalso()..notas = [nota('pronta')];
    await _irParaEmitidas(t, repo);

    await t.tap(find.text('🔁 Coleta Reversa'));
    await t.pumpAndSettle();
    await t.tap(find.text('Vincular a um envio já enviado'));
    await t.pumpAndSettle();

    expect(find.text('Coleta reversa de um envio'), findsOneWidget);
  });

  testWidgets('Emitidas: seleciona, imprime em lote com o pacote padrão e avisa falha parcial', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final n1 = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Um', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final n2 = NotaEmitida.fromJson({'ID': 2, 'NNF': '2', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Dois', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final repo = _RepoFalso()
      ..notas = [n1, n2]
      ..documentoLote = Documento(
          bytes: const [37, 80, 68, 70], nomeArquivo: 'etiquetas_lote.pdf', mimeType: 'application/pdf',
          avisoFalhas: '2: falhou');
    await _irParaEmitidas(t, repo);

    await t.longPress(find.text('Um'));
    await t.pump();
    await t.tap(find.text('Dois'));
    await t.pump();
    expect(find.text('Imprimir selecionadas'), findsOneWidget);

    await t.tap(find.text('Imprimir selecionadas'));
    await t.pumpAndSettle();
    expect(find.text('0.333'), findsOneWidget);

    await t.tap(find.text('Gerar e compartilhar'));
    await t.pumpAndSettle();

    expect(repo.ultimoLote, [1, 2]);
    expect(repo.ultimoPacoteLote, {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30});
    expect(find.text('Gerar e compartilhar'), findsNothing);
    expect(find.textContaining('2: falhou'), findsOneWidget);
  });

  testWidgets('Emitidas: falha ao compartilhar não trava a sheet', (t) async {
    compartilharParaTeste = (_) async => throw Exception('sem espaço em disco');
    addTearDown(() => compartilharParaTeste = null);
    final n1 = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'DESTINATARIO': 'Um', 'VNF': 1, 'etiquetaStatus': 'nao_iniciada'});
    final repo = _RepoFalso()..notas = [n1];
    await _irParaEmitidas(t, repo);

    await t.longPress(find.text('Um'));
    await t.pump();
    await t.tap(find.text('Imprimir selecionadas'));
    await t.pumpAndSettle();

    await t.tap(find.text('Gerar e compartilhar'));
    await t.pumpAndSettle();

    // a sheet não deve ficar travada com o spinner girando pra sempre
    expect(find.byType(SpinnerPequeno), findsNothing);
  });

  Future<_RepoFalso> abrirComDestino(WidgetTester t, AcaoNota acao,
      {bool soEm90Dias = false, String cnpj = '12345678000199'}) async {
    final repo = _RepoFalso()
      ..notas = [nota('aguardando_servico')]
      ..soEm90Dias = soEm90Dias;
    final nav = AppNavigation()
      ..abrirMarketplace(MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 447, acao: acao, cnpj: cnpj));
    await t.pumpWidget(tela(repo, nav));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(nav.destinoPendente, isNull);
    expect(find.text('Fulano'), findsWidgets);
    return repo;
  }

  testWidgets('destino do push abre os downloads da nota em Emitidas', (t) async {
    await abrirComDestino(t, AcaoNota.downloads);
    expect(find.text('NF 447'), findsOneWidget);
    expect(find.text('Escolher serviço (PAC/SEDEX)'), findsOneWidget);
    expect(find.text('Etiqueta + DANFE (10x15)'), findsOneWidget);
    expect(find.text('Só DANFE'), findsOneWidget);
    expect(find.text('XML'), findsOneWidget);
  });

  testWidgets('destino escolher_servico sem cotações oferece PAC e SEDEX fixos', (t) async {
    await abrirComDestino(t, AcaoNota.escolherServico);
    expect(find.text('Correios PAC'), findsOneWidget);
    expect(find.text('Correios SEDEX'), findsWidgets); // também aparece no cartão da nota
    final gerar = find.widgetWithText(ElevatedButton, 'Gerar etiqueta');
    expect(t.widget<ElevatedButton>(gerar).onPressed, isNull);
    await t.tap(find.text('Correios PAC'));
    await t.pump();
    expect(t.widget<ElevatedButton>(gerar).onPressed, isNotNull);
  });

  testWidgets('push de nota fora do período amplia para 90 dias e abre os downloads', (t) async {
    // CNPJ do push formatado: a comparação é só por dígitos
    await abrirComDestino(t, AcaoNota.downloads, soEm90Dias: true, cnpj: '12.345.678/0001-99');
    expect(find.text('Últimos 90 dias'), findsOneWidget);
    expect(find.text('NF 447'), findsOneWidget);
    expect(find.text('Etiqueta + DANFE (10x15)'), findsOneWidget);
    expect(find.text('Nota não encontrada no período selecionado.'), findsNothing);
  });

  testWidgets('ServicoSheet sem cotações envia o servico_id escolhido ao gerar', (t) async {
    final repo = await abrirComDestino(t, AcaoNota.escolherServico);
    await t.tap(find.text('Correios SEDEX').last);
    await t.pump();
    await t.tap(find.text('Gerar etiqueta'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // o compartilhamento falha no ambiente de teste (sem plugin), mas o pedido já saiu com o serviço
    expect(repo.servicosPedidos, ['03220']);
  });

  // ---- atualização: push em primeiro plano, abrir a aba, voltar ao app --------

  Future<void> assentar(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Tentar novamente esquece o token guardado e recarrega', (t) async {
    final repo = _RepoFalso(indisponivel: true);
    await repo.session.store.write('nfe_market_token_12345678000199', 'velho');
    await t.pumpWidget(tela(repo));
    await assentar(t);
    expect(find.text('Recurso ainda não disponível para sua conta'), findsOneWidget);

    repo.indisponivel = false; // a contabilidade ativou a conta
    await t.tap(find.text('Tentar novamente'));
    await assentar(t);
    expect(await repo.session.store.read('nfe_market_token_12345678000199'), isNull);
    expect(find.text('João Souza'), findsOneWidget);
    expect(find.text('Recurso ainda não disponível para sua conta'), findsNothing);
  });

  testWidgets('push em primeiro plano recarrega só a lista correspondente', (t) async {
    final repo = _RepoFalso();
    final pushes = StreamController<Map<String, dynamic>>.broadcast();
    addTearDown(pushes.close);
    await t.pumpWidget(ChangeNotifierProvider<AppNavigation>.value(
      value: AppNavigation(),
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: MarketplaceScreen(
            cnpj: '12345678000199', repo: repo, onFalarComContabilidade: () {}, pushEmPrimeiroPlano: pushes.stream),
      ),
    ));
    await assentar(t);
    expect([repo.cargasPendentes, repo.cargasEmitidas], [1, 1]);

    pushes.add({'tipo': 'aprovado', 'cnpj': '12.345.678/0001-99'});
    await assentar(t);
    expect([repo.cargasPendentes, repo.cargasEmitidas], [2, 1]);

    for (final tipo in ['etiqueta_pronta', 'escolher_servico', 'lote_resumo']) {
      pushes.add({'tipo': tipo}); // sem cnpj: vale para a filial atual
      await assentar(t);
    }
    expect([repo.cargasPendentes, repo.cargasEmitidas], [2, 4]);

    // outra filial ou outra área do app: nada recarrega
    pushes.add({'tipo': 'aprovado', 'cnpj': '99999999000199'});
    pushes.add({'tipo': 'relatorio_pronto'});
    await assentar(t);
    expect([repo.cargasPendentes, repo.cargasEmitidas], [2, 4]);
  });

  testWidgets('abrir a aba e voltar ao app recarregam a lista visível só depois de 60 s', (t) async {
    final repo = _RepoFalso();
    final nav = AppNavigation();
    var agora = DateTime(2026, 10, 9, 10);
    await t.pumpWidget(ChangeNotifierProvider<AppNavigation>.value(
      value: nav,
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: MarketplaceScreen(
            cnpj: '12345678000199', repo: repo, onFalarComContabilidade: () {}, agora: () => agora),
      ),
    ));
    await assentar(t);
    expect([repo.cargasPendentes, repo.cargasEmitidas], [1, 1]);

    Future<void> voltarAoApp() async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await assentar(t);
    }

    Future<void> sairEVoltarParaAAba() async {
      nav.irPara(AbaApp.chat);
      await t.pump();
      nav.irPara(AbaApp.marketplace);
      await assentar(t);
    }

    // carga recente: nada acontece
    agora = agora.add(const Duration(seconds: 30));
    await voltarAoApp();
    await sairEVoltarParaAAba();
    expect([repo.cargasPendentes, repo.cargasEmitidas], [1, 1]);

    // carga antiga: voltar ao app recarrega só a lista visível (Pendentes)
    agora = agora.add(const Duration(seconds: 31));
    await voltarAoApp();
    expect([repo.cargasPendentes, repo.cargasEmitidas], [2, 1]);

    // em outra aba do app, voltar ao app não recarrega o Marketplace
    agora = agora.add(const Duration(seconds: 61));
    nav.irPara(AbaApp.chat);
    await t.pump();
    await voltarAoApp();
    expect([repo.cargasPendentes, repo.cargasEmitidas], [2, 1]);

    // abrir a aba recarrega
    nav.irPara(AbaApp.marketplace);
    await assentar(t);
    expect([repo.cargasPendentes, repo.cargasEmitidas], [3, 1]);

    // com Emitidas visível, é ela que recarrega
    await t.tap(find.text('Emitidas'));
    await assentar(t);
    agora = agora.add(const Duration(seconds: 61));
    await sairEVoltarParaAAba();
    expect([repo.cargasPendentes, repo.cargasEmitidas], [3, 2]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('baixar Etiqueta + DANFE recarrega as emitidas; Só DANFE não', (t) async {
    compartilharParaTeste = (_) async {};
    addTearDown(() => compartilharParaTeste = null);
    final repo = await abrirComDestino(t, AcaoNota.downloads);
    final antes = repo.cargasEmitidas;

    await t.tap(find.text('Etiqueta + DANFE (10x15)'));
    await assentar(t);
    expect(find.text('Etiqueta + DANFE (10x15)'), findsNothing); // sheet fechou
    expect(repo.cargasEmitidas, antes + 1);

    await t.tap(find.text('Fulano').first);
    await assentar(t);
    await t.tap(find.text('Só DANFE'));
    await assentar(t);
    expect(repo.cargasEmitidas, antes + 1);
  });
}

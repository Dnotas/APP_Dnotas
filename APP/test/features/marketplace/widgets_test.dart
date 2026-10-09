// APP/test/features/marketplace/widgets_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/ui/marketplace_screen.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/pedido_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/nota_card.dart';
import 'package:dnotas_app/features/marketplace/ui/widgets/indisponivel_view.dart';

Widget wrap(Widget w) => MaterialApp(theme: ThemeData.dark(), home: Scaffold(body: SingleChildScrollView(child: w)));

class _RepoFalso extends MarketplaceRepository {
  _RepoFalso({this.indisponivel = false}) : super(MarketplaceSession(NfeMarketApi(), MemoryKeyValueStore()));
  final bool indisponivel;
  final decisoes = <String>[];

  @override
  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) async =>
      decisoes.add('${p.id}:${aprovar ? 'APROVADO' : 'REPROVADO'}');

  @override
  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30}) async {
    if (indisponivel) throw NfeMarketException.de(NfeMarketErro.indisponivel);
    return PaginaPedidos.fromJson({
      'total': 1,
      'pedidos': [
        {'id': '555', 'marketplace': 'SHOPEE', 'buyer_nome': 'João Souza', 'valor': 42, 'itens': 1},
      ],
    });
  }

  List<NotaEmitida> notas = [];

  bool soEm90Dias = false;
  final servicosPedidos = <String?>[];

  @override
  Future<List<NotaEmitida>> emitidas(String cnpj, {int dias = 15}) async =>
      soEm90Dias && dias != 90 ? [] : notas;

  @override
  Future<Documento> documento(String cnpj, int idNfe, DocumentoTipo tipo, {String? servicoId}) async {
    servicosPedidos.add(servicoId);
    return Documento(bytes: [37, 80, 68, 70], nomeArquivo: 'etiqueta_danfe_$idNfe.pdf', mimeType: 'application/pdf');
  }

  @override
  Future<List<Cotacao>> cotacoes(String cnpj, int idNfe) async => [];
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
    final gerar = find.widgetWithText(FilledButton, 'Gerar etiqueta');
    expect(t.widget<FilledButton>(gerar).onPressed, isNull);
    await t.tap(find.text('Correios PAC'));
    await t.pump();
    expect(t.widget<FilledButton>(gerar).onPressed, isNotNull);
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
}

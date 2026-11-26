// Gera capturas do Marketplace para revisão visual. Só roda com:
//   flutter test --update-goldens --dart-define=SHOTS=true test/features/marketplace/screenshot_test.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/ui/marketplace_screen.dart';
import 'package:dnotas_app/utils/app_theme.dart';

const bool _shots = bool.fromEnvironment('SHOTS');
const String _saida =
    '/private/tmp/claude-501/-Users-williammartins-Downloads-ERP-SISTEMAS-APP-Dnotas/ce2eaa93-9fd4-485a-9ece-8d54eaccaeb8/scratchpad/shots';

class _Repo extends MarketplaceRepository {
  _Repo() : super(MarketplaceSession(NfeMarketApi(), MemoryKeyValueStore()));

  @override
  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30, bool todasEmpresas = false}) async => PaginaPedidos.fromJson({
        'total': 3,
        'pedidos': [
          {
            'id': '2310987654', 'marketplace': 'SHOPEE', 'buyer_nome': 'Mariana Alves Ribeiro',
            'data': '2026-10-09T14:20:00.000Z', 'valor': 189.9, 'itens': 2,
            'itens_detalhe': [
              {'nome': 'Capa Silicone iPhone 13', 'qty': 1, 'preco': 59.9},
              {'nome': 'Película de Vidro 3D', 'qty': 1, 'preco': 130.0},
            ],
          },
          {
            'id': 'NS-48213', 'marketplace': 'NUVEMSHOP', 'buyer_nome': 'Carlos Eduardo Lima',
            'data': '2026-10-09T11:05:00.000Z', 'valor': 1249.0, 'itens': 1,
            'itens_detalhe': [
              {'nome': 'Fone Bluetooth Pro Max', 'qty': 1, 'preco': 1249.0},
            ],
          },
          {
            'id': '2000009981234', 'marketplace': 'MERCADO_LIVRE', 'buyer_nome': 'Fernanda Souza',
            'data': '2026-10-08T19:42:00.000Z', 'valor': 76.5, 'itens': 5,
            'itens_detalhe': [
              {'nome': 'Cabo USB-C 1m', 'qty': 3, 'preco': 12.5},
              {'nome': 'Carregador Turbo 20W', 'qty': 2, 'preco': 19.5},
            ],
          },
        ],
      });

  @override
  Future<PaginaEmitidas> emitidas(String cnpj,
      {int pagina = 1, int dias = 15, String? marketplace, String? busca}) async {
    final notas = [
      _nota(447, 'SHOPEE', 'Mariana Alves Ribeiro', 189.9, 'pronta', 'Correios SEDEX', 24.9),
      _nota(446, 'NUVEMSHOP', 'Carlos Eduardo Lima', 1249.0, 'aguardando_servico', null, null),
      _nota(445, 'MERCADO_LIVRE', 'Fernanda Souza', 76.5, 'nao_iniciada', null, null),
    ];
    return PaginaEmitidas(total: notas.length, notas: notas, marketplaces: const []);
  }

  static NotaEmitida _nota(int id, String mkt, String dest, double v, String st, String? serv, double? frete) =>
      NotaEmitida.fromJson({
        'ID': id, 'NNF': '$id', 'SERIE': '1', 'DHEMI': '2026-10-09T16:03:00.000Z', 'MARKETPLACE': mkt,
        'DESTINATARIO': dest, 'VNF': v, 'SERVICO': serv, 'VALOR_FRETE': frete, 'etiquetaStatus': st,
      });
}

Future<void> _carregarFontes() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.path; // .../bin/cache/dart-sdk/bin/dart
  final dir = '$raiz/bin/cache/artifacts/material_fonts';
  Future<ByteData> ler(String f) async => ByteData.sublistView(await File('$dir/$f').readAsBytes());
  final roboto = FontLoader('Roboto')
    ..addFont(ler('Roboto-Regular.ttf'))
    ..addFont(ler('Roboto-Medium.ttf'))
    ..addFont(ler('Roboto-Bold.ttf'));
  await roboto.load();
  final icones = FontLoader('MaterialIcons')..addFont(ler('MaterialIcons-Regular.otf'));
  await icones.load();
}

void main() {
  testWidgets('capturas do Marketplace', (t) async {
    await _carregarFontes();
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);

    final nav = AppNavigation();
    await t.pumpWidget(
      ChangeNotifierProvider<AppNavigation>.value(
        value: nav,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme.copyWith(
            textTheme: AppTheme.darkTheme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          home: Scaffold(
            appBar: AppBar(title: const Text('Empresa Teste LTDA')),
            body: MarketplaceScreen(cnpj: '12345678000199', repo: _Repo(), onFalarComContabilidade: () {}),
            bottomNavigationBar: BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: 1,
              onTap: (_) {},
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: 'Chat'),
                BottomNavigationBarItem(icon: Icon(Icons.storefront_outlined), label: 'Marketplace'),
                BottomNavigationBarItem(icon: Icon(Icons.folder_outlined), label: 'Relatórios'),
                BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'Boletos'),
              ],
            ),
          ),
        ),
      ),
    );
    Future<void> assentar() async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    await assentar();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_saida/pendentes.png')));

    await t.tap(find.text('Emitidas'));
    await assentar();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_saida/emitidas.png')));

    await t.tap(find.text('Carlos Eduardo Lima'));
    await assentar();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$_saida/downloads_sheet.png')));
  }, skip: !_shots);
}

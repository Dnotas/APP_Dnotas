import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dnotas_app/providers/auth_provider.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/screens/login_screen.dart';
import '../features/marketplace/fake_adapter.dart';

const cnpj = '38344607000161';

Widget montar(AuthProvider auth) => ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: ThemeData.dark(),
        initialRoute: '/login',
        routes: {
          '/login': (_) => const LoginScreen(),
          '/home': (_) => const Scaffold(body: Text('HOME')),
        },
      ),
    );

class _GateAdapter implements HttpClientAdapter {
  _GateAdapter(this.gate);
  final Completer<ResponseBody> gate;
  int chamadas = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    chamadas++;
    return gate.future;
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('tela de login: digita CNPJ e senha, sucesso navega pra /home', (t) async {
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
        }));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    await t.pumpWidget(montar(auth));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
    await t.enterText(find.byKey(const ValueKey('campo_senha')), '383446');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(a.chamadas.last.data, {'cnpj': cnpj, 'senha': '383446'});
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('tela de login: senha errada mostra a mensagem de erro sem navegar', (t) async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    await t.pumpWidget(montar(auth));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
    await t.enterText(find.byKey(const ValueKey('campo_senha')), '000000');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.textContaining('CNPJ ou senha incorretos'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
  });

  testWidgets('tela de login: fundo é preto absoluto', (t) async {
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(401, {}))));
    await t.pumpWidget(montar(auth));
    await t.pumpAndSettle();
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFF000000));
  });

  testWidgets('tela de login: um toque em voo não dispara uma segunda chamada', (t) async {
    final gate = Completer<ResponseBody>();
    final adapter = _GateAdapter(gate);
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = adapter));
    await t.pumpWidget(montar(auth));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
    await t.enterText(find.byKey(const ValueKey('campo_senha')), '383446');
    await t.tap(find.byType(ElevatedButton));
    await t.pump();
    await t.tap(find.byType(ElevatedButton)); // segundo toque, ainda em voo (botão desabilitado, onPressed null)
    await t.pump();
    gate.complete(respJson(200, {
      'token': 't',
      'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana'},
    }));
    await t.pumpAndSettle();
    expect(adapter.chamadas, 1);
  });
}

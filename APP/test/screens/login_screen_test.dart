import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:dnotas_app/core/theme/tokens.dart';
import 'package:dnotas_app/providers/auth_provider.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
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

/// Reproduz a árvore raiz real de main.dart: um `Consumer<AuthProvider>` que
/// troca entre splash/Login/Home conforme `isLoading`/`isAuthenticated` — ao
/// contrário de `montar()` acima (que isola a LoginScreen numa rota própria),
/// esta é a única forma de pegar um bug onde `signInComNfeMarket` derruba a
/// própria LoginScreen ao notificar um `isLoading` que a raiz também observa.
Widget montarRaiz(AuthProvider auth) => ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: ThemeData.dark(),
        home: Consumer<AuthProvider>(
          builder: (context, authProvider, child) {
            if (authProvider.isLoading) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            return authProvider.isAuthenticated ? const Scaffold(body: Text('HOME')) : const LoginScreen();
          },
        ),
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
    // Usa montarRaiz: desde a correção do Critical finding, a LoginScreen
    // não navega mais sozinha — quem troca pra Home é a raiz (main.dart),
    // reagindo a isAuthenticated, no mesmo padrão que o logout já usa.
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
        }));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a), sessaoStore: MemoryKeyValueStore());
    await t.pumpWidget(montarRaiz(auth));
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
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a), sessaoStore: MemoryKeyValueStore());
    await t.pumpWidget(montar(auth));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
    await t.enterText(find.byKey(const ValueKey('campo_senha')), '000000');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.textContaining('CNPJ ou senha incorretos'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
  });

  testWidgets('tela de login: fundo bate com o tema claro do portal', (t) async {
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(401, {}))), sessaoStore: MemoryKeyValueStore());
    await t.pumpWidget(montar(auth));
    await t.pumpAndSettle();
    final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, DnColors.bg);
  });

  testWidgets('tela de login: um toque em voo não dispara uma segunda chamada', (t) async {
    final gate = Completer<ResponseBody>();
    final adapter = _GateAdapter(gate);
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = adapter), sessaoStore: MemoryKeyValueStore());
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

  testWidgets('tela de login: na árvore raiz real, senha errada mostra o erro sem derrubar a tela', (t) async {
    // Precisa de um atraso de verdade entre o isLoading=true e a resposta
    // (como numa rede real) — um FakeAdapter síncrono resolve rápido demais
    // pra expor o bug: a raiz nunca chega a pintar o frame de "carregando".
    final gate = Completer<ResponseBody>();
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = _GateAdapter(gate)), sessaoStore: MemoryKeyValueStore());
    await t.pumpWidget(montarRaiz(auth));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
    await t.enterText(find.byKey(const ValueKey('campo_senha')), '000000');
    await t.tap(find.text('Entrar'));
    await t.pump(); // frame com isLoading=true — confirma que a tela não some aqui
    expect(find.byKey(const ValueKey('campo_cnpj')), findsOneWidget);
    gate.complete(respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
    await t.pumpAndSettle();
    expect(find.textContaining('CNPJ ou senha incorretos'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('campo_cnpj')), findsOneWidget);
  });
}

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/providers/auth_provider.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import '../features/marketplace/fake_adapter.dart';

void main() {
  test('signInComNfeMarket: sucesso preenche currentCnpj e nome (fantasia tem prioridade)', () async {
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
        }));
    final auth = AuthProvider(
      nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a),
      sessaoStore: MemoryKeyValueStore(),
    );
    final ok = await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    expect(ok, isTrue);
    expect(auth.currentCnpj, '38344607000161');
    expect(auth.currentCompanyName, 'Loja da Ana');
    expect(auth.entrando, isFalse);
  });

  test('signInComNfeMarket: sem fantasia usa razaoSocial', () async {
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': null, 'email': null},
        }));
    final auth = AuthProvider(
      nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a),
      sessaoStore: MemoryKeyValueStore(),
    );
    await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    expect(auth.currentCompanyName, 'Ana LTDA');
  });

  test('signInComNfeMarket: falha preenche errorMessage, limpa isLoading e devolve false', () async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
    final auth = AuthProvider(
      nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a),
      sessaoStore: MemoryKeyValueStore(),
    );
    final ok = await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '000000');
    expect(ok, isFalse);
    expect(auth.errorMessage, contains('CNPJ ou senha incorretos'));
    expect(auth.entrando, isFalse);
    expect(auth.isAuthenticated, isFalse);
  });

  test('signInComNfeMarket: sessão salva sobrevive a um novo AuthProvider (restaura login)', () async {
    final store = MemoryKeyValueStore();
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
        }));
    final auth1 = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a), sessaoStore: store);
    await auth1.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');

    // Simula o app reabrindo do zero: um AuthProvider novo, mesmo KeyValueStore.
    final auth2 = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a), sessaoStore: store);
    for (var i = 0; i < 5 && auth2.isLoading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(auth2.isAuthenticated, isTrue);
    expect(auth2.currentCnpj, '38344607000161');
    expect(auth2.currentCompanyName, 'Loja da Ana');
  });

  test('signOut apaga a sessão guardada — um AuthProvider novo não a restaura mais', () async {
    final store = MemoryKeyValueStore();
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': null, 'email': null},
        }));
    final auth1 = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a), sessaoStore: store);
    await auth1.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    await auth1.signOut();

    final auth2 = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a), sessaoStore: store);
    for (var i = 0; i < 5 && auth2.isLoading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(auth2.isAuthenticated, isFalse);
  });
}

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/providers/auth_provider.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import '../features/marketplace/fake_adapter.dart';

void main() {
  test('signInComNfeMarket: sucesso preenche currentCnpj e nome (fantasia tem prioridade)', () async {
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
        }));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    final ok = await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    expect(ok, isTrue);
    expect(auth.currentCnpj, '38344607000161');
    expect(auth.currentCompanyName, 'Loja da Ana');
    expect(auth.isLoading, isFalse);
  });

  test('signInComNfeMarket: sem fantasia usa razaoSocial', () async {
    final a = FakeAdapter((r) => respJson(200, {
          'token': 't',
          'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': null, 'email': null},
        }));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    expect(auth.currentCompanyName, 'Ana LTDA');
  });

  test('signInComNfeMarket: falha preenche errorMessage, limpa isLoading e devolve false', () async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    final ok = await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '000000');
    expect(ok, isFalse);
    expect(auth.errorMessage, contains('CNPJ ou senha incorretos'));
    expect(auth.isLoading, isFalse);
    expect(auth.isAuthenticated, isFalse);
  });
}

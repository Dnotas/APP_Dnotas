import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'fake_adapter.dart';

const cnpj = '38344607000161';

void main() {
  test('login envia os 6 primeiros dígitos e devolve token', () async {
    final a = FakeAdapter((r) => respJson(200, {'token': 'tk1', 'empresa': {}}));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    expect(await api.login(cnpj), 'tk1');
    expect(a.chamadas.single.path, endsWith('/auth/login'));
    expect(a.chamadas.single.data, {'cnpj': cnpj, 'senha': '383446'});
  });

  test('empresa não cadastrada vira indisponivel', () async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'Empresa não cadastrada no sistema.'}));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    await expectLater(() => api.login(cnpj), throwsA(isA<NfeMarketException>().having((e) => e.tipo, 'tipo', NfeMarketErro.indisponivel)));
  });

  test('sessão faz login, guarda token e reusa', () async {
    var logins = 0;
    final a = FakeAdapter((r) {
      if (r.path.endsWith('/auth/login')) { logins++; return respJson(200, {'token': 'tk$logins'}); }
      expect(r.headers['Authorization'], 'Bearer tk1');
      return respJson(200, {'ok': true});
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
      if (r.path.endsWith('/auth/login')) return respJson(200, {'token': 'novo'});
      chamadasPedidos++;
      return r.headers['Authorization'] == 'Bearer novo' ? respJson(200, {'ok': true}) : respJson(401, {'error': 'Token inválido ou expirado.'});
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
      if (r.path.endsWith('/auth/login')) return respJson(200, {'token': 't'});
      n++;
      return respJson(401, {'error': 'Token inválido ou expirado.'});
    });
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(s.chamar(cnpj, 'GET', '/pedidos'), throwsA(isA<NfeMarketException>().having((e) => e.tipo, 't', NfeMarketErro.naoAutorizado)));
    expect(n, 2);
  });

  test('409 SERVICO_INDEFINIDO traz cotações', () async {
    final a = FakeAdapter((r) => r.path.endsWith('/auth/login')
        ? respJson(200, {'token': 't'})
        : respJson(409, {'code': 'SERVICO_INDEFINIDO', 'error': 'x', 'cotacoes': [{'servico_id': '03298', 'nome': 'Correios PAC', 'preco': 18.27, 'prazo_dias': 6}]}));
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(
      s.chamar(cnpj, 'POST', '/notas/447/documentos-envio', body: {}),
      throwsA(isA<NfeMarketException>()
          .having((e) => e.tipo, 'tipo', NfeMarketErro.servicoIndefinido)
          .having((e) => e.cotacoes.single.prazoDias, 'prazo', 6)),
    );
  });

  test('409 SERVICO_INDEFINIDO em requisição de bytes (download) traz cotações', () async {
    final corpo = utf8.encode(jsonEncode({'code': 'SERVICO_INDEFINIDO', 'cotacoes': [{'servico_id': '03220', 'nome': 'SEDEX', 'preco': 30.5, 'prazo_dias': 2}]}));
    final a = FakeAdapter((r) => r.path.endsWith('/auth/login')
        ? respJson(200, {'token': 't'})
        : respBytes(409, corpo, Headers.jsonContentType));
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(
      s.chamar<List<int>>(cnpj, 'POST', '/notas/447/documentos-envio', body: {}, tipo: ResponseType.bytes),
      throwsA(isA<NfeMarketException>()
          .having((e) => e.tipo, 'tipo', NfeMarketErro.servicoIndefinido)
          .having((e) => e.cotacoes.single.servicoId, 'id', '03220')),
    );
  });

  test('500 vira servidor com mensagem amigável', () async {
    final a = FakeAdapter((r) => r.path.endsWith('/auth/login') ? respJson(200, {'token': 't'}) : respJson(500, {'error': 'ORA-00942'}));
    final s = MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore());
    await expectLater(s.chamar(cnpj, 'GET', '/pedidos'),
        throwsA(isA<NfeMarketException>().having((e) => e.mensagem, 'msg', isNot(contains('ORA')))));
  });
}

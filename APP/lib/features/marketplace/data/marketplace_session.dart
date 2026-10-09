import 'package:dio/dio.dart';
import '../../../core/storage/key_value_store.dart';
import 'nfe_market_api.dart';

class MarketplaceSession {
  MarketplaceSession(this.api, this.store);
  final NfeMarketApi api;
  final KeyValueStore store;
  final Map<String, Future<String>> _loginsEmAndamento = {};

  String _chave(String cnpj) => 'nfe_market_token_$cnpj';

  Future<String> _novoToken(String cnpj) {
    return _loginsEmAndamento.putIfAbsent(cnpj, () async {
      try {
        final t = await api.login(cnpj);
        await store.write(_chave(cnpj), t);
        return t;
      } finally {
        _loginsEmAndamento.remove(cnpj);
      }
    });
  }

  Future<Response<T>> chamar<T>(
    String cnpj,
    String metodo,
    String caminho, {
    Map<String, dynamic>? query,
    Object? body,
    ResponseType tipo = ResponseType.json,
    Duration? timeout,
  }) async {
    var token = await store.read(_chave(cnpj)) ?? await _novoToken(cnpj);
    try {
      return await api.requisitar<T>(token, metodo, caminho, query: query, body: body, tipo: tipo, timeout: timeout);
    } on NfeMarketException catch (e) {
      if (e.tipo != NfeMarketErro.naoAutorizado) rethrow;
      await store.delete(_chave(cnpj));
      token = await _novoToken(cnpj);
      return api.requisitar<T>(token, metodo, caminho, query: query, body: body, tipo: tipo, timeout: timeout);
    }
  }

  Future<void> esquecer(String cnpj) => store.delete(_chave(cnpj));
}

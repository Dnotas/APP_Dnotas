import 'package:dio/dio.dart';

class Endereco {
  Endereco({required this.logradouro, this.complemento, required this.bairro, required this.cidade, required this.uf});
  final String logradouro;
  final String? complemento;
  final String bairro;
  final String cidade;
  final String uf;
}

/// Busca de endereço por CEP via ViaCEP — chamada direta (sem passar pelo
/// NFE_MARKET), igual a web faz. Nunca lança: qualquer falha (CEP inválido,
/// rede fora do ar, CEP inexistente) devolve `null`, mesmo comportamento do
/// try/catch vazio que a web já usa nesse fluxo.
class CepService {
  CepService({Dio? dio}) : _dio = dio ?? Dio();
  final Dio _dio;

  Future<Endereco?> buscar(String cep) async {
    final digitos = cep.replaceAll(RegExp(r'\D'), '');
    if (digitos.length != 8) return null;
    try {
      final r = await _dio.get<dynamic>('https://viacep.com.br/ws/$digitos/json/');
      final corpo = r.data;
      if (corpo is! Map || corpo['erro'] == true) return null;
      return Endereco(
        logradouro: '${corpo['logradouro'] ?? ''}',
        complemento: corpo['complemento'] == null || '${corpo['complemento']}'.isEmpty ? null : '${corpo['complemento']}',
        bairro: '${corpo['bairro'] ?? ''}',
        cidade: '${corpo['localidade'] ?? ''}',
        uf: '${corpo['uf'] ?? ''}',
      );
    } catch (_) {
      return null;
    }
  }
}

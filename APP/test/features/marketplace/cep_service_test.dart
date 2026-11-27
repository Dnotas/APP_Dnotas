import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/marketplace/data/cep_service.dart';
import 'fake_adapter.dart';

void main() {
  test('buscar devolve o endereco quando o cep existe', () async {
    final a = FakeAdapter((r) => respJson(200, {'logradouro': 'Praça da Sé', 'bairro': 'Sé', 'localidade': 'São Paulo', 'uf': 'SP', 'complemento': ''}));
    final servico = CepService(dio: Dio()..httpClientAdapter = a);
    final e = await servico.buscar('01001-000');
    expect(e!.cidade, 'São Paulo');
    expect(a.chamadas.single.path, contains('01001000'));
  });

  test('buscar devolve null quando o cep nao existe ou a api falha', () async {
    final servico1 = CepService(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(200, {'erro': true})));
    expect(await servico1.buscar('00000000'), isNull);
    final servico2 = CepService(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(500, {})));
    expect(await servico2.buscar('01001000'), isNull);
  });
}

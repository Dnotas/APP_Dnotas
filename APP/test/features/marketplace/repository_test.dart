import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'fake_adapter.dart';

const cnpj = '38344607000161';

(MarketplaceRepository, FakeAdapter) montar(Responder resp) {
  final a = FakeAdapter((r) => r.path.endsWith('/auth/login') ? respJson(200, {'token': 't'}) : resp(r));
  return (MarketplaceRepository(MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore())), a);
}

void main() {
  test('pendentes usa filtros obrigatórios', () async {
    final (repo, a) = montar((r) => respJson(200, {'total': 1, 'pedidos': [{'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1}], 'erros': []}));
    final pg = await repo.pendentes(cnpj, pagina: 2, dias: 7);
    final q = a.chamadas.last.queryParameters;
    expect(q, {'nfe': 'pendente', 'aprovado': 'PENDENTE', 'page': 2, 'limit': 20, 'days': 7});
    expect(pg.pedidos.single.id, '1');
  });

  test('decidir envia APROVADO/REPROVADO', () async {
    final (repo, a) = montar((r) => respJson(200, {'ok': true}));
    final p = Pedido.fromJson({'id': '9', 'marketplace': 'NUVEMSHOP', 'valor': 1, 'itens': 1});
    await repo.decidir(cnpj, p, aprovar: false);
    expect(a.chamadas.last.path, endsWith('/aprovacao'));
    expect(a.chamadas.last.data, {'marketplace': 'NUVEMSHOP', 'idPedido': '9', 'aprovado': 'REPROVADO'});
  });

  test('lote', () async {
    final (repo, a) = montar((r) => respJson(200, {'ok': true, 'total': 2}));
    final ps = [
      Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1}),
      Pedido.fromJson({'id': '2', 'marketplace': 'NUVEMSHOP', 'valor': 1, 'itens': 1}),
    ];
    await repo.aprovarLote(cnpj, ps);
    expect(a.chamadas.last.data, {
      'itens': [{'marketplace': 'SHOPEE', 'idPedido': '1'}, {'marketplace': 'NUVEMSHOP', 'idPedido': '2'}],
      'aprovado': 'APROVADO',
    });
  });

  test('emitidas usa paginacao, filtro e busca', () async {
    final (repo, a) = montar((r) => respJson(200, {'total': 1, 'marketplaces': ['SHOPEE'],
      'pedidos': [{'ID': 447, 'NNF': '447', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'etiquetaStatus': 'pronta'}]}));
    final pg = await repo.emitidas(cnpj, pagina: 2, dias: 30, marketplace: 'SHOPEE', busca: '447');
    expect(a.chamadas.last.queryParameters, {'page': 2, 'limit': 30, 'days': 30, 'marketplace': 'SHOPEE', 'busca': '447'});
    expect(pg.notas.single.etiquetaStatus, EtiquetaStatus.pronta);
  });

  test('emitidas sem filtro nem busca não manda esses parâmetros', () async {
    final (repo, a) = montar((r) => respJson(200, {'total': 0, 'marketplaces': [], 'pedidos': []}));
    await repo.emitidas(cnpj, dias: 15);
    expect(a.chamadas.last.queryParameters, {'page': 1, 'limit': 30, 'days': 15});
  });

  test('documento etiqueta+danfe manda pacote padrão, formato 10x15 e serviço', () async {
    final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
    final d = await repo.documento(cnpj, 447, DocumentoTipo.etiquetaDanfe, servicoId: '03220');
    expect(a.chamadas.last.path, endsWith('/notas/447/documentos-envio'));
    expect(a.chamadas.last.data, {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30, 'formato': '10x15', 'servico_id': '03220'});
    expect(d.nomeArquivo, 'etiqueta_danfe_447.pdf');
    expect(d.mimeType, 'application/pdf');
    expect(d.bytes, [37, 80, 68, 70]);
  });

  test('danfe e xml', () async {
    final (repo, a) = montar((r) => r.path.endsWith('/xml') ? respBytes(200, [60], 'application/xml') : respBytes(200, [37, 80, 68, 70], 'application/pdf'));
    expect((await repo.documento(cnpj, 5, DocumentoTipo.danfe)).nomeArquivo, 'danfe_5.pdf');
    expect(a.chamadas.last.path, endsWith('/notas/5/danfe-oficial'));
    final x = await repo.documento(cnpj, 5, DocumentoTipo.xml);
    expect(x.nomeArquivo, 'nfe_5.xml');
    expect(x.mimeType, 'application/xml');
  });

  test('cotações usam o pacote padrão', () async {
    final (repo, a) = montar((r) => respJson(200, {'cotacoes': [{'servico_id': '03220', 'nome': 'Correios SEDEX', 'preco': 30.1, 'prazo_dias': 2}]}));
    final c = await repo.cotacoes(cnpj, 447);
    expect(a.chamadas.last.queryParameters, {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30});
    expect(c.single.nome, 'Correios SEDEX');
  });

  test('registrarDispositivo segue mesmo se um CNPJ for indisponível', () async {
    final a = FakeAdapter((r) {
      if (r.path.endsWith('/auth/login')) {
        return (r.data as Map)['cnpj'] == '11111111000111'
            ? respJson(401, {'error': 'Empresa não cadastrada no sistema.'})
            : respJson(200, {'token': 't'});
      }
      return respJson(200, {'ok': true});
    });
    final repo = MarketplaceRepository(MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = a), MemoryKeyValueStore()));
    await repo.registrarDispositivo(['11111111000111', cnpj], 'fcm', 'android');
    final registros = a.chamadas.where((c) => c.path.endsWith('/app/device-token')).toList();
    expect(registros, hasLength(1));
    expect(registros.single.data, {'fcmToken': 'fcm', 'plataforma': 'android'});
  });

  test('removerDispositivo nunca lança', () async {
    final (repo, _) = montar((r) => respJson(500, {'error': 'x'}));
    await repo.removerDispositivo([cnpj], 'fcm');
  });

  final servidorErro = throwsA(isA<NfeMarketException>().having((e) => e.tipo, 'tipo', NfeMarketErro.servidor));

  test('documento com 200 vazio vira servidor (não arquivo em branco)', () async {
    final (repo, _) = montar((r) => respBytes(200, [], 'application/pdf'));
    await expectLater(repo.documento(cnpj, 5, DocumentoTipo.danfe), servidorErro);
  });

  test('danfe com 200 em JSON (não é PDF) vira servidor', () async {
    final (repo, _) = montar((r) => respJson(200, {'error': 'x'}));
    await expectLater(repo.documento(cnpj, 5, DocumentoTipo.danfe), servidorErro);
  });

  test('xml que não começa com < vira servidor', () async {
    final (repo, _) = montar((r) => respJson(200, {'error': 'x'}));
    await expectLater(repo.documento(cnpj, 5, DocumentoTipo.xml), servidorErro);
  });

  test('pendentes com corpo que não é objeto vira servidor', () async {
    final (repo, _) = montar((r) => respJson(200, [1, 2]));
    await expectLater(repo.pendentes(cnpj), servidorErro);
  });

  test('registrarDispositivo: erro não-Nfe no CNPJ do meio não impede os demais', () async {
    const a = '11111111000111', b = '22222222000122', c = '33333333000133';
    final store = _StoreQueFalha('nfe_market_token_$b')
      ..dados['nfe_market_token_$a'] = 'ta'
      ..dados['nfe_market_token_$c'] = 'tc';
    final fake = FakeAdapter((r) => respJson(200, {'ok': true}));
    final repo = MarketplaceRepository(MarketplaceSession(NfeMarketApi(dio: Dio()..httpClientAdapter = fake), store));
    await repo.registrarDispositivo([a, b, c], 'fcm', 'android');
    final tokens = fake.chamadas.where((x) => x.path.endsWith('/app/device-token')).map((x) => x.headers['Authorization']).toList();
    expect(tokens, ['Bearer ta', 'Bearer tc']);
  });

  test('devolucoesPendentes', () async {
    final (repo, a) = montar((r) => respJson(200, {'pendentes': [
      {'ID': 5, 'ID_NFE_ORIGINAL': 447, 'ID_PEDIDO': '900', 'MARKETPLACE': 'SHOPEE', 'STATUS': 'AGUARDANDO'},
    ]}));
    final lista = await repo.devolucoesPendentes(cnpj);
    expect(a.chamadas.last.path, endsWith('/devolucoes/pendentes'));
    expect(lista.single.id, 5);
  });

  test('decidirDevolucao aprovar devolve nnf/serie da nota emitida', () async {
    final (repo, a) = montar((r) => respJson(200, {'id': 900, 'nnf': '900', 'serie': '1', 'chnfe': 'x', 'status': 'AUTORIZADO'}));
    final res = await repo.decidirDevolucao(cnpj, 5, aprovar: true);
    expect(a.chamadas.last.path, endsWith('/devolucoes/5/aprovar'));
    expect(res.nnf, '900');
    expect(res.serie, '1');
  });

  test('decidirDevolucao rejeitar não tem nnf/serie', () async {
    final (repo, a) = montar((r) => respJson(200, {'ok': true}));
    final res = await repo.decidirDevolucao(cnpj, 5, aprovar: false);
    expect(a.chamadas.last.path, endsWith('/devolucoes/5/rejeitar'));
    expect(res.nnf, isNull);
  });

  test('imprimirLote manda ids, formato e pacote padrao', () async {
    final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
    final d = await repo.imprimirLote(cnpj, [1, 2, 3]);
    expect(a.chamadas.last.path, endsWith('/notas/etiquetas-bulk'));
    expect(a.chamadas.last.data, {'ids': [1, 2, 3], 'formato': '10x15', 'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30});
    expect(d.nomeArquivo, 'etiquetas_lote.pdf');
    expect(d.avisoFalhas, isNull);
  });

  test('imprimirLote expõe falha parcial sem lançar exceção', () async {
    final (repo, _) = montar((r) => ResponseBody.fromBytes([37, 80, 68, 70], 200, headers: {
          Headers.contentTypeHeader: ['application/pdf'],
          'x-etiquetas-falhas': ['123: servico indisponivel'],
        }));
    final d = await repo.imprimirLote(cnpj, [1, 2, 3]);
    expect(d.avisoFalhas, contains('123'));
  });

  test('imprimirLote sem nenhuma etiqueta gerada lança NfeMarketException', () async {
    final (repo, _) = montar((r) => respJson(500, {'error': 'Nenhuma etiqueta pôde ser gerada.', 'falhas': ['1: erro']}));
    expect(() => repo.imprimirLote(cnpj, [1]), throwsA(isA<NfeMarketException>()));
  });

  test('empresasVinculadas', () async {
    final (repo, a) = montar((r) => respJson(200, {'empresas': [{'cnpj': '2', 'razaoSocial': 'B', 'fantasia': null}]}));
    final lista = await repo.empresasVinculadas(cnpj);
    expect(a.chamadas.last.path, endsWith('/empresas-vinculadas'));
    expect(lista.single.cnpj, '2');
  });

  test('pendentes manda todasEmpresas só quando true', () async {
    final (repo, a) = montar((r) => respJson(200, {'total': 0, 'pedidos': []}));
    await repo.pendentes(cnpj, todasEmpresas: true);
    expect(a.chamadas.last.queryParameters['todasEmpresas'], 1);
    await repo.pendentes(cnpj);
    expect(a.chamadas.last.queryParameters.containsKey('todasEmpresas'), isFalse);
  });

  test('decidir e aprovarLote mandam cnpj da empresa vinculada no corpo', () async {
    final (repo, a) = montar((r) => respJson(200, {'ok': true}));
    final p = Pedido.fromJson({'id': '9', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1, 'empresa_cnpj': '22222222000122'});
    await repo.decidir(cnpj, p, aprovar: true);
    expect(a.chamadas.last.data, {'marketplace': 'SHOPEE', 'idPedido': '9', 'aprovado': 'APROVADO', 'cnpj': '22222222000122'});
    await repo.aprovarLote(cnpj, [p]);
    expect(a.chamadas.last.data, {
      'itens': [{'marketplace': 'SHOPEE', 'idPedido': '9', 'cnpj': '22222222000122'}],
      'aprovado': 'APROVADO',
    });
  });

  test('403 vira mensagem especifica de vinculo desfeito', () async {
    final (repo, a) = montar((r) => respJson(403, {'error': 'CNPJ não vinculado à empresa logada.'}));
    final p = Pedido.fromJson({'id': '9', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1, 'empresa_cnpj': '22222222000122'});
    await expectLater(
      repo.decidir(cnpj, p, aprovar: true),
      throwsA(isA<NfeMarketException>().having((e) => e.tipo, 'tipo', NfeMarketErro.vinculoRevogado)),
    );
  });

  test('trocas', () async {
    final (repo, a) = montar((r) => respJson(200, {'trocas': [{'ID': 1, 'NOME_CLIENTE': 'Ana', 'STATUS': 'GERADO'}]}));
    final lista = await repo.trocas(cnpj);
    expect(a.chamadas.last.path, endsWith('/trocas'));
    expect(lista.single.id, 1);
  });

  test('buscarEnviosParaReversa manda a busca na query', () async {
    final (repo, a) = montar((r) => respJson(200, {'envios': [{'ID_ENVIO': 5, 'COD_RASTREIO': 'AB123'}]}));
    final lista = await repo.buscarEnviosParaReversa(cnpj, 'Carlos');
    expect(a.chamadas.last.path, endsWith('/trocas/envios-busca'));
    expect(a.chamadas.last.queryParameters, {'busca': 'Carlos'});
    expect(lista.single.idEnvio, 5);
  });

  test('etiquetaTroca busca o pdf de uma troca existente', () async {
    final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
    final d = await repo.etiquetaTroca(cnpj, 7);
    expect(a.chamadas.last.path, endsWith('/trocas/7/etiqueta'));
    expect(d.nomeArquivo, isNotEmpty);
  });

  test('aguardarEtiquetaTroca tenta de novo até funcionar, sem esperar de verdade no teste', () async {
    var chamadas = 0;
    final (repo, a) = montar((r) {
      chamadas++;
      return chamadas < 3 ? respJson(500, {'error': 'ainda processando'}) : respBytes(200, [37, 80, 68, 70], 'application/pdf');
    });
    final d = await repo.aguardarEtiquetaTroca(cnpj, 7, esperar: (_) async {});
    expect(chamadas, 3);
    expect(d.bytes, isNotEmpty);
  });

  test('aguardarEtiquetaTroca esgota as tentativas e lança etiquetaPendente (não convida a reenviar)', () async {
    final (repo, a) = montar((r) => respJson(500, {'error': 'nunca fica pronta'}));
    await expectLater(
      repo.aguardarEtiquetaTroca(cnpj, 7, tentativas: 2, esperar: (_) async {}),
      throwsA(isA<NfeMarketException>().having((e) => e.tipo, 'tipo', NfeMarketErro.etiquetaPendente)),
    );
  });

  test('aguardarEtiquetaTroca aplica um timeout curto em cada tentativa, pra não ficar presa numa rede lenta', () async {
    final (repo, a) = montar((r) => respJson(500, {'error': 'ainda processando'}));
    await expectLater(
      repo.aguardarEtiquetaTroca(cnpj, 7, tentativas: 2, esperar: (_) async {}),
      throwsA(isA<NfeMarketException>()),
    );
    for (final chamada in a.chamadas.where((c) => c.path.endsWith('/etiqueta'))) {
      expect(chamada.receiveTimeout, isNotNull);
      expect(chamada.receiveTimeout!.inSeconds, lessThanOrEqualTo(10));
    }
  });

  test('gerarEtiquetaTroca: pdf direto não aciona espera', () async {
    final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
    await repo.gerarEtiquetaTroca(cnpj, destinatario: {'nome': 'Ana', 'cep': '01001000'}, pacote: {'altura': 10, 'largura': 10, 'comprimento': 10});
    expect(a.chamadas.last.path, endsWith('/trocas/etiqueta'));
  });

  test('gerarEtiquetaTroca: pendente aciona aguardarEtiquetaTroca', () async {
    var chamadas = 0;
    final (repo, a) = montar((r) {
      chamadas++;
      if (r.path.endsWith('/trocas/etiqueta')) {
        return ResponseBody.fromString(jsonEncode({'error': 'pendente', 'idTroca': 9, 'pendente': true}), 200,
            headers: {Headers.contentTypeHeader: ['application/json']});
      }
      return respBytes(200, [37, 80, 68, 70], 'application/pdf');
    });
    final d = await repo.gerarEtiquetaTroca(cnpj, destinatario: {'nome': 'Ana', 'cep': '01001000'}, pacote: {'altura': 10, 'largura': 10, 'comprimento': 10});
    expect(d.bytes, isNotEmpty);
    expect(chamadas, greaterThan(1));
  });

  test('gerarEtiquetaReversaVinculada manda idEnvio e servico_id, nunca espera', () async {
    final (repo, a) = montar((r) => respBytes(200, [37, 80, 68, 70], 'application/pdf'));
    await repo.gerarEtiquetaReversaVinculada(cnpj, idEnvio: 5, servicoId: '03301');
    expect(a.chamadas.last.path, endsWith('/trocas/etiqueta-reversa-vinculada'));
    expect(a.chamadas.last.data, {'idEnvio': 5, 'servico_id': '03301'});
  });

  test('loginComEmpresa: sucesso devolve token e dados da empresa', () async {
    final a = FakeAdapter((r) => respJson(200, {
          'token': 'tok123',
          'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana Comercio LTDA', 'fantasia': 'Loja da Ana', 'email': 'ana@ex.com'},
        }));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    final r = await api.loginComEmpresa(cnpj, senha: '383446');
    expect(r.token, 'tok123');
    expect(r.empresa.razaoSocial, 'Ana Comercio LTDA');
    expect(r.empresa.fantasia, 'Loja da Ana');
    expect(a.chamadas.last.data, {'cnpj': cnpj, 'senha': '383446'});
  });

  test('loginComEmpresa: senha errada gera mensagem especifica, nao a generica', () async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    await expectLater(
      api.loginComEmpresa(cnpj, senha: '000000'),
      throwsA(predicate((e) => e.toString().contains('CNPJ ou senha incorretos'))),
    );
  });

  test('loginComEmpresa: empresa nao encontrada gera mensagem diferente da de senha errada', () async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'Empresa não encontrada.'}));
    final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
    await expectLater(
      api.loginComEmpresa(cnpj, senha: '383446'),
      throwsA(predicate((e) => e.toString().contains('não encontrada') && !e.toString().contains('senha incorretos'))),
    );
  });
}

class _StoreQueFalha extends MemoryKeyValueStore {
  _StoreQueFalha(this.chaveQuebrada);
  final String chaveQuebrada;
  @override
  Future<String?> read(String key) async {
    if (key == chaveQuebrada) throw StateError('falha inesperada');
    return super.read(key);
  }
}

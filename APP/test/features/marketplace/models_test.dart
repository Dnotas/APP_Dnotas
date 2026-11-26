import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/marketplace/data/models.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_nomes.dart';

void main() {
  test('Pedido aceita números como string e campos nulos', () {
    final p = Pedido.fromJson({
      'id': 2089948644, 'marketplace': 'NUVEMSHOP', 'buyer': 'joao', 'buyer_nome': null,
      'data': null, 'valor': '189.90', 'frete': null, 'itens': '2',
      'itens_detalhe': [{'nome': 'Camisa', 'sku': null, 'qty': '2', 'preco': 94.95}],
    });
    expect(p.id, '2089948644');
    expect(p.comprador, 'joao');
    expect(p.valor, 189.90);
    expect(p.frete, 0);
    expect(p.itens, 2);
    expect(p.itensDetalhe.single.qty, 2);
    expect(p.data, isNull);
    expect(p.aprovado, isNull);
    expect(p.chave, 'NUVEMSHOP|2089948644');
  });

  test('Pedido usa buyer_nome quando existe', () {
    final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'buyer': 'nick', 'buyer_nome': 'Maria', 'valor': 10, 'itens': 1, 'data': '2026-10-08T14:22:10.000Z'});
    expect(p.comprador, 'Maria');
    expect(p.data, DateTime.utc(2026, 10, 8, 14, 22, 10));
    expect(p.itensDetalhe, isEmpty);
  });

  test('Pedido lê ultimo_erro/ultimo_erro_em quando a emissão falhou', () {
    final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1,
      'ultimo_erro': 'CPF do destinatario invalido', 'ultimo_erro_em': '2026-11-20T10:00:00'});
    expect(p.ultimoErro, 'CPF do destinatario invalido');
    expect(p.ultimoErroEm, isNotNull);
  });

  test('Pedido sem erro de emissão tem ultimoErro nulo', () {
    final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1});
    expect(p.ultimoErro, isNull);
    expect(p.ultimoErroEm, isNull);
  });

  test('PaginaPedidos lê erros por marketplace', () {
    final pg = PaginaPedidos.fromJson({'total': 3, 'pedidos': [], 'erros': [{'_erro': true, 'marketplace': 'SHOPEE', 'mensagem': 'timeout'}]});
    expect(pg.total, 3);
    expect(pg.erros.single.marketplace, 'SHOPEE');
  });

  test('NotaEmitida lê chaves maiúsculas e etiquetaStatus', () {
    final n = NotaEmitida.fromJson({
      'ID': 447, 'NNF': '447', 'SERIE': '1', 'DHEMI': '2026-10-09T16:03:00.000Z', 'STATUS': 'AUTORIZADO',
      'ID_PEDIDO': '2090500945', 'MARKETPLACE': 'NUVEMSHOP', 'DESTINATARIO': 'Fulano', 'VNF': 189.9,
      'BAIXADO_EM': null, 'VALOR_FRETE': '24.90', 'SERVICO': 'Correios SEDEX', 'etiquetaStatus': 'aguardando_servico',
    });
    expect(n.id, 447);
    expect(n.numero, '447');
    expect(n.valorFrete, 24.90);
    expect(n.etiquetaStatus, EtiquetaStatus.aguardandoServico);
  });

  test('etiquetaStatus desconhecido vira naoIniciada', () {
    expect(etiquetaStatusDe('qualquer'), EtiquetaStatus.naoIniciada);
    expect(etiquetaStatusDe(null), EtiquetaStatus.naoIniciada);
    expect(etiquetaStatusDe('pronta'), EtiquetaStatus.pronta);
    expect(etiquetaStatusDe('gerando'), EtiquetaStatus.gerando);
  });

  test('Cotacao', () {
    final c = Cotacao.fromJson({'servico_id': '03298', 'nome': 'Correios PAC', 'preco': 18.27, 'prazo_dias': null});
    expect(c.servicoId, '03298');
    expect(c.prazoDias, isNull);
  });

  test('nomes de marketplace', () {
    expect(nomeMarketplace('MERCADOLIVRE'), 'Mercado Livre');
    expect(nomeMarketplace('TIKTOK'), 'TikTok Shop');
    expect(nomeMarketplace('AMAZON'), 'Amazon');
    expect(nomeMarketplace('NOVO'), 'NOVO');
  });
}

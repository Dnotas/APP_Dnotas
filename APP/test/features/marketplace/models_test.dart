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

  test('DevolucaoPendente lê colunas maiúsculas e normaliza marketplace', () {
    final d = DevolucaoPendente.fromJson({
      'ID': 5, 'ID_NFE_ORIGINAL': 447, 'ID_PEDIDO': '900', 'MARKETPLACE': 'shopee',
      'MOTIVO': 'Produto com defeito', 'STATUS': 'AGUARDANDO', 'DETECTADO_EM': '2026-11-20T08:00:00',
      'NNF': '447', 'SERIE': '1', 'DHEMI': '2026-11-10T12:00:00',
    });
    expect(d.id, 5);
    expect(d.idNfeOriginal, 447);
    expect(d.idPedido, '900');
    expect(d.marketplace, 'SHOPEE');
    expect(d.motivo, 'Produto com defeito');
    expect(d.status, 'AGUARDANDO');
    expect(d.aguardando, isTrue);
    expect(d.detectadoEm, isNotNull);
    expect(d.nnf, '447');
    expect(d.serie, '1');
    expect(d.dhemi, isNotNull);
  });

  test('PaginaEmitidas lê total, marketplaces e notas', () {
    final pg = PaginaEmitidas.fromJson({'total': 2, 'marketplaces': ['SHOPEE', 'SHEIN'],
      'pedidos': [{'ID': 447, 'NNF': '447', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'etiquetaStatus': 'pronta'}]});
    expect(pg.total, 2);
    expect(pg.marketplaces, ['SHOPEE', 'SHEIN']);
    expect(pg.notas.single.id, 447);
  });

  test('DevolucaoPendente em andamento não está aguardando', () {
    final d = DevolucaoPendente.fromJson({
      'ID': 6, 'ID_NFE_ORIGINAL': 448, 'ID_PEDIDO': '901', 'MARKETPLACE': 'SHEIN', 'STATUS': 'EM_ANDAMENTO',
    });
    expect(d.aguardando, isFalse);
    expect(d.motivo, isNull);
  });

  test('EmpresaVinculada usa fantasia, senão razao social, senão o cnpj', () {
    expect(EmpresaVinculada.fromJson({'cnpj': '1', 'razaoSocial': 'A LTDA', 'fantasia': 'Loja A'}).nome, 'Loja A');
    expect(EmpresaVinculada.fromJson({'cnpj': '1', 'razaoSocial': 'A LTDA', 'fantasia': null}).nome, 'A LTDA');
    expect(EmpresaVinculada.fromJson({'cnpj': '1'}).nome, '1');
  });

  test('Pedido lê empresa_cnpj/empresa_nome quando vem de uma vinculada', () {
    final p = Pedido.fromJson({'id': '1', 'marketplace': 'SHOPEE', 'valor': 1, 'itens': 1,
      'empresa_cnpj': '22222222000122', 'empresa_nome': 'Outra Loja'});
    expect(p.empresaCnpj, '22222222000122');
    expect(p.empresaNome, 'Outra Loja');
  });

  test('TrocaEnvio distingue reversa de troca normal pelo texto do servico', () {
    final normal = TrocaEnvio.fromJson({'ID': 1, 'NOME_CLIENTE': 'Ana', 'SERVICO': 'Correios PAC', 'STATUS': 'GERADO'});
    final reversa = TrocaEnvio.fromJson({'ID': 2, 'NOME_CLIENTE': 'Bia', 'SERVICO': 'PAC Reverso', 'STATUS': 'AGUARDANDO'});
    expect(normal.reversa, isFalse);
    expect(normal.gerada, isTrue);
    expect(reversa.reversa, isTrue);
    expect(reversa.gerada, isFalse);
  });

  test('EnvioParaReversa lê colunas do join com NFE_IDENTIF_V/NFE_DEST_V', () {
    final e = EnvioParaReversa.fromJson({'ID_ENVIO': 5, 'COD_RASTREIO': 'AB123', 'SERVICO': 'Correios SEDEX', 'NNF_B08': '447', 'XNOME_E04': 'Carlos'});
    expect(e.idEnvio, 5);
    expect(e.destinatario, 'Carlos');
  });

  test('ItemEmitido.data vem da nota ou da troca', () {
    final nota = NotaEmitida.fromJson({'ID': 1, 'NNF': '1', 'MARKETPLACE': 'SHOPEE', 'VNF': 1, 'DHEMI': '2026-11-01T10:00:00'});
    final troca = TrocaEnvio.fromJson({'ID': 2, 'NOME_CLIENTE': 'Ana', 'STATUS': 'GERADO', 'DT_CRIACAO': '2026-11-02T10:00:00'});
    expect(ItemNota(nota).data, nota.emissao);
    expect(ItemTroca(troca).data, troca.criadoEm);
  });
}

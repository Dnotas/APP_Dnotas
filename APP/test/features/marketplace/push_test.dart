import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/features/marketplace/push/marketplace_push.dart';

void main() {
  test('aprovado → pendentes', () {
    expect(destinoDoPush({'tipo': 'aprovado', 'idPedido': '1'}), const MarketplaceDestino(aba: MarketplaceAba.pendentes));
  });

  test('etiqueta_pronta → emitidas + downloads da nota', () {
    expect(destinoDoPush({'tipo': 'etiqueta_pronta', 'idNfe': '447', 'cnpj': '38344607000161'}),
        const MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 447, acao: AcaoNota.downloads, cnpj: '38344607000161'));
  });

  test('escolher_servico → seletor da nota', () {
    final d = destinoDoPush({'tipo': 'escolher_servico', 'idNfe': '12'})!;
    expect(d.acao, AcaoNota.escolherServico);
    expect(d.idNfe, 12);
  });

  test('lote_resumo → emitidas sem nota', () {
    expect(destinoDoPush({'tipo': 'lote_resumo', 'idsPronta': '1,2', 'idsAguardando': ''}),
        const MarketplaceDestino(aba: MarketplaceAba.emitidas));
  });

  test('erro_emissao → pendentes', () {
    expect(destinoDoPush({'tipo': 'erro_emissao', 'idPedido': '42', 'cnpj': '38344607000161'}),
        const MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: '38344607000161'));
  });

  test('devolucao_detectada → devoluções', () {
    expect(destinoDoPush({'tipo': 'devolucao_detectada', 'idPedido': '7', 'cnpj': '38344607000161'}),
        const MarketplaceDestino(aba: MarketplaceAba.devolucoes, cnpj: '38344607000161'));
  });

  test('tipos de outras áreas ou idNfe inválido', () {
    expect(destinoDoPush({'tipo': 'relatorio_pronto'}), isNull);
    expect(destinoDoPush({}), isNull);
    expect(destinoDoPush({'tipo': 'etiqueta_pronta', 'idNfe': 'abc'})!.idNfe, isNull);
  });

  test('destino pendente sobrevive até ser consumido', () {
    final nav = AppNavigation();
    var avisos = 0;
    nav.addListener(() => avisos++);
    nav.abrirMarketplace(const MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 1, acao: AcaoNota.downloads));
    expect(nav.aba, AbaApp.marketplace);
    expect(avisos, 1);
    expect(nav.consumirDestino()!.idNfe, 1);
    expect(nav.consumirDestino(), isNull);
  });
}

import '../../../core/nav/app_navigation.dart';

MarketplaceDestino? destinoDoPush(Map<String, dynamic> data) {
  final cnpj = data['cnpj']?.toString();
  final idNfe = int.tryParse('${data['idNfe'] ?? ''}');
  return switch (data['tipo']) {
    'aprovado' => MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: cnpj),
    'etiqueta_pronta' => MarketplaceDestino(
        aba: MarketplaceAba.emitidas,
        idNfe: idNfe,
        acao: idNfe == null ? AcaoNota.nenhuma : AcaoNota.downloads,
        cnpj: cnpj),
    'escolher_servico' => MarketplaceDestino(
        aba: MarketplaceAba.emitidas,
        idNfe: idNfe,
        acao: idNfe == null ? AcaoNota.nenhuma : AcaoNota.escolherServico,
        cnpj: cnpj),
    'lote_resumo' => MarketplaceDestino(aba: MarketplaceAba.emitidas, cnpj: cnpj),
    'erro_emissao' => MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: cnpj),
    'devolucao_detectada' => MarketplaceDestino(aba: MarketplaceAba.devolucoes, cnpj: cnpj),
    _ => null,
  };
}

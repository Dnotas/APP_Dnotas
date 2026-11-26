import 'package:flutter/foundation.dart';

enum AbaApp { chat, marketplace, relatorios, boletos }

enum MarketplaceAba { pendentes, emitidas, devolucoes }

enum AcaoNota { nenhuma, downloads, escolherServico }

@immutable
class MarketplaceDestino {
  const MarketplaceDestino({required this.aba, this.idNfe, this.acao = AcaoNota.nenhuma, this.cnpj});
  final MarketplaceAba aba;
  final int? idNfe;
  final AcaoNota acao;
  final String? cnpj;

  @override
  bool operator ==(Object other) =>
      other is MarketplaceDestino && other.aba == aba && other.idNfe == idNfe && other.acao == acao && other.cnpj == cnpj;

  @override
  int get hashCode => Object.hash(aba, idNfe, acao, cnpj);
}

class AppNavigation extends ChangeNotifier {
  AbaApp aba = AbaApp.marketplace;
  MarketplaceDestino? destinoPendente;

  void irPara(AbaApp a) {
    if (a == aba) return;
    aba = a;
    notifyListeners();
  }

  void abrirMarketplace(MarketplaceDestino d) {
    aba = AbaApp.marketplace;
    destinoPendente = d;
    notifyListeners();
  }

  MarketplaceDestino? consumirDestino() {
    final d = destinoPendente;
    destinoPendente = null;
    return d;
  }
}

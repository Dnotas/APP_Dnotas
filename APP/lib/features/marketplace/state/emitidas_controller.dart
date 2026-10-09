// APP/lib/features/marketplace/state/emitidas_controller.dart
import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../data/models.dart';
import '../data/nfe_market_api.dart';
import 'pendentes_controller.dart' show CargaEstado, mensagemDe;

class EmitidasController extends ChangeNotifier {
  EmitidasController(this.repo, this.cnpj);
  final MarketplaceRepository repo;
  final String cnpj;

  CargaEstado estado = CargaEstado.carregando;
  List<NotaEmitida> notas = [];
  int dias = 15;
  int? destaque;
  String? mensagemErro;

  Future<void> carregar() async {
    estado = CargaEstado.carregando;
    mensagemErro = null;
    notifyListeners();
    try {
      notas = await repo.emitidas(cnpj, dias: dias);
      estado = notas.isEmpty ? CargaEstado.vazio : CargaEstado.pronto;
    } on NfeMarketException catch (e) {
      estado = e.tipo == NfeMarketErro.indisponivel ? CargaEstado.indisponivel : CargaEstado.erro;
      mensagemErro = e.mensagem;
    } catch (e) {
      estado = CargaEstado.erro;
      mensagemErro = mensagemDe(e);
    }
    notifyListeners();
  }

  Future<void> mudarDias(int d) async {
    if (d == dias) return;
    dias = d;
    await carregar();
  }

  void destacar(int? idNfe) {
    destaque = idNfe;
    notifyListeners();
  }

  NotaEmitida? nota(int idNfe) {
    for (final n in notas) {
      if (n.id == idNfe) return n;
    }
    return null;
  }

  Future<Documento> baixar(int idNfe, DocumentoTipo tipo, {String? servicoId}) =>
      repo.documento(cnpj, idNfe, tipo, servicoId: servicoId);

  Future<List<Cotacao>> cotacoes(int idNfe) => repo.cotacoes(cnpj, idNfe);
}

// APP/lib/features/marketplace/state/devolucoes_controller.dart
import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../data/models.dart';
import '../data/nfe_market_api.dart';
import 'pendentes_controller.dart' show CargaEstado, mensagemDe;

class DevolucoesController extends ChangeNotifier {
  DevolucoesController(this.repo, this.cnpj, {DateTime Function()? agora}) : _agora = agora ?? DateTime.now;
  final MarketplaceRepository repo;
  final String cnpj;
  final DateTime Function() _agora;

  /// Quando a última carga foi pedida (para não recarregar à toa ao voltar à aba).
  DateTime? ultimaCarga;

  CargaEstado estado = CargaEstado.carregando;
  List<DevolucaoPendente> pendentes = [];
  String? mensagemErro;
  ResultadoDevolucao? ultimoResultado;
  int _geracao = 0;
  bool _descartado = false;

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (_descartado) return;
    super.notifyListeners();
  }

  Future<void> carregar() async {
    final g = ++_geracao;
    ultimaCarga = _agora();
    estado = CargaEstado.carregando;
    mensagemErro = null;
    notifyListeners();
    try {
      final novas = await repo.devolucoesPendentes(cnpj);
      if (g != _geracao) return;
      pendentes = novas;
      estado = pendentes.isEmpty ? CargaEstado.vazio : CargaEstado.pronto;
    } on NfeMarketException catch (e) {
      if (g != _geracao) return;
      estado = e.tipo == NfeMarketErro.indisponivel ? CargaEstado.indisponivel : CargaEstado.erro;
      mensagemErro = e.mensagem;
    } catch (e) {
      if (g != _geracao) return;
      estado = CargaEstado.erro;
      mensagemErro = mensagemDe(e);
    }
    notifyListeners();
  }

  Future<String?> decidir(DevolucaoPendente d, {required bool aprovar}) async {
    ultimoResultado = null;
    final i = pendentes.indexWhere((x) => x.id == d.id);
    if (i < 0) return null;
    pendentes = [...pendentes]..removeAt(i);
    if (pendentes.isEmpty) estado = CargaEstado.vazio;
    final g = _geracao;
    notifyListeners();
    try {
      final resultado = await repo.decidirDevolucao(cnpj, d.id, aprovar: aprovar);
      if (aprovar && g == _geracao) ultimoResultado = resultado;
      return null;
    } catch (e) {
      if (g != _geracao) return mensagemDe(e);
      pendentes = [...pendentes]..insert(i.clamp(0, pendentes.length), d);
      estado = CargaEstado.pronto;
      notifyListeners();
      return mensagemDe(e);
    }
  }
}

// APP/lib/features/marketplace/state/pendentes_controller.dart
import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../data/models.dart';
import '../data/nfe_market_api.dart';

enum CargaEstado { carregando, pronto, vazio, indisponivel, erro }

String mensagemDe(Object e) =>
    e is NfeMarketException ? e.mensagem : 'Não foi possível concluir agora. Tente novamente em instantes.';

class PendentesController extends ChangeNotifier {
  PendentesController(this.repo, this.cnpj, {DateTime Function()? agora}) : _agora = agora ?? DateTime.now;
  final MarketplaceRepository repo;
  final String cnpj;
  final DateTime Function() _agora;

  /// Quando a última carga foi pedida (para não recarregar à toa ao voltar à aba).
  DateTime? ultimaCarga;

  CargaEstado estado = CargaEstado.carregando;
  List<Pedido> pedidos = [];
  int total = 0;
  List<ErroMarketplace> errosMarketplace = [];
  String? mensagemErro;
  int dias = 30;
  bool carregandoMais = false;
  int _pagina = 1;
  int _geracao = 0;
  bool _descartado = false;
  bool aprovandoLote = false;
  final Set<String> selecionados = {};
  List<EmpresaVinculada> vinculadas = [];
  bool verTodasEmpresas = true;
  bool _vinculadasCarregadas = false;

  bool get temMais => pedidos.length < total;
  bool get selecionando => selecionados.isNotEmpty;
  bool get _todasEmpresas => verTodasEmpresas && vinculadas.isNotEmpty;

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
    final diasAlvo = dias;
    ultimaCarga = _agora();
    carregandoMais = false;
    estado = CargaEstado.carregando;
    mensagemErro = null;
    notifyListeners();
    try {
      if (!_vinculadasCarregadas) {
        _vinculadasCarregadas = true;
        try {
          vinculadas = await repo.empresasVinculadas(cnpj);
        } catch (_) {
          // vinculadas são um extra; não impede a tela de mostrar os pendentes
        }
      }
      final pg = await repo.pendentes(cnpj, pagina: 1, dias: diasAlvo, todasEmpresas: _todasEmpresas);
      if (g != _geracao) return;
      _pagina = 1;
      pedidos = pg.pedidos;
      total = pg.total;
      errosMarketplace = pg.erros;
      selecionados.clear();
      estado = pedidos.isEmpty ? CargaEstado.vazio : CargaEstado.pronto;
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

  Future<void> carregarMais() async {
    if (carregandoMais || !temMais) return;
    final g = _geracao;
    carregandoMais = true;
    notifyListeners();
    try {
      final pg = await repo.pendentes(cnpj, pagina: _pagina + 1, dias: dias, todasEmpresas: _todasEmpresas);
      if (g != _geracao) return;
      _pagina += 1;
      final existentes = pedidos.map((p) => p.chave).toSet();
      pedidos = [...pedidos, ...pg.pedidos.where((p) => !existentes.contains(p.chave))];
      total = pg.total;
    } catch (_) {
      // mantém o que já está na tela; o usuário pode rolar de novo
    } finally {
      if (g == _geracao) {
        carregandoMais = false;
        notifyListeners();
      }
    }
  }

  Future<void> mudarDias(int d) async {
    if (d == dias) return;
    dias = d;
    await carregar();
  }

  Future<void> alternarTodasEmpresas(bool v) async {
    if (v == verTodasEmpresas) return;
    verTodasEmpresas = v;
    await carregar();
  }

  Future<String?> decidir(Pedido p, {required bool aprovar}) async {
    final i = pedidos.indexWhere((x) => x.chave == p.chave);
    if (i < 0) return null;
    pedidos = [...pedidos]..removeAt(i);
    total = total > 0 ? total - 1 : 0;
    if (pedidos.isEmpty) estado = CargaEstado.vazio;
    final g = _geracao;
    notifyListeners();
    try {
      await repo.decidir(cnpj, p, aprovar: aprovar);
      return null;
    } catch (e) {
      if (g != _geracao) return mensagemDe(e);
      pedidos = [...pedidos]..insert(i.clamp(0, pedidos.length), p);
      total += 1;
      estado = CargaEstado.pronto;
      notifyListeners();
      return mensagemDe(e);
    }
  }

  void alternarSelecao(Pedido p) {
    selecionados.contains(p.chave) ? selecionados.remove(p.chave) : selecionados.add(p.chave);
    notifyListeners();
  }

  void sairSelecao() {
    selecionados.clear();
    notifyListeners();
  }

  Future<String?> aprovarSelecionados() async {
    if (aprovandoLote) return null;
    final chaves = {...selecionados};
    final escolhidos = pedidos.where((p) => chaves.contains(p.chave)).toList();
    if (escolhidos.isEmpty) return null;
    aprovandoLote = true;
    notifyListeners();
    final g = _geracao;
    try {
      await repo.aprovarLote(cnpj, escolhidos);
      if (g == _geracao) {
        final feitas = escolhidos.map((p) => p.chave).toSet();
        pedidos = pedidos.where((p) => !feitas.contains(p.chave)).toList();
        total = (total - escolhidos.length).clamp(0, 1 << 30);
        selecionados.removeAll(feitas);
        if (pedidos.isEmpty) estado = CargaEstado.vazio;
      }
      return null;
    } catch (e) {
      return mensagemDe(e);
    } finally {
      aprovandoLote = false;
      notifyListeners();
    }
  }
}

// APP/lib/features/marketplace/state/emitidas_controller.dart
import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../data/models.dart';
import '../data/nfe_market_api.dart';
import 'pendentes_controller.dart' show CargaEstado, mensagemDe;

class EmitidasController extends ChangeNotifier {
  EmitidasController(this.repo, this.cnpj, {DateTime Function()? agora}) : _agora = agora ?? DateTime.now;
  final MarketplaceRepository repo;
  final String cnpj;
  final DateTime Function() _agora;

  /// Quando a última carga foi pedida (para não recarregar à toa ao voltar à aba).
  DateTime? ultimaCarga;

  CargaEstado estado = CargaEstado.carregando;
  List<NotaEmitida> notas = [];
  List<TrocaEnvio> trocas = [];
  int total = 0;
  List<String> marketplaces = [];
  String? marketplaceSelecionado;
  String? busca;
  int dias = 15;
  int? destaque;
  String? mensagemErro;
  bool carregandoMais = false;
  bool imprimindoLote = false;
  Documento? ultimoDocumentoGerado;
  int _pagina = 1;
  int _geracao = 0;
  bool _descartado = false;
  final Set<int> selecionados = {};
  bool _modoSelecaoForcado = false;

  bool get temMais => notas.length < total;
  bool get selecionando => selecionados.isNotEmpty || _modoSelecaoForcado;

  /// Liga o modo de seleção (botão flutuante "Selecionar várias"), sem
  /// precisar segurar o toque numa nota primeiro.
  void ativarSelecao() {
    _modoSelecaoForcado = true;
    notifyListeners();
  }

  List<ItemEmitido> get itens {
    final lista = <ItemEmitido>[...notas.map(ItemNota.new), ...trocas.map(ItemTroca.new)];
    lista.sort((a, b) => (b.data ?? DateTime(0)).compareTo(a.data ?? DateTime(0)));
    return lista;
  }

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
    carregandoMais = false;
    estado = CargaEstado.carregando;
    mensagemErro = null;
    notifyListeners();
    try {
      final notasFuture = repo.emitidas(cnpj, pagina: 1, dias: dias, marketplace: marketplaceSelecionado, busca: busca);
      final trocasFuture = repo.trocas(cnpj).catchError((_) => <TrocaEnvio>[]);
      final pg = await notasFuture;
      if (g != _geracao) return;
      final novasTrocas = await trocasFuture;
      if (g != _geracao) return;
      _pagina = 1;
      notas = pg.notas;
      trocas = novasTrocas;
      total = pg.total;
      marketplaces = pg.marketplaces;
      selecionados.clear();
      estado = notas.isEmpty && trocas.isEmpty ? CargaEstado.vazio : CargaEstado.pronto;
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
      final pg = await repo.emitidas(cnpj,
          pagina: _pagina + 1, dias: dias, marketplace: marketplaceSelecionado, busca: busca);
      if (g != _geracao) return;
      _pagina += 1;
      final existentes = notas.map((n) => n.id).toSet();
      notas = [...notas, ...pg.notas.where((n) => !existentes.contains(n.id))];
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

  Future<void> mudarMarketplace(String? m) async {
    if (m == marketplaceSelecionado) return;
    marketplaceSelecionado = m;
    await carregar();
  }

  Future<void> mudarBusca(String texto) async {
    final novaBusca = texto.trim().isEmpty ? null : texto.trim();
    if (novaBusca == busca) return;
    busca = novaBusca;
    await carregar();
  }

  void alternarSelecao(NotaEmitida n) {
    selecionados.contains(n.id) ? selecionados.remove(n.id) : selecionados.add(n.id);
    notifyListeners();
  }

  /// Seleciona de uma vez todas as notas já carregadas na lista (igual ao
  /// "selecionar todas" do portal web).
  void selecionarTodas() {
    selecionados
      ..clear()
      ..addAll(notas.map((n) => n.id));
    notifyListeners();
  }

  void sairSelecao() {
    selecionados.clear();
    _modoSelecaoForcado = false;
    notifyListeners();
  }

  Future<String?> imprimirSelecionadas({String formato = '10x15', Map<String, num>? pacote}) async {
    ultimoDocumentoGerado = null;
    if (imprimindoLote) return null;
    final ids = {...selecionados};
    if (ids.isEmpty) return null;
    imprimindoLote = true;
    notifyListeners();
    try {
      final doc = await repo.imprimirLote(cnpj, ids.toList(), formato: formato, pacote: pacote);
      ultimoDocumentoGerado = doc;
      selecionados.removeAll(ids);
      return null;
    } catch (e) {
      return mensagemDe(e);
    } finally {
      imprimindoLote = false;
      notifyListeners();
    }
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

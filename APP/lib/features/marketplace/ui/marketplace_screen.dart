import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/nav/app_navigation.dart';
import '../../../core/theme/tokens.dart';
import '../data/marketplace_repository.dart';
import '../state/devolucoes_controller.dart';
import '../state/emitidas_controller.dart';
import '../state/pendentes_controller.dart';
import 'devolucoes_view.dart';
import 'emitidas_view.dart';
import 'pendentes_view.dart';
import 'sheets/downloads_sheet.dart';
import 'sheets/servico_sheet.dart';
import 'widgets/estilo.dart';
import 'widgets/indisponivel_view.dart';
import 'widgets/marketplace_filtro_chip.dart';
import 'widgets/periodo_chip.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({
    super.key,
    required this.cnpj,
    required this.repo,
    required this.onFalarComContabilidade,
    this.pushEmPrimeiroPlano,
    this.agora = DateTime.now,
  });
  final String cnpj;
  final MarketplaceRepository repo;
  final VoidCallback onFalarComContabilidade;

  /// `data` de cada push recebido com o app aberto; recarrega a lista correspondente.
  final Stream<Map<String, dynamic>>? pushEmPrimeiroPlano;

  /// Relógio (trocado nos testes).
  final DateTime Function() agora;

  /// Ao abrir a aba ou voltar ao app, só recarrega se a última carga for mais antiga que isto.
  static const validadeDaCarga = Duration(seconds: 60);

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> with WidgetsBindingObserver {
  late PendentesController _pendentes;
  late EmitidasController _emitidas;
  late DevolucoesController _devolucoes;
  MarketplaceAba _aba = MarketplaceAba.pendentes;
  bool _destinoAgendado = false;
  StreamSubscription<Map<String, dynamic>>? _pushes;
  AbaApp? _abaAppAnterior;
  final _buscaController = TextEditingController();
  Timer? _buscaDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _criarControllers();
    _ouvirPushes();
  }

  void _criarControllers() {
    _pendentes = PendentesController(widget.repo, widget.cnpj, agora: widget.agora)..carregar();
    _emitidas = EmitidasController(widget.repo, widget.cnpj, agora: widget.agora)..carregar();
    _devolucoes = DevolucoesController(widget.repo, widget.cnpj, agora: widget.agora)..carregar();
  }

  void _ouvirPushes() {
    _pushes?.cancel();
    _pushes = widget.pushEmPrimeiroPlano?.listen(_aoReceberPush);
  }

  // ---- atualização sem polling: push recebido, abrir a aba, voltar ao app -----

  /// Push com o app aberto: recarrega a lista que ele afeta.
  void _aoReceberPush(Map<String, dynamic> data) {
    if (!mounted) return;
    final cnpj = data['cnpj']?.toString() ?? '';
    if (cnpj.isNotEmpty && _digitos(cnpj) != _digitos(widget.cnpj)) return;
    switch (data['tipo']) {
      case 'aprovado' || 'erro_emissao':
        final pe = _pendentes;
        // não derruba a seleção nem uma aprovação em lote em andamento
        if (pe.estado != CargaEstado.carregando && !pe.selecionando && !pe.aprovandoLote) pe.carregar();
      case 'etiqueta_pronta' || 'escolher_servico' || 'lote_resumo':
        if (_emitidas.estado != CargaEstado.carregando) _emitidas.carregar();
      case 'devolucao_detectada':
        if (_devolucoes.estado != CargaEstado.carregando) _devolucoes.carregar();
    }
  }

  /// Recarrega a lista visível se a última carga já passou da validade.
  void _recarregarVisivelSeAntiga() {
    if (!mounted) return;
    final agora = widget.agora();
    bool antiga(DateTime? ultima) =>
        ultima == null || agora.difference(ultima) >= MarketplaceScreen.validadeDaCarga;
    switch (_aba) {
      case MarketplaceAba.pendentes:
        final pe = _pendentes;
        if (pe.estado == CargaEstado.carregando || pe.selecionando || pe.aprovandoLote) return;
        if (antiga(pe.ultimaCarga)) pe.carregar();
      case MarketplaceAba.emitidas:
        final em = _emitidas;
        if (em.estado == CargaEstado.carregando) return;
        if (antiga(em.ultimaCarga)) em.carregar();
      case MarketplaceAba.devolucoes:
        final de = _devolucoes;
        if (de.estado == CargaEstado.carregando) return;
        if (antiga(de.ultimaCarga)) de.carregar();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (context.read<AppNavigation>().aba != AbaApp.marketplace) return;
    _recarregarVisivelSeAntiga();
  }

  /// Chamado a cada build com a aba atual do app: detecta a entrada na aba Marketplace.
  void _observarAbaDoApp(AppNavigation nav) {
    final anterior = _abaAppAnterior;
    _abaAppAnterior = nav.aba;
    if (anterior == null || anterior == nav.aba || nav.aba != AbaApp.marketplace) return;
    // com destino de push pendente, quem recarrega é o próprio destino
    if (nav.destinoPendente != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _recarregarVisivelSeAntiga());
  }

  /// "Tentar novamente" do estado indisponível: esquece o token guardado e refaz o login.
  Future<void> _tentarNovamente() async {
    final pe = _pendentes;
    final em = _emitidas;
    final de = _devolucoes;
    try {
      await widget.repo.session.esquecer(widget.cnpj);
    } catch (_) {}
    if (!mounted || pe != _pendentes || em != _emitidas || de != _devolucoes) return;
    await Future.wait([pe.carregar(), em.carregar(), de.carregar()]);
  }

  @override
  void didUpdateWidget(MarketplaceScreen old) {
    super.didUpdateWidget(old);
    if (old.pushEmPrimeiroPlano != widget.pushEmPrimeiroPlano) _ouvirPushes();
    if (old.cnpj == widget.cnpj) return;
    final antigos = [_pendentes, _emitidas, _devolucoes];
    _criarControllers();
    // descarta depois do frame, quando os providers já soltaram os antigos
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final c in antigos) {
        c.dispose();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pushes?.cancel();
    _buscaDebounce?.cancel();
    _buscaController.dispose();
    _pendentes.dispose();
    _emitidas.dispose();
    _devolucoes.dispose();
    super.dispose();
  }

  // ---- destino vindo do push -------------------------------------------------

  void _agendarDestino(AppNavigation nav) {
    if (nav.destinoPendente == null || _destinoAgendado) return;
    _destinoAgendado = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _destinoAgendado = false;
      _aplicarDestino(nav);
    });
  }

  Future<void> _aplicarDestino(AppNavigation nav) async {
    if (!mounted) return;
    final pendente = nav.destinoPendente;
    if (pendente == null) return;
    // destino de outra filial: a Home troca o CNPJ primeiro; consumimos quando ele chegar aqui
    if (pendente.cnpj != null && _digitos(pendente.cnpj!) != _digitos(widget.cnpj)) return;
    final d = nav.consumirDestino()!;
    setState(() => _aba = d.aba);

    if (d.aba == MarketplaceAba.pendentes) {
      final pe = _pendentes;
      await _recarregarOuAguardar(pe, () => pe.estado == CargaEstado.carregando, pe.carregar);
      return;
    }
    if (d.aba == MarketplaceAba.devolucoes) {
      final de = _devolucoes;
      await _recarregarOuAguardar(de, () => de.estado == CargaEstado.carregando, de.carregar);
      return;
    }
    final em = _emitidas;
    await _recarregarOuAguardar(em, () => em.estado == CargaEstado.carregando, em.carregar);
    final id = d.idNfe;
    if (!mounted || em != _emitidas || id == null) return;
    var nota = em.nota(id);
    if (nota == null && em.dias < 90) {
      // nota fora do período carregado: amplia para 90 dias e procura de novo
      await em.mudarDias(90);
      if (!mounted || em != _emitidas) return;
      nota = em.nota(id);
    }
    em.destacar(id);
    if (d.acao == AcaoNota.nenhuma) return;
    if (nota == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Nota não encontrada no período selecionado.')));
      return;
    }
    if (d.acao == AcaoNota.downloads) {
      await abrirDownloads(context, nota, em);
    } else {
      await abrirServico(context, nota, em);
    }
  }

  static String _digitos(String v) => v.replaceAll(RegExp(r'\D'), '');

  /// Recarrega; se já houver carga em andamento, só espera ela terminar.
  Future<void> _recarregarOuAguardar(Listenable c, bool Function() carregando, Future<void> Function() carregar) {
    if (!carregando()) return carregar();
    final pronto = Completer<void>();
    void ouvir() {
      if (carregando() || pronto.isCompleted) return;
      c.removeListener(ouvir);
      pronto.complete();
    }

    c.addListener(ouvir);
    return pronto.future;
  }

  // ---- UI ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<AppNavigation>();
    _observarAbaDoApp(nav);
    _agendarDestino(nav);
    final dur = duracaoMovimento(context, const Duration(milliseconds: 200));

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<PendentesController>.value(value: _pendentes),
        ChangeNotifierProvider<EmitidasController>.value(value: _emitidas),
        ChangeNotifierProvider<DevolucoesController>.value(value: _devolucoes),
      ],
      child: ListenableBuilder(
        listenable: Listenable.merge([_pendentes, _emitidas, _devolucoes]),
        builder: (context, _) {
          final indisponivel = _pendentes.estado == CargaEstado.indisponivel ||
              _emitidas.estado == CargaEstado.indisponivel ||
              _devolucoes.estado == CargaEstado.indisponivel;
          return Scaffold(
            body: AnimatedSwitcher(
              duration: dur,
              child: indisponivel
                  ? IndisponivelView(
                      key: const ValueKey('indisponivel'),
                      onFalarComContabilidade: widget.onFalarComContabilidade,
                      onTentarNovamente: _tentarNovamente,
                    )
                  : Column(
                      key: const ValueKey('conteudo'),
                      children: [
                        _topo(),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: dur,
                            child: switch (_aba) {
                              MarketplaceAba.pendentes => const PendentesView(key: ValueKey(MarketplaceAba.pendentes)),
                              MarketplaceAba.emitidas => const EmitidasView(key: ValueKey(MarketplaceAba.emitidas)),
                              MarketplaceAba.devolucoes =>
                                const DevolucoesView(key: ValueKey(MarketplaceAba.devolucoes)),
                            },
                          ),
                        ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _topo() {
    final pend = _pendentes;
    final mostraContagem = pend.estado == CargaEstado.pronto || pend.estado == CargaEstado.vazio;
    final qtd = pend.total > pend.pedidos.length ? pend.total : pend.pedidos.length;
    final mostraContagemDevolucao =
        _devolucoes.estado == CargaEstado.pronto || _devolucoes.estado == CargaEstado.vazio;

    final segmentos = _SeletorAbas(
      aba: _aba,
      rotuloPendentes: mostraContagem ? 'Pendentes ($qtd)' : 'Pendentes',
      rotuloDevolucoes: mostraContagemDevolucao ? 'Devoluções (${_devolucoes.pendentes.length})' : 'Devoluções',
      onSelecionar: (a) => setState(() => _aba = a),
    );

    final emEmitidas = _aba == MarketplaceAba.emitidas;
    final (rotulo, chips) = switch (_aba) {
      MarketplaceAba.pendentes => (
          'AGUARDANDO APROVAÇÃO',
          [PeriodoChip(dias: pend.dias, onSelecionar: pend.mudarDias)],
        ),
      MarketplaceAba.emitidas => (
          'NOTAS EMITIDAS',
          [
            MarketplaceFiltroChip(
              selecionado: _emitidas.marketplaceSelecionado,
              opcoes: _emitidas.marketplaces,
              onSelecionar: _emitidas.mudarMarketplace,
            ),
            const SizedBox(width: DnSpace.xs),
            PeriodoChip(dias: _emitidas.dias, onSelecionar: _emitidas.mudarDias),
          ],
        ),
      MarketplaceAba.devolucoes => ('DEVOLUÇÕES PENDENTES', const <Widget>[]),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        segmentos,
        Padding(
          padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.sm, DnSpace.lg, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  rotulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MkTexto.rotulo,
                ),
              ),
              ...chips,
            ],
          ),
        ),
        if (emEmitidas)
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.md, DnSpace.lg, 0),
            child: TextField(
              controller: _buscaController,
              style: const TextStyle(color: DnColors.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Buscar por pedido, NNF ou ID...',
                hintStyle: const TextStyle(color: DnColors.textSecondary, fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: DnColors.textSecondary, size: 20),
                filled: true,
                fillColor: DnColors.surfaceRaised,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
              ),
              onChanged: _aoDigitarBusca,
            ),
          ),
        if (_aba == MarketplaceAba.pendentes && pend.vinculadas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.md, 0, DnSpace.lg, 0),
            child: Row(
              children: [
                Switch(value: pend.verTodasEmpresas, onChanged: pend.alternarTodasEmpresas),
                const Expanded(
                  child: Text(
                    'Ver pedidos das empresas vinculadas juntos',
                    maxLines: 2,
                    style: TextStyle(fontSize: 13, color: DnColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _aoDigitarBusca(String texto) {
    _buscaDebounce?.cancel();
    _buscaDebounce = Timer(const Duration(milliseconds: 400), () => _emitidas.mudarBusca(texto));
  }
}

/// Seletor com a aparência do `TabBar` de Boletos: faixa #1E1E1E, rótulo branco e
/// indicador branco de 2 px na aba ativa; a inativa fica em cinza.
class _SeletorAbas extends StatelessWidget {
  const _SeletorAbas({
    required this.aba,
    required this.rotuloPendentes,
    required this.rotuloDevolucoes,
    required this.onSelecionar,
  });
  final MarketplaceAba aba;
  final String rotuloPendentes;
  final String rotuloDevolucoes;
  final ValueChanged<MarketplaceAba> onSelecionar;

  @override
  Widget build(BuildContext context) => Container(
        color: DnColors.chrome,
        child: Row(
          children: [
            Expanded(child: _Aba(rotuloPendentes, aba == MarketplaceAba.pendentes, () => onSelecionar(MarketplaceAba.pendentes))),
            Expanded(child: _Aba('Emitidas', aba == MarketplaceAba.emitidas, () => onSelecionar(MarketplaceAba.emitidas))),
            Expanded(child: _Aba(rotuloDevolucoes, aba == MarketplaceAba.devolucoes, () => onSelecionar(MarketplaceAba.devolucoes))),
          ],
        ),
      );
}

class _Aba extends StatelessWidget {
  const _Aba(this.texto, this.ativa, this.onToque);
  final String texto;
  final bool ativa;
  final VoidCallback onToque;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: ativa,
        child: InkWell(
          onTap: onToque,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: ativa ? Colors.white : Colors.transparent, width: 2)),
            ),
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ativa ? Colors.white : Colors.grey,
              ),
            ),
          ),
        ),
      );
}

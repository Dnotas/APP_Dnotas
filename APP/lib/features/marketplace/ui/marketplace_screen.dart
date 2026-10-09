import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/nav/app_navigation.dart';
import '../../../core/theme/tokens.dart';
import '../data/marketplace_repository.dart';
import '../state/emitidas_controller.dart';
import '../state/pendentes_controller.dart';
import 'emitidas_view.dart';
import 'pendentes_view.dart';
import 'sheets/downloads_sheet.dart';
import 'sheets/servico_sheet.dart';
import 'widgets/estilo.dart';
import 'widgets/indisponivel_view.dart';
import 'widgets/periodo_chip.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({
    super.key,
    required this.cnpj,
    required this.repo,
    required this.onFalarComContabilidade,
  });
  final String cnpj;
  final MarketplaceRepository repo;
  final VoidCallback onFalarComContabilidade;

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  late PendentesController _pendentes;
  late EmitidasController _emitidas;
  MarketplaceAba _aba = MarketplaceAba.pendentes;
  bool _destinoAgendado = false;

  @override
  void initState() {
    super.initState();
    _criarControllers();
  }

  void _criarControllers() {
    _pendentes = PendentesController(widget.repo, widget.cnpj)..carregar();
    _emitidas = EmitidasController(widget.repo, widget.cnpj)..carregar();
  }

  @override
  void didUpdateWidget(MarketplaceScreen old) {
    super.didUpdateWidget(old);
    if (old.cnpj == widget.cnpj) return;
    final antigos = [_pendentes, _emitidas];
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
    _pendentes.dispose();
    _emitidas.dispose();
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
    _agendarDestino(context.watch<AppNavigation>());
    final dur = duracaoMovimento(context, const Duration(milliseconds: 200));

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<PendentesController>.value(value: _pendentes),
        ChangeNotifierProvider<EmitidasController>.value(value: _emitidas),
      ],
      child: ListenableBuilder(
        listenable: Listenable.merge([_pendentes, _emitidas]),
        builder: (context, _) {
          final indisponivel =
              _pendentes.estado == CargaEstado.indisponivel || _emitidas.estado == CargaEstado.indisponivel;
          return Scaffold(
            backgroundColor: DnColors.bg,
            body: AnimatedSwitcher(
              duration: dur,
              child: indisponivel
                  ? IndisponivelView(
                      key: const ValueKey('indisponivel'),
                      onFalarComContabilidade: widget.onFalarComContabilidade,
                    )
                  : Column(
                      key: const ValueKey('conteudo'),
                      children: [
                        _topo(),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: dur,
                            child: _aba == MarketplaceAba.pendentes
                                ? const PendentesView(key: ValueKey(MarketplaceAba.pendentes))
                                : const EmitidasView(key: ValueKey(MarketplaceAba.emitidas)),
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
    final emPendentes = _aba == MarketplaceAba.pendentes;

    final segmentos = SegmentedButton<MarketplaceAba>(
      segments: [
        ButtonSegment(
          value: MarketplaceAba.pendentes,
          label: Text(mostraContagem ? 'Pendentes ($qtd)' : 'Pendentes', maxLines: 1),
        ),
        const ButtonSegment(value: MarketplaceAba.emitidas, label: Text('Emitidas', maxLines: 1)),
      ],
      selected: {_aba},
      showSelectedIcon: false,
      onSelectionChanged: (s) => setState(() => _aba = s.first),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? DnColors.action : DnColors.surface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? DnColors.onAction : DnColors.textSecondary,
        ),
        overlayColor: const WidgetStatePropertyAll(Color(0x14FFFFFF)),
        side: const WidgetStatePropertyAll(BorderSide(color: DnColors.border)),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: DnSpace.md)),
        visualDensity: VisualDensity.compact,
      ),
    );

    final chip = PeriodoChip(
      dias: emPendentes ? pend.dias : _emitidas.dias,
      onSelecionar: (d) => emPendentes ? pend.mudarDias(d) : _emitidas.mudarDias(d),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.md, DnSpace.lg, 0),
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 440) {
            return Row(children: [segmentos, const Spacer(), chip]);
          }
          // telas estreitas: o seletor ocupa a largura e o período desce para a linha de legenda
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              segmentos,
              const SizedBox(height: DnSpace.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      emPendentes ? 'AGUARDANDO APROVAÇÃO' : 'NOTAS EMITIDAS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MkTexto.rotulo,
                    ),
                  ),
                  chip,
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

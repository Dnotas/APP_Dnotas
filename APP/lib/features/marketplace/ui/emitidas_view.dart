import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/tokens.dart';
import '../data/models.dart';
import '../state/emitidas_controller.dart';
import '../state/pendentes_controller.dart' show CargaEstado, mensagemDe;
import 'compartilhar.dart';
import 'sheets/downloads_sheet.dart';
import 'sheets/escolher_modelo_reversa_sheet.dart';
import 'sheets/pacote_sheet.dart';
import 'sheets/reversa_vinculada_sheet.dart';
import 'sheets/troca_sheet.dart';
import 'widgets/barra_selecao.dart';
import 'widgets/estado_view.dart';
import 'widgets/estilo.dart';
import 'widgets/nota_card.dart';
import 'widgets/skeleton_list.dart';
import 'widgets/troca_card.dart';

class EmitidasView extends StatefulWidget {
  const EmitidasView({super.key});

  @override
  State<EmitidasView> createState() => _EmitidasViewState();
}

class _EmitidasViewState extends State<EmitidasView> {
  static const _alturaEstimada = 150.0;
  final _scroll = ScrollController();
  final Map<int, GlobalKey> _chaves = {};
  int? _ultimoDestaque;
  Timer? _limparDestaque;
  bool _atualizando = false;

  @override
  void dispose() {
    _limparDestaque?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _atualizar(EmitidasController c) async {
    setState(() => _atualizando = true);
    await c.carregar();
    if (mounted) setState(() => _atualizando = false);
  }

  GlobalKey _chave(int id) => _chaves.putIfAbsent(id, () => GlobalKey(debugLabel: 'nota_$id'));

  void _observarDestaque(EmitidasController c) {
    if (c.estado != CargaEstado.pronto) return;
    final id = c.destaque;
    if (id == _ultimoDestaque) return;
    _ultimoDestaque = id;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _rolarPara(c, id));
    _limparDestaque?.cancel();
    _limparDestaque = Timer(const Duration(milliseconds: 1600), () {
      if (c.destaque == id) c.destacar(null);
    });
  }

  Future<void> _rolarPara(EmitidasController c, int id) async {
    if (!mounted) return;
    final dur = duracaoMovimento(context, const Duration(milliseconds: 350));
    var alvo = _chaves[id]?.currentContext;
    if (alvo == null) {
      // item fora da área construída: pula para a posição estimada e ajusta no próximo frame
      final idx = c.notas.indexWhere((n) => n.id == id);
      if (idx < 0 || !_scroll.hasClients) return;
      _scroll.jumpTo((idx * _alturaEstimada).clamp(0, _scroll.position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      alvo = _chaves[id]?.currentContext;
    }
    if (alvo != null && alvo.mounted) {
      await Scrollable.ensureVisible(alvo, duration: dur, curve: Curves.easeOutCubic, alignment: 0.2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<EmitidasController>();
    _observarDestaque(c);
    final manterLista = c.estado == CargaEstado.carregando && _atualizando && c.notas.isNotEmpty;
    final conteudo = (c.estado == CargaEstado.pronto || manterLista)
        ? _lista(c)
        : switch (c.estado) {
            CargaEstado.carregando => const SkeletonList(),
            CargaEstado.erro => RefreshIndicator(
                onRefresh: c.carregar,
                color: DnColors.textPrimary,
                backgroundColor: DnColors.surfaceRaised,
                child: EstadoView(
                  icone: Icons.cloud_off_outlined,
                  mensagem: c.mensagemErro ?? mensagemDe(Object()),
                  acao: 'Tentar novamente',
                  onAcao: c.carregar,
                ),
              ),
            CargaEstado.vazio => RefreshIndicator(
                onRefresh: c.carregar,
                color: DnColors.textPrimary,
                backgroundColor: DnColors.surfaceRaised,
                child: const EstadoView(icone: Icons.inbox_outlined, mensagem: 'Nenhuma nota emitida no período'),
              ),
            _ => const SizedBox.shrink(),
          };

    // A fileira de ações (ou a BarraSelecao) fica fora do switch acima: elas
    // precisam aparecer mesmo sem nenhuma nota no período (lista vazia) ou com
    // erro no carregamento, já que trocas/coletas reversas não dependem de notas.
    return PopScope(
      canPop: !c.selecionando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !c.imprimindoLote) c.sairSelecao();
      },
      child: Column(
        children: [
          Expanded(child: conteudo),
          if (c.selecionando)
            BarraSelecao(
              quantidade: c.selecionados.length,
              processando: c.imprimindoLote,
              rotuloAcao: 'Imprimir selecionadas',
              onCancelar: c.sairSelecao,
              onAcao: () => _imprimirSelecionadas(c),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.sm, DnSpace.lg, DnSpace.lg),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: estiloContorno(),
                      onPressed: () => abrirTrocaSheet(context, c, modoReversa: false),
                      child: const Text('🔄 Etiqueta de Troca'),
                    ),
                  ),
                  const SizedBox(width: DnSpace.sm),
                  Expanded(
                    child: OutlinedButton(
                      style: estiloContorno(),
                      onPressed: () => _abrirColetaReversa(c),
                      child: const Text('🔁 Coleta Reversa'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _imprimirSelecionadas(EmitidasController c) async {
    await abrirPacoteSheet(context, c);
  }

  Future<void> _abrirColetaReversa(EmitidasController c) async {
    final ctx = context;
    final avulsa = await escolherModeloReversa(ctx);
    if (avulsa == null || !mounted) return;
    if (avulsa) {
      await abrirTrocaSheet(ctx, c, modoReversa: true);
    } else {
      await abrirReversaVinculadaSheet(ctx, c);
    }
  }

  Future<void> _baixarTroca(EmitidasController c, TrocaEnvio troca) async {
    final ctx = context;
    try {
      final doc = await c.repo.etiquetaTroca(c.cnpj, troca.id);
      if (!mounted) return;
      await compartilharDocumento(doc, origem: origemDe(ctx));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(mensagemDe(e))));
    }
  }

  Widget _lista(EmitidasController c) {
    final itens = c.itens;
    final totalLinhas = itens.length + (c.carregandoMais ? 1 : 0);
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 300) c.carregarMais();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: () => _atualizar(c),
        color: DnColors.textPrimary,
        backgroundColor: DnColors.surfaceRaised,
        child: ListView.separated(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(DnSpace.lg),
          itemCount: totalLinhas,
          separatorBuilder: (_, __) => const SizedBox(height: DnSpace.md),
          itemBuilder: (context, i) {
            if (i >= itens.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: DnSpace.sm),
                child: Center(child: SpinnerPequeno(cor: DnColors.textSecondary, tamanho: 20)),
              );
            }
            return switch (itens[i]) {
              ItemNota(nota: final n) => KeyedSubtree(
                  key: _chave(n.id),
                  child: NotaCard(
                    nota: n,
                    destacada: c.destaque == n.id,
                    selecionado: c.selecionados.contains(n.id),
                    modoSelecao: c.selecionando,
                    onToque: () {
                      if (c.selecionando && !c.imprimindoLote) {
                        c.alternarSelecao(n);
                      } else {
                        abrirDownloads(this.context, n, c);
                      }
                    },
                    onToqueLongo: () {
                      if (c.imprimindoLote) return;
                      HapticFeedback.selectionClick();
                      c.alternarSelecao(n);
                    },
                  ),
                ),
              ItemTroca(troca: final t) => TrocaCard(troca: t, onBaixar: () => _baixarTroca(c, t)),
            };
          },
        ),
      ),
    );
  }
}

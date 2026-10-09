import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/tokens.dart';
import '../data/marketplace_nomes.dart';
import '../data/models.dart';
import '../state/pendentes_controller.dart';
import 'sheets/confirmar_reprovar_sheet.dart';
import 'widgets/barra_selecao.dart';
import 'widgets/estado_view.dart';
import 'widgets/estilo.dart';
import 'widgets/faixa_aviso.dart';
import 'widgets/pedido_card.dart';
import 'widgets/saida_animada.dart';
import 'widgets/skeleton_list.dart';

class PendentesView extends StatefulWidget {
  const PendentesView({super.key});

  @override
  State<PendentesView> createState() => _PendentesViewState();
}

class _PendentesViewState extends State<PendentesView> {
  /// Pedidos em animação de saída (chave → aprovar?).
  final Map<String, bool> _saindo = {};
  bool _atualizando = false;

  /// Cartões com a confirmação de reprovação aberta (evita abrir duas vezes).
  final Set<String> _confirmando = {};

  Future<void> _atualizar(PendentesController c) async {
    setState(() => _atualizando = true);
    await c.carregar();
    if (mounted) setState(() => _atualizando = false);
  }

  void _avisar(String msg) =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _decidir(PendentesController c, Pedido p, {required bool aprovar}) async {
    if (_saindo.containsKey(p.chave) || _confirmando.contains(p.chave)) return;
    if (aprovar) {
      HapticFeedback.lightImpact();
    } else {
      _confirmando.add(p.chave);
      final ok = await confirmarReprovar(context, p);
      _confirmando.remove(p.chave);
      if (!ok || !mounted || _saindo.containsKey(p.chave)) return;
    }
    setState(() => _saindo[p.chave] = aprovar);
    // deixa a animação de saída terminar antes de remover o cartão da lista
    await Future<void>.delayed(duracaoMovimento(context, SaidaAnimada.duracao));
    final msg = await c.decidir(p, aprovar: aprovar);
    if (!mounted) return;
    setState(() => _saindo.remove(p.chave));
    if (msg != null) _avisar(msg);
  }

  Future<void> _aprovarLote(PendentesController c) async {
    // cartões já saindo (decisão individual em curso) não entram no lote
    c.selecionados.removeAll(_saindo.keys);
    if (c.selecionados.isEmpty) {
      c.sairSelecao();
      return;
    }
    HapticFeedback.mediumImpact();
    final msg = await c.aprovarSelecionados();
    if (msg != null && mounted) _avisar(msg);
  }

  String _nomes(List<ErroMarketplace> erros) {
    final nomes = erros.map((e) => nomeMarketplace(e.marketplace)).toSet().toList();
    if (nomes.length <= 1) return nomes.join();
    return '${nomes.sublist(0, nomes.length - 1).join(', ')} e ${nomes.last}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PendentesController>();
    final manterLista = c.estado == CargaEstado.carregando && _atualizando && c.pedidos.isNotEmpty;
    if (c.estado == CargaEstado.pronto || manterLista) return _lista(c);
    return switch (c.estado) {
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
          child: const EstadoView(icone: Icons.inbox_outlined, mensagem: 'Nenhum pedido aguardando aprovação'),
        ),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _lista(PendentesController c) {
    final temFaixa = c.errosMarketplace.isNotEmpty;
    final inicio = temFaixa ? 1 : 0;
    final total = inicio + c.pedidos.length + (c.carregandoMais ? 1 : 0);

    final lista = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 300) c.carregarMais();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: () => _atualizar(c),
        color: DnColors.textPrimary,
        backgroundColor: DnColors.surfaceRaised,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(DnSpace.lg),
          itemCount: total,
          separatorBuilder: (_, __) => const SizedBox(height: DnSpace.md),
          itemBuilder: (context, i) {
            if (temFaixa && i == 0) {
              return FaixaAviso('Não foi possível carregar ${_nomes(c.errosMarketplace)} agora.');
            }
            final idx = i - inicio;
            if (idx >= c.pedidos.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: DnSpace.sm),
                child: Center(child: SpinnerPequeno(cor: DnColors.textSecondary, tamanho: 20)),
              );
            }
            final p = c.pedidos[idx];
            return SaidaAnimada(
              key: ValueKey(p.chave),
              saindo: _saindo.containsKey(p.chave),
              child: PedidoCard(
                pedido: p,
                selecionado: c.selecionados.contains(p.chave),
                modoSelecao: c.selecionando,
                onAprovar: () => _decidir(c, p, aprovar: true),
                onReprovar: () => _decidir(c, p, aprovar: false),
                onToque: () {
                  if (c.selecionando && !c.aprovandoLote) c.alternarSelecao(p);
                },
                onToqueLongo: () {
                  if (c.aprovandoLote) return;
                  HapticFeedback.selectionClick();
                  c.alternarSelecao(p);
                },
              ),
            );
          },
        ),
      ),
    );

    return PopScope(
      canPop: !c.selecionando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !c.aprovandoLote) c.sairSelecao();
      },
      child: Column(
        children: [
          Expanded(child: lista),
          if (c.selecionando)
            BarraSelecao(
              quantidade: c.selecionados.length,
              aprovando: c.aprovandoLote,
              onCancelar: c.sairSelecao,
              onAprovar: () => _aprovarLote(c),
            ),
        ],
      ),
    );
  }
}

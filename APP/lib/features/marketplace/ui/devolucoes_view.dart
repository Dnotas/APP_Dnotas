import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/tokens.dart';
import '../data/models.dart';
import '../state/devolucoes_controller.dart';
import '../state/pendentes_controller.dart' show CargaEstado, mensagemDe;
import 'sheets/confirmar_devolucao_sheet.dart';
import 'widgets/devolucao_card.dart';
import 'widgets/estado_view.dart';
import 'widgets/skeleton_list.dart';

class DevolucoesView extends StatefulWidget {
  const DevolucoesView({super.key});

  @override
  State<DevolucoesView> createState() => _DevolucoesViewState();
}

class _DevolucoesViewState extends State<DevolucoesView> {
  bool _atualizando = false;

  Future<void> _atualizar(DevolucoesController c) async {
    setState(() => _atualizando = true);
    await c.carregar();
    if (mounted) setState(() => _atualizando = false);
  }

  void _avisar(String msg) =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _decidir(DevolucoesController c, DevolucaoPendente d, {required bool aprovar}) async {
    final ok = await confirmarDevolucao(context, d, aprovar: aprovar);
    if (!ok || !mounted) return;
    final msg = await c.decidir(d, aprovar: aprovar);
    if (!mounted) return;
    if (msg != null) {
      _avisar(msg);
    } else if (aprovar && c.ultimoResultado != null) {
      _avisar('NF-e ${c.ultimoResultado!.nnf}/${c.ultimoResultado!.serie} emitida');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<DevolucoesController>();
    final manterLista = c.estado == CargaEstado.carregando && _atualizando && c.pendentes.isNotEmpty;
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
          child: const EstadoView(icone: Icons.inbox_outlined, mensagem: 'Nenhuma devolução pendente'),
        ),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _lista(DevolucoesController c) => RefreshIndicator(
        onRefresh: () => _atualizar(c),
        color: DnColors.textPrimary,
        backgroundColor: DnColors.surfaceRaised,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(DnSpace.lg),
          itemCount: c.pendentes.length,
          separatorBuilder: (_, __) => const SizedBox(height: DnSpace.md),
          itemBuilder: (context, i) {
            final d = c.pendentes[i];
            return DevolucaoCard(
              key: ValueKey(d.id),
              devolucao: d,
              onAprovar: () => _decidir(c, d, aprovar: true),
              onRejeitar: () => _decidir(c, d, aprovar: false),
            );
          },
        ),
      );
}

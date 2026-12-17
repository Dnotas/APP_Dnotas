import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/marketplace_nomes.dart';
import '../sheets/sheet_base.dart';
import 'estilo.dart';

/// Chip de filtro por marketplace — mesma linguagem visual do [PeriodoChip]:
/// toque abre uma folha com as opções ("Todos" + cada marketplace já visto).
class MarketplaceFiltroChip extends StatelessWidget {
  const MarketplaceFiltroChip({super.key, required this.selecionado, required this.opcoes, required this.onSelecionar});
  final String? selecionado;
  final List<String> opcoes;
  final ValueChanged<String?> onSelecionar;

  Future<void> _abrir(BuildContext context) async {
    // Sentinela: '' representa "Todos" (null não dá pra distinguir de "fechou sem escolher").
    const todos = '';
    final escolhido = await abrirSheet<String>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(DnSpace.xl, 0, DnSpace.xl, DnSpace.sm),
            child: Text('MARKETPLACE', style: MkTexto.rotulo),
          ),
          _opcao(ctx, 'Todos', todos, selecionado == null),
          for (final m in opcoes) _opcao(ctx, nomeMarketplace(m), m, m == selecionado),
          const SizedBox(height: DnSpace.sm),
        ],
      ),
    );
    if (escolhido == null) return;
    onSelecionar(escolhido == todos ? null : escolhido);
  }

  Widget _opcao(BuildContext ctx, String texto, String valor, bool ativo) => InkWell(
        onTap: () => Navigator.of(ctx).pop(valor),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DnSpace.xl, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  texto,
                  style: TextStyle(
                    fontSize: 15,
                    color: DnColors.textPrimary,
                    fontWeight: ativo ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (ativo) const Icon(CupertinoIcons.checkmark_alt, size: 18, color: DnColors.textPrimary),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final texto = selecionado == null ? 'Todos' : nomeMarketplace(selecionado!);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _abrir(context),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              height: 36,
              padding: const EdgeInsets.only(left: DnSpace.md, right: DnSpace.sm),
              decoration: BoxDecoration(
                color: DnColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DnColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: DnColors.textPrimary),
                  ),
                  const SizedBox(width: 2),
                  const Icon(CupertinoIcons.chevron_down, size: 13, color: DnColors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../sheets/sheet_base.dart';
import 'estilo.dart';

/// Chip “Últimos N dias” que abre a escolha do período.
class PeriodoChip extends StatelessWidget {
  const PeriodoChip({super.key, required this.dias, required this.onSelecionar, this.opcoes = const [7, 15, 30, 90]});
  final int dias;
  final List<int> opcoes;
  final ValueChanged<int> onSelecionar;

  Future<void> _abrir(BuildContext context) async {
    final escolhido = await abrirSheet<int>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(DnSpace.xl, 0, DnSpace.xl, DnSpace.sm),
            child: Text('PERÍODO', style: MkTexto.rotulo),
          ),
          for (final d in opcoes)
            InkWell(
              onTap: () => Navigator.of(ctx).pop(d),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: DnSpace.xl, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Últimos $d dias',
                        style: TextStyle(
                          fontSize: 15,
                          color: DnColors.textPrimary,
                          fontWeight: d == dias ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (d == dias) const Icon(CupertinoIcons.checkmark_alt, size: 18, color: DnColors.textPrimary),
                  ],
                ),
              ),
            ),
          const SizedBox(height: DnSpace.sm),
        ],
      ),
    );
    if (escolhido != null && escolhido != dias) onSelecionar(escolhido);
  }

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _abrir(context),
          borderRadius: BorderRadius.circular(8),
          // área de toque de 44 px; o chip visível continua com 36 px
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
                    Text('$dias dias', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: DnColors.textPrimary)),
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

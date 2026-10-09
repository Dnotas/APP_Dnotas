import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';

/// Faixa discreta de aviso (borda `warning`).
class FaixaAviso extends StatelessWidget {
  const FaixaAviso(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: DnSpace.md, vertical: DnSpace.md),
        decoration: BoxDecoration(
          color: DnColors.surfaceRaised,
          borderRadius: BorderRadius.circular(DnRadius.card),
          border: Border.all(color: DnColors.warning),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber, size: 18, color: DnColors.warning),
            const SizedBox(width: DnSpace.sm),
            Expanded(
              child: Text(texto, style: const TextStyle(fontSize: 13, color: DnColors.textPrimary, height: 1.35)),
            ),
          ],
        ),
      );
}

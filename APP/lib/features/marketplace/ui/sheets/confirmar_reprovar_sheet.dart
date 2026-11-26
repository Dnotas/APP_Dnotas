import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../utils/app_theme.dart';
import '../../data/models.dart';
import '../widgets/estilo.dart';
import 'sheet_base.dart';

/// Pergunta antes de reprovar. Retorna `true` se o usuário confirmar.
Future<bool> confirmarReprovar(BuildContext context, Pedido pedido) async =>
    await abrirSheet<bool>(context, (_) => ConfirmarReprovarSheet(pedido: pedido)) ?? false;

class ConfirmarReprovarSheet extends StatelessWidget {
  const ConfirmarReprovarSheet({super.key, required this.pedido});
  final Pedido pedido;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(DnSpace.xl, 0, DnSpace.xl, DnSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Reprovar pedido #${pedido.id}?',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: DnColors.textPrimary),
            ),
            const SizedBox(height: DnSpace.sm),
            const Text('O pedido não será faturado.',
                style: TextStyle(fontSize: 14, color: DnColors.textSecondary, height: 1.4)),
            const SizedBox(height: DnSpace.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    style: estiloContorno(altura: 48),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: DnSpace.sm),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: estiloPrimario(altura: 48).copyWith(
                      backgroundColor: const WidgetStatePropertyAll(AppTheme.primaryRed),
                      foregroundColor: const WidgetStatePropertyAll(Colors.white),
                    ),
                    child: const Text('Reprovar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
}

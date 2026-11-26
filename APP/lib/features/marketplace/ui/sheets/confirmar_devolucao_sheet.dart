import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../utils/app_theme.dart';
import '../../data/models.dart';
import '../widgets/estilo.dart';
import 'sheet_base.dart';

/// Pergunta antes de aprovar ou rejeitar uma devolução — aprovar emite uma
/// NF-e na SEFAZ (irreversível), rejeitar tira a sugestão de vez. Retorna
/// `true` se o usuário confirmar.
Future<bool> confirmarDevolucao(BuildContext context, DevolucaoPendente devolucao, {required bool aprovar}) async =>
    await abrirSheet<bool>(context, (_) => ConfirmarDevolucaoSheet(devolucao: devolucao, aprovar: aprovar)) ?? false;

class ConfirmarDevolucaoSheet extends StatelessWidget {
  const ConfirmarDevolucaoSheet({super.key, required this.devolucao, required this.aprovar});
  final DevolucaoPendente devolucao;
  final bool aprovar;

  @override
  Widget build(BuildContext context) {
    final titulo = aprovar ? 'Aprovar e emitir a devolução?' : 'Rejeitar esta devolução?';
    final corpo = aprovar
        ? 'Uma NF-e de devolução será emitida na SEFAZ. Essa ação não pode ser desfeita.'
        : 'Essa devolução não será mais sugerida para aprovação.';
    return Padding(
      padding: const EdgeInsets.fromLTRB(DnSpace.xl, 0, DnSpace.xl, DnSpace.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: DnColors.textPrimary)),
          const SizedBox(height: DnSpace.sm),
          Text(corpo, style: const TextStyle(fontSize: 14, color: DnColors.textSecondary, height: 1.4)),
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
                    backgroundColor: aprovar ? null : const WidgetStatePropertyAll(AppTheme.primaryRed),
                    foregroundColor: aprovar ? null : const WidgetStatePropertyAll(Colors.white),
                  ),
                  child: Text(aprovar ? 'Aprovar e emitir' : 'Rejeitar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

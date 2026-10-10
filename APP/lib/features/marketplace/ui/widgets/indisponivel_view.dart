import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import 'estilo.dart';

class IndisponivelView extends StatelessWidget {
  const IndisponivelView({super.key, required this.onFalarComContabilidade, this.onTentarNovamente});
  final VoidCallback onFalarComContabilidade;

  /// Refaz o login no NFE_MARKET e recarrega (a conta pode ter sido ativada).
  final VoidCallback? onTentarNovamente;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(DnSpace.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storefront_outlined, size: 48, color: DnColors.textSecondary),
              const SizedBox(height: DnSpace.lg),
              const Text(
                'Recurso ainda não disponível para sua conta',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DnColors.textPrimary),
              ),
              const SizedBox(height: DnSpace.sm),
              const Text(
                'Fale com a contabilidade para ativar o Marketplace.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: DnColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: DnSpace.xl),
              FilledButton(
                onPressed: onFalarComContabilidade,
                style: estiloPrimario(altura: 48),
                child: const Text('Falar com a contabilidade'),
              ),
              if (onTentarNovamente != null) ...[
                const SizedBox(height: DnSpace.sm),
                TextButton(
                  onPressed: onTentarNovamente,
                  style: TextButton.styleFrom(
                    foregroundColor: DnColors.textSecondary,
                    minimumSize: const Size(88, 48),
                  ),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ],
          ),
        ),
      );
}

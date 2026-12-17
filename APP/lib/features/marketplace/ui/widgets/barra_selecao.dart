import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import 'estilo.dart';

/// Barra fixa do modo de seleção em lote.
class BarraSelecao extends StatelessWidget {
  const BarraSelecao({
    super.key,
    required this.quantidade,
    required this.processando,
    required this.onCancelar,
    required this.onAcao,
    this.rotuloAcao = 'Aprovar selecionados',
    this.onSelecionarTodas,
  });
  final int quantidade;
  final bool processando;
  final VoidCallback onCancelar;
  final VoidCallback onAcao;
  final String rotuloAcao;
  final VoidCallback? onSelecionarTodas;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: DnColors.chrome,
          border: Border(top: BorderSide(color: DnColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.md, DnSpace.lg, DnSpace.md),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$quantidade',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold, color: DnColors.textPrimary, height: 1.1)),
                    Text(
                      quantidade == 1 ? 'selecionado' : 'selecionados',
                      style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                    ),
                  ],
                ),
                if (onSelecionarTodas != null) ...[
                  const SizedBox(width: DnSpace.sm),
                  TextButton(
                    onPressed: processando ? null : onSelecionarTodas,
                    style: TextButton.styleFrom(
                      foregroundColor: DnColors.textPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: DnSpace.sm),
                      minimumSize: const Size(0, 44),
                    ),
                    child: const Text(
                      'Selecionar todas',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                    ),
                  ),
                ],
                const SizedBox(width: DnSpace.md),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: processando ? null : onCancelar,
                        style: TextButton.styleFrom(
                          foregroundColor: DnColors.textSecondary,
                          padding: const EdgeInsets.symmetric(horizontal: DnSpace.md),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: DnSpace.xs),
                      Flexible(
                        child: ElevatedButton(
                          onPressed: processando ? null : onAcao,
                          style: estiloPrimario().copyWith(
                            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14)),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // mantém a largura do botão enquanto o spinner aparece; encolhe o texto se faltar espaço
                              Opacity(
                                opacity: processando ? 0 : 1,
                                child: FittedBox(fit: BoxFit.scaleDown, child: Text(rotuloAcao)),
                              ),
                              if (processando) const SpinnerPequeno(cor: DnColors.onAction),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

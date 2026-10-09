import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import 'estilo.dart';

/// Barra fixa do modo de seleção em lote.
class BarraSelecao extends StatelessWidget {
  const BarraSelecao({
    super.key,
    required this.quantidade,
    required this.aprovando,
    required this.onCancelar,
    required this.onAprovar,
  });
  final int quantidade;
  final bool aprovando;
  final VoidCallback onCancelar;
  final VoidCallback onAprovar;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: DnColors.surfaceRaised,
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
                        style: MkTexto.mono.copyWith(
                            fontSize: 18, fontWeight: FontWeight.w700, color: DnColors.textPrimary, height: 1.1)),
                    Text(
                      quantidade == 1 ? 'selecionado' : 'selecionados',
                      style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(width: DnSpace.md),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: aprovando ? null : onCancelar,
                        style: TextButton.styleFrom(
                          foregroundColor: DnColors.textSecondary,
                          padding: const EdgeInsets.symmetric(horizontal: DnSpace.md),
                          minimumSize: const Size(0, 44),
                        ),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: DnSpace.xs),
                      Flexible(
                        child: FilledButton(
                          onPressed: aprovando ? null : onAprovar,
                          style: estiloPrimario().copyWith(
                            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14)),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // mantém a largura do botão enquanto o spinner aparece; encolhe o texto se faltar espaço
                              Opacity(
                                opacity: aprovando ? 0 : 1,
                                child: const FittedBox(fit: BoxFit.scaleDown, child: Text('Aprovar selecionados')),
                              ),
                              if (aprovando) const SpinnerPequeno(cor: DnColors.textSecondary),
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

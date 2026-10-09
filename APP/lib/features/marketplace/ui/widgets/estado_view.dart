import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import 'estilo.dart';

/// Estado de lista vazia/erro. Fica dentro de um scroll para permitir pull-to-refresh.
class EstadoView extends StatelessWidget {
  const EstadoView({super.key, required this.icone, required this.mensagem, this.acao, this.onAcao});
  final IconData icone;
  final String mensagem;
  final String? acao;
  final VoidCallback? onAcao;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(DnSpace.xxl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icone, size: 40, color: DnColors.textSecondary),
                      const SizedBox(height: DnSpace.md),
                      Text(
                        mensagem,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, color: DnColors.textSecondary, height: 1.4),
                      ),
                      if (acao != null) ...[
                        const SizedBox(height: DnSpace.lg),
                        OutlinedButton(
                          onPressed: onAcao,
                          style: estiloContorno(cor: DnColors.textPrimary),
                          child: Text(acao!),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}

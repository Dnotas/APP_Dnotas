import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import 'sheet_base.dart';

/// Pergunta se a coleta reversa é avulsa (sem nota fiscal) ou vinculada a um
/// envio já feito antes. `true` = avulsa, `false` = vinculada, `null` = fechou sem escolher.
Future<bool?> escolherModeloReversa(BuildContext context) =>
    abrirSheet<bool>(context, (_) => const _EscolherModeloReversaSheet());

class _EscolherModeloReversaSheet extends StatelessWidget {
  const _EscolherModeloReversaSheet();

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetCabecalho(titulo: 'Coleta reversa', subtitulo: 'Como você quer registrar essa coleta?'),
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, 0, DnSpace.lg, DnSpace.lg),
            child: Column(
              children: [
                _Opcao(
                  titulo: 'Reversa avulsa',
                  subtitulo: 'Pedido novo, sem nota fiscal vinculada',
                  onToque: () => Navigator.of(context).pop(true),
                ),
                const SizedBox(height: DnSpace.sm),
                _Opcao(
                  titulo: 'Vincular a um envio já enviado',
                  subtitulo: 'Busca um envio feito antes e pede a coleta de volta',
                  onToque: () => Navigator.of(context).pop(false),
                ),
              ],
            ),
          ),
        ],
      );
}

class _Opcao extends StatelessWidget {
  const _Opcao({required this.titulo, required this.subtitulo, required this.onToque});
  final String titulo;
  final String subtitulo;
  final VoidCallback onToque;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onToque,
        borderRadius: BorderRadius.circular(DnRadius.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo,
                        style: const TextStyle(fontSize: 15, color: DnColors.textPrimary, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(subtitulo, style: const TextStyle(fontSize: 12, color: DnColors.textSecondary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, size: 20, color: DnColors.textSecondary),
            ],
          ),
        ),
      );
}

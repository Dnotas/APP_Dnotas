import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';

/// Bottom sheet padrão do Marketplace: fundo `surface`, cantos superiores arredondados e alça.
Future<T?> abrirSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: DnColors.surface,
      barrierColor: const Color(0x99000000),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(top: false, child: builder(ctx)),
    );

/// Cabeçalho de sheet: título grande + subtítulo cinza.
class SheetCabecalho extends StatelessWidget {
  const SheetCabecalho({super.key, required this.titulo, this.subtitulo});
  final String titulo;
  final String? subtitulo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(DnSpace.xl, 0, DnSpace.xl, DnSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: DnColors.textPrimary)),
            if (subtitulo != null && subtitulo!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(subtitulo!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: DnColors.textSecondary)),
            ],
          ],
        ),
      );
}

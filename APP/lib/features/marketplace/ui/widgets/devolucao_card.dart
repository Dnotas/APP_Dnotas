import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import 'estilo.dart';
import 'marketplace_pill.dart';

class DevolucaoCard extends StatelessWidget {
  const DevolucaoCard({super.key, required this.devolucao, required this.onAprovar, required this.onRejeitar});

  final DevolucaoPendente devolucao;
  final VoidCallback onAprovar;
  final VoidCallback onRejeitar;

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(18);
    final d = devolucao;
    return Container(
      decoration: BoxDecoration(color: DnColors.surface, borderRadius: raio, border: Border.all(color: DnColors.border)),
      padding: const EdgeInsets.all(DnSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MarketplacePill(d.marketplace),
              const SizedBox(width: DnSpace.sm),
              Flexible(
                child: Text(
                  '#${d.idPedido}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: DnSpace.md),
          if (d.nnf != null)
            Text(
              'NF ${d.nnf}${d.serie != null ? '/${d.serie}' : ''}',
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: DnColors.textPrimary),
            ),
          if (d.motivo != null) ...[
            const SizedBox(height: 4),
            Text(d.motivo!, style: MkTexto.secundario),
          ],
          if (!d.aguardando) ...[
            const SizedBox(height: DnSpace.md),
            const Row(
              children: [
                const Icon(Icons.hourglass_top, size: 16, color: DnColors.textSecondary),
                const SizedBox(width: DnSpace.sm),
                const Expanded(
                  child: Text('Em andamento no marketplace', style: MkTexto.secundario),
                ),
              ],
            ),
          ],
          if (d.aguardando) ...[
            const SizedBox(height: DnSpace.lg),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(onPressed: onAprovar, style: estiloPrimario(), child: const Text('Aprovar e emitir')),
                ),
                const SizedBox(width: DnSpace.sm),
                Expanded(
                  child: OutlinedButton(onPressed: onRejeitar, style: estiloContorno(), child: const Text('Rejeitar')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

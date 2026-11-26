import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import 'estilo.dart';

/// Cartão de uma etiqueta de troca ou coleta reversa, na lista mesclada com as
/// notas emitidas. Troca normal tem um único botão de download obrigatório;
/// reversa mostra o código de rastreio copiável e o download é opcional.
class TrocaCard extends StatelessWidget {
  const TrocaCard({super.key, required this.troca, required this.onBaixar});
  final TrocaEnvio troca;
  final VoidCallback onBaixar;

  void _copiarRastreio(BuildContext context) {
    Clipboard.setData(ClipboardData(text: troca.codRastreio ?? ''));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Código copiado')));
  }

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(DnRadius.card);
    final linhaEnvio = [
      if (troca.servico != null) troca.servico!,
      if (troca.valorFrete != null) formatarMoeda(troca.valorFrete!),
    ].join(' · ');

    return Container(
      decoration: BoxDecoration(color: DnColors.surface, borderRadius: raio),
      child: Material(
        color: Colors.transparent,
        borderRadius: raio,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(DnSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(troca.reversa ? 'Reversa' : 'Troca', style: MkTexto.rotulo),
                  const Spacer(),
                  _SeloStatus(gerada: troca.gerada),
                ],
              ),
              const SizedBox(height: DnSpace.md),
              Text(
                troca.nomeCliente,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DnColors.textPrimary),
              ),
              if (linhaEnvio.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(linhaEnvio, style: MkTexto.secundario),
              ],
              const SizedBox(height: DnSpace.md),
              if (troca.reversa) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(troca.codRastreio ?? '', style: MkTexto.secundario),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18, color: DnColors.textSecondary),
                      onPressed: () => _copiarRastreio(context),
                    ),
                  ],
                ),
                OutlinedButton(onPressed: onBaixar, style: estiloContorno(), child: const Text('Baixar PDF (opcional)')),
              ] else
                ElevatedButton(onPressed: onBaixar, style: estiloPrimario(), child: const Text('Baixar Etiqueta')),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeloStatus extends StatelessWidget {
  const _SeloStatus({required this.gerada});
  final bool gerada;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7, height: 7,
            decoration: BoxDecoration(color: gerada ? DnColors.success : DnColors.warning, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            gerada ? 'Gerada' : 'Aguardando rótulo',
            style: const TextStyle(fontSize: 12, color: DnColors.textSecondary, fontWeight: FontWeight.w500),
          ),
        ],
      );
}

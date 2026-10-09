import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge.deEtiqueta(this.status, {super.key});
  final EtiquetaStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      EtiquetaStatus.pronta => const _Selo(indicador: _Ponto(DnColors.success), texto: 'Etiqueta pronta'),
      EtiquetaStatus.gerando => const _Selo(
          indicador: SizedBox(
            width: 12, height: 12,
            child: CircularProgressIndicator(strokeWidth: 2, color: DnColors.textSecondary),
          ),
          texto: 'Gerando etiqueta…',
        ),
      EtiquetaStatus.aguardandoServico => const _Selo(indicador: _Ponto(DnColors.warning), texto: 'Escolha o serviço'),
      EtiquetaStatus.naoIniciada => const SizedBox.shrink(),
    };
  }
}

class _Selo extends StatelessWidget {
  const _Selo({required this.indicador, required this.texto});
  final Widget indicador;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          indicador,
          const SizedBox(width: 6),
          Text(texto, style: const TextStyle(fontSize: 12, color: DnColors.textSecondary, fontWeight: FontWeight.w500)),
        ],
      );
}

class _Ponto extends StatelessWidget {
  const _Ponto(this.cor);
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
        width: 7, height: 7,
        decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
      );
}

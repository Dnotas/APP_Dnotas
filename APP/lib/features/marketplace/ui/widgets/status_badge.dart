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
      // "Gerando" é só o instante entre o pedido e a resposta do serviço de postagem —
      // o app não tem como saber quando o status real muda sem recarregar a lista, e
      // deixar esse selo fixo na tela passa a impressão (errada) de que travou.
      EtiquetaStatus.gerando => const SizedBox.shrink(),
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

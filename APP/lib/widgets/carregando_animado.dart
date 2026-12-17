import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import '../core/theme/tokens.dart';

/// Carregamento com ícone pulsando + barra de progresso indeterminada —
/// pra ficar claro que está buscando algo, não travado.
class CarregandoAnimado extends StatefulWidget {
  const CarregandoAnimado({super.key, this.rotulo = 'Carregando...', this.icone = CupertinoIcons.search});
  final String rotulo;
  final IconData icone;

  @override
  State<CarregandoAnimado> createState() => _CarregandoAnimadoState();
}

class _CarregandoAnimadoState extends State<CarregandoAnimado> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semMovimento = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DnSpace.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          semMovimento
              ? Icon(widget.icone, size: 28, color: DnColors.textSecondary)
              : AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, child) => Transform.scale(
                    scale: 0.85 + (_ctrl.value * 0.3),
                    child: Opacity(opacity: 0.5 + (_ctrl.value * 0.5), child: child),
                  ),
                  child: Icon(widget.icone, size: 28, color: DnColors.textSecondary),
                ),
          const SizedBox(height: DnSpace.lg),
          SizedBox(
            width: 140,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: const LinearProgressIndicator(
                minHeight: 4,
                backgroundColor: DnColors.surfaceRaised,
                valueColor: AlwaysStoppedAnimation<Color>(DnColors.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: DnSpace.md),
          Text(widget.rotulo, style: const TextStyle(fontSize: 12.5, color: DnColors.textSecondary)),
        ],
      ),
    );
  }
}

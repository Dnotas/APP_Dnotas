import 'package:flutter/material.dart';
import 'estilo.dart';

/// Quando `saindo` vira `true`, o filho some com fade + deslize para a direita e recolhe (250 ms).
class SaidaAnimada extends StatefulWidget {
  const SaidaAnimada({super.key, required this.saindo, required this.child});
  static const duracao = Duration(milliseconds: 250);
  final bool saindo;
  final Widget child;

  @override
  State<SaidaAnimada> createState() => _SaidaAnimadaState();
}

class _SaidaAnimadaState extends State<SaidaAnimada> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: SaidaAnimada.duracao);
  late final Animation<double> _opacidade =
      Tween(begin: 1.0, end: 0.0).animate(CurvedAnimation(parent: _c, curve: const Interval(0, 0.7)));
  late final Animation<Offset> _deslize = Tween(begin: Offset.zero, end: const Offset(0.15, 0))
      .animate(CurvedAnimation(parent: _c, curve: Curves.easeIn));
  late final Animation<double> _altura = Tween(begin: 1.0, end: 0.0)
      .animate(CurvedAnimation(parent: _c, curve: const Interval(0.4, 1, curve: Curves.easeInOut)));

  @override
  void initState() {
    super.initState();
    if (widget.saindo) _c.value = 1;
  }

  @override
  void didUpdateWidget(SaidaAnimada old) {
    super.didUpdateWidget(old);
    if (widget.saindo == old.saindo) return;
    if (widget.saindo) {
      _c.duration = duracaoMovimento(context, SaidaAnimada.duracao);
      _c.forward();
    } else {
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: widget.saindo,
        child: SizeTransition(
          sizeFactor: _altura,
          axisAlignment: -1,
          child: FadeTransition(
            opacity: _opacidade,
            child: SlideTransition(position: _deslize, child: widget.child),
          ),
        ),
      );
}

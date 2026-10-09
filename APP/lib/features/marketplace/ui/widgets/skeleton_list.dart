import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';

/// 6 cartões-fantasma com opacidade pulsando 0.4 ↔ 1.0 (900 ms).
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key});

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final Animation<double> _opacidade =
      Tween(begin: 0.4, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _opacidade,
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(DnSpace.lg),
          itemCount: 6,
          separatorBuilder: (_, __) => const SizedBox(height: DnSpace.md),
          itemBuilder: (_, __) => const _Fantasma(),
        ),
      );
}

class _Fantasma extends StatelessWidget {
  const _Fantasma();

  @override
  Widget build(BuildContext context) => Container(
        height: 128,
        padding: const EdgeInsets.all(DnSpace.lg),
        decoration: BoxDecoration(
          color: DnColors.surface,
          borderRadius: BorderRadius.circular(DnRadius.card),
          border: Border.all(color: DnColors.border),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Barra(largura: 72, altura: 14),
            SizedBox(height: DnSpace.md),
            _Barra(largura: 160, altura: 14),
            SizedBox(height: DnSpace.sm),
            _Barra(largura: 96, altura: 10),
            Spacer(),
            _Barra(largura: 120, altura: 18),
          ],
        ),
      );
}

class _Barra extends StatelessWidget {
  const _Barra({required this.largura, required this.altura});
  final double largura;
  final double altura;

  @override
  Widget build(BuildContext context) => Container(
        width: largura,
        height: altura,
        decoration: BoxDecoration(color: DnColors.surfaceRaised, borderRadius: BorderRadius.circular(4)),
      );
}

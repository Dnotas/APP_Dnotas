import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import 'estilo.dart';
import 'marketplace_pill.dart';
import 'status_badge.dart';

/// Cartão de nota emitida. Quando `destacada` passa a `true`, a borda pisca em `action` por 1,5 s.
class NotaCard extends StatefulWidget {
  const NotaCard({
    super.key,
    required this.nota,
    required this.destacada,
    required this.onToque,
    this.selecionado = false,
    this.modoSelecao = false,
    this.onToqueLongo,
  });
  final NotaEmitida nota;
  final bool destacada;
  final VoidCallback onToque;
  final bool selecionado;
  final bool modoSelecao;
  final VoidCallback? onToqueLongo;

  @override
  State<NotaCard> createState() => _NotaCardState();
}

class _NotaCardState extends State<NotaCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pisca =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    if (widget.destacada) _pisca.forward(from: 0);
  }

  @override
  void didUpdateWidget(NotaCard old) {
    super.didUpdateWidget(old);
    if (widget.destacada && !old.destacada) _pisca.forward(from: 0);
  }

  @override
  void dispose() {
    _pisca.dispose();
    super.dispose();
  }

  /// 0 → borda normal, 1 → borda `action`. Três pulsos, ou sólido se “reduzir movimento”.
  double _intensidade(bool semMovimento) {
    if (!_pisca.isAnimating) return 0;
    if (semMovimento) return 1;
    return math.sin(_pisca.value * 3 * math.pi).abs();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.nota;
    final semMovimento = MediaQuery.disableAnimationsOf(context);
    final raio = BorderRadius.circular(18);
    final linhaNota = [
      'NF ${n.numero}',
      'Série ${n.serie}',
      if (n.emissao != null) formatarDataHora(n.emissao!),
    ].join(' · ');
    final temEnvio = n.servico != null || n.valorFrete != null;
    final linhaEnvio = [
      'Etiqueta ${n.servico ?? 'Correios'}',
      if (n.valorFrete != null) formatarMoeda(n.valorFrete!),
    ].join(' · ');

    final conteudo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MarketplacePill(n.marketplace),
            const Spacer(),
            StatusBadge.deEtiqueta(n.etiquetaStatus),
          ],
        ),
        const SizedBox(height: DnSpace.md),
        Text(
          n.destinatario.isEmpty ? 'Destinatário não informado' : n.destinatario,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: DnColors.textPrimary),
        ),
        const SizedBox(height: 2),
        Text(linhaNota, style: MkTexto.secundario),
        if (temEnvio) Text(linhaEnvio, style: MkTexto.secundario),
        const SizedBox(height: DnSpace.md),
        Text(
          formatarMoeda(n.valor),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: DnColors.textPrimary,
          ),
        ),
      ],
    );

    return AnimatedBuilder(
      animation: _pisca,
      builder: (context, child) {
        final t = _intensidade(semMovimento);
        final corBorda = widget.selecionado ? DnColors.action : Color.lerp(DnColors.border, DnColors.action, t)!;
        return Container(
          decoration: BoxDecoration(
            color: DnColors.surface,
            borderRadius: raio,
            // largura fixa (borda transparente em repouso) para o cartão não mudar de tamanho
            border: Border.all(color: corBorda, width: 1.5),
          ),
          child: child,
        );
      },
      child: Material(
        color: Colors.transparent,
        borderRadius: raio,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onToque,
          onLongPress: widget.onToqueLongo,
          child: Padding(
            padding: const EdgeInsets.all(DnSpace.lg),
            child: widget.modoSelecao
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: DnSpace.md, top: 1),
                        child: Icon(
                          widget.selecionado ? Icons.check_circle : Icons.radio_button_unchecked,
                          size: 22,
                          color: widget.selecionado ? DnColors.action : DnColors.textSecondary,
                        ),
                      ),
                      Expanded(child: conteudo),
                    ],
                  )
                : conteudo,
          ),
        ),
      ),
    );
  }
}

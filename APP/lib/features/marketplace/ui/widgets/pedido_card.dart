import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import 'estilo.dart';
import 'faixa_aviso.dart';
import 'marketplace_pill.dart';

class PedidoCard extends StatelessWidget {
  const PedidoCard({
    super.key,
    required this.pedido,
    required this.selecionado,
    required this.modoSelecao,
    required this.onAprovar,
    required this.onReprovar,
    required this.onToque,
    required this.onToqueLongo,
  });

  final Pedido pedido;
  final bool selecionado;
  final bool modoSelecao;
  final VoidCallback onAprovar;
  final VoidCallback onReprovar;
  final VoidCallback onToque;
  final VoidCallback onToqueLongo;

  int get _qtdItens => pedido.itens > 0 ? pedido.itens : pedido.itensDetalhe.fold(0, (s, i) => s + i.qty);

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(18);
    final dur = duracaoMovimento(context, const Duration(milliseconds: 150));
    final qtd = _qtdItens;
    final extras = pedido.itensDetalhe.length - 3;

    final conteudo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MarketplacePill(pedido.marketplace),
            const SizedBox(width: DnSpace.sm),
            Flexible(
              child: Text(
                '#${pedido.id}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
              ),
            ),
          ],
        ),
        if (pedido.empresaNome != null) ...[
          const SizedBox(height: 2),
          Text(pedido.empresaNome!, maxLines: 1, overflow: TextOverflow.ellipsis, style: MkTexto.secundario),
        ],
        const SizedBox(height: DnSpace.md),
        Text(
          pedido.comprador.isEmpty ? 'Comprador não informado' : pedido.comprador,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: DnColors.textPrimary),
        ),
        if (pedido.data != null) ...[
          const SizedBox(height: 2),
          Text(formatarDiaHora(pedido.data!), style: MkTexto.secundario),
        ],
        const SizedBox(height: DnSpace.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              formatarMoeda(pedido.valor),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: DnColors.textPrimary),
            ),
            Flexible(
              child: Text(
                '  ·  $qtd ${qtd == 1 ? 'item' : 'itens'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MkTexto.secundario,
              ),
            ),
          ],
        ),
        if (pedido.itensDetalhe.isNotEmpty) ...[
          const SizedBox(height: DnSpace.md),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final i in pedido.itensDetalhe.take(3)) _Chip('${i.nome} × ${i.qty}'),
              if (extras > 0) _Chip('+$extras'),
            ],
          ),
        ],
        if (pedido.ultimoErro != null) ...[
          const SizedBox(height: DnSpace.md),
          FaixaAviso(pedido.ultimoErro!),
        ],
        if (!modoSelecao) ...[
          const SizedBox(height: DnSpace.lg),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(onPressed: onAprovar, style: estiloPrimario(), child: const Text('Aprovar')),
              ),
              const SizedBox(width: DnSpace.sm),
              Expanded(
                child: OutlinedButton(onPressed: onReprovar, style: estiloContorno(), child: const Text('Reprovar')),
              ),
            ],
          ),
        ],
      ],
    );

    return Semantics(
      selected: modoSelecao ? selecionado : null,
      child: AnimatedContainer(
        duration: dur,
        decoration: BoxDecoration(
          color: DnColors.surface,
          borderRadius: raio,
          border: Border.all(color: selecionado ? DnColors.action : DnColors.border, width: 1.5),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: raio,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onToque,
            onLongPress: onToqueLongo,
            child: Padding(
              padding: const EdgeInsets.all(DnSpace.lg),
              child: modoSelecao
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: DnSpace.md, top: 1),
                          child: Icon(
                            selecionado ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 22,
                            color: selecionado ? DnColors.action : DnColors.textSecondary,
                          ),
                        ),
                        Expanded(child: conteudo),
                      ],
                    )
                  : conteudo,
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: DnColors.surfaceRaised,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: DnColors.textPrimary),
        ),
      );
}

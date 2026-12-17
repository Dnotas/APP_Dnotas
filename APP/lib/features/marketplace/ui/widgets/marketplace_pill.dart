import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/marketplace_nomes.dart';

class MarketplacePill extends StatelessWidget {
  const MarketplacePill(this.codigo, {super.key});
  final String codigo;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: DnColors.action,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          nomeMarketplace(codigo),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11, fontWeight: FontWeight.w600, color: DnColors.onAction,
          ),
        ),
      );
}

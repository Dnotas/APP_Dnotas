import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';

class ReplyPreview extends StatelessWidget {
  final Map<String, dynamic> mensagemRespondida;
  final VoidCallback? aoCancelar;

  const ReplyPreview({super.key, required this.mensagemRespondida, this.aoCancelar});

  @override
  Widget build(BuildContext context) {
    final conteudo = mensagemRespondida['conteudo']?.toString() ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: DnColors.surfaceRaised,
        border: const Border(left: BorderSide(color: DnColors.action, width: 3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.reply, size: 16, color: DnColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              conteudo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: DnColors.textSecondary, fontSize: 13),
            ),
          ),
          if (aoCancelar != null)
            IconButton(
              icon: const Icon(Icons.close, size: 18, color: DnColors.textSecondary),
              onPressed: aoCancelar,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}

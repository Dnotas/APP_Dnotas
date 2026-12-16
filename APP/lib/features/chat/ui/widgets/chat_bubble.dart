import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../audio/tocador_de_audio.dart';
import 'audio_message_player.dart';

class ChatBubble extends StatelessWidget {
  final Map<String, dynamic> mensagem;
  final Map<String, dynamic>? mensagemRespondida;
  final bool deCliente;
  final void Function() aoResponder;
  final TocadorDeAudio _tocador = AudioplayersTocadorDeAudio();

  ChatBubble({
    super.key,
    required this.mensagem,
    required this.mensagemRespondida,
    required this.deCliente,
    required this.aoResponder,
  });

  @override
  Widget build(BuildContext context) {
    final timestamp = DateTime.parse(mensagem['created_at']);
    final corFundo = deCliente ? DnColors.action : DnColors.surfaceRaised;
    final corTexto = deCliente ? DnColors.onAction : DnColors.textPrimary;
    final temReply = mensagem['responde_mensagem_id'] != null && mensagemRespondida != null;
    final ehAudio = mensagem['tipo_conteudo'] == 'audio' && mensagem['arquivo_url'] != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: deCliente ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: GestureDetector(
              onLongPress: aoResponder,
              child: Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: corFundo,
                  borderRadius: BorderRadius.circular(DnRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!deCliente && mensagem['remetente_nome'] != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          mensagem['remetente_nome'].toString(),
                          style: const TextStyle(color: DnColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                    if (temReply)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: corTexto.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          mensagemRespondida!['conteudo']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: corTexto.withValues(alpha: 0.75), fontSize: 12),
                        ),
                      ),
                    if (ehAudio)
                      AudioMessagePlayer(url: mensagem['arquivo_url'].toString(), tocador: _tocador)
                    else
                      Text(
                        mensagem['conteudo']?.toString() ?? '',
                        style: TextStyle(color: corTexto, fontSize: 14),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(color: corTexto.withValues(alpha: 0.6), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

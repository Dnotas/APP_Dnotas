import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../../../services/api_service.dart';
import '../../audio/tocador_de_audio.dart';
import 'audio_message_player.dart';

/// Monta a URL absoluta de um anexo: o backend guarda `arquivo_url` como
/// caminho relativo (`/uploads/chat/...`), que só funciona prefixado com o
/// host da API — `UrlSource`/`Image.network` não resolvem caminho relativo.
String _urlAbsolutaDoAnexo(String arquivoUrl) {
  if (arquivoUrl.startsWith('http')) return arquivoUrl;
  return '${ApiService.baseUrl}$arquivoUrl';
}

class ChatBubble extends StatefulWidget {
  final Map<String, dynamic> mensagem;
  final Map<String, dynamic>? mensagemRespondida;
  final bool deCliente;
  final void Function() aoResponder;

  const ChatBubble({
    super.key,
    required this.mensagem,
    required this.mensagemRespondida,
    required this.deCliente,
    required this.aoResponder,
  });

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble> {
  // criado sob demanda (só quando a mensagem é de áudio) e mantido estável
  // pela vida do State — sem isso, cada rebuild da lista criaria um
  // AudioPlayer nativo novo, derrubando o controle de play/pause e nunca
  // liberando o anterior.
  TocadorDeAudio? _tocador;
  TocadorDeAudio get _tocadorDoAudio => _tocador ??= AudioplayersTocadorDeAudio();

  @override
  void dispose() {
    _tocador?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mensagem = widget.mensagem;
    final deCliente = widget.deCliente;
    final mensagemRespondida = widget.mensagemRespondida;
    final timestamp = DateTime.parse(mensagem['created_at']).toLocal();
    final corFundo = deCliente ? DnColors.action : DnColors.surfaceRaised;
    final corTexto = deCliente ? DnColors.onAction : DnColors.textPrimary;
    final temReply = mensagem['responde_mensagem_id'] != null && mensagemRespondida != null;
    final arquivoUrl = mensagem['arquivo_url']?.toString();
    final ehAudio = mensagem['tipo_conteudo'] == 'audio' && arquivoUrl != null;
    final ehAnexoNaoAudio = !ehAudio && arquivoUrl != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: deCliente ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: GestureDetector(
              onLongPress: widget.aoResponder,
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
                          mensagemRespondida['tipo_conteudo'] == 'audio'
                              ? 'Áudio'
                              : (mensagemRespondida['conteudo']?.toString() ?? ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: corTexto.withValues(alpha: 0.75), fontSize: 12),
                        ),
                      ),
                    if (ehAudio)
                      AudioMessagePlayer(url: _urlAbsolutaDoAnexo(arquivoUrl), tocador: _tocadorDoAudio)
                    else if (ehAnexoNaoAudio)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.attach_file, size: 16, color: corTexto.withValues(alpha: 0.75)),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                (mensagem['arquivo_nome'] ?? mensagem['conteudo'] ?? 'Anexo').toString(),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: corTexto, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      )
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

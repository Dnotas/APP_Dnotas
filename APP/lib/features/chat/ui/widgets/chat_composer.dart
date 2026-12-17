import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/tokens.dart';
import '../../audio/gravador_de_audio.dart';
import 'record_button.dart';
import 'reply_preview.dart';

class ChatComposer extends StatefulWidget {
  final GravadorDeAudio gravador;
  final Map<String, dynamic>? mensagemRespondida;
  final VoidCallback? aoCancelarResposta;
  final Future<void> Function({required String conteudo, File? arquivo, String? tipoConteudo}) aoEnviar;

  const ChatComposer({
    super.key,
    required this.gravador,
    this.mensagemRespondida,
    this.aoCancelarResposta,
    required this.aoEnviar,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final TextEditingController _controller = TextEditingController();
  File? _arquivoSelecionado;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_aoMudarTexto);
  }

  @override
  void dispose() {
    _controller.removeListener(_aoMudarTexto);
    _controller.dispose();
    super.dispose();
  }

  void _aoMudarTexto() => setState(() {});

  Future<void> _escolherAnexo() async {
    final opcao = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: DnColors.surface,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: DnColors.textPrimary),
              title: const Text('Câmera'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: DnColors.textPrimary),
              title: const Text('Galeria'),
              onTap: () => Navigator.pop(context, 'galeria'),
            ),
            ListTile(
              leading: const Icon(Icons.attach_file, color: DnColors.textPrimary),
              title: const Text('Arquivo'),
              onTap: () => Navigator.pop(context, 'arquivo'),
            ),
          ],
        ),
      ),
    );

    if (opcao == 'camera' || opcao == 'galeria') {
      final imagem = await ImagePicker().pickImage(
        source: opcao == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (imagem != null) {
        setState(() => _arquivoSelecionado = File(imagem.path));
      }
    } else if (opcao == 'arquivo') {
      final resultado = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'jpg', 'jpeg', 'png', 'gif', 'txt'],
        allowMultiple: false,
      );
      if (resultado != null && resultado.files.isNotEmpty) {
        setState(() => _arquivoSelecionado = File(resultado.files.first.path!));
      }
    }
  }

  Future<void> _enviarTexto() async {
    if ((_controller.text.trim().isEmpty && _arquivoSelecionado == null) || _enviando) return;
    final textoDigitado = _controller.text.trim();
    final arquivo = _arquivoSelecionado;
    // conteúdo nunca pode ir vazio pro backend (ele rejeita com 400) — texto
    // vazio só acontece quando é só anexo, então usa o nome do arquivo.
    final conteudo = textoDigitado.isNotEmpty ? textoDigitado : arquivo!.path.split('/').last;
    setState(() => _enviando = true);
    try {
      await widget.aoEnviar(
        conteudo: conteudo,
        arquivo: arquivo,
        tipoConteudo: arquivo != null ? 'arquivo' : 'texto',
      );
      if (mounted) {
        _controller.clear();
        setState(() => _arquivoSelecionado = null);
      }
    } catch (_) {
      // mantém o texto e o anexo pro usuário tentar de novo; o erro já é
      // avisado por quem implementa aoEnviar (SnackBar na tela de conversa).
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _enviarAudio(File arquivo) async {
    setState(() => _enviando = true);
    try {
      await widget.aoEnviar(conteudo: '🎤 Áudio', arquivo: arquivo, tipoConteudo: 'audio');
    } catch (_) {
      // erro já avisado por quem implementa aoEnviar.
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.mensagemRespondida != null)
          ReplyPreview(mensagemRespondida: widget.mensagemRespondida!, aoCancelar: widget.aoCancelarResposta),
        if (_arquivoSelecionado != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: DnColors.surfaceRaised,
              borderRadius: BorderRadius.circular(DnRadius.card),
            ),
            child: Row(
              children: [
                const Icon(Icons.attach_file, color: DnColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _arquivoSelecionado!.path.split('/').last,
                    style: const TextStyle(color: DnColors.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: DnColors.danger),
                  onPressed: () => setState(() => _arquivoSelecionado = null),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: DnColors.chrome,
            border: Border(top: BorderSide(color: DnColors.border)),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.attach_file, color: DnColors.textSecondary),
                onPressed: _escolherAnexo,
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: 'Digite sua mensagem...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(DnRadius.pill),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: DnColors.surfaceRaised,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  ),
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _enviarTexto(),
                ),
              ),
              const SizedBox(width: 8),
              if (_enviando)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(DnColors.action)),
                  ),
                )
              else if (_controller.text.trim().isEmpty && _arquivoSelecionado == null)
                RecordButton(gravador: widget.gravador, aoGravar: _enviarAudio)
              else
                Container(
                  decoration: const BoxDecoration(color: DnColors.action, shape: BoxShape.circle),
                  child: IconButton(
                    icon: const Icon(Icons.send, color: DnColors.onAction),
                    onPressed: _enviarTexto,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

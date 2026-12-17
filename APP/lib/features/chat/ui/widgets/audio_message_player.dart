import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../../core/theme/tokens.dart';
import '../../audio/tocador_de_audio.dart';

class AudioMessagePlayer extends StatefulWidget {
  final String url;
  final TocadorDeAudio tocador;

  const AudioMessagePlayer({super.key, required this.url, required this.tocador});

  @override
  State<AudioMessagePlayer> createState() => _AudioMessagePlayerState();
}

class _AudioMessagePlayerState extends State<AudioMessagePlayer> {
  bool _tocando = false;
  StreamSubscription<bool>? _subscricao;

  @override
  void initState() {
    super.initState();
    _escutar();
  }

  @override
  void didUpdateWidget(AudioMessagePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tocador != widget.tocador) _escutar();
  }

  void _escutar() {
    _subscricao?.cancel();
    _subscricao = widget.tocador.tocando.listen((tocando) {
      if (mounted) setState(() => _tocando = tocando);
    });
  }

  @override
  void dispose() {
    _subscricao?.cancel();
    super.dispose();
  }

  Future<void> _alternar() async {
    if (_tocando) {
      await widget.tocador.pausar();
    } else {
      await widget.tocador.tocar(widget.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _alternar,
      child: Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(
          color: DnColors.action,
          shape: BoxShape.circle,
        ),
        child: Icon(
          _tocando ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
          color: DnColors.onAction,
          size: 18,
        ),
      ),
    );
  }
}

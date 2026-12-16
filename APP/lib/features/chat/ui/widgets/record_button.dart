import 'dart:io';

import 'package:flutter/cupertino.dart';

import '../../../../core/theme/tokens.dart';
import '../../audio/gravador_de_audio.dart';

class RecordButton extends StatefulWidget {
  final GravadorDeAudio gravador;
  final void Function(File arquivo) aoGravar;

  const RecordButton({super.key, required this.gravador, required this.aoGravar});

  @override
  State<RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<RecordButton> {
  bool _gravando = false;

  Future<void> _iniciar() async {
    await widget.gravador.iniciar();
    setState(() => _gravando = widget.gravador.gravando);
  }

  Future<void> _parar() async {
    final arquivo = await widget.gravador.parar();
    setState(() => _gravando = false);
    if (arquivo != null) {
      widget.aoGravar(arquivo);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: (_) => _iniciar(),
      onLongPressEnd: (_) => _parar(),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: _gravando ? DnColors.danger : DnColors.action,
          shape: BoxShape.circle,
        ),
        child: Icon(
          CupertinoIcons.mic_fill,
          color: DnColors.onAction,
          size: 20,
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show ScaffoldMessenger, SnackBar, Text;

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
  StreamSubscription<File?>? _limiteSubscricao;

  @override
  void initState() {
    super.initState();
    _limiteSubscricao = widget.gravador.aoAtingirLimite.listen(_aoAtingirLimite);
  }

  @override
  void dispose() {
    _limiteSubscricao?.cancel();
    super.dispose();
  }

  void _aoAtingirLimite(File? arquivo) {
    if (!mounted) return;
    setState(() => _gravando = false);
    if (arquivo != null) widget.aoGravar(arquivo);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Limite de 2 minutos de gravação atingido')),
    );
  }

  Future<void> _iniciar() async {
    final ok = await widget.gravador.iniciar();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permissão de microfone negada')),
      );
      return;
    }
    setState(() => _gravando = widget.gravador.gravando);
  }

  Future<void> _parar() async {
    final arquivo = await widget.gravador.parar();
    if (mounted) setState(() => _gravando = false);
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

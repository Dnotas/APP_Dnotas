import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

const Duration duracaoMaximaGravacao = Duration(seconds: 120);

abstract class GravadorDeAudio {
  Future<bool> temPermissao();
  Future<void> iniciar();
  Future<File?> parar();
  bool get gravando;
}

class RecordGravadorDeAudio implements GravadorDeAudio {
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _timer;
  bool _gravando = false;
  String? _caminho;

  @override
  bool get gravando => _gravando;

  @override
  Future<bool> temPermissao() => _recorder.hasPermission();

  @override
  Future<void> iniciar() async {
    if (!await temPermissao()) return;
    final diretorio = await getTemporaryDirectory();
    _caminho = '${diretorio.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _caminho!);
    _gravando = true;
    _timer?.cancel();
    _timer = Timer(duracaoMaximaGravacao, () {
      parar();
    });
  }

  @override
  Future<File?> parar() async {
    if (!_gravando) return null;
    _timer?.cancel();
    _timer = null;
    _gravando = false;
    final caminho = await _recorder.stop();
    if (caminho == null) return null;
    return File(caminho);
  }
}

class FakeGravadorDeAudio implements GravadorDeAudio {
  final Duration duracaoMaximaParaTeste;
  Timer? _timer;
  bool _gravando = false;

  FakeGravadorDeAudio({this.duracaoMaximaParaTeste = duracaoMaximaGravacao});

  @override
  bool get gravando => _gravando;

  @override
  Future<bool> temPermissao() async => true;

  @override
  Future<void> iniciar() async {
    _gravando = true;
    _timer?.cancel();
    _timer = Timer(duracaoMaximaParaTeste, () {
      _gravando = false;
      _timer = null;
    });
  }

  @override
  Future<File?> parar() async {
    if (!_gravando) return null;
    _timer?.cancel();
    _timer = null;
    _gravando = false;
    return File('fake_audio.m4a');
  }
}

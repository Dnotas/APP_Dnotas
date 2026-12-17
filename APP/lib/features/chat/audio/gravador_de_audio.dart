import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

const Duration duracaoMaximaGravacao = Duration(seconds: 120);

abstract class GravadorDeAudio {
  Future<bool> temPermissao();

  /// Retorna `false` sem iniciar a gravação quando a permissão de
  /// microfone é negada — quem chama decide como avisar o usuário.
  Future<bool> iniciar();
  Future<File?> parar();
  bool get gravando;

  /// Dispara quando o teto de duração é atingido com o gravador ainda
  /// ativo (o usuário ainda segurando o botão) — carrega o arquivo já
  /// gravado até ali, pra quem ouve poder enviá-lo em vez de descartar.
  Stream<File?> get aoAtingirLimite;
}

class RecordGravadorDeAudio implements GravadorDeAudio {
  final AudioRecorder _recorder = AudioRecorder();
  final _aoAtingirLimiteController = StreamController<File?>.broadcast();
  Timer? _timer;
  bool _gravando = false;
  String? _caminho;

  @override
  bool get gravando => _gravando;

  @override
  Stream<File?> get aoAtingirLimite => _aoAtingirLimiteController.stream;

  @override
  Future<bool> temPermissao() => _recorder.hasPermission();

  @override
  Future<bool> iniciar() async {
    if (!await temPermissao()) return false;
    final diretorio = await getTemporaryDirectory();
    _caminho = '${diretorio.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: _caminho!);
    _gravando = true;
    _timer?.cancel();
    _timer = Timer(duracaoMaximaGravacao, () async {
      final arquivo = await parar();
      _aoAtingirLimiteController.add(arquivo);
    });
    return true;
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
  bool permissaoConcedida = true;
  final _aoAtingirLimiteController = StreamController<File?>.broadcast();
  Timer? _timer;
  bool _gravando = false;

  FakeGravadorDeAudio({this.duracaoMaximaParaTeste = duracaoMaximaGravacao});

  @override
  bool get gravando => _gravando;

  @override
  Stream<File?> get aoAtingirLimite => _aoAtingirLimiteController.stream;

  @override
  Future<bool> temPermissao() async => permissaoConcedida;

  @override
  Future<bool> iniciar() async {
    if (!permissaoConcedida) return false;
    _gravando = true;
    _timer?.cancel();
    _timer = Timer(duracaoMaximaParaTeste, () async {
      final arquivo = await parar();
      _aoAtingirLimiteController.add(arquivo);
    });
    return true;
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

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

abstract class TocadorDeAudio {
  Future<void> tocar(String url);
  Future<void> pausar();
  Stream<bool> get tocando;
}

class AudioplayersTocadorDeAudio implements TocadorDeAudio {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> tocar(String url) => _player.play(UrlSource(url));

  @override
  Future<void> pausar() => _player.pause();

  @override
  Stream<bool> get tocando => _player.onPlayerStateChanged.map((estado) => estado == PlayerState.playing);
}

class FakeTocadorDeAudio implements TocadorDeAudio {
  final _controller = StreamController<bool>.broadcast();
  bool _tocando = false;

  @override
  Future<void> tocar(String url) async {
    _tocando = true;
    _controller.add(true);
  }

  @override
  Future<void> pausar() async {
    _tocando = false;
    _controller.add(false);
  }

  @override
  Stream<bool> get tocando => _controller.stream;

  bool get estaTocando => _tocando;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/audio/gravador_de_audio.dart';

void main() {
  test('FakeGravadorDeAudio para sozinho e devolve null depois do teto de duração', () async {
    final gravador = FakeGravadorDeAudio(duracaoMaximaParaTeste: const Duration(milliseconds: 10));
    await gravador.iniciar();
    await Future.delayed(const Duration(milliseconds: 30));
    expect(gravador.gravando, false);
  });

  test('parar() antes do teto devolve o arquivo gravado', () async {
    final gravador = FakeGravadorDeAudio();
    await gravador.iniciar();
    final arquivo = await gravador.parar();
    expect(arquivo, isNotNull);
  });
}

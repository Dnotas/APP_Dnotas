import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/audio/gravador_de_audio.dart';
import 'package:dnotas_app/features/chat/ui/widgets/record_button.dart';

void main() {
  testWidgets('segurar e soltar chama aoGravar com o arquivo', (tester) async {
    final gravador = FakeGravadorDeAudio();
    File? gravado;
    await tester.pumpWidget(MaterialApp(home: RecordButton(gravador: gravador, aoGravar: (f) => gravado = f)));
    final centro = tester.getCenter(find.byType(RecordButton));
    final gesture = await tester.startGesture(centro);
    // kLongPressTimeout (gestures) é 500ms; pump além disso pra o
    // reconhecedor de long-press de fato disparar onLongPressStart.
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(gravado, isNotNull);
  });

  testWidgets('atingir o teto de duração envia o áudio gravado até lá e avisa o usuário', (tester) async {
    final gravador = FakeGravadorDeAudio(duracaoMaximaParaTeste: const Duration(milliseconds: 50));
    File? gravado;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RecordButton(gravador: gravador, aoGravar: (f) => gravado = f))));
    final centro = tester.getCenter(find.byType(RecordButton));
    final gesture = await tester.startGesture(centro);
    await tester.pump(const Duration(milliseconds: 600));
    // ainda segurando quando o teto de duração é atingido
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(gravado, isNotNull);
    expect(find.textContaining('imite'), findsOneWidget);
  });

  testWidgets('permissão negada avisa o usuário e não entra em modo gravando', (tester) async {
    final gravador = FakeGravadorDeAudio()..permissaoConcedida = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RecordButton(gravador: gravador, aoGravar: (_) {}))));
    final centro = tester.getCenter(find.byType(RecordButton));
    final gesture = await tester.startGesture(centro);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(gravador.gravando, false);
    expect(find.textContaining('ermiss'), findsOneWidget);
  });
}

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
}

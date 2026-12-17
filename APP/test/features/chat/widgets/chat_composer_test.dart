import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dnotas_app/features/chat/audio/gravador_de_audio.dart';
import 'package:dnotas_app/features/chat/ui/widgets/chat_composer.dart';
import 'package:dnotas_app/features/chat/ui/widgets/record_button.dart';

void main() {
  Widget build({
    required Future<void> Function({required String conteudo, File? arquivo, String? tipoConteudo}) aoEnviar,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: ChatComposer(
          gravador: FakeGravadorDeAudio(),
          aoEnviar: aoEnviar,
        ),
      ),
    );
  }

  testWidgets('enviar áudio manda um conteúdo não vazio', (tester) async {
    String? conteudoRecebido;
    final gravador = FakeGravadorDeAudio();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatComposer(
            gravador: gravador,
            aoEnviar: ({required conteudo, arquivo, tipoConteudo}) async {
              conteudoRecebido = conteudo;
            },
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(find.byType(RecordButton)));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(conteudoRecebido, isNotNull);
    expect(conteudoRecebido, isNotEmpty);
  });

  testWidgets('digitar texto troca o microfone pelo botão de enviar', (tester) async {
    await tester.pumpWidget(build(aoEnviar: ({required conteudo, arquivo, tipoConteudo}) async {}));

    expect(find.byIcon(Icons.send), findsNothing);

    await tester.enterText(find.byType(TextField), 'oi');
    await tester.pump();

    expect(find.byIcon(Icons.send), findsOneWidget);
  });

  testWidgets('falha no envio preserva o texto digitado', (tester) async {
    await tester.pumpWidget(build(aoEnviar: ({required conteudo, arquivo, tipoConteudo}) async {
      throw Exception('falhou');
    }));

    await tester.enterText(find.byType(TextField), 'nao pode sumir');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.pump();

    expect(find.text('nao pode sumir'), findsOneWidget);
  });
}

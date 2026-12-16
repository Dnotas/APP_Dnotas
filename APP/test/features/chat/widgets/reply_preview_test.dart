import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/ui/widgets/reply_preview.dart';

void main() {
  testWidgets('mostra o trecho da mensagem original', (tester) async {
    final original = {'id': 'm1', 'conteudo': 'pergunta original', 'remetente_tipo': 'funcionario'};
    await tester.pumpWidget(MaterialApp(home: ReplyPreview(mensagemRespondida: original)));
    expect(find.textContaining('pergunta original'), findsOneWidget);
  });

  testWidgets('botao de fechar chama aoCancelar', (tester) async {
    final original = {'id': 'm1', 'conteudo': 'pergunta original', 'remetente_tipo': 'funcionario'};
    var cancelado = false;
    await tester.pumpWidget(MaterialApp(
      home: ReplyPreview(mensagemRespondida: original, aoCancelar: () => cancelado = true),
    ));
    await tester.tap(find.byIcon(Icons.close));
    expect(cancelado, true);
  });
}

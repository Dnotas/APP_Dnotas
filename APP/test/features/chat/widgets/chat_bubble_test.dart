import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/ui/widgets/chat_bubble.dart';

void main() {
  testWidgets('mensagem com responde_mensagem_id mas sem a mensagem original renderiza sem o preview, sem quebrar', (tester) async {
    final mensagem = {'id': 'm2', 'conteudo': 'oi', 'remetente_tipo': 'cliente', 'created_at': DateTime.now().toIso8601String(), 'responde_mensagem_id': 'm1-nao-existe'};
    await tester.pumpWidget(MaterialApp(home: ChatBubble(mensagem: mensagem, mensagemRespondida: null, deCliente: true, aoResponder: () {})));
    expect(tester.takeException(), isNull);
    expect(find.text('oi'), findsOneWidget);
  });

  testWidgets('mensagem com reply e mensagemRespondida presente mostra o preview da citação', (tester) async {
    final original = {'id': 'm1', 'conteudo': 'pergunta original', 'remetente_tipo': 'funcionario'};
    final mensagem = {'id': 'm2', 'conteudo': 'resposta', 'remetente_tipo': 'cliente', 'created_at': DateTime.now().toIso8601String(), 'responde_mensagem_id': 'm1'};
    await tester.pumpWidget(MaterialApp(home: ChatBubble(mensagem: mensagem, mensagemRespondida: original, deCliente: true, aoResponder: () {})));
    expect(find.textContaining('pergunta original'), findsOneWidget);
  });
}

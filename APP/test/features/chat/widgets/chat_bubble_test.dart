import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/ui/widgets/chat_bubble.dart';
import 'package:dnotas_app/features/chat/ui/widgets/audio_message_player.dart';
import 'package:dnotas_app/services/api_service.dart';

void main() {
  testWidgets('audio com url relativa do servidor toca com a url absoluta', (tester) async {
    final mensagem = {
      'id': 'm1',
      'conteudo': '🎤 Áudio',
      'remetente_tipo': 'cliente',
      'tipo_conteudo': 'audio',
      'arquivo_url': '/uploads/chat/audio123.m4a',
      'created_at': DateTime.now().toIso8601String(),
    };
    await tester.pumpWidget(MaterialApp(home: ChatBubble(mensagem: mensagem, mensagemRespondida: null, deCliente: true, aoResponder: () {})));

    final player = tester.widget<AudioMessagePlayer>(find.byType(AudioMessagePlayer));
    expect(player.url, '${ApiService.baseUrl}/uploads/chat/audio123.m4a');
  });

  testWidgets('anexo que nao e audio mostra um chip com o nome do arquivo', (tester) async {
    final mensagem = {
      'id': 'm1',
      'conteudo': '',
      'remetente_tipo': 'funcionario',
      'tipo_conteudo': 'arquivo',
      'arquivo_url': '/uploads/chat/relatorio.pdf',
      'arquivo_nome': 'relatorio.pdf',
      'created_at': DateTime.now().toIso8601String(),
    };
    await tester.pumpWidget(MaterialApp(home: ChatBubble(mensagem: mensagem, mensagemRespondida: null, deCliente: false, aoResponder: () {})));

    expect(find.text('relatorio.pdf'), findsOneWidget);
    expect(find.byType(AudioMessagePlayer), findsNothing);
  });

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

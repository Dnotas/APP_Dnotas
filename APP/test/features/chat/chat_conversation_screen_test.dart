import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/ui/chat_conversation_screen.dart';
import 'package:dnotas_app/features/chat/data/chat_api.dart';
import 'package:dnotas_app/core/realtime/chat_realtime_client.dart';
import 'package:dnotas_app/features/chat/ui/widgets/record_button.dart';

void main() {
  testWidgets('mensagem inserida via Realtime aparece na conversa aberta', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'em_atendimento', api: api, realtime: realtime)));
    await tester.pumpAndSettle();

    realtime.emitirMensagem('c1', {'id': 'm1', 'conteudo': 'Olá!', 'remetente_tipo': 'funcionario', 'remetente_nome': 'Ana', 'created_at': DateTime.now().toIso8601String()});
    await tester.pumpAndSettle();

    expect(find.text('Olá!'), findsOneWidget);
  });

  testWidgets('conversa finalizada mantem o composer visivel, com aviso de que enviar reabre', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'finalizado', api: api, realtime: FakeChatRealtimeClient())));
    await tester.pumpAndSettle();
    expect(find.byType(RecordButton), findsOneWidget);
    expect(find.textContaining('reabrir'), findsOneWidget);
  });

  testWidgets('reemitir a mesma mensagem (reconexao) nao duplica a bolha', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'em_atendimento', api: api, realtime: realtime)));
    await tester.pumpAndSettle();
    final linha = {'id': 'm1', 'conteudo': 'oi', 'remetente_tipo': 'funcionario', 'remetente_nome': 'Ana', 'created_at': DateTime.now().toIso8601String()};
    realtime.emitirMensagem('c1', linha);
    await tester.pumpAndSettle();
    realtime.emitirMensagem('c1', linha);
    await tester.pumpAndSettle();
    expect(find.text('oi'), findsOneWidget);
  });

  testWidgets('realtime com o mesmo id substitui o eco local (corrige a url do servidor)', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'em_atendimento', api: api, realtime: realtime)));
    await tester.pumpAndSettle();

    realtime.emitirMensagem('c1', {'id': 'm1', 'conteudo': 'versao provisoria', 'remetente_tipo': 'cliente', 'created_at': DateTime.now().toIso8601String()});
    await tester.pumpAndSettle();
    expect(find.text('versao provisoria'), findsOneWidget);

    realtime.emitirMensagem('c1', {'id': 'm1', 'conteudo': 'versao do servidor', 'remetente_tipo': 'cliente', 'created_at': DateTime.now().toIso8601String()});
    await tester.pumpAndSettle();

    expect(find.text('versao do servidor'), findsOneWidget);
    expect(find.text('versao provisoria'), findsNothing);
  });

  testWidgets('status mudando pra finalizado via realtime mantem o composer visivel', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'em_atendimento', api: api, realtime: realtime)));
    await tester.pumpAndSettle();
    expect(find.byType(RecordButton), findsOneWidget);

    realtime.emitirConversa('c1', {'id': 'c1', 'status': 'finalizado'});
    await tester.pumpAndSettle();

    expect(find.byType(RecordButton), findsOneWidget);
    expect(find.textContaining('reabrir'), findsOneWidget);
  });

  testWidgets('enviar mensagem numa conversa finalizada funciona normalmente (reabre no backend)', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'finalizado', api: api, realtime: FakeChatRealtimeClient(), cnpj: '12345678900000')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ainda preciso de ajuda');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(api.enviadas, hasLength(1));
    expect(find.text('ainda preciso de ajuda'), findsOneWidget);
  });

  testWidgets('falha ao enviar mostra erro e mantem o estado de resposta armada', (tester) async {
    final api = FakeChatApi()
      ..mensagensPorConversa['c1'] = [
        {'id': 'm0', 'conteudo': 'original', 'remetente_tipo': 'funcionario', 'created_at': DateTime.now().toIso8601String()},
      ]
      ..proximaResposta = {'success': false, 'error': 'falhou'};
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'em_atendimento', api: api, realtime: FakeChatRealtimeClient(), cnpj: '12345678900000')));
    await tester.pumpAndSettle();

    await tester.longPress(find.text('original'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'resposta que falha');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.textContaining('Erro ao enviar mensagem'), findsOneWidget);
    // a resposta armada continua visível (não foi limpa por uma falha)
    expect(find.text('original'), findsNWidgets(2));
  });
}

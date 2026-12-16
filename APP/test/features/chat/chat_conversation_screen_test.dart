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

  testWidgets('conversa finalizada esconde o RecordButton e o botao de responder', (tester) async {
    final api = FakeChatApi()..mensagensPorConversa['c1'] = [];
    await tester.pumpWidget(MaterialApp(home: ChatConversationScreen(conversationId: 'c1', title: 'Suporte', status: 'finalizado', api: api, realtime: FakeChatRealtimeClient())));
    await tester.pumpAndSettle();
    expect(find.byType(RecordButton), findsNothing);
    expect(find.text('Esta conversa foi finalizada'), findsOneWidget);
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
}

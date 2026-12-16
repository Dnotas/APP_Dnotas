import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:dnotas_app/features/chat/ui/chat_list_screen.dart';
import 'package:dnotas_app/features/chat/data/chat_api.dart';
import 'package:dnotas_app/core/realtime/chat_realtime_client.dart';

void main() {
  testWidgets('conversa nova emitida pelo Realtime aparece na lista sem recarregar', (tester) async {
    final api = FakeChatApi()..conversas = [];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatListScreen(api: api, realtime: realtime, cnpj: '123')));
    await tester.pumpAndSettle();
    expect(find.text('Suporte conversa'), findsNothing);

    realtime.emitirConversa('123', {
      'id': 'c1',
      'titulo': 'Suporte conversa',
      'status': 'aberto',
      'mensagens_nao_lidas': 1,
      'ultima_mensagem': 'oi',
      'created_at': DateTime.now().toIso8601String(),
    });
    await tester.pumpAndSettle();

    expect(find.text('Suporte conversa'), findsOneWidget);
  });
}

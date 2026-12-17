import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:dnotas_app/features/chat/ui/chat_list_screen.dart';
import 'package:dnotas_app/features/chat/ui/chat_conversation_screen.dart';
import 'package:dnotas_app/features/chat/data/chat_api.dart';
import 'package:dnotas_app/core/realtime/chat_realtime_client.dart';

void main() {
  testWidgets('botao + cria uma conversa nova na hora, sem formulario, e navega pra ela', (tester) async {
    final api = FakeChatApi()..conversas = [];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatListScreen(api: api, realtime: realtime, cnpj: '123')));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.add), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('Nova conversa'), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(api.conversasCriadas, hasLength(1));
    expect(api.conversasCriadas.first['cnpj'], '123');
    expect(find.byType(ChatConversationScreen), findsOneWidget);
  });

  testWidgets('falha ao criar conversa mostra o erro em vez de nao fazer nada', (tester) async {
    final api = FakeChatApi()
      ..conversas = []
      ..proximaConversaCriada = {'success': false, 'error': 'Cliente não encontrado ou inativo'};
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatListScreen(api: api, realtime: realtime, cnpj: '123')));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.textContaining('Cliente não encontrado ou inativo'), findsOneWidget);
    expect(find.byType(ChatConversationScreen), findsNothing);
  });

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

  testWidgets('atualizar uma conversa existente via Realtime nao quebra a lista', (tester) async {
    final api = FakeChatApi()
      ..conversas = [
        {
          'id': 'c1',
          'titulo': 'Suporte conversa',
          'status': 'aberto',
          'mensagens_nao_lidas': 0,
          'ultima_mensagem': 'oi',
          'created_at': DateTime.now().toIso8601String(),
        },
      ];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatListScreen(api: api, realtime: realtime, cnpj: '123')));
    await tester.pumpAndSettle();

    // UPDATE real de `chat_conversations`: traz o nome de coluna cru
    // (mensagens_nao_lidas_cliente), sem o alias que o RPC de REST devolve.
    realtime.emitirConversa('123', {
      'id': 'c1',
      'titulo': 'Suporte conversa',
      'status': 'aberto',
      'mensagens_nao_lidas_cliente': 2,
      'ultima_mensagem_em': DateTime.now().toIso8601String(),
    });
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('evento sem id (DELETE do realtime_client) e ignorado sem quebrar a lista', (tester) async {
    final api = FakeChatApi()
      ..conversas = [
        {
          'id': 'c1',
          'titulo': 'Suporte conversa',
          'status': 'aberto',
          'mensagens_nao_lidas': 0,
          'ultima_mensagem': 'oi',
          'created_at': DateTime.now().toIso8601String(),
        },
      ];
    final realtime = FakeChatRealtimeClient();
    await tester.pumpWidget(MaterialApp(home: ChatListScreen(api: api, realtime: realtime, cnpj: '123')));
    await tester.pumpAndSettle();

    realtime.emitirConversa('123', {});
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Suporte conversa'), findsOneWidget);
  });
}

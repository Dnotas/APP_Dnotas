import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:dnotas_app/screens/chat_screen.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/features/chat/ui/chat_list_screen.dart';
import 'package:dnotas_app/features/chat/ui/chat_conversation_screen.dart';
import 'package:dnotas_app/features/chat/data/chat_api.dart';
import 'package:dnotas_app/core/realtime/chat_realtime_client.dart';

void main() {
  testWidgets('sem conversas, cria uma nova automaticamente e entra direto nela, sem pedir nada', (tester) async {
    final api = FakeChatApi()..conversas = [];
    final realtime = FakeChatRealtimeClient();
    final nav = AppNavigation()..aba = AbaApp.chat;
    await tester.pumpWidget(MaterialApp(home: ChatScreen(api: api, realtime: realtime, cnpj: '123', navigation: nav)));
    await tester.pumpAndSettle();

    expect(api.conversasCriadas, hasLength(1));
    expect(api.conversasCriadas.first['cnpj'], '123');
    expect(find.byType(ChatConversationScreen), findsOneWidget);
    expect(find.text('Nova conversa'), findsNothing);
  });

  testWidgets('com conversa existente, entra direto nela sem criar outra', (tester) async {
    final api = FakeChatApi()
      ..conversas = [
        {
          'id': 'c1',
          'titulo': 'Suporte',
          'status': 'aberto',
          'mensagens_nao_lidas': 0,
          'ultima_mensagem': 'oi',
          'created_at': DateTime.now().toIso8601String(),
        },
      ];
    final realtime = FakeChatRealtimeClient();
    final nav = AppNavigation()..aba = AbaApp.chat;
    await tester.pumpWidget(MaterialApp(home: ChatScreen(api: api, realtime: realtime, cnpj: '123', navigation: nav)));
    await tester.pumpAndSettle();

    expect(api.conversasCriadas, isEmpty);
    final tela = tester.widget<ChatConversationScreen>(find.byType(ChatConversationScreen));
    expect(tela.conversationId, 'c1');
  });

  testWidgets('entra na conversa mais recente quando existem varias', (tester) async {
    final api = FakeChatApi()
      ..conversas = [
        {
          'id': 'antiga',
          'titulo': 'Suporte',
          'status': 'finalizado',
          'mensagens_nao_lidas': 0,
          'ultima_mensagem': 'oi',
          'created_at': '2026-01-01T10:00:00.000Z',
          'ultima_mensagem_em': '2026-01-01T10:00:00.000Z',
        },
        {
          'id': 'recente',
          'titulo': 'Suporte',
          'status': 'aberto',
          'mensagens_nao_lidas': 0,
          'ultima_mensagem': 'oi',
          'created_at': '2026-02-01T10:00:00.000Z',
          'ultima_mensagem_em': '2026-02-01T10:00:00.000Z',
        },
      ];
    final realtime = FakeChatRealtimeClient();
    final nav = AppNavigation()..aba = AbaApp.chat;
    await tester.pumpWidget(MaterialApp(home: ChatScreen(api: api, realtime: realtime, cnpj: '123', navigation: nav)));
    await tester.pumpAndSettle();

    final tela = tester.widget<ChatConversationScreen>(find.byType(ChatConversationScreen));
    expect(tela.conversationId, 'recente');
  });

  testWidgets('voltar da conversa cai no historico (lista de conversas)', (tester) async {
    final api = FakeChatApi()..conversas = [];
    final realtime = FakeChatRealtimeClient();
    final nav = AppNavigation()..aba = AbaApp.chat;
    await tester.pumpWidget(MaterialApp(home: ChatScreen(api: api, realtime: realtime, cnpj: '123', navigation: nav)));
    await tester.pumpAndSettle();

    expect(find.byType(ChatConversationScreen), findsOneWidget);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.byType(ChatListScreen), findsOneWidget);
    expect(find.byType(ChatConversationScreen), findsNothing);
  });

  testWidgets('nao entra em conversa automaticamente quando a aba de chat nao esta ativa (bug do IndexedStack)', (tester) async {
    final api = FakeChatApi()..conversas = [];
    final realtime = FakeChatRealtimeClient();
    final nav = AppNavigation(); // default: AbaApp.relatorios, nunca chat
    await tester.pumpWidget(MaterialApp(home: ChatScreen(api: api, realtime: realtime, cnpj: '123', navigation: nav)));
    await tester.pumpAndSettle();

    expect(api.conversasCriadas, isEmpty);
    expect(find.byType(ChatConversationScreen), findsNothing);
    expect(find.byType(ChatListScreen), findsOneWidget);
  });

  testWidgets('entra na conversa soh depois que o usuario troca pra aba de chat', (tester) async {
    final api = FakeChatApi()..conversas = [];
    final realtime = FakeChatRealtimeClient();
    final nav = AppNavigation();
    await tester.pumpWidget(MaterialApp(home: ChatScreen(api: api, realtime: realtime, cnpj: '123', navigation: nav)));
    await tester.pumpAndSettle();
    expect(api.conversasCriadas, isEmpty);

    nav.irPara(AbaApp.chat);
    await tester.pumpAndSettle();

    expect(api.conversasCriadas, hasLength(1));
    expect(find.byType(ChatConversationScreen), findsOneWidget);
  });
}

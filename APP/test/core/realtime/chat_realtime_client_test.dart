import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/realtime/chat_realtime_client.dart';

void main() {
  test('FakeChatRealtimeClient chama o callback de mensagem quando emitirMensagem é chamado pra conversa certa', () {
    final cliente = FakeChatRealtimeClient();
    Map<String, dynamic>? recebida;
    cliente.ouvirMensagens('conv-1', (linha) => recebida = linha);
    cliente.emitirMensagem('conv-1', {'id': 'm1', 'conteudo': 'oi'});
    expect(recebida, {'id': 'm1', 'conteudo': 'oi'});
  });

  test('FakeChatRealtimeClient nao chama o callback de outra conversa', () {
    final cliente = FakeChatRealtimeClient();
    var chamado = false;
    cliente.ouvirMensagens('conv-1', (_) => chamado = true);
    cliente.emitirMensagem('conv-2', {'id': 'm2'});
    expect(chamado, false);
  });

  test('FakeChatRealtimeClient chama o callback de conversas quando o filtro bate', () {
    final cliente = FakeChatRealtimeClient();
    Map<String, dynamic>? recebida;
    cliente.ouvirConversas('cliente_cnpj', '123', (linha) => recebida = linha);
    cliente.emitirConversa('123', {'id': 'c1', 'titulo': 'Suporte'});
    expect(recebida, {'id': 'c1', 'titulo': 'Suporte'});
  });
}

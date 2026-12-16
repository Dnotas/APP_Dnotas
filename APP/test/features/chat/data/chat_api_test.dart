import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/data/chat_api.dart';

void main() {
  test('FakeChatApi registra a mensagem enviada com tipoConteudo e respondeMensagemId', () async {
    final api = FakeChatApi();
    await api.enviarMensagem(conversaId: 'c1', cnpj: '123', conteudo: 'oi', tipoConteudo: 'audio', respondeMensagemId: 'm0');
    expect(api.enviadas.single.conversaId, 'c1');
    expect(api.enviadas.single.tipoConteudo, 'audio');
    expect(api.enviadas.single.respondeMensagemId, 'm0');
  });
}

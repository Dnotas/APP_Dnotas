import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/features/chat/push/chat_push.dart';

void main() {
  test('push de nova mensagem de chat aponta pra tela de conversa certa', () {
    final destino = destinoDoPushChat({'tipo': 'nova_mensagem_chat', 'conversa_id': 'c1'});
    expect(destino?.conversaId, 'c1');
  });

  test('push de outro tipo nao é tratado aqui', () {
    expect(destinoDoPushChat({'tipo': 'etiqueta_pronta'}), isNull);
  });
}

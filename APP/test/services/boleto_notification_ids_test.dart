import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/services/boleto_notification_ids.dart';

void main() {
  test('id é determinístico e fica na faixa reservada aos boletos', () {
    final a = boletoNotificationId('pay_123_due_5');
    expect(boletoNotificationId('pay_123_due_5'), a);
    expect(a, inInclusiveRange(boletoIdMin, boletoIdMax));
    expect(isBoletoNotificationId(a), isTrue);
  });

  test('chaves diferentes geram ids diferentes', () {
    final ids = {
      for (final k in ['new_pay_1', 'pay_1_due_10', 'pay_1_due_5', 'pay_1_overdue', 'weekly_summary'])
        boletoNotificationId(k)
    };
    expect(ids.length, 5);
  });

  test('ids fixos do NotificationService ficam fora da faixa dos boletos', () {
    for (final id in [1, 2, 3, 4, 999]) {
      expect(isBoletoNotificationId(id), isFalse);
    }
  });

  test('id do push é estável por messageId e fora das faixas reservadas', () {
    final a = pushNotificationId('0:1760000000000000%abc');
    expect(pushNotificationId('0:1760000000000000%abc'), a);
    expect(pushNotificationId('0:1760000000000001%abc'), isNot(a));
    for (final m in ['0:1760000000000000%abc', 'x', 'projects/p/messages/123']) {
      final id = pushNotificationId(m);
      expect(id, inInclusiveRange(pushIdMin, pushIdMax));
      expect(isBoletoNotificationId(id), isFalse);
      expect(id, lessThanOrEqualTo(0x7fffffff)); // int de 32 bits no Android
    }
  });

  test('push sem messageId usa contador: ids seguidos não se repetem', () {
    final ids = {pushNotificationId(null), pushNotificationId(''), pushNotificationId(null)};
    expect(ids.length, 3);
    for (final id in ids) {
      expect(id, inInclusiveRange(pushIdMin, pushIdMax));
      expect(isBoletoNotificationId(id), isFalse);
    }
  });

  test('atualiza a lista persistida sem repetir', () {
    expect(registrarIdBoleto(['10', '20'], 20), ['10', '20']);
    expect(registrarIdBoleto(['10'], 30), ['10', '30']);
    expect(idsBoletoParaCancelar(['10', 'x', '${boletoIdMin + 1}']), [boletoIdMin + 1]);
  });
}

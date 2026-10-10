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

  test('ids do Marketplace/FCM e fixos ficam fora da faixa', () {
    // FCM usa segundos desde a época; NotificationService usa 1..4 e 999
    final agora = DateTime(2026, 10, 9).millisecondsSinceEpoch ~/ 1000;
    for (final id in [1, 2, 3, 4, 999, agora]) {
      expect(isBoletoNotificationId(id), isFalse);
    }
  });

  test('atualiza a lista persistida sem repetir', () {
    expect(registrarIdBoleto(['10', '20'], 20), ['10', '20']);
    expect(registrarIdBoleto(['10'], 30), ['10', '30']);
    expect(idsBoletoParaCancelar(['10', 'x', '${boletoIdMin + 1}']), [boletoIdMin + 1]);
  });
}

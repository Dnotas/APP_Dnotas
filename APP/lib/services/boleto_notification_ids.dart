/// Ids das notificações locais de boletos.
///
/// O plugin de notificações é compartilhado com o Marketplace/FCM, então os
/// boletos usam uma faixa própria de ids e só cancelam os que mostraram.
/// FCM usa segundos desde a época (> 1,7 bi) e o NotificationService usa
/// 1..4 e 999 — ambos fora desta faixa.
const boletoIdMin = 900000000;
const boletoIdMax = 999999999;

/// Id determinístico (FNV-1a 32 bits) para a chave da notificação de boleto.
/// `String.hashCode` não é estável entre execuções, por isso não é usado.
int boletoNotificationId(String chave) {
  var h = 0x811c9dc5;
  for (final c in chave.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return boletoIdMin + h % (boletoIdMax - boletoIdMin + 1);
}

bool isBoletoNotificationId(int id) => id >= boletoIdMin && id <= boletoIdMax;

/// Acrescenta `id` à lista persistida (strings), sem repetir.
List<String> registrarIdBoleto(List<String> atuais, int id) {
  final s = '$id';
  return atuais.contains(s) ? List.of(atuais) : [...atuais, s];
}

/// Ids válidos da faixa de boletos a cancelar, a partir da lista persistida.
List<int> idsBoletoParaCancelar(List<String> persistidos) => persistidos
    .map(int.tryParse)
    .whereType<int>()
    .where(isBoletoNotificationId)
    .toList();

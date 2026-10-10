/// Ids das notificações locais de boletos.
///
/// O plugin de notificações é compartilhado com o Marketplace/FCM, então os
/// boletos usam uma faixa própria de ids e só cancelam os que mostraram.
/// Os pushes em primeiro plano usam [pushIdMin]..[pushIdMax] e o
/// NotificationService usa 1..4 e 999 — ambos fora desta faixa.
const boletoIdMin = 900000000;
const boletoIdMax = 999999999;

/// Faixa das notificações locais criadas a partir de um push em primeiro plano.
const pushIdMin = 1000000;
const pushIdMax = 899999999;

/// FNV-1a 32 bits. `String.hashCode` não é estável entre execuções, por isso não é usado.
int _fnv1a(String chave) {
  var h = 0x811c9dc5;
  for (final c in chave.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Id determinístico para a chave da notificação de boleto.
int boletoNotificationId(String chave) => boletoIdMin + _fnv1a(chave) % (boletoIdMax - boletoIdMin + 1);

int _contadorPush = 0;

/// Id da notificação local de um push: estável por `messageId` (a mesma
/// mensagem entregue duas vezes substitui a anterior, e duas mensagens no mesmo
/// segundo não se sobrepõem). Sem `messageId`, usa um contador da sessão.
int pushNotificationId(String? messageId) {
  const tamanho = pushIdMax - pushIdMin + 1;
  if (messageId == null || messageId.isEmpty) {
    final id = pushIdMin + _contadorPush % tamanho;
    _contadorPush++;
    return id;
  }
  return pushIdMin + _fnv1a(messageId) % tamanho;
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

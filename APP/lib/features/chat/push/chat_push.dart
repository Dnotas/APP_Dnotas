class ChatDestino {
  final String conversaId;
  const ChatDestino({required this.conversaId});
}

ChatDestino? destinoDoPushChat(Map<String, dynamic> data) {
  if (data['tipo'] != 'nova_mensagem_chat') return null;
  final conversaId = data['conversa_id']?.toString();
  return conversaId == null ? null : ChatDestino(conversaId: conversaId);
}

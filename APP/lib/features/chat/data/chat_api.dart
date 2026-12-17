import 'dart:io';

import '../../../services/api_service.dart';

/// Contrato de acesso a dados do chat, testável e independente de HTTP.
///
/// `ApiServiceChatApi` delega para o `ApiService` existente (uso real).
/// `FakeChatApi` é a implementação em memória usada pelos testes (Tasks 9 e 10).
abstract class ChatApi {
  Future<Map<String, dynamic>> criarConversa({
    required String cnpj,
    required String titulo,
    String? descricao,
    String? nomeEmpresa,
  });

  Future<List<dynamic>> buscarConversas(String cnpj);

  Future<List<Map<String, dynamic>>> buscarMensagens(String conversaId);

  Future<Map<String, dynamic>> enviarMensagem({
    required String conversaId,
    required String cnpj,
    required String conteudo,
    File? arquivo,
    String? tipoConteudo,
    String? respondeMensagemId,
  });

  Future<Map<String, dynamic>> marcarComoLida(String conversaId);
}

/// Implementação real, delegando para o `ApiService` já existente.
class ApiServiceChatApi implements ChatApi {
  @override
  Future<Map<String, dynamic>> criarConversa({
    required String cnpj,
    required String titulo,
    String? descricao,
    String? nomeEmpresa,
  }) {
    return ApiService.createConversation(
      cnpj: cnpj,
      title: titulo,
      description: descricao ?? '',
      priority: 'normal',
      nomeEmpresa: nomeEmpresa,
    );
  }

  @override
  Future<List<dynamic>> buscarConversas(String cnpj) {
    return ApiService.getClientConversations(cnpj);
  }

  @override
  Future<List<Map<String, dynamic>>> buscarMensagens(String conversaId) {
    return ApiService.getConversationMessages(conversaId);
  }

  @override
  Future<Map<String, dynamic>> enviarMensagem({
    required String conversaId,
    required String cnpj,
    required String conteudo,
    File? arquivo,
    String? tipoConteudo,
    String? respondeMensagemId,
  }) {
    return ApiService.sendMessage(
      conversationId: conversaId,
      cnpj: cnpj,
      content: conteudo,
      file: arquivo,
      tipoConteudo: tipoConteudo,
      respondeMensagemId: respondeMensagemId,
    );
  }

  @override
  Future<Map<String, dynamic>> marcarComoLida(String conversaId) {
    return ApiService.markMessagesAsRead(conversaId);
  }
}

/// Registro em memória de uma mensagem enviada via `FakeChatApi`.
class MensagemEnviadaFake {
  final String conversaId;
  final String cnpj;
  final String conteudo;
  final File? arquivo;
  final String? tipoConteudo;
  final String? respondeMensagemId;

  MensagemEnviadaFake({
    required this.conversaId,
    required this.cnpj,
    required this.conteudo,
    this.arquivo,
    this.tipoConteudo,
    this.respondeMensagemId,
  });
}

/// Implementação em memória de `ChatApi`, usada em testes (Tasks 9 e 10).
class FakeChatApi implements ChatApi {
  final List<MensagemEnviadaFake> enviadas = [];

  /// Registro em memória de cada chamada de `criarConversa`, pra testes
  /// verificarem o que foi enviado pro backend.
  final List<Map<String, dynamic>> conversasCriadas = [];

  /// Resposta pré-programada pra próxima chamada de `criarConversa`.
  /// Quando nula, usa a resposta padrão com `conversa_id` incremental.
  Map<String, dynamic>? proximaConversaCriada;

  /// Resposta pré-programada para a próxima chamada de `enviarMensagem`.
  /// Quando nula, usa a resposta padrão com `mensagem_id` incremental.
  Map<String, dynamic>? proximaResposta;

  List<dynamic> conversas = [];
  Map<String, List<Map<String, dynamic>>> mensagensPorConversa = {};

  @override
  Future<Map<String, dynamic>> criarConversa({
    required String cnpj,
    required String titulo,
    String? descricao,
    String? nomeEmpresa,
  }) async {
    conversasCriadas.add({'cnpj': cnpj, 'titulo': titulo, 'descricao': descricao, 'nomeEmpresa': nomeEmpresa});

    if (proximaConversaCriada != null) {
      final resposta = proximaConversaCriada!;
      proximaConversaCriada = null;
      return resposta;
    }

    return {
      'success': true,
      'data': {
        'conversa_id': 'nova-${conversasCriadas.length}',
        'cliente_cnpj': cnpj,
        'titulo': titulo,
        'status': 'aberto',
      },
    };
  }

  @override
  Future<List<dynamic>> buscarConversas(String cnpj) async {
    return conversas;
  }

  @override
  Future<List<Map<String, dynamic>>> buscarMensagens(String conversaId) async {
    return mensagensPorConversa[conversaId] ?? [];
  }

  @override
  Future<Map<String, dynamic>> enviarMensagem({
    required String conversaId,
    required String cnpj,
    required String conteudo,
    File? arquivo,
    String? tipoConteudo,
    String? respondeMensagemId,
  }) async {
    enviadas.add(MensagemEnviadaFake(
      conversaId: conversaId,
      cnpj: cnpj,
      conteudo: conteudo,
      arquivo: arquivo,
      tipoConteudo: tipoConteudo,
      respondeMensagemId: respondeMensagemId,
    ));

    if (proximaResposta != null) {
      final resposta = proximaResposta!;
      proximaResposta = null;
      return resposta;
    }

    return {
      'success': true,
      'data': {'mensagem_id': 'fake-${enviadas.length}'},
    };
  }

  @override
  Future<Map<String, dynamic>> marcarComoLida(String conversaId) async {
    return {'success': true};
  }
}

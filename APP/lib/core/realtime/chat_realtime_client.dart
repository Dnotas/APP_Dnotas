import 'package:supabase_flutter/supabase_flutter.dart';

/// Representa uma inscrição ativa de Realtime, usada para encerrar depois.
abstract class ChatInscricao {}

/// Abstração de Realtime (Supabase Postgres Changes) pro chat.
///
/// Permite ouvir inserções de mensagens de uma conversa específica e
/// mudanças em conversas filtradas por uma coluna/valor (ex: cliente_cnpj).
abstract class ChatRealtimeClient {
  ChatInscricao ouvirMensagens(
    String conversaId,
    void Function(Map<String, dynamic> linha) aoInserir,
  );

  ChatInscricao ouvirConversas(
    String filtroColuna,
    String filtroValor,
    void Function(Map<String, dynamic> linha) aoMudar,
  );

  void encerrar(ChatInscricao inscricao);
}

class _SupabaseChatInscricao implements ChatInscricao {
  _SupabaseChatInscricao(this.canal);
  final RealtimeChannel canal;
}

/// Implementação real, usa `Supabase.instance.client` (chave anon).
/// Não testada isoladamente — segue o mesmo padrão de `SecureKeyValueStore`.
/// Validada no device/integração (Tasks 9 e 10).
///
/// Nota: a API de Postgres Changes usada aqui (`channel(...).on(...)`) é a
/// do `realtime_client` 1.4.0 (via `supabase_flutter` 1.10.25, que é a
/// versão realmente instalada neste projeto), e não a API `onPostgresChanges`
/// mais nova do `supabase_flutter` 2.x.
class SupabaseChatRealtimeClient implements ChatRealtimeClient {
  @override
  ChatInscricao ouvirMensagens(
    String conversaId,
    void Function(Map<String, dynamic> linha) aoInserir,
  ) {
    final canal = Supabase.instance.client.channel('chat:$conversaId');
    canal.on(
      RealtimeListenTypes.postgresChanges,
      ChannelFilter(
        event: 'INSERT',
        schema: 'public',
        table: 'chat_messages',
        filter: 'conversa_id=eq.$conversaId',
      ),
      (payload, [ref]) => aoInserir(_registroNovo(payload)),
    );
    canal.subscribe();
    return _SupabaseChatInscricao(canal);
  }

  @override
  ChatInscricao ouvirConversas(
    String filtroColuna,
    String filtroValor,
    void Function(Map<String, dynamic> linha) aoMudar,
  ) {
    final canal =
        Supabase.instance.client.channel('chat:conversas:$filtroColuna:$filtroValor');
    canal.on(
      RealtimeListenTypes.postgresChanges,
      ChannelFilter(
        event: '*',
        schema: 'public',
        table: 'chat_conversations',
        filter: '$filtroColuna=eq.$filtroValor',
      ),
      (payload, [ref]) => aoMudar(_registroNovo(payload)),
    );
    canal.subscribe();
    return _SupabaseChatInscricao(canal);
  }

  @override
  void encerrar(ChatInscricao inscricao) {
    if (inscricao is _SupabaseChatInscricao) {
      Supabase.instance.client.removeChannel(inscricao.canal);
    }
  }

  /// Extrai o registro novo (`new`) do payload entregue pelo callback de
  /// Postgres Changes do `realtime_client`.
  Map<String, dynamic> _registroNovo(dynamic payload) {
    final novo = (payload as Map)['new'];
    return Map<String, dynamic>.from(novo as Map);
  }
}

class _FakeChatInscricao implements ChatInscricao {
  _FakeChatInscricao(this._aoEncerrar);
  final void Function() _aoEncerrar;
}

/// Implementação fake, usada nos testes (Tasks 9 e 10) pra disparar os
/// callbacks manualmente, sem depender do Supabase real.
class FakeChatRealtimeClient implements ChatRealtimeClient {
  final Map<String, List<void Function(Map<String, dynamic> linha)>>
      _callbacksMensagens = {};
  final Map<String, List<void Function(Map<String, dynamic> linha)>>
      _callbacksConversas = {};

  @override
  ChatInscricao ouvirMensagens(
    String conversaId,
    void Function(Map<String, dynamic> linha) aoInserir,
  ) {
    final lista = _callbacksMensagens.putIfAbsent(conversaId, () => []);
    lista.add(aoInserir);
    return _FakeChatInscricao(() => lista.remove(aoInserir));
  }

  @override
  ChatInscricao ouvirConversas(
    String filtroColuna,
    String filtroValor,
    void Function(Map<String, dynamic> linha) aoMudar,
  ) {
    final lista = _callbacksConversas.putIfAbsent(filtroValor, () => []);
    lista.add(aoMudar);
    return _FakeChatInscricao(() => lista.remove(aoMudar));
  }

  @override
  void encerrar(ChatInscricao inscricao) {
    if (inscricao is _FakeChatInscricao) {
      inscricao._aoEncerrar();
    }
  }

  /// Dispara manualmente os callbacks de mensagem registrados pra
  /// [conversaId], simulando um INSERT em `mensagens`.
  void emitirMensagem(String conversaId, Map<String, dynamic> linha) {
    final lista = _callbacksMensagens[conversaId];
    if (lista == null) return;
    for (final callback in List.of(lista)) {
      callback(linha);
    }
  }

  /// Dispara manualmente os callbacks de conversa registrados pra
  /// [filtroValor], simulando uma mudança em `conversas`.
  void emitirConversa(String filtroValor, Map<String, dynamic> linha) {
    final lista = _callbacksConversas[filtroValor];
    if (lista == null) return;
    for (final callback in List.of(lista)) {
      callback(linha);
    }
  }
}

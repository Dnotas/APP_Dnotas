import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/nav/app_navigation.dart';
import '../core/realtime/chat_realtime_client.dart';
import '../features/chat/data/chat_api.dart';
import '../features/chat/ui/chat_conversation_screen.dart';
import '../features/chat/ui/chat_list_screen.dart';
import '../providers/auth_provider.dart';

/// Ponto de entrada da aba de Chat: pula a lista e entra direto na conversa
/// mais recente com a gente (ou cria uma, se não houver nenhuma), pra ficar
/// parecido com o WhatsApp — a lista fica reservada pro histórico, acessível
/// voltando da conversa.
///
/// Esse widget é construído pelo `IndexedStack` do HomeScreen assim que o app
/// abre, mesmo quando a aba selecionada é outra (o IndexedStack constrói
/// todos os filhos de uma vez pra preservar o estado deles) — por isso a
/// entrada automática só pode disparar quando `AppNavigation.aba` realmente
/// for `AbaApp.chat`, nunca incondicionalmente no `initState`.
class ChatScreen extends StatefulWidget {
  final ChatApi? api;
  final ChatRealtimeClient? realtime;
  final String? cnpj;
  final AppNavigation? navigation;

  const ChatScreen({super.key, this.api, this.realtime, this.cnpj, this.navigation});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatApi _api = widget.api ?? ApiServiceChatApi();
  AppNavigation? _nav;
  bool _jaEntrou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_nav == null) {
      _nav = widget.navigation ?? Provider.of<AppNavigation>(context, listen: false);
      _nav!.addListener(_aoNavegarMudar);
      _aoNavegarMudar();
    }
  }

  @override
  void dispose() {
    _nav?.removeListener(_aoNavegarMudar);
    super.dispose();
  }

  void _aoNavegarMudar() {
    if (_nav?.aba == AbaApp.chat) {
      // Microtask em vez de addPostFrameCallback: esse listener pode disparar
      // fora de qualquer frame em andamento (ex: logo que o usuário troca de
      // aba), e nesse caso um postFrameCallback só seria processado no
      // próximo frame que alguma outra coisa viesse a agendar — o que não
      // necessariamente acontece sozinho. Um microtask roda assim que a pilha
      // síncrona atual termina, o que já é seguro pra chamar Navigator.push
      // (não é mais "durante o build").
      Future.microtask(_entrarNaConversaMaisRecente);
    }
  }

  Future<void> _entrarNaConversaMaisRecente() async {
    if (_jaEntrou || !mounted) return;
    _jaEntrou = true;

    final cnpj = widget.cnpj ?? Provider.of<AuthProvider>(context, listen: false).currentCnpj;
    if (cnpj == null) return;

    Map<String, dynamic>? conversa;
    try {
      final conversas = await _api.buscarConversas(cnpj);
      if (conversas.isNotEmpty) {
        final ordenadas = List<dynamic>.from(conversas)
          ..sort((a, b) {
            final dataA = (a as Map)['ultima_mensagem_em'] ?? a['created_at'];
            final dataB = (b as Map)['ultima_mensagem_em'] ?? b['created_at'];
            return DateTime.parse(dataB.toString()).compareTo(DateTime.parse(dataA.toString()));
          });
        conversa = Map<String, dynamic>.from(ordenadas.first as Map);
      } else {
        String? nomeEmpresa;
        if (mounted) {
          try {
            nomeEmpresa = Provider.of<AuthProvider>(context, listen: false).currentCompanyName;
          } catch (_) {}
        }
        final resposta = await _api.criarConversa(cnpj: cnpj, titulo: 'Suporte', nomeEmpresa: nomeEmpresa);
        if (resposta['success'] == true) {
          conversa = Map<String, dynamic>.from(resposta['data'] as Map);
        }
      }
    } catch (_) {
      return;
    }

    if (conversa == null || !mounted) return;
    final dados = conversa;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatConversationScreen(
          conversationId: (dados['id'] ?? dados['conversa_id']).toString(),
          title: dados['titulo']?.toString() ?? 'Suporte',
          status: dados['status']?.toString() ?? 'aberto',
          cnpj: cnpj,
          api: widget.api,
          realtime: widget.realtime,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChatListScreen(api: widget.api, realtime: widget.realtime, cnpj: widget.cnpj);
  }
}

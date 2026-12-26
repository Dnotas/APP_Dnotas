import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/realtime/chat_realtime_client.dart';
import '../../../core/theme/tokens.dart';
import '../../../providers/auth_provider.dart';
import '../data/chat_api.dart';
import 'chat_conversation_screen.dart';

class ChatListScreen extends StatefulWidget {
  final ChatApi? api;
  final ChatRealtimeClient? realtime;
  final String? cnpj;

  const ChatListScreen({super.key, this.api, this.realtime, this.cnpj});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  late final ChatApi _api = widget.api ?? ApiServiceChatApi();
  late final ChatRealtimeClient _realtime = widget.realtime ?? SupabaseChatRealtimeClient();

  ChatInscricao? _inscricao;
  String? _cnpj;
  List<dynamic> _conversations = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _cnpj = widget.cnpj;
    _carregarConversas();
  }

  Future<void> _carregarConversas() async {
    _cnpj ??= Provider.of<AuthProvider>(context, listen: false).currentCnpj;
    final cnpj = _cnpj;
    if (cnpj == null) {
      setState(() {
        _conversations = [];
        _isLoading = false;
      });
      return;
    }

    try {
      final resposta = await _api.buscarConversas(cnpj);
      if (!mounted) return;
      setState(() {
        _conversations = resposta;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _conversations = [];
        _isLoading = false;
      });
    }

    _inscricao ??= _realtime.ouvirConversas('cliente_cnpj', cnpj, _aoMudarConversa);
  }

  void _aoMudarConversa(Map<String, dynamic> linhaRecebida) {
    if (!mounted) return;
    // DELETE no realtime_client 1.x só popula 'old', então 'new' chega
    // como {} (sem 'id') — ignora em vez de inserir uma linha vazia.
    if (linhaRecebida['id'] == null) return;

    // o row cru de `chat_conversations` usa o nome de coluna da tabela
    // (mensagens_nao_lidas_cliente); a tela usa o alias que o RPC de REST
    // (buscar_conversas_cliente) devolve (mensagens_nao_lidas).
    final linha = Map<String, dynamic>.from(linhaRecebida);
    if (linha.containsKey('mensagens_nao_lidas_cliente')) {
      linha['mensagens_nao_lidas'] = linha['mensagens_nao_lidas_cliente'];
    }

    setState(() {
      final index = _conversations.indexWhere((c) => (c as Map)['id'] == linha['id']);
      if (index >= 0) {
        final atual = Map<String, dynamic>.from(_conversations[index] as Map);
        _conversations[index] = {...atual, ...linha};
      } else {
        _conversations = [linha, ..._conversations];
      }
      _conversations.sort((a, b) {
        final dataA = (a as Map)['ultima_mensagem_em'] ?? a['created_at'];
        final dataB = (b as Map)['ultima_mensagem_em'] ?? b['created_at'];
        return DateTime.parse(dataB.toString()).compareTo(DateTime.parse(dataA.toString()));
      });
    });

    // O row cru de `chat_conversations` não tem coluna de texto da última
    // mensagem — só o timestamp muda. Sem isso, a prévia da lista nunca
    // atualizava depois da primeira carga, sempre mostrando a 1ª mensagem.
    _carregarConversas();
  }

  @override
  void dispose() {
    final inscricao = _inscricao;
    if (inscricao != null) _realtime.encerrar(inscricao);
    super.dispose();
  }

  Future<void> _refreshConversations() async {
    await _carregarConversas();
  }

  List<dynamic> get _filteredConversations {
    if (_searchQuery.isEmpty) return _conversations;

    return _conversations.where((conv) {
      return conv['titulo'].toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
          conv['ultima_mensagem'].toString().toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'aberto':
        return 'Aberto';
      case 'em_atendimento':
        return 'Em atendimento';
      case 'aguardando_cliente':
        return 'Aguardando';
      case 'finalizado':
        return 'Finalizado';
      default:
        return status;
    }
  }

  String _formatTime(String timestamp) {
    final date = DateTime.parse(timestamp);
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 0) {
      return '${difference.inDays}d';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m';
    } else {
      return 'agora';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DnColors.bg,
      appBar: AppBar(
        title: const Text('Suporte', style: TextStyle(color: DnColors.textPrimary)),
        backgroundColor: DnColors.chrome,
        elevation: 0,
        iconTheme: const IconThemeData(color: DnColors.textPrimary),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: DnColors.textPrimary),
            onPressed: _refreshConversations,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar conversas...',
                prefixIcon: const Icon(Icons.search, color: DnColors.textSecondary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DnRadius.pill),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: DnColors.surface,
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredConversations.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: _refreshConversations,
                        child: ListView.builder(
                          itemCount: _filteredConversations.length,
                          itemBuilder: (context, index) {
                            final conversation = _filteredConversations[index];
                            return _buildConversationTile(conversation);
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: DnColors.action,
        foregroundColor: DnColors.onAction,
        onPressed: _abrirNovaConversa,
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _abrirNovaConversa() async {
    final cnpj = _cnpj;
    if (cnpj == null) return;

    String? nomeEmpresa;
    try {
      nomeEmpresa = Provider.of<AuthProvider>(context, listen: false).currentCompanyName;
    } catch (_) {}

    try {
      final resposta = await _api.criarConversa(cnpj: cnpj, titulo: 'Suporte', nomeEmpresa: nomeEmpresa);
      if (!mounted) return;

      if (resposta['success'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível iniciar a conversa: ${resposta['error'] ?? 'erro desconhecido'}'),
            backgroundColor: DnColors.danger,
          ),
        );
        return;
      }

      final dados = resposta['data'] as Map<String, dynamic>;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatConversationScreen(
            conversationId: dados['conversa_id'].toString(),
            title: dados['titulo']?.toString() ?? 'Suporte',
            status: dados['status']?.toString() ?? 'aberto',
            cnpj: _cnpj,
            api: widget.api,
            realtime: widget.realtime,
          ),
        ),
      );
      _refreshConversations();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível iniciar a conversa: $e'), backgroundColor: DnColors.danger),
      );
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.chat_bubble_outline, size: 64, color: DnColors.textSecondary),
          const SizedBox(height: 16),
          const Text(
            'Nenhuma conversa ainda',
            style: TextStyle(fontSize: 18, color: DnColors.textSecondary, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          const Text(
            'Toque no botão + para iniciar uma conversa',
            style: TextStyle(color: DnColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildConversationTile(Map<String, dynamic> conversation) {
    final hasUnread = (conversation['mensagens_nao_lidas'] ?? 0) > 0;
    final status = conversation['status'] ?? 'aberto';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: DnColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DnRadius.card),
        side: const BorderSide(color: DnColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: DnColors.action,
              child: Text(
                (conversation['titulo'] ?? 'C').toString().substring(0, 1).toUpperCase(),
                style: const TextStyle(color: DnColors.onAction, fontWeight: FontWeight.bold),
              ),
            ),
            if (hasUnread)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: const BoxDecoration(color: DnColors.danger, shape: BoxShape.circle),
                  child: Center(
                    child: Text(
                      conversation['mensagens_nao_lidas'].toString(),
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                conversation['titulo'] ?? 'Conversa',
                style: TextStyle(
                  fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                  color: DnColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: DnColors.action, borderRadius: BorderRadius.circular(DnRadius.pill)),
              child: Text(
                _getStatusText(status),
                style: const TextStyle(color: DnColors.onAction, fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            if (conversation['atendente_nome'] != null)
              Text(
                'Atendente: ${conversation['atendente_nome']}',
                style: const TextStyle(color: DnColors.textSecondary, fontSize: 12),
              ),
            const SizedBox(height: 4),
            Text(
              conversation['ultima_mensagem'] ?? 'Nenhuma mensagem',
              style: TextStyle(
                color: DnColors.textSecondary,
                fontWeight: hasUnread ? FontWeight.w500 : FontWeight.normal,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: Text(
          _formatTime(conversation['ultima_mensagem_em'] ?? conversation['created_at']),
          style: const TextStyle(color: DnColors.textSecondary, fontSize: 12),
        ),
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatConversationScreen(
                conversationId: conversation['id'],
                title: conversation['titulo'],
                status: status,
                cnpj: _cnpj,
                api: widget.api,
                realtime: widget.realtime,
              ),
            ),
          );

          if (result == true) {
            _refreshConversations();
          }
        },
      ),
    );
  }
}

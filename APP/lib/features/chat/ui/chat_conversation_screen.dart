import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/realtime/chat_realtime_client.dart';
import '../../../core/theme/tokens.dart';
import '../../../providers/auth_provider.dart';
import '../audio/gravador_de_audio.dart';
import '../data/chat_api.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_composer.dart';

class ChatConversationScreen extends StatefulWidget {
  final String conversationId;
  final String title;
  final String status;
  final ChatApi? api;
  final ChatRealtimeClient? realtime;
  final String? cnpj;

  const ChatConversationScreen({
    super.key,
    required this.conversationId,
    required this.title,
    required this.status,
    this.api,
    this.realtime,
    this.cnpj,
  });

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  late final ChatApi _api = widget.api ?? ApiServiceChatApi();
  late final ChatRealtimeClient _realtime = widget.realtime ?? SupabaseChatRealtimeClient();
  final GravadorDeAudio _gravador = RecordGravadorDeAudio();
  final ScrollController _scrollController = ScrollController();

  ChatInscricao? _inscricao;
  ChatInscricao? _inscricaoConversa;
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  Map<String, dynamic>? _respondendoA;
  late String _status = widget.status;

  @override
  void initState() {
    super.initState();
    _carregarMensagens();
    _marcarComoLida();
    _inscricao = _realtime.ouvirMensagens(widget.conversationId, _aoInserirMensagem);
    _inscricaoConversa = _realtime.ouvirConversas('id', widget.conversationId, _aoMudarConversa);
  }

  @override
  void dispose() {
    final inscricao = _inscricao;
    if (inscricao != null) _realtime.encerrar(inscricao);
    final inscricaoConversa = _inscricaoConversa;
    if (inscricaoConversa != null) _realtime.encerrar(inscricaoConversa);
    _scrollController.dispose();
    super.dispose();
  }

  void _aoMudarConversa(Map<String, dynamic> linha) {
    if (!mounted) return;
    final novoStatus = linha['status']?.toString();
    if (novoStatus != null) setState(() => _status = novoStatus);
  }

  Future<void> _carregarMensagens() async {
    try {
      final mensagens = await _api.buscarMensagens(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _messages = mensagens;
        _isLoading = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages = [];
        _isLoading = false;
      });
    }
  }

  Future<void> _marcarComoLida() async {
    try {
      await _api.marcarComoLida(widget.conversationId);
    } catch (_) {}
  }

  void _aoInserirMensagem(Map<String, dynamic> linha) {
    if (!mounted) return;
    final index = _messages.indexWhere((m) => m['id'] == linha['id']);
    if (index != -1) {
      // mesma mensagem reemitida (reconexão) ou o eco real do Realtime
      // chegando depois do eco local otimista — substitui pelos dados reais
      // (ex: arquivo_url relativo do servidor em vez do caminho local).
      setState(() {
        _messages = [
          ..._messages.sublist(0, index),
          linha,
          ..._messages.sublist(index + 1),
        ];
      });
      return;
    }
    setState(() => _messages = [..._messages, linha]);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Map<String, dynamic>? _resolverMensagemRespondida(Map<String, dynamic> mensagem) {
    final id = mensagem['responde_mensagem_id'];
    if (id == null) return null;
    for (final m in _messages) {
      if (m['id'] == id) return m;
    }
    return null;
  }

  Future<void> _enviar({required String conteudo, File? arquivo, String? tipoConteudo}) async {
    final cnpj = widget.cnpj ?? Provider.of<AuthProvider>(context, listen: false).currentCnpj;
    if (cnpj == null) throw Exception('CNPJ não encontrado');

    final respondeMensagemId = _respondendoA?['id']?.toString();
    try {
      final resposta = await _api.enviarMensagem(
        conversaId: widget.conversationId,
        cnpj: cnpj,
        conteudo: conteudo,
        arquivo: arquivo,
        tipoConteudo: tipoConteudo,
        respondeMensagemId: respondeMensagemId,
      );

      if (resposta['success'] != true) {
        throw Exception(resposta['error']?.toString() ?? 'erro desconhecido');
      }

      if (mounted) setState(() => _respondendoA = null);

      final dados = resposta['data'];
      final mensagemId = dados is Map ? dados['mensagem_id'] : null;
      if (mensagemId != null && mounted) {
        _aoInserirMensagem({
          'id': mensagemId,
          'conteudo': conteudo,
          'remetente_tipo': 'cliente',
          'tipo_conteudo': tipoConteudo ?? 'texto',
          'arquivo_url': arquivo?.path,
          'responde_mensagem_id': respondeMensagemId,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao enviar mensagem: $e'), backgroundColor: DnColors.danger),
        );
      }
      rethrow;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'aberto':
        return 'Aberto';
      case 'em_atendimento':
        return 'Em atendimento';
      case 'aguardando_cliente':
        return 'Aguardando resposta';
      case 'finalizado':
        return 'Finalizado';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DnColors.bg,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 16, color: DnColors.textPrimary), overflow: TextOverflow.ellipsis),
            Text(
              _getStatusText(_status),
              style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
            ),
          ],
        ),
        backgroundColor: DnColors.chrome,
        elevation: 0,
        iconTheme: const IconThemeData(color: DnColors.textPrimary),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final mensagem = _messages[index];
                          if (mensagem['remetente_tipo'] == 'sistema') {
                            return _buildSystemMessage(mensagem);
                          }
                          return ChatBubble(
                            mensagem: mensagem,
                            mensagemRespondida: _resolverMensagemRespondida(mensagem),
                            deCliente: mensagem['remetente_tipo'] == 'cliente',
                            aoResponder: () => setState(() => _respondendoA = mensagem),
                          );
                        },
                      ),
          ),
          if (_status == 'finalizado')
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: DnColors.surfaceRaised,
                border: Border(top: BorderSide(color: DnColors.border)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline, color: DnColors.textSecondary, size: 16),
                  SizedBox(width: 8),
                  Text(
                    'Conversa finalizada — envie uma mensagem pra reabrir',
                    style: TextStyle(color: DnColors.textSecondary, fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          ChatComposer(
            gravador: _gravador,
            mensagemRespondida: _respondendoA,
            aoCancelarResposta: () => setState(() => _respondendoA = null),
            aoEnviar: _enviar,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.chat_bubble_outline, size: 64, color: DnColors.textSecondary),
          const SizedBox(height: 16),
          const Text(
            'Nenhuma mensagem ainda',
            style: TextStyle(fontSize: 18, color: DnColors.textSecondary, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          const Text('Envie uma mensagem para iniciar a conversa', style: TextStyle(color: DnColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _buildSystemMessage(Map<String, dynamic> mensagem) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: DnColors.surfaceRaised, borderRadius: BorderRadius.circular(DnRadius.pill)),
          child: Text(
            mensagem['conteudo']?.toString() ?? '',
            style: const TextStyle(color: DnColors.textSecondary, fontSize: 12, fontStyle: FontStyle.italic),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

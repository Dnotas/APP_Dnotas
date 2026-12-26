import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../core/theme/tokens.dart';
import '../widgets/filial_selector.dart';
import '../mixins/update_checker_mixin.dart';
import '../services/update_debug_service.dart';
import 'reports_screen.dart';
import 'chat_screen.dart';
import 'boletos_screen.dart';
import '../core/nav/app_navigation.dart';
import '../features/marketplace/data/marketplace_repository.dart';
import '../features/marketplace/marketplace_dispositivo.dart';
import '../features/marketplace/push/marketplace_push.dart';
import '../features/marketplace/ui/marketplace_screen.dart';
import '../features/chat/push/chat_push.dart';
import '../features/chat/data/chat_api.dart';
import '../features/chat/ui/chat_conversation_screen.dart';
import '../services/notification_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with UpdateCheckerMixin, WidgetsBindingObserver {
  void Function(Map<String, dynamic> data)? _ouvintePush;
  StreamSubscription<String>? _tokenRefresh;
  Timer? _novaTentativa;
  bool _aparelhoRegistrado = false;
  bool _registrando = false;
  bool _saindo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final nav = context.read<AppNavigation>();
      final repo = context.read<MarketplaceRepository>();
      _ouvintePush = (data) {
        final destinoChat = destinoDoPushChat(data);
        if (destinoChat != null) {
          if (!mounted || _saindo) return;
          Navigator.of(context).popUntil((r) => r.isFirst);
          _abrirConversaDoPush(destinoChat, auth);
          return;
        }
        final d = destinoDoPush(data);
        if (d == null || !mounted || _saindo) return;
        // push de CNPJ que não é desta conta: ignora sem mexer na tela
        final cnpj = (d.cnpj ?? '').replaceAll(RegExp(r'\D'), '');
        if (cnpj.isNotEmpty && !auth.todosCnpjs.contains(cnpj)) return;
        // fecha Ajustes, sheets e diálogos para o destino aparecer
        Navigator.of(context).popUntil((r) => r.isFirst);
        aplicarDestino(nav, auth, d);
      };
      NotificationService.onAbrirPayload = _ouvintePush;
      _registrarAparelho(repo, auth, tentarDeNovo: true);
      try {
        _tokenRefresh = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
          // no logout o token é apagado e o FCM pode emitir um novo: não registrar
          if (_saindo) return;
          try {
            await repo.registrarDispositivo(auth.todosCnpjs, token, MarketplaceDispositivo.plataforma);
          } catch (_) {}
          // Sem isso, só o backend do marketplace recebia o token renovado —
          // o do chat (clientes.fcm_token) ficava com o token antigo, inválido,
          // e o push de mensagem nova parava de chegar (achado em produção).
          NotificationService.atualizarToken(token);
          final cnpj = auth.currentCnpj;
          if (cnpj != null) {
            try {
              await NotificationService.registerFCMToken(cnpj);
            } catch (_) {}
          }
        });
      } catch (_) {}
    });
  }

  Future<void> _registrarAparelho(MarketplaceRepository repo, AuthProvider auth, {required bool tentarDeNovo}) async {
    if (_registrando || _aparelhoRegistrado || _saindo) return;
    _registrando = true;
    final bool ok;
    try {
      ok = await MarketplaceDispositivo.registrar(repo, auth.todosCnpjs);
    } finally {
      _registrando = false;
    }
    if (ok) _aparelhoRegistrado = true;
    // iOS: o token pode não existir logo na abertura (APNs ainda registrando).
    if (!ok && tentarDeNovo && mounted) {
      _novaTentativa = Timer(const Duration(seconds: 5), () {
        if (mounted) _registrarAparelho(repo, auth, tentarDeNovo: false);
      });
    }
  }

  /// Navega pra tela de conversa a partir de um push, buscando título/status
  /// reais (o payload do push só traz o id); se a busca falhar, usa valores
  /// de fallback em vez de travar a navegação.
  Future<void> _abrirConversaDoPush(ChatDestino destino, AuthProvider auth) async {
    String title = 'Conversa';
    String status = 'aberto';
    try {
      final cnpj = auth.currentCnpj;
      if (cnpj != null) {
        final conversas = await ApiServiceChatApi().buscarConversas(cnpj);
        final conversa = conversas.firstWhere(
          (c) => c['id'] == destino.conversaId,
          orElse: () => null,
        );
        if (conversa != null) {
          title = conversa['titulo'] ?? title;
          status = conversa['status'] ?? status;
        }
      }
    } catch (_) {}
    if (!mounted || _saindo) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(
          conversationId: destino.conversaId,
          title: title,
          status: status,
          cnpj: auth.currentCnpj,
        ),
      ),
    );
  }

  /// Ao voltar ao app, tenta de novo o registro se ele ainda não deu certo nesta
  /// sessão (iOS: o token do APNs pode chegar depois das primeiras tentativas).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted || _aparelhoRegistrado) return;
    _registrarAparelho(context.read<MarketplaceRepository>(), context.read<AuthProvider>(), tentarDeNovo: false);
  }

  /// O logout começou: nada mais de registrar o aparelho nesta Home.
  void _aoSair() {
    _saindo = true;
    _novaTentativa?.cancel();
    _tokenRefresh?.cancel();
    _tokenRefresh = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tokenRefresh?.cancel();
    _novaTentativa?.cancel();
    if (NotificationService.onAbrirPayload == _ouvintePush) {
      NotificationService.onAbrirPayload = null;
    }
    super.dispose();
  }

  void _abrirAjustes() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Ajustes')),
          body: SettingsScreen(onVerificarAtualizacoes: forceCheckForUpdates, onSair: _aoSair),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final nav = context.watch<AppNavigation>();
    final cnpjAtual = (authProvider.currentCnpj ?? '').replaceAll(RegExp(r'\D'), '');

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    authProvider.currentCompanyName ?? 'DNOTAS',
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, letterSpacing: -0.1),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'CNPJ: ${_formatCnpj(authProvider.currentCnpj ?? '')}',
                    style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Seletor de filiais
          const FilialSelector(),
          // Sino: notas emitidas do Marketplace
          IconButton(
            icon: const Icon(CupertinoIcons.bell, size: 21),
            tooltip: 'Notas emitidas',
            onPressed: () => nav.abrirMarketplace(const MarketplaceDestino(aba: MarketplaceAba.emitidas)),
          ),
          // Avatar: Ajustes
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Semantics(
              button: true,
              label: 'Ajustes',
              child: InkResponse(
                onTap: _abrirAjustes,
                radius: 22,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: DnColors.surfaceRaised,
                  child: Text(
                    _iniciais(authProvider.currentCompanyName ?? 'DNOTAS'),
                    style: const TextStyle(color: DnColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: nav.aba.index,
        children: [
          const ChatScreen(),
          cnpjAtual.isEmpty
              ? const SizedBox.shrink()
              : MarketplaceScreen(
                  cnpj: cnpjAtual,
                  repo: context.read<MarketplaceRepository>(),
                  onFalarComContabilidade: () => nav.irPara(AbaApp.chat),
                  pushEmPrimeiroPlano: NotificationService.pushEmPrimeiroPlano,
                ),
          const ReportsScreen(),
          const BoletosScreen(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: DnColors.border, width: 0.5)),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: nav.aba.index,
          onTap: (i) => nav.irPara(AbaApp.values[i]),
          selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
          items: [
            _item(CupertinoIcons.chat_bubble_2, CupertinoIcons.chat_bubble_2_fill, 'Chat', nav.aba.index == 0),
            _item(CupertinoIcons.bag, CupertinoIcons.bag_fill, 'Marketplace', nav.aba.index == 1),
            _item(CupertinoIcons.doc_text, CupertinoIcons.doc_text_fill, 'Relatórios', nav.aba.index == 2),
            _item(CupertinoIcons.creditcard, CupertinoIcons.creditcard_fill, 'Boletos', nav.aba.index == 3),
          ],
        ),
      ),
    );
  }

  BottomNavigationBarItem _item(IconData outline, IconData filled, String label, bool selecionado) {
    final icone = Icon(
      selecionado ? filled : outline,
      color: selecionado ? DnColors.textPrimary : DnColors.textSecondary,
    );
    return BottomNavigationBarItem(
      icon: selecionado
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(
                color: DnColors.surfaceRaised,
                borderRadius: BorderRadius.circular(14),
              ),
              child: icone,
            )
          : Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: icone),
      label: label,
    );
  }

  static String _iniciais(String nome) {
    final partes = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return 'D';
    final letras = partes.take(2).map((p) => p.characters.first.toUpperCase()).join();
    return letras;
  }

  String _formatCnpj(String cnpj) {
    if (cnpj.length != 14) return cnpj;
    return '${cnpj.substring(0, 2)}.${cnpj.substring(2, 5)}.${cnpj.substring(5, 8)}/${cnpj.substring(8, 12)}-${cnpj.substring(12)}';
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.onVerificarAtualizacoes, this.onSair});

  /// Avisa a Home que o logout começou (ela para de registrar o aparelho).
  final VoidCallback? onSair;

  /// Verificação normal de atualização (vem da Home, que tem o UpdateCheckerMixin).
  final Future<void> Function()? onVerificarAtualizacoes;

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Perfil'),
            subtitle: Text(authProvider.currentUser?.email ?? ''),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Funcionalidade em desenvolvimento'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.notifications),
            title: const Text('Notificações'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Configurações de notificação em desenvolvimento'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.help),
            title: const Text('Ajuda'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Seção de ajuda em desenvolvimento'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info),
            title: const Text('Sobre'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Sobre o App'),
                  content: const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('DNOTAS App'),
                      Text('Versão: 3.0.0'),
                      SizedBox(height: 8),
                      Text('Desenvolvido para facilitar a comunicação entre a empresa e seus clientes.'),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Fechar'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.system_update),
            title: const Text('Verificar Atualizações'),
            subtitle: const Text('Versão atual: 3.0.0'),
            trailing: const Icon(Icons.arrow_forward_ios),
            onTap: () async {
              // Debug: Executar debug completo do sistema de atualização
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Executando debug do sistema de atualização...'),
                  duration: Duration(seconds: 3),
                ),
              );
              
              final debugService = UpdateDebugService();
              final result = await debugService.debugUpdateSystem();
              
              if (context.mounted) {
                // Mostrar resultado do debug
                final hasUpdate = result['has_update'] ?? false;
                final success = result['success'] ?? false;
                
                String message;
                if (!success) {
                  message = 'Erro no debug: ${result['error']}';
                } else if (hasUpdate) {
                  message = 'Atualização disponível! Versão: ${result['remote_version_name']}';
                } else {
                  message = 'Nenhuma atualização disponível. App está atualizado.';
                }
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(message),
                    duration: const Duration(seconds: 5),
                    backgroundColor: hasUpdate ? Colors.orange : Colors.green,
                  ),
                );
                
                // Se tem atualização, forçar verificação normal também
                if (hasUpdate) {
                  await onVerificarAtualizacoes?.call();
                }
              }
            },
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: () async {
            final shouldLogout = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Confirmar Logout'),
                content: const Text('Deseja realmente sair da conta?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancelar'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Sair'),
                  ),
                ],
              ),
            );
            
            if (shouldLogout == true && context.mounted) {
              final navigator = Navigator.of(context);
              final nav = context.read<AppNavigation>();
              final repo = context.read<MarketplaceRepository>();
              onSair?.call();
              // progresso enquanto o aparelho é removido (limitado a ~8 s sem rede)
              showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => const PopScope(
                  canPop: false,
                  child: AlertDialog(
                    content: Row(
                      children: [
                        SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 16),
                        Text('Saindo…'),
                      ],
                    ),
                  ),
                ),
              );
              await MarketplaceDispositivo.remover(repo, authProvider.todosCnpjs);
              NotificationService.esquecerToken();
              await authProvider.signOut();
              NotificationService.limparPendente();
              // A raiz já troca para o login; aqui só fechamos a tela de Ajustes
              // e deixamos a navegação limpa para o próximo login.
              nav.consumirDestino();
              nav.irPara(AbaApp.marketplace);
              navigator.popUntil((r) => r.isFirst);
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('Sair da Conta'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryRed,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
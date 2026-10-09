import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../widgets/filial_selector.dart';
import '../mixins/update_checker_mixin.dart';
import '../services/update_debug_service.dart';
import 'reports_screen.dart';
import 'chat_screen.dart';
import 'boletos_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with UpdateCheckerMixin {
  int _currentIndex = 2; // Inicializar com Reports como tela padrão
  
  final List<Widget> _screens = [
    const ChatScreen(),
    const RequestNFScreen(),
    const ReportsScreen(),
    const BoletosScreen(),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Image.asset(
                'assets/images/logo_dnotas.png',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    authProvider.currentCompanyName ?? 'DNOTAS',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'CNPJ: ${_formatCnpj(authProvider.currentCnpj ?? '')}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Seletor de filiais
          const FilialSelector(),
          const SizedBox(width: 8),
          // Ícone de notificações
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              // TODO: Implementar notificações
            },
          ),
        ],
      ),
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.chat_bubble_outline),
            label: 'Chat',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'Solicitar NF',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.folder_outlined),
            label: 'Relatórios',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet),
            label: 'Boletos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_outlined),
            label: 'Configurações',
          ),
        ],
      ),
    );
  }

  String _formatCnpj(String cnpj) {
    if (cnpj.length != 14) return cnpj;
    return '${cnpj.substring(0, 2)}.${cnpj.substring(2, 5)}.${cnpj.substring(5, 8)}/${cnpj.substring(8, 12)}-${cnpj.substring(12)}';
  }
}

// Telas temporárias - serão implementadas posteriormente

class RequestNFScreen extends StatelessWidget {
  const RequestNFScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text('Solicitar NF', style: TextStyle(fontSize: 24, color: Colors.grey)),
          Text('Em breve...', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}



class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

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
                  final homeState = context.findAncestorStateOfType<_HomeScreenState>();
                  if (homeState != null) {
                    await homeState.forceCheckForUpdates();
                  }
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
            
            if (shouldLogout == true) {
              await authProvider.signOut();
              if (context.mounted) {
                Navigator.pushReplacementNamed(context, '/login');
              }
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
import 'package:flutter/material.dart';
import '../mixins/update_checker_mixin.dart';

/// Exemplo de como usar o UpdateCheckerMixin em uma tela
class HomeScreenExample extends StatefulWidget {
  const HomeScreenExample({Key? key}) : super(key: key);

  @override
  State<HomeScreenExample> createState() => _HomeScreenExampleState();
}

class _HomeScreenExampleState extends State<HomeScreenExample> 
    with UpdateCheckerMixin {

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DNOTAS'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          // Botão para verificar atualizações manualmente (opcional)
          IconButton(
            onPressed: () async {
              await forceCheckForUpdates();
            },
            icon: const Icon(Icons.system_update),
            tooltip: 'Verificar atualizações',
          ),
        ],
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.home,
              size: 100,
              color: Colors.grey,
            ),
            SizedBox(height: 20),
            Text(
              'Bem-vindo ao DNOTAS',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'O app verifica atualizações automaticamente',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Exemplo alternativo usando apenas o service (sem mixin)
class HomeScreenAlternative extends StatefulWidget {
  const HomeScreenAlternative({Key? key}) : super(key: key);

  @override
  State<HomeScreenAlternative> createState() => _HomeScreenAlternativeState();
}

class _HomeScreenAlternativeState extends State<HomeScreenAlternative> {
  
  @override
  void initState() {
    super.initState();
    // Verificar atualizações ao inicializar a tela
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates() async {
    // Implementação manual usando apenas o service
    // (caso não queira usar o mixin)
    
    /* Exemplo:
    try {
      final updateService = UpdateService();
      final updateInfo = await updateService.checkForUpdate();
      
      if (updateInfo != null && mounted) {
        await UpdateDialog.show(context, updateInfo);
      }
    } catch (e) {
      print('Erro ao verificar atualizações: $e');
    }
    */
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DNOTAS - Alternativo'),
      ),
      body: const Center(
        child: Text('Implementação alternativa'),
      ),
    );
  }
}
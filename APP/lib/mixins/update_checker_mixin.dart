import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/update_service.dart';
import '../widgets/update_dialog.dart';

mixin UpdateCheckerMixin<T extends StatefulWidget> on State<T> {
  static const String _lastUpdateCheckKey = 'last_update_check';
  static const String _skipVersionKey = 'skip_version';
  
  /// Verifica atualizações automaticamente quando o widget é inicializado
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdatesIfNeeded();
    });
  }

  /// Verifica atualizações se necessário (não mais que uma vez por dia)
  /// Se estivermos na LoginScreen, sempre verifica para garantir que atualizações sejam vistas imediatamente
  Future<void> _checkForUpdatesIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastCheck = prefs.getInt(_lastUpdateCheckKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      // Verificar se é tela de login para sempre verificar atualizações
      final isLoginScreen = toString().contains('_LoginScreenState');
      
      // Verificar apenas uma vez por dia (86400000 ms = 24 horas), exceto na tela de login
      const dayInMs = 86400000;
      
      if (kDebugMode) {
        print('🔄 UpdateCheckerMixin: Verificando se precisa checar atualizações...');
        print('🔄 É tela de login: $isLoginScreen');
        print('🔄 Última verificação: ${DateTime.fromMillisecondsSinceEpoch(lastCheck)}');
        print('🔄 Agora: ${DateTime.fromMillisecondsSinceEpoch(now)}');
        print('🔄 Diferença: ${now - lastCheck}ms (limite: ${dayInMs}ms)');
        print('🔄 Deve verificar: ${isLoginScreen || now - lastCheck > dayInMs}');
      }
      
      if (isLoginScreen || now - lastCheck > dayInMs) {
        if (kDebugMode) {
          print('🔄 Executando verificação de atualização...');
        }
        await checkForUpdates();
        await prefs.setInt(_lastUpdateCheckKey, now);
      } else {
        if (kDebugMode) {
          print('🔄 Pulando verificação (já verificado recentemente)');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao verificar necessidade de atualização: $e');
      }
    }
  }

  /// Força a verificação de atualização (pode ser chamado manualmente)
  Future<void> checkForUpdates() async {
    try {
      final updateService = UpdateService();
      final updateInfo = await updateService.checkForUpdate();
      
      if (updateInfo != null && mounted) {
        final shouldShow = await _shouldShowUpdate(updateInfo);
        
        if (shouldShow) {
          await UpdateDialog.show(
            context,
            updateInfo,
            onSkip: updateInfo.isRequired ? null : () => _skipVersion(updateInfo.versionNumber),
          );
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao verificar atualizações: $e');
      }
    }
  }

  /// Verifica se deve mostrar a atualização (considerando versões puladas)
  Future<bool> _shouldShowUpdate(UpdateInfo updateInfo) async {
    // Se for obrigatória, sempre mostrar
    if (updateInfo.isRequired) {
      return true;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final skippedVersion = prefs.getInt(_skipVersionKey) ?? 0;
      
      // Se o usuário pulou esta versão, não mostrar novamente
      return updateInfo.versionNumber > skippedVersion;
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao verificar versão pulada: $e');
      }
      return true;
    }
  }

  /// Marca uma versão como pulada pelo usuário
  Future<void> _skipVersion(int versionNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_skipVersionKey, versionNumber);
      
      if (kDebugMode) {
        print('⏭️ Versão $versionNumber pulada pelo usuário');
      }
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao pular versão: $e');
      }
    }
  }

  /// Força a verificação de atualização ignorando o cache de tempo
  Future<void> forceCheckForUpdates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastUpdateCheckKey);
      await checkForUpdates();
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao forçar verificação de atualização: $e');
      }
    }
  }

  /// Limpa o cache de versões puladas (útil para testes)
  Future<void> clearSkippedVersions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_skipVersionKey);
      
      if (kDebugMode) {
        print('🗑️ Cache de versões puladas limpo');
      }
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao limpar versões puladas: $e');
      }
    }
  }
}
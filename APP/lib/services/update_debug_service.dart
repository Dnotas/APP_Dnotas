import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'update_service.dart';

/// Service para debugar o sistema de atualização
class UpdateDebugService {
  static final UpdateDebugService _instance = UpdateDebugService._internal();
  factory UpdateDebugService() => _instance;
  UpdateDebugService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Teste completo do sistema de atualização
  Future<Map<String, dynamic>> debugUpdateSystem() async {
    final result = <String, dynamic>{};
    
    try {
      print('🔍 ===== DEBUG SISTEMA DE ATUALIZAÇÃO =====');
      
      // 1. Verificar informações do app
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      final String platform = Platform.isIOS ? 'ios' : 'android';
      
      result['app_version'] = packageInfo.version;
      result['app_build'] = packageInfo.buildNumber;
      result['platform'] = platform;
      
      print('📱 App Info:');
      print('   - Nome: ${packageInfo.appName}');
      print('   - Versão: ${packageInfo.version}');
      print('   - Build: ${packageInfo.buildNumber}');
      print('   - Plataforma: $platform');
      
      // 2. Converter versão atual para número
      final updateService = UpdateService();
      final currentVersionNumber = _extractVersionNumber(packageInfo.version);
      result['current_version_number'] = currentVersionNumber;
      
      print('📱 Versão atual convertida: $currentVersionNumber');
      
      // 3. Consultar banco de dados
      print('🗄️ Consultando Supabase...');
      final response = await _supabase
          .from('updates')
          .select('*')
          .eq('platform', platform);
      
      result['database_response'] = response;
      print('🗄️ Resposta do banco: $response');
      
      if (response.isNotEmpty) {
        final updateData = response.first;
        final remoteVersion = updateData['version_number'] as int;
        result['remote_version_number'] = remoteVersion;
        result['remote_version_name'] = updateData['version_name'];
        result['is_required'] = updateData['is_required'];
        result['store_url'] = updateData['store_url'];
        
        print('🌐 Dados do servidor:');
        print('   - Versão remota: ${updateData['version_name']} (${remoteVersion})');
        print('   - É obrigatória: ${updateData['is_required']}');
        print('   - URL da loja: ${updateData['store_url']}');
        
        // 4. Comparar versões
        final hasUpdate = remoteVersion > currentVersionNumber;
        result['has_update'] = hasUpdate;
        result['version_comparison'] = {
          'current': currentVersionNumber,
          'remote': remoteVersion,
          'difference': remoteVersion - currentVersionNumber,
        };
        
        print('🔄 Comparação:');
        print('   - Versão atual: $currentVersionNumber');
        print('   - Versão remota: $remoteVersion');
        print('   - Diferença: ${remoteVersion - currentVersionNumber}');
        print('   - Tem atualização: $hasUpdate');
        
        if (hasUpdate) {
          print('✅ ATUALIZAÇÃO DISPONÍVEL!');
        } else {
          print('❌ Nenhuma atualização disponível');
        }
      } else {
        print('❌ Nenhum dado encontrado no banco para a plataforma $platform');
        result['error'] = 'Nenhum dado encontrado no banco';
      }
      
      // 5. Testar sistema completo
      print('🧪 Testando UpdateService...');
      final updateInfo = await updateService.checkForUpdate();
      result['update_service_result'] = updateInfo != null ? {
        'version_name': updateInfo.versionName,
        'version_number': updateInfo.versionNumber,
        'is_required': updateInfo.isRequired,
        'store_url': updateInfo.storeUrl,
        'release_notes': updateInfo.releaseNotes,
      } : null;
      
      if (updateInfo != null) {
        print('✅ UpdateService encontrou atualização: ${updateInfo.versionName}');
      } else {
        print('❌ UpdateService não encontrou atualização');
      }
      
      print('🔍 ===== FIM DEBUG =====');
      result['success'] = true;
      
    } catch (e, stackTrace) {
      print('❌ Erro no debug: $e');
      print('📚 Stack trace: $stackTrace');
      result['error'] = e.toString();
      result['stack_trace'] = stackTrace.toString();
      result['success'] = false;
    }
    
    return result;
  }

  /// Extrai o número da versão (cópia do método privado do UpdateService)
  int _extractVersionNumber(String version) {
    try {
      final parts = version.split('.');
      if (parts.length >= 2) {
        final major = int.parse(parts[0]);
        final minor = int.parse(parts[1]);
        final patch = parts.length > 2 ? int.parse(parts[2]) : 0;
        final result = (major * 1000) + (minor * 100) + patch;
        
        print('🔢 Convertendo versão "$version":');
        print('   - Major: $major');
        print('   - Minor: $minor'); 
        print('   - Patch: $patch');
        print('   - Resultado: $result');
        
        return result;
      }
      return int.parse(parts[0]) * 1000;
    } catch (e) {
      print('❌ Erro ao extrair número da versão: $e');
      return 0;
    }
  }
}
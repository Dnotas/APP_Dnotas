import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final int versionNumber;
  final String versionName;
  final String storeUrl;
  final String? releaseNotes;
  final bool isRequired;

  UpdateInfo({
    required this.versionNumber,
    required this.versionName,
    required this.storeUrl,
    this.releaseNotes,
    required this.isRequired,
  });

  factory UpdateInfo.fromMap(Map<String, dynamic> map) {
    return UpdateInfo(
      versionNumber: map['version_number'] ?? 0,
      versionName: map['version_name'] ?? '',
      storeUrl: map['store_url'] ?? '',
      releaseNotes: map['release_notes'],
      isRequired: map['is_required'] ?? false,
    );
  }
}

class UpdateService {
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Verifica se há uma nova atualização disponível
  Future<UpdateInfo?> checkForUpdate() async {
    try {
      // Obter informações do app atual
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      final int currentVersion = _extractVersionNumber(packageInfo.version);
      
      // Determinar plataforma
      final String platform = Platform.isIOS ? 'ios' : 'android';
      
      if (kDebugMode) {
        print('📱 Verificando atualização...');
        print('📱 Plataforma: $platform');
        print('📱 Versão atual: ${packageInfo.version} (número: $currentVersion)');
      }

      // Consultar versão mais recente no Supabase
      final response = await _supabase
          .from('updates')
          .select('*')
          .eq('platform', platform)
          .single();

      final UpdateInfo latestUpdate = UpdateInfo.fromMap(response);
      
      if (kDebugMode) {
        print('📱 Versão disponível: ${latestUpdate.versionName} (número: ${latestUpdate.versionNumber})');
      }

      // Verificar se a versão remota é maior que a atual
      if (kDebugMode) {
        print('📱 Comparando versões:');
        print('📱 Versão atual (app): $currentVersion');
        print('📱 Versão disponível (servidor): ${latestUpdate.versionNumber}');
        print('📱 Nova atualização? ${latestUpdate.versionNumber > currentVersion}');
      }
      
      if (latestUpdate.versionNumber > currentVersion) {
        if (kDebugMode) {
          print('🆕 Nova atualização disponível!');
          print('🆕 Dados da atualização: ${latestUpdate.versionName}');
          print('🆕 É obrigatória? ${latestUpdate.isRequired}');
        }
        return latestUpdate;
      }

      if (kDebugMode) {
        print('✅ App está atualizado');
      }
      return null;

    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao verificar atualização: $e');
      }
      return null;
    }
  }

  /// Extrai o número da versão (ex: "3.0.1" -> 3001, "3.0.0" -> 3000)
  int _extractVersionNumber(String version) {
    try {
      final parts = version.split('.');
      if (parts.length >= 2) {
        final major = int.parse(parts[0]);
        final minor = int.parse(parts[1]);
        final patch = parts.length > 2 ? int.parse(parts[2]) : 0;
        final result = (major * 1000) + (minor * 100) + patch;
        
        if (kDebugMode) {
          print('📱 Versão "$version" convertida para número: $result');
          print('📱 Major: $major, Minor: $minor, Patch: $patch');
        }
        
        return result;
      }
      return int.parse(parts[0]) * 1000;
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao extrair número da versão: $e');
      }
      return 0;
    }
  }

  /// Abre a loja para baixar a atualização
  Future<bool> openStore(String storeUrl) async {
    try {
      final Uri url = Uri.parse(storeUrl);
      
      if (await canLaunchUrl(url)) {
        await launchUrl(
          url,
          mode: LaunchMode.externalApplication,
        );
        return true;
      }
      return false;
    } catch (e) {
      if (kDebugMode) {
        print('❌ Erro ao abrir loja: $e');
      }
      return false;
    }
  }

  /// Obter informações da versão atual do app
  Future<String> getCurrentVersion() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.version;
  }

  /// Obter nome do app
  Future<String> getAppName() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.appName;
  }
}
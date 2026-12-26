import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/supabase_service.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../services/boleto_notification_service.dart';
import '../services/webhook_service.dart';
import '../config/webhook_config.dart';
import '../models/user_model.dart';
import '../core/storage/key_value_store.dart';
import '../features/marketplace/marketplace_dispositivo.dart';
import '../features/marketplace/data/nfe_market_api.dart';

/// Chave onde a sessão do login direto via NFE_MARKET fica guardada — sem
/// isso, derrubar o app (ou o iOS matar em segundo plano) sempre voltava
/// pro login, mesmo com o CNPJ/senha corretos na última vez.
const _chaveSessaoNfeMarket = 'nfe_market_sessao_principal';

class AuthProvider with ChangeNotifier implements AuthDestino {
  UserModel? _currentUser;
  bool _isLoading = true;
  bool _entrando = false;
  String? _errorMessage;
  String? _authToken;
  Map<String, dynamic>? _selectedFilial;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  // Flag própria do login direto via NFE_MARKET: a raiz do app (main.dart)
  // observa `isLoading` para trocar entre splash/Login/Home, então
  // signInComNfeMarket NÃO pode usar `isLoading` sem derrubar a própria
  // LoginScreen a meio do login (ver Final Review do plano login-nfe-market).
  bool get entrando => _entrando;
  bool get isAuthenticated => _currentUser != null;
  String? get errorMessage => _errorMessage;
  String? get token => _authToken ?? Supabase.instance.client.auth.currentSession?.accessToken;
  Map<String, dynamic>? get selectedFilial => _selectedFilial;
  
  /// Retorna o CNPJ atual (matriz ou filial selecionada)
  @override
  String? get currentCnpj {
    if (_selectedFilial != null) {
      return _selectedFilial!['cnpj'];
    }
    return _currentUser?.cnpj;
  }
  
  /// Retorna o nome da empresa atual (matriz ou filial selecionada)
  String? get currentCompanyName {
    if (_selectedFilial != null) {
      return _selectedFilial!['nome'];
    }
    return _currentUser?.nomeEmpresa;
  }

  AuthProvider({NfeMarketApi? nfeMarketApi, KeyValueStore? sessaoStore})
      : _nfeMarketApi = nfeMarketApi ?? NfeMarketApi(),
        _sessaoStore = sessaoStore ?? SecureKeyValueStore() {
    _initialize();
  }
  final NfeMarketApi _nfeMarketApi;
  final KeyValueStore _sessaoStore;

  Future<void> _initialize() async {
    try {
      print('🔄 Inicializando AuthProvider...');

      // Aguardar um pouco para garantir que Supabase foi inicializado
      await Future.delayed(const Duration(milliseconds: 100));

      // Verificar se há um usuário logado
      if (SupabaseService.isAuthenticated) {
        _currentUser = await SupabaseService.getCurrentUserData();
        print('✅ Usuário recuperado: ${_currentUser?.nomeEmpresa}');
      } else {
        // Sem sessão Supabase: tenta restaurar o login direto via NFE_MARKET
        // (senão, fechar o app ou o iOS matar em segundo plano sempre
        // devolvia pro login, mesmo logo depois de entrar certinho).
        _currentUser = await _restaurarSessaoNfeMarket();
        print(_currentUser != null
            ? '✅ Sessão NFE_MARKET restaurada: ${_currentUser?.nomeEmpresa}'
            : 'ℹ️ Nenhum usuário logado');
      }

      // Reabrir o app com sessão já ativa (sem passar por signIn) nunca
      // registrava o token FCM atual no backend do chat — só o login
      // explícito fazia isso. Deixava clientes.fcm_token desatualizado
      // sempre que o app reabria com um token diferente do último login.
      if (_currentUser?.cnpj != null) {
        NotificationService.registerFCMToken(_currentUser!.cnpj);
      }
    } catch (e) {
      print('❌ Erro ao inicializar AuthProvider: $e');
      _errorMessage = 'Erro ao inicializar: ${e.toString()}';
    } finally {
      _isLoading = false;
      print('✅ AuthProvider inicializado (loading: $_isLoading)');
      notifyListeners();
    }
  }

  Future<UserModel?> _restaurarSessaoNfeMarket() async {
    try {
      final json = await _sessaoStore.read(_chaveSessaoNfeMarket);
      if (json == null) return null;
      final m = Map<String, dynamic>.from(jsonDecode(json) as Map);
      return UserModel(
        id: m['cnpj'] as String,
        cnpj: m['cnpj'] as String,
        nomeEmpresa: m['nomeEmpresa'] as String,
        email: m['email'] as String?,
        filialId: '',
        createdAt: DateTime.now(),
      );
    } catch (_) {
      // sessão guardada corrompida/incompleta: trata como se não houvesse
      return null;
    }
  }

  Future<void> _salvarSessaoNfeMarket(UserModel u) =>
      _sessaoStore.write(_chaveSessaoNfeMarket, jsonEncode({
        'cnpj': u.cnpj,
        'nomeEmpresa': u.nomeEmpresa,
        'email': u.email,
      }));

  Future<bool> signIn({
    required String cnpj,
    required String password,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      // Login direto com Supabase
      final response = await SupabaseService.signInWithCnpjAndPassword(
        cnpj: cnpj,
        password: password,
      );

      if (response != null) {
        print('Tentando criar UserModel com: $response');
        _currentUser = UserModel.fromJson(response);
        print('UserModel criado com sucesso: ${_currentUser?.nomeEmpresa}');
        
        // Registrar token FCM após login bem-sucedido
        if (_currentUser?.cnpj != null) {
          NotificationService.registerFCMToken(_currentUser!.cnpj);
          
          // Inicializar sistema de notificações de boletos
          await _initializeBoletoNotifications(_currentUser!.cnpj);
          
          // Configurar webhooks automaticamente
          await setupWebhooks();
        }
        
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        print('Login falhou - response é null');
        _errorMessage = 'CNPJ ou senha inválidos';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = _getErrorMessage(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Login direto do app, igual ao portal web do NFE_MARKET: CNPJ + senha
  /// (6 primeiros dígitos do CNPJ). Não toca em Supabase/APIS_APP — chat e
  /// financeiro continuam com o login deles de hoje, intocado.
  Future<bool> signInComNfeMarket({required String cnpj, required String senha}) async {
    try {
      _entrando = true;
      _errorMessage = null;
      notifyListeners();
      final resultado = await _nfeMarketApi.loginComEmpresa(cnpj, senha: senha);
      final nome = (resultado.empresa.fantasia?.isNotEmpty ?? false)
          ? resultado.empresa.fantasia!
          : resultado.empresa.razaoSocial;
      _currentUser = UserModel(
        id: resultado.empresa.cnpj,
        cnpj: resultado.empresa.cnpj,
        nomeEmpresa: nome,
        email: resultado.empresa.email,
        filialId: '',
        createdAt: DateTime.now(),
      );
      await _salvarSessaoNfeMarket(_currentUser!);
      _entrando = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _entrando = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUp({
    required String cnpj,
    required String nomeEmpresa,
    required String email,
    required String password,
    required String filialId,
    String? telefone,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final response = await SupabaseService.signUpWithCnpj(
        cnpj: cnpj,
        nomeEmpresa: nomeEmpresa,
        email: email,
        password: password,
        filialId: filialId,
        telefone: telefone,
      );

      if (response != null) {
        _currentUser = UserModel.fromJson(response);
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Erro ao criar conta';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = _getErrorMessage(e);
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    try {
      // Parar monitoramento de boletos
      BoletoNotificationService.stopPeriodicCheck();
      
      await SupabaseService.signOut();
      await _sessaoStore.delete(_chaveSessaoNfeMarket);
      _currentUser = null;
      _selectedFilial = null;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Erro ao fazer logout: ${e.toString()}';
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _getErrorMessage(dynamic error) {
    return 'Erro: ${error.toString()}';
  }

  /// Inicializar notificações de boletos após login
  Future<void> _initializeBoletoNotifications(String userCnpj) async {
    try {
      // Inicializar serviço de notificações de boletos
      await BoletoNotificationService.initialize();
      
      // Iniciar monitoramento periódico
      BoletoNotificationService.startPeriodicCheck(userCnpj);
      
      // Fazer verificação inicial
      await BoletoNotificationService.manualCheck(userCnpj);
      
      print('✅ Sistema de notificações de boletos inicializado para $userCnpj');
    } catch (e) {
      print('❌ Erro ao inicializar notificações de boletos: $e');
    }
  }

  /// Verificar manualmente boletos (para pull-to-refresh)
  Future<void> checkBoletos() async {
    if (_currentUser?.cnpj != null) {
      await BoletoNotificationService.manualCheck(_currentUser!.cnpj);
    }
  }

  /// Limpar notificações antigas
  Future<void> clearOldNotifications() async {
    await BoletoNotificationService.clearOldNotifications();
  }

  /// Configurar webhooks automaticamente
  Future<void> setupWebhooks() async {
    if (_currentUser?.cnpj != null) {
      try {
        final webhookUrl = WebhookConfig.webhookUrl;
        
        // Determinar tipo de documento
        final cleanCnpj = _currentUser!.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
        final isCpf = cleanCnpj.length == 11;
        
        // Só configurar webhook em produção ou se explicitamente solicitado
        if (WebhookConfig.isProd || WebhookConfig.isDev) {
          bool success;
          if (isCpf) {
            success = await WebhookService.setupCpfWebhook(webhookUrl);
          } else {
            success = await WebhookService.setupCnpjWebhook(webhookUrl);
          }
          
          if (success) {
            print('✅ Webhook configurado com sucesso para ${isCpf ? 'CPF' : 'CNPJ'}');
          } else {
            print('❌ Falha ao configurar webhook para ${isCpf ? 'CPF' : 'CNPJ'}');
          }
        } else {
          print('⚠️ Webhook não configurado - ambiente de desenvolvimento');
        }
      } catch (e) {
        print('❌ Erro ao configurar webhook: $e');
      }
    }
  }

  /// Listar webhooks existentes
  Future<List<Map<String, dynamic>>> getExistingWebhooks() async {
    if (_currentUser?.cnpj != null) {
      final cleanCnpj = _currentUser!.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
      final documentType = cleanCnpj.length == 11 ? 'cpf' : 'cnpj';
      
      return await WebhookService.listWebhooks(documentType);
    }
    
    return [];
  }

  /// Remover webhooks existentes
  Future<bool> removeWebhook(String webhookId) async {
    if (_currentUser?.cnpj != null) {
      final cleanCnpj = _currentUser!.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
      final documentType = cleanCnpj.length == 11 ? 'cpf' : 'cnpj';
      
      return await WebhookService.deleteWebhook(webhookId, documentType);
    }
    
    return false;
  }

  /// Selecionar filial ativa (null = matriz)
  void selectFilial(Map<String, dynamic>? filial) {
    _selectedFilial = filial;
    notifyListeners();
    
    // Reinicializar notificações de boletos com o novo CNPJ
    if (currentCnpj != null) {
      _initializeBoletoNotifications(currentCnpj!);
    }
  }

  /// Resetar seleção para matriz
  void selectMatriz() {
    selectFilial(null);
  }

  static String _digitos(String v) => v.replaceAll(RegExp(r'\D'), '');

  /// CNPJs (só dígitos) da matriz e de todas as filiais do cliente, sem repetir.
  @override
  List<String> get todosCnpjs {
    final u = _currentUser;
    if (u == null) return const [];
    final lista = <String>[u.cnpj, ...?u.filiais?.map((f) => '${f['cnpj'] ?? ''}')]
        .map(_digitos)
        .where((c) => c.isNotEmpty);
    return lista.toSet().toList();
  }

  /// Seleciona a matriz ou a filial com esse CNPJ; CNPJ desconhecido é ignorado.
  @override
  void selecionarPorCnpj(String cnpj) {
    final u = _currentUser;
    if (u == null) return;
    final alvo = _digitos(cnpj);
    if (alvo.isEmpty) return;
    if (alvo == _digitos(u.cnpj)) return selectFilial(null);
    for (final f in u.filiais ?? const <Map<String, dynamic>>[]) {
      if (_digitos('${f['cnpj'] ?? ''}') == alvo) return selectFilial(f);
    }
  }
}
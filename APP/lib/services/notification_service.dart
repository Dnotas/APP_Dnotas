import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:http/http.dart' as http;
import '../firebase_options.dart';
import 'boleto_notification_ids.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  static FirebaseMessaging? _firebaseMessaging;
  static String? _fcmToken;

  /// Instância única do plugin, inicializada só aqui (com o handler de toque).
  static FlutterLocalNotificationsPlugin get plugin => _notificationsPlugin;

  static const _canalId = 'dnotas_notifications';
  static const _canalNome = 'Notificações DNOTAS';

  // ---- ponte de navegação: toque numa notificação -> app ---------------------

  static void Function(Map<String, dynamic> data)? _onAbrirPayload;
  static Map<String, dynamic>? _payloadPendente;

  /// Chamado com o `data` do push quando o usuário toca numa notificação.
  /// Se o toque chegar antes de haver ouvinte (app aberto pelo push), o payload
  /// fica guardado e é entregue assim que o ouvinte for definido.
  static set onAbrirPayload(void Function(Map<String, dynamic> data)? fn) {
    _onAbrirPayload = fn;
    final p = _payloadPendente;
    if (fn != null && p != null) {
      _payloadPendente = null;
      fn(p);
    }
  }

  static void Function(Map<String, dynamic> data)? get onAbrirPayload => _onAbrirPayload;

  static Map<String, dynamic>? get payloadPendente => _payloadPendente;

  /// Descarta um toque ainda não entregue (ex.: no logout).
  static void limparPendente() => _payloadPendente = null;

  static void _entregar(Map<String, dynamic> data) {
    final fn = _onAbrirPayload;
    if (fn == null) {
      _payloadPendente = data;
    } else {
      fn(data);
    }
  }

  // ---- push recebido com o app em primeiro plano ------------------------------

  static final StreamController<Map<String, dynamic>> _emPrimeiroPlano =
      StreamController<Map<String, dynamic>>.broadcast();

  /// `data` de cada push recebido com o app aberto (para recarregar a tela visível).
  static Stream<Map<String, dynamic>> get pushEmPrimeiroPlano => _emPrimeiroPlano.stream;

  /// Esquece o token FCM em memória (logout); o próximo login busca um novo.
  static void esquecerToken() => _fcmToken = null;

  /// Atualiza o token em cache quando o FCM o renova (`onTokenRefresh`).
  /// Sem isso, uma chamada a [registerFCMToken] depois da renovação
  /// reenviaria o token antigo (só busca um novo via `getToken()` quando
  /// o campo em cache está nulo), deixando `clientes.fcm_token` desatualizado
  /// no backend do chat — o próprio Firebase rejeita esse token depois
  /// ("registration token is not a valid FCM registration token").
  static void atualizarToken(String token) => _fcmToken = token;

  static void _log(String msg) {
    if (kDebugMode) debugPrint(msg);
  }

  // ---- inicialização ---------------------------------------------------------

  static Future<void> initialize() async {
    if (kIsWeb) return;

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // A permissão é pedida uma única vez, pelo FCM (iOS e Android 13+).
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Canal de alta importância (Android 8+) antes de qualquer notificação.
    const canal = AndroidNotificationChannel(
      _canalId,
      _canalNome,
      description: 'Pedidos, etiquetas e mensagens',
      importance: Importance.high,
    );
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(canal);

    // App aberto por toque numa notificação local (app estava fechado).
    try {
      final lancamento = await _notificationsPlugin.getNotificationAppLaunchDetails();
      final resposta = lancamento?.notificationResponse;
      if (lancamento?.didNotificationLaunchApp == true && resposta != null) {
        _onNotificationTapped(resposta);
      }
    } catch (_) {}

    try {
      _firebaseMessaging = FirebaseMessaging.instance;
      await _initializeFCM();
    } catch (e) {
      _log('Erro ao inicializar FCM: $e');
    }
  }

  static void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is Map) _entregar(Map<String, dynamic>.from(data));
    } catch (_) {
      // payload antigo em texto puro ('chat', 'reports'...): nada a abrir
    }
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      _canalId,
      _canalNome,
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _notificationsPlugin.show(
      id,
      title,
      body,
      platformChannelSpecifics,
      payload: payload,
    );
  }

  // Notificação de nova mensagem
  static Future<void> showNewMessageNotification({
    required String senderName,
    required String message,
  }) async {
    await showNotification(
      id: 1,
      title: 'Nova mensagem de $senderName',
      body: message,
      payload: 'chat',
    );
  }

  // Notificação de boleto vencendo
  static Future<void> showBoletoExpiringNotification({
    required String boletoNumber,
    required double amount,
    required int daysToExpire,
  }) async {
    await showNotification(
      id: 2,
      title: 'Boleto vencendo em $daysToExpire dias',
      body: 'Boleto $boletoNumber - R\$ ${amount.toStringAsFixed(2).replaceAll('.', ',')}',
      payload: 'financial',
    );
  }

  // Notificação de relatório disponível
  static Future<void> showReportAvailableNotification({
    required String reportType,
  }) async {
    await showNotification(
      id: 3,
      title: 'Novo relatório disponível',
      body: '$reportType está pronto para download',
      payload: 'reports',
    );
  }

  // Notificação de NF-e processada
  static Future<void> showNFeProcessedNotification({
    required String nfeNumber,
    required String status,
  }) async {
    await showNotification(
      id: 4,
      title: 'NF-e $status',
      body: 'NF-e $nfeNumber foi $status com sucesso',
      payload: 'nfe',
    );
  }

  // Cancelar notificação específica
  static Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }

  // Cancelar todas as notificações
  static Future<void> cancelAllNotifications() async {
    await _notificationsPlugin.cancelAll();
  }

  // Verificar se notificações estão habilitadas
  static Future<bool> areNotificationsEnabled() async {
    if (kIsWeb) return false; // Web não suporta notificações locais

    if (Platform.isAndroid) {
      final bool? enabled = await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.areNotificationsEnabled();
      return enabled ?? false;
    }
    return true; // iOS sempre retorna true se permissão foi concedida
  }

  // Abrir configurações de notificação
  static Future<void> openNotificationSettings() async {
    if (kIsWeb) return; // Web não suporta

    if (Platform.isAndroid) {
      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              _canalId,
              _canalNome,
              description: 'Pedidos, etiquetas e mensagens',
              importance: Importance.high,
            ),
          );
    }
  }

  // ===============================
  // FIREBASE CLOUD MESSAGING (FCM)
  // ===============================

  static Future<void> _initializeFCM() async {
    try {
      // iOS e Android 13+ (POST_NOTIFICATIONS) pedem permissão aqui.
      final settings = await _firebaseMessaging!.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      _log('Permissão de notificações: ${settings.authorizationStatus}');

      // iOS em primeiro plano: o próprio sistema mostra a notificação.
      await _firebaseMessaging!.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      _log('Erro ao pedir permissão de notificações: $e');
    }

    // Mesmo sem permissão, os toques/aberturas continuam funcionando.
    _setupFCMHandlers();

    try {
      // Pode vir nulo (ex.: simulador sem APNs): então apenas não registra.
      _fcmToken = await _firebaseMessaging!.getToken();
    } catch (e) {
      _log('Token FCM indisponível: $e');
    }
  }

  static bool _handlersConfigurados = false;

  static void _setupFCMHandlers() {
    if (_handlersConfigurados) return;
    _handlersConfigurados = true;

    // Primeiro plano: no Android mostramos uma notificação local; no iOS o
    // sistema já apresenta (setForegroundNotificationPresentationOptions).
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _emPrimeiroPlano.add(Map<String, dynamic>.from(message.data));
      final notification = message.notification;
      if (notification == null || !Platform.isAndroid) return;
      showNotification(
        id: pushNotificationId(message.messageId),
        title: notification.title ?? 'DNOTAS',
        body: notification.body ?? 'Nova notificação',
        payload: jsonEncode(message.data),
      );
    });

    // App em segundo plano aberto pelo toque.
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleFCMNavigation(message.data);
    });

    // App fechado aberto pelo toque.
    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) _handleFCMNavigation(message.data);
    }).catchError((_) {});
  }

  static void _handleFCMNavigation(Map<String, dynamic> data) {
    _entregar(data);
  }

  // Registrar token FCM no backend
  static Future<void> registerFCMToken(String cnpj) async {
    if (_fcmToken == null) {
      // token esquecido no logout (ou ainda não obtido): busca de novo
      try {
        _fcmToken = await _firebaseMessaging?.getToken();
      } catch (e) {
        _log('Token FCM indisponível: $e');
      }
    }
    if (_fcmToken == null) {
      _log('Token FCM não disponível');
      return;
    }

    try {
      const String apiUrl = 'https://api.dnotas.com.br:9999/api/fcm/register';

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'cnpj': cnpj,
          'fcm_token': _fcmToken,
          'platform': Platform.isAndroid ? 'android' : 'ios',
        }),
      );

      if (response.statusCode != 200) {
        _log('Erro ao registrar token FCM: ${response.statusCode}');
      }
    } catch (e) {
      _log('Erro ao registrar token FCM: $e');
    }
  }

  // Obter token FCM
  static String? get fcmToken => _fcmToken;

  // Notificação específica para relatório pronto
  static Future<void> showReportReadyNotification({
    required String reportId,
    required String period,
  }) async {
    await showNotification(
      id: 999, // ID específico para relatórios
      title: '📊 Relatório Pronto!',
      body: 'Seu relatório de vendas ($period) está disponível para visualização.',
      payload: jsonEncode({
        'tipo': 'relatorio_pronto',
        'relatorio_id': reportId,
        'screen': 'reports'
      }),
    );
  }
}

// Handler para mensagens em background (deve ser função top-level)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Esse isolate roda no mesmo processo nativo do app: se o app já tiver
  // sido lançado (ou estiver sendo lançado ao mesmo tempo), o app
  // "[DEFAULT]" já existe e chamar initializeApp de novo lança
  // [core/duplicate-app] — o que já aconteceu e derrubava a inicialização
  // do Supabase em main.dart por estarem no mesmo bloco try/catch.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
}

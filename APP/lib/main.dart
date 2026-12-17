import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/supabase_service.dart';
import 'services/notification_service.dart';
import 'services/boleto_notification_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'utils/app_theme.dart';
import 'firebase_options.dart';
import 'core/nav/app_navigation.dart';
import 'core/storage/key_value_store.dart';
import 'features/marketplace/data/marketplace_repository.dart';
import 'features/marketplace/data/marketplace_session.dart';
import 'features/marketplace/data/nfe_market_api.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Firebase e Supabase são independentes: uma falha num não pode impedir o
  // outro de inicializar (já aconteceu de um erro no Firebase, ex:
  // [core/duplicate-app], abortar o bloco antes de chegar no Supabase,
  // deixando o app inteiro sem Supabase — e por tabela, sem Realtime do chat
  // nem busca de chaves Asaas — silenciosamente).
  try {
    // O handler de push em background (notification_service.dart) roda num
    // isolate que compartilha o mesmo processo nativo e pode já ter
    // inicializado o Firebase antes desse main() rodar — por isso o guard.
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    print('✅ Firebase inicializado');
  } catch (e) {
    print('❌ Erro na inicialização do Firebase: $e');
    // Continue mesmo com erro: o app funciona sem notificações push.
  }

  try {
    await SupabaseService.initialize();
    print('✅ Supabase inicializado');
  } catch (e) {
    print('❌ Erro na inicialização do Supabase: $e');
    // Continue mesmo com erro: as telas que dependem do Supabase mostram
    // seus próprios erros em vez de travar o app inteiro.
  }
  
  runApp(const DNotasApp());
}

class DNotasApp extends StatefulWidget {
  const DNotasApp({super.key});

  @override
  State<DNotasApp> createState() => _DNotasAppState();
}

class _DNotasAppState extends State<DNotasApp> {
  // Criado uma única vez: o build pode rodar várias vezes (troca de tema etc.).
  late final Future<void> _inicializacao = _initializeApp();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AppNavigation()),
        Provider(create: (_) => MarketplaceRepository(MarketplaceSession(NfeMarketApi(), SecureKeyValueStore()))),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'DNOTAS',
            theme: AppTheme.darkTheme,
            debugShowCheckedModeBanner: false,
            home: FutureBuilder(
              future: _inicializacao,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Scaffold(
                    backgroundColor: Colors.black,
                    body: Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  );
                }
                
                return Consumer<AuthProvider>(
                  builder: (context, authProvider, child) {
                    if (authProvider.isLoading) {
                      return const Scaffold(
                        backgroundColor: Colors.black,
                        body: Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                      );
                    }
                    
                    return authProvider.isAuthenticated 
                        ? const HomeScreen() 
                        : const LoginScreen();
                  },
                );
              },
            ),
            routes: {
              '/login': (context) => const LoginScreen(),
              '/home': (context) => const HomeScreen(),
            },
          );
        },
      ),
    );
  }
}

Future<void> _initializeApp() async {
  try {
    print('🚀 Iniciando serviços secundários...');
    
    // Aguardar um pouco para garantir que o Firebase foi totalmente inicializado
    await Future.delayed(const Duration(milliseconds: 500));
    
    // Inicializar serviços de forma mais robusta e independente
    final futures = <Future>[];
    
    // NotificationService
    futures.add(
      NotificationService.initialize().catchError((e) {
        print('⚠️ Erro na inicialização de notificações: $e');
        return null;
      }).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          print('⏰ Timeout na inicialização de notificações - continuando sem elas');
          return null;
        },
      )
    );
    
    // BoletoNotificationService
    futures.add(
      BoletoNotificationService.initialize().catchError((e) {
        print('⚠️ Erro na inicialização de notificações de boletos: $e');
        return null;
      }).timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          print('⏰ Timeout na inicialização de notificações de boletos - continuando sem elas');
          return null;
        },
      )
    );
    
    // Executar todas as inicializações em paralelo
    await Future.wait(futures);
    
    print('✅ Serviços secundários inicializados');
  } catch (e) {
    print('❌ Erro geral na inicialização de serviços: $e');
    // App continua funcionando mesmo com erros de inicialização
  }
}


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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    // Inicializar Firebase primeiro
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    
    // Inicializar Supabase
    await SupabaseService.initialize();
    
    print('✅ Inicialização completa');
  } catch (e) {
    print('❌ Erro na inicialização: $e');
    // Continue mesmo com erros de inicialização
  }
  
  runApp(const DNotasApp());
}

class DNotasApp extends StatelessWidget {
  const DNotasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, child) {
          return MaterialApp(
            title: 'DNOTAS',
            theme: AppTheme.darkTheme,
            debugShowCheckedModeBanner: false,
            home: FutureBuilder(
              future: _initializeApp(),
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


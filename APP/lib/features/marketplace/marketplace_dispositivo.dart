import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../core/nav/app_navigation.dart';
import 'data/marketplace_repository.dart';

/// O que a navegação por push precisa saber da sessão do cliente.
/// Separado do `AuthProvider` para os testes não dependerem do Supabase.
abstract class AuthDestino {
  String? get currentCnpj;
  List<String> get todosCnpjs;
  void selecionarPorCnpj(String cnpj);
}

String _digitos(String v) => v.replaceAll(RegExp(r'\D'), '');

/// Abre o destino do push; se ele for de outra filial do cliente, troca a filial antes.
void aplicarDestino(AppNavigation nav, AuthDestino auth, MarketplaceDestino d) {
  final alvo = d.cnpj == null ? '' : _digitos(d.cnpj!);
  final atual = _digitos(auth.currentCnpj ?? '');
  if (alvo.isNotEmpty && alvo != atual && auth.todosCnpjs.map(_digitos).contains(alvo)) {
    auth.selecionarPorCnpj(alvo);
  }
  nav.abrirMarketplace(d);
}

class MarketplaceDispositivo {
  static String get plataforma => Platform.isIOS ? 'ios' : 'android';

  /// Registra o token FCM em cada CNPJ. Devolve `false` se o token não estava
  /// disponível (ex.: iOS antes do APNs responder: `apns-token-not-set`).
  static Future<bool> registrar(MarketplaceRepository repo, List<String> cnpjs) async {
    final String? token;
    try {
      token = await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return false;
    }
    if (token == null) return false;
    try {
      await repo.registrarDispositivo(cnpjs, token, plataforma);
    } catch (_) {}
    return true;
  }

  static Future<void> remover(MarketplaceRepository repo, List<String> cnpjs) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await repo.removerDispositivo(cnpjs, token);
    } catch (_) {}
    try {
      await repo.sair(cnpjs);
    } catch (_) {}
  }
}

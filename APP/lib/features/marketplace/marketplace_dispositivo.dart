import 'dart:async';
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
/// Push de um CNPJ que não é desta conta (ex.: de quem usou o aparelho antes) é
/// descartado. Devolve `false` nesse caso.
bool aplicarDestino(AppNavigation nav, AuthDestino auth, MarketplaceDestino d) {
  final alvo = d.cnpj == null ? '' : _digitos(d.cnpj!);
  if (alvo.isNotEmpty) {
    if (!auth.todosCnpjs.map(_digitos).contains(alvo)) return false;
    if (alvo != _digitos(auth.currentCnpj ?? '')) auth.selecionarPorCnpj(alvo);
  }
  nav.abrirMarketplace(d);
  return true;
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

  /// Logout: tira o aparelho de cada CNPJ, invalida o token FCM (para nenhum
  /// push antigo chegar) e esquece as sessões do NFE_MARKET. A parte de rede
  /// tem um limite total, para o logout nunca ficar preso sem internet.
  static Future<void> remover(
    MarketplaceRepository repo,
    List<String> cnpjs, {
    Duration limite = const Duration(seconds: 8),
    Future<String?> Function()? obterToken,
    Future<void> Function()? apagarToken,
  }) async {
    final obter = obterToken ?? () => FirebaseMessaging.instance.getToken();
    final apagar = apagarToken ?? () => FirebaseMessaging.instance.deleteToken();
    // A maior parte do prazo vai para avisar o servidor; o resto fica reservado
    // para apagar o token, que é o que garante o silêncio mesmo se o aviso falhar.
    final paraServidor = limite * 0.75;
    try {
      await () async {
        final token = await obter();
        if (token != null) await repo.removerDispositivo(cnpjs, token);
      }()
          .timeout(paraServidor);
    } catch (_) {
      // sem rede ou servidor lento: segue com o logout local
    }
    try {
      await apagar().timeout(limite - paraServidor);
    } catch (_) {}
    try {
      await repo.sair(cnpjs);
    } catch (_) {}
  }
}

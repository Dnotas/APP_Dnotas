import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/nav/app_navigation.dart';
import 'package:dnotas_app/features/marketplace/marketplace_dispositivo.dart';

class AuthFake implements AuthDestino {
  AuthFake(this.currentCnpj, this.todosCnpjs);
  @override
  String? currentCnpj;
  @override
  final List<String> todosCnpjs;
  final trocas = <String>[];
  @override
  void selecionarPorCnpj(String cnpj) {
    trocas.add(cnpj);
    currentCnpj = cnpj;
  }
}

void main() {
  test('push de outra filial troca a filial antes de abrir', () {
    final nav = AppNavigation()..aba = AbaApp.chat;
    final auth = AuthFake('11111111000111', ['11111111000111', '22222222000122']);
    aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 9, acao: AcaoNota.downloads, cnpj: '22222222000122'));
    expect(auth.trocas, ['22222222000122']);
    expect(nav.aba, AbaApp.marketplace);
    expect(nav.destinoPendente!.idNfe, 9);
  });

  test('CNPJ desconhecido não troca filial mas abre a aba', () {
    final nav = AppNavigation();
    final auth = AuthFake('11111111000111', ['11111111000111']);
    aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: '99999999000199'));
    expect(auth.trocas, isEmpty);
    expect(nav.destinoPendente, isNotNull);
  });

  test('mesmo CNPJ com máscara não troca filial', () {
    final nav = AppNavigation();
    final auth = AuthFake('11.111.111/0001-11', ['11111111000111']);
    aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: '11111111000111'));
    expect(auth.trocas, isEmpty);
    expect(nav.aba, AbaApp.marketplace);
  });
}

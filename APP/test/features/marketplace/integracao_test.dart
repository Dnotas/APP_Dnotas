import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/core/storage/key_value_store.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_repository.dart';
import 'package:dnotas_app/features/marketplace/data/marketplace_session.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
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

class _RepoLogout extends MarketplaceRepository {
  _RepoLogout({this.travar = false}) : super(MarketplaceSession(NfeMarketApi(), MemoryKeyValueStore()));
  final bool travar;
  final eventos = <String>[];

  @override
  Future<void> removerDispositivo(List<String> cnpjs, String fcmToken) {
    eventos.add('remover:$fcmToken');
    return travar ? Completer<void>().future : Future.value();
  }

  @override
  Future<void> sair(List<String> cnpjs) async => eventos.add('sair');
}

void main() {
  test('logout remove o aparelho, apaga o token FCM e esquece as sessões', () async {
    final repo = _RepoLogout();
    await MarketplaceDispositivo.remover(repo, ['1'],
        obterToken: () async => 'tok', apagarToken: () async => repo.eventos.add('apagar'));
    expect(repo.eventos, ['remover:tok', 'apagar', 'sair']);
  });

  test('logout sem token ou com falha ao apagar ainda esquece as sessões', () async {
    final repo = _RepoLogout();
    await MarketplaceDispositivo.remover(repo, ['1'],
        obterToken: () async => throw Exception('apns-token-not-set'),
        apagarToken: () async => throw Exception('sem rede'));
    expect(repo.eventos, ['sair']);
  });

  test('logout não fica preso: servidor e FCM travados respeitam o limite total', () {
    fakeAsync((async) {
      final repo = _RepoLogout(travar: true);
      var terminou = false;
      var tentouApagar = false;
      MarketplaceDispositivo.remover(repo, ['1'], obterToken: () async => 'tok', apagarToken: () {
        tentouApagar = true;
        return Completer<void>().future;
      }).then((_) => terminou = true);
      async.elapse(const Duration(seconds: 7));
      expect(tentouApagar, isTrue); // o token é apagado mesmo com o servidor mudo
      expect(terminou, isFalse);
      async.elapse(const Duration(seconds: 1, milliseconds: 100));
      expect(terminou, isTrue);
      expect(repo.eventos, ['remover:tok', 'sair']);
    });
  });

  test('push de outra filial troca a filial antes de abrir', () {
    final nav = AppNavigation()..aba = AbaApp.chat;
    final auth = AuthFake('11111111000111', ['11111111000111', '22222222000122']);
    aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.emitidas, idNfe: 9, acao: AcaoNota.downloads, cnpj: '22222222000122'));
    expect(auth.trocas, ['22222222000122']);
    expect(nav.aba, AbaApp.marketplace);
    expect(nav.destinoPendente!.idNfe, 9);
  });

  test('push de CNPJ que não é da conta é descartado', () {
    final nav = AppNavigation()..aba = AbaApp.chat;
    final auth = AuthFake('11111111000111', ['11111111000111']);
    final abriu =
        aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.pendentes, cnpj: '99999999000199'));
    expect(abriu, isFalse);
    expect(auth.trocas, isEmpty);
    expect(nav.destinoPendente, isNull);
    expect(nav.aba, AbaApp.chat);
  });

  test('push sem CNPJ abre a aba na filial atual', () {
    final nav = AppNavigation()..aba = AbaApp.chat;
    final auth = AuthFake('11111111000111', ['11111111000111']);
    expect(aplicarDestino(nav, auth, const MarketplaceDestino(aba: MarketplaceAba.emitidas)), isTrue);
    expect(auth.trocas, isEmpty);
    expect(nav.aba, AbaApp.marketplace);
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

# Login direto via NFE_MARKET Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the app's Supabase-based login screen with a CNPJ+Senha login that authenticates directly against NFE_MARKET's `/auth/login` (same mechanism as the web portal), so any client with an NFE_MARKET account can log in and immediately reach the already-built Marketplace feature.

**Architecture:** Add a new `NfeMarketApi.loginComEmpresa` method that returns both the token and the company data (today's `login()` only returns the token, used internally by `MarketplaceSession`'s lazy re-login — left untouched). Add a new `AuthProvider.signInComNfeMarket` method that calls it and populates the exact same `_currentUser`/`currentCnpj` fields every other feature (HomeScreen, MarketplaceScreen, FCM registration) already reads — so nothing downstream needs to change. Rewrite `LoginScreen`'s body to call the new method instead of the old Supabase `signIn`.

**Tech Stack:** Flutter/Dart, Provider, Dio, existing `test/features/marketplace/fake_adapter.dart` pattern for HTTP mocking.

**Spec:** No separate spec file — captured in full in this plan's Goal/Architecture/Global Constraints/Review Focus below, per the conversation (small change, brainstorming skill's sizing guide).

## Global Constraints

- Senha sent to `/auth/login` is exactly what the user typed — never silently replaced by the derived value. The backend independently enforces `senha === cnpj.substring(0,6)`; a mismatch must surface a specific "CNPJ ou senha incorretos" message, distinct from "empresa não encontrada" (no NFE_MARKET account at all).
- Visual copy matches the web portal (`NFE_MARKET/portal/assets/views/Login.js`) in spirit: CNPJ field (existing `_formatCnpj` mask, reused verbatim), Senha field (`maxLength: 6`, obscured), submit button, loading state, error banner.
- This screen's background is true black (`Color(0xFF000000)`), not the app's shared `DnColors.bg` (`0xFF121212`) — a deliberate one-screen exception, not a global theme change. Reuse `DnColors.textPrimary`/`textSecondary`/`surfaceRaised`/`action`/`onAction` for everything else, for visual consistency with the rest of the app's dark theme.
- Apply the frontend-design skill for this screen's layout (per the user's standing instruction for all new UI) before writing its widget tree.
- Do not modify `NfeMarketApi.login(String cnpj)` (used by `MarketplaceSession._novoToken`) — add a new method instead, so existing marketplace re-login behavior is untouched.
- Do not touch `AuthProvider.signIn`/`signUp`/`SupabaseService` or the APIS_APP-backed chat/financial login — they stay exactly as they are; this plan only changes what `LoginScreen` calls and adds a new, additive `AuthProvider` method.
- No new backend endpoint or flag in NFE_MARKET — the Marketplace tab in `HomeScreen`'s `BottomNavigationBar` is already unconditional (confirmed: no gating logic exists today), and `MarketplaceScreen`'s existing `CargaEstado.indisponivel` state already handles a CNPJ with no marketplace data — nothing to build there.
- `AuthProvider`'s constructor gains an optional `NfeMarketApi? nfeMarketApi` parameter (defaults to `NfeMarketApi()`) so tests can inject a fake-adapter-backed instance; `main.dart`'s existing `ChangeNotifierProvider(create: (_) => AuthProvider())` call needs no change.

## Review Focus

- Wrong senha (doesn't match `cnpj.substring(0,6)`) on an otherwise-valid CNPJ must show "CNPJ ou senha incorretos", not the generic "conta indisponível" message — covered by Task 1's test.
- A CNPJ with no NFE_MARKET schema at all (`Empresa não encontrada.`/`Empresa não cadastrada no sistema.`) must show a message distinguishable from a wrong password, so the user knows which one to fix — covered by Task 1's test.
- `AuthProvider.signInComNfeMarket` must set `isLoading` back to `false` on every path (success, each error case, unexpected exception) — a stuck spinner on the button is the single most visible failure mode here — covered by Task 2's test.
- `fantasia` empty/null must fall back to `razaoSocial` for the displayed company name, not show a blank name — covered by Task 2's test.
- Submitting the form while a previous login call is still in flight must not fire a second concurrent request (matches the old screen's `authProvider.isLoading ? null : _handleLogin` pattern) — covered by Task 3's test.

---

### Task 1: `NfeMarketApi.loginComEmpresa`

**Files:**
- Modify: `lib/features/marketplace/data/nfe_market_api.dart`
- Test: `test/features/marketplace/repository_test.dart`

**Interfaces:**
- Consumes: nothing new (uses the existing private `_enviar` method already in this class).
- Produces: `class EmpresaLogin { final String cnpj; final String razaoSocial; final String? fantasia; final String? email; }`; `class LoginResultado { final String token; final EmpresaLogin empresa; }`; `Future<LoginResultado> loginComEmpresa(String cnpj, {required String senha}) -> Future<LoginResultado>` (throws a plain `Exception(String mensagem)` on any failure — not `NfeMarketException`, since this is a login-screen-only concern, not a Marketplace-feature error state) — used by Task 2.

- [ ] **Step 1: Write the failing tests**

```dart
test('loginComEmpresa: sucesso devolve token e dados da empresa', () async {
  final (repo, a) = montar((r) => respJson(200, {
    'token': 'tok123',
    'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana Comercio LTDA', 'fantasia': 'Loja da Ana', 'email': 'ana@ex.com'},
  }));
  final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
  final r = await api.loginComEmpresa(cnpj, senha: '383446');
  expect(r.token, 'tok123');
  expect(r.empresa.razaoSocial, 'Ana Comercio LTDA');
  expect(r.empresa.fantasia, 'Loja da Ana');
  expect(a.chamadas.last.data, {'cnpj': cnpj, 'senha': '383446'}); // manda exatamente o que foi digitado
});

test('loginComEmpresa: senha errada gera mensagem especifica, nao a generica', () async {
  final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
  final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
  await expectLater(
    api.loginComEmpresa(cnpj, senha: '000000'),
    throwsA(predicate((e) => e.toString().contains('CNPJ ou senha incorretos'))),
  );
});

test('loginComEmpresa: empresa nao encontrada gera mensagem diferente da de senha errada', () async {
  final a = FakeAdapter((r) => respJson(401, {'error': 'Empresa não encontrada.'}));
  final api = NfeMarketApi(dio: Dio()..httpClientAdapter = a);
  await expectLater(
    api.loginComEmpresa(cnpj, senha: '383446'),
    throwsA(predicate((e) => e.toString().contains('não encontrada') && !e.toString().contains('senha incorretos'))),
  );
});
```

Use the existing `cnpj` constant and `FakeAdapter`/`respJson` already imported in `repository_test.dart`; this test does not need `montar()`'s `MarketplaceRepository` wrapper for the first case either — constructing `NfeMarketApi` directly with its own `FakeAdapter` (same pattern as `cep_service_test.dart`) is simpler and sufficient for all three.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/marketplace/repository_test.dart --plain-name "loginComEmpresa"`
Expected: FAIL with "The method 'loginComEmpresa' isn't defined"

- [ ] **Step 3: Implement in `lib/features/marketplace/data/nfe_market_api.dart`**

Add `EmpresaLogin`/`LoginResultado` classes near the top of the file (plain data classes, no `fromJson` factory needed beyond what the method itself does). Add `loginComEmpresa`:

```dart
Future<LoginResultado> loginComEmpresa(String cnpj, {required String senha}) async {
  final r = await _enviar<dynamic>('POST', '/auth/login', body: {'cnpj': cnpj, 'senha': senha});
  final corpo = r.data is Map ? r.data as Map : const {};
  if (r.statusCode == 200 && corpo['token'] is String) {
    final e = corpo['empresa'] is Map ? corpo['empresa'] as Map : const {};
    return LoginResultado(corpo['token'] as String, EmpresaLogin(
      cnpj: '${e['cnpj'] ?? cnpj}',
      razaoSocial: '${e['razaoSocial'] ?? ''}',
      fantasia: e['fantasia'] as String?,
      email: e['email'] as String?,
    ));
  }
  final erro = corpo['error'] as String?;
  if (erro == 'CNPJ ou senha incorretos.') throw Exception('CNPJ ou senha incorretos.');
  if (_semCadastro.contains(erro)) throw Exception('Empresa não encontrada no sistema.');
  throw Exception('Não foi possível entrar agora. Tente novamente.');
}
```

`_semCadastro` is the private set already defined in this file (`{'Empresa não cadastrada no sistema.', 'Empresa não encontrada.'}`) — reuse it, don't redefine.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/marketplace/repository_test.dart --plain-name "loginComEmpresa"`
Expected: PASS

- [ ] **Step 5: Run the full marketplace suite to confirm no regression, then commit**

Run: `flutter test test/features/marketplace/`
Expected: all pass

```bash
git add lib/features/marketplace/data/nfe_market_api.dart test/features/marketplace/repository_test.dart
git commit -m "feat: NfeMarketApi.loginComEmpresa para o login direto do app"
```

---

### Task 2: `AuthProvider.signInComNfeMarket`

**Files:**
- Modify: `lib/providers/auth_provider.dart`
- Test: `test/providers/auth_provider_test.dart` (new file/folder — first test for this class)

**Interfaces:**
- Consumes: `NfeMarketApi.loginComEmpresa(String cnpj, {required String senha})` (Task 1); `UserModel` (existing, `lib/models/user_model.dart`, plain constructor — no JSON shape required).
- Produces: `AuthProvider({NfeMarketApi? nfeMarketApi})` (new optional constructor param); `Future<bool> signInComNfeMarket({required String cnpj, required String senha}) -> Future<bool>` — used by Task 3.

- [ ] **Step 1: Write the failing tests**

```dart
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dnotas_app/providers/auth_provider.dart';
import 'package:dnotas_app/features/marketplace/data/nfe_market_api.dart';
import '../features/marketplace/fake_adapter.dart';

void main() {
  test('signInComNfeMarket: sucesso preenche currentCnpj e nome (fantasia tem prioridade)', () async {
    final a = FakeAdapter((r) => respJson(200, {
      'token': 't', 'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
    }));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    final ok = await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    expect(ok, isTrue);
    expect(auth.currentCnpj, '38344607000161');
    expect(auth.currentCompanyName, 'Loja da Ana');
    expect(auth.isLoading, isFalse);
  });

  test('signInComNfeMarket: sem fantasia usa razaoSocial', () async {
    final a = FakeAdapter((r) => respJson(200, {
      'token': 't', 'empresa': {'cnpj': '38344607000161', 'razaoSocial': 'Ana LTDA', 'fantasia': null, 'email': null},
    }));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '383446');
    expect(auth.currentCompanyName, 'Ana LTDA');
  });

  test('signInComNfeMarket: falha preenche errorMessage, limpa isLoading e devolve false', () async {
    final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
    final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
    final ok = await auth.signInComNfeMarket(cnpj: '38344607000161', senha: '000000');
    expect(ok, isFalse);
    expect(auth.errorMessage, contains('CNPJ ou senha incorretos'));
    expect(auth.isLoading, isFalse);
    expect(auth.isAuthenticated, isFalse);
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/providers/auth_provider_test.dart`
Expected: FAIL with "The named parameter 'nfeMarketApi' isn't defined" (or similar — constructor/method don't exist yet)

- [ ] **Step 3: Implement in `lib/providers/auth_provider.dart`**

Add the import for `nfe_market_api.dart`. Change the constructor to:

```dart
AuthProvider({NfeMarketApi? nfeMarketApi}) : _nfeMarketApi = nfeMarketApi ?? NfeMarketApi() {
  _initialize();
}
final NfeMarketApi _nfeMarketApi;
```

Add:

```dart
Future<bool> signInComNfeMarket({required String cnpj, required String senha}) async {
  try {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    final resultado = await _nfeMarketApi.loginComEmpresa(cnpj, senha: senha);
    final nome = (resultado.empresa.fantasia?.isNotEmpty ?? false) ? resultado.empresa.fantasia! : resultado.empresa.razaoSocial;
    _currentUser = UserModel(
      id: resultado.empresa.cnpj,
      cnpj: resultado.empresa.cnpj,
      nomeEmpresa: nome,
      email: resultado.empresa.email,
      filialId: '',
      createdAt: DateTime.now(),
    );
    _isLoading = false;
    notifyListeners();
    return true;
  } catch (e) {
    _errorMessage = e.toString().replaceFirst('Exception: ', '');
    _isLoading = false;
    notifyListeners();
    return false;
  }
}
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/providers/auth_provider_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/providers/auth_provider.dart test/providers/auth_provider_test.dart
git commit -m "feat: AuthProvider.signInComNfeMarket, login direto via NFE_MARKET"
```

---

### Task 3: Nova tela de login (CNPJ + Senha, preto absoluto)

**Files:**
- Modify: `lib/screens/login_screen.dart`
- Test: `test/screens/login_screen_test.dart` (new file/folder)

**Interfaces:**
- Consumes: `AuthProvider.signInComNfeMarket` (Task 2); existing private `_formatCnpj` helper already in this file (keep as-is, reuse verbatim).
- Produces: nothing new for later tasks (leaf task).

- [ ] **Step 1: Load the frontend-design skill** before writing the widget tree, per the user's standing instruction for all new UI in this app. Keep the layout simple and close to the current screen's structure (logo, title, two fields, button, footer link) — the content and flow are already fully specified by this task; the skill governs spacing/type/visual polish, not structure.

- [ ] **Step 2: Write the failing tests**

Helper to mount the screen (write once, reuse across the four tests below):

```dart
Widget montar(AuthProvider auth) => ChangeNotifierProvider<AuthProvider>.value(
  value: auth,
  child: MaterialApp(
    theme: ThemeData.dark(),
    initialRoute: '/login',
    routes: {'/login': (_) => const LoginScreen(), '/home': (_) => const Scaffold(body: Text('HOME'))},
  ),
);
```

```dart
testWidgets('tela de login: digita CNPJ e senha, sucesso navega pra /home', (t) async {
  final a = FakeAdapter((r) => respJson(200, {
    'token': 't', 'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana LTDA', 'fantasia': 'Loja da Ana', 'email': 'a@a.com'},
  }));
  final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
  await t.pumpWidget(montar(auth));
  await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
  await t.enterText(find.byKey(const ValueKey('campo_senha')), '383446');
  await t.tap(find.text('Entrar'));
  await t.pumpAndSettle();
  expect(a.chamadas.last.data, {'cnpj': cnpj, 'senha': '383446'});
  expect(find.text('HOME'), findsOneWidget);
});

testWidgets('tela de login: senha errada mostra a mensagem de erro sem navegar', (t) async {
  final a = FakeAdapter((r) => respJson(401, {'error': 'CNPJ ou senha incorretos.'}));
  final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = a));
  await t.pumpWidget(montar(auth));
  await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
  await t.enterText(find.byKey(const ValueKey('campo_senha')), '000000');
  await t.tap(find.text('Entrar'));
  await t.pumpAndSettle();
  expect(find.textContaining('CNPJ ou senha incorretos'), findsOneWidget);
  expect(find.text('HOME'), findsNothing);
});

testWidgets('tela de login: fundo é preto absoluto', (t) async {
  final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = FakeAdapter((r) => respJson(401, {}))));
  await t.pumpWidget(montar(auth));
  final scaffold = t.widget<Scaffold>(find.byType(Scaffold).first);
  expect(scaffold.backgroundColor, const Color(0xFF000000));
});

testWidgets('tela de login: um toque em voo não dispara uma segunda chamada', (t) async {
  final gate = Completer<ResponseBody>();
  final auth = AuthProvider(nfeMarketApi: NfeMarketApi(dio: Dio()..httpClientAdapter = _GateAdapter(gate)));
  await t.pumpWidget(montar(auth));
  await t.enterText(find.byKey(const ValueKey('campo_cnpj')), cnpj);
  await t.enterText(find.byKey(const ValueKey('campo_senha')), '383446');
  await t.tap(find.text('Entrar'));
  await t.pump();
  await t.tap(find.text('Entrar')); // segundo toque, ainda em voo
  await t.pump();
  gate.complete(respJson(200, {'token': 't', 'empresa': {'cnpj': cnpj, 'razaoSocial': 'Ana'}}));
  await t.pumpAndSettle();
  expect(_GateAdapter.chamadas, 1);
});
```

`_GateAdapter` is a small `HttpClientAdapter` the implementer writes inline in the test file (same shape as `FakeAdapter`, but `fetch` awaits a `Completer<ResponseBody>` instead of calling a synchronous responder, so the request only resolves when the test explicitly completes it) — needed because `FakeAdapter`'s responder is synchronous and can't model "still loading" for this test. Follow the `ValueKey('campo_<name>')` convention already established in `test/features/marketplace/widgets_test.dart` for `campo_cnpj`/`campo_senha`, so the tests can target them unambiguously.

- [ ] **Step 3: Run tests to verify they fail**

Run: `flutter test test/screens/login_screen_test.dart`
Expected: FAIL (old screen still calls `authProvider.signIn`, has no `campo_senha` key, gray not black background)

- [ ] **Step 4: Rewrite `_LoginScreenState.build` and `_handleLogin` in `lib/screens/login_screen.dart`**

- Scaffold `backgroundColor: const Color(0xFF000000)`.
- Keep `_formKey`, `_cnpjController`, dispose, and `_formatCnpj` exactly as they are; rename `_passwordController` usage site to feed `senha` (keep the controller itself, just change what it's used for) — add `maxLength: 6` and keyboard type number to that field's `TextFormField`, matching the web's senha constraint; update its validator to require exactly non-empty (length check can stay simple — the backend is the source of truth for correctness, per Global Constraints: errors come back as a specific message, not pre-validated client-side beyond "not empty").
- `_handleLogin` calls `context.read<AuthProvider>().signInComNfeMarket(cnpj: cnpjDigits, senha: _passwordController.text)` instead of `.signIn(...)`; same `mounted`/success/failure handling as today (`Navigator.pushReplacementNamed(context, '/home')` on success, `ScaffoldMessenger` SnackBar with `authProvider.errorMessage` on failure).
- Title/subtitle copy: "Bem-vindo de volta" / "Acesse o portal com o CNPJ da sua empresa." (matching the web portal exactly, per Global Constraints).
- Button label "Entrar" (keep existing label — the plan's Global Constraints only pin the web's copy for title/subtitle/field semantics, not the exact button string, since "Entrar no Portal" reads oddly inside a mobile app that isn't itself "the portal"; this is the implementer's call, consistent with the rest of this screen's existing button).

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/screens/login_screen_test.dart`
Expected: PASS

- [ ] **Step 6: Run the whole Flutter test suite to confirm no regression, then commit**

Run: `flutter test`
Expected: all pass

```bash
git add lib/screens/login_screen.dart test/screens/login_screen_test.dart
git commit -m "feat: tela de login direto via NFE_MARKET (CNPJ + senha, preto absoluto)"
```

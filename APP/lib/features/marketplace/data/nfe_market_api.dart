import 'dart:convert';
import 'package:dio/dio.dart';
import 'models.dart';

enum NfeMarketErro { indisponivel, naoAutorizado, servicoIndefinido, rede, servidor, vinculoRevogado, etiquetaPendente }

class NfeMarketException implements Exception {
  NfeMarketException(this.tipo, this.mensagem, {this.cotacoes = const []});
  final NfeMarketErro tipo;
  final String mensagem;
  final List<Cotacao> cotacoes;

  static const _msgs = {
    NfeMarketErro.indisponivel: 'Recurso ainda não disponível para sua conta.',
    NfeMarketErro.naoAutorizado: 'Sua sessão expirou. Tente novamente.',
    NfeMarketErro.servicoIndefinido: 'Escolha o serviço de envio.',
    NfeMarketErro.rede: 'Sem conexão com o servidor. Tente novamente.',
    NfeMarketErro.servidor: 'Não foi possível concluir agora. Tente novamente em instantes.',
    NfeMarketErro.vinculoRevogado: 'O vínculo com essa empresa não existe mais.',
    NfeMarketErro.etiquetaPendente: 'A etiqueta ainda está sendo processada pelos Correios. Ela vai aparecer na '
        'lista de Emitidas como "Aguardando rótulo" — baixe por lá assim que estiver pronta.',
  };

  factory NfeMarketException.de(NfeMarketErro tipo, {List<Cotacao> cotacoes = const []}) =>
      NfeMarketException(tipo, _msgs[tipo]!, cotacoes: cotacoes);

  @override
  String toString() => mensagem;
}

/// Dados da empresa devolvidos por `/auth/login` — usado pela tela de login
/// do app (diferente do `login()` interno de `MarketplaceSession`, que só
/// precisa do token).
class EmpresaLogin {
  const EmpresaLogin({required this.cnpj, required this.razaoSocial, this.fantasia, this.email});
  final String cnpj;
  final String razaoSocial;
  final String? fantasia;
  final String? email;
}

class LoginResultado {
  const LoginResultado(this.token, this.empresa);
  final String token;
  final EmpresaLogin empresa;
}

class NfeMarketApi {
  NfeMarketApi({Dio? dio, this.baseUrl = 'https://market.dnotas.com.br/portal'})
      : _dio = dio ?? Dio() {
    _dio.options
      ..connectTimeout = const Duration(seconds: 15)
      ..receiveTimeout = const Duration(seconds: 45)
      ..validateStatus = (_) => true;
  }

  final Dio _dio;
  final String baseUrl;

  static const _semCadastro = {'Empresa não cadastrada no sistema.', 'Empresa não encontrada.'};

  Future<String> login(String cnpj) async {
    final r = await _enviar<dynamic>('POST', '/auth/login', body: {'cnpj': cnpj, 'senha': cnpj.substring(0, 6)});
    final corpo = r.data is Map ? r.data as Map : const {};
    if (r.statusCode == 200 && corpo['token'] is String) return corpo['token'] as String;
    if (r.statusCode == 401 && _semCadastro.contains(corpo['error'])) {
      throw NfeMarketException.de(NfeMarketErro.indisponivel);
    }
    if (r.statusCode == 401 || r.statusCode == 400) throw NfeMarketException.de(NfeMarketErro.indisponivel);
    throw NfeMarketException.de(NfeMarketErro.servidor);
  }

  /// Login da tela de entrada do app — manda exatamente a senha digitada
  /// (nunca deriva do CNPJ como `login()` acima faz), e devolve os dados da
  /// empresa junto, pra exibir o nome de quem acabou de entrar.
  Future<LoginResultado> loginComEmpresa(String cnpj, {required String senha}) async {
    final r = await _enviar<dynamic>('POST', '/auth/login', body: {'cnpj': cnpj, 'senha': senha});
    final corpo = r.data is Map ? r.data as Map : const {};
    if (r.statusCode == 200 && corpo['token'] is String) {
      final e = corpo['empresa'] is Map ? corpo['empresa'] as Map : const {};
      return LoginResultado(
        corpo['token'] as String,
        EmpresaLogin(
          cnpj: '${e['cnpj'] ?? cnpj}',
          razaoSocial: '${e['razaoSocial'] ?? ''}',
          fantasia: e['fantasia'] as String?,
          email: e['email'] as String?,
        ),
      );
    }
    final erro = corpo['error'] as String?;
    if (erro == 'CNPJ ou senha incorretos.') throw Exception('CNPJ ou senha incorretos.');
    if (_semCadastro.contains(erro)) throw Exception('Empresa não encontrada no sistema.');
    throw Exception('Não foi possível entrar agora. Tente novamente.');
  }

  Future<Response<T>> requisitar<T>(
    String token,
    String metodo,
    String caminho, {
    Map<String, dynamic>? query,
    Object? body,
    ResponseType tipo = ResponseType.json,
    Duration? timeout,
  }) async {
    final r = await _enviar<T>(metodo, caminho, token: token, query: query, body: body, tipo: tipo, timeout: timeout);
    final status = r.statusCode ?? 0;
    if (status >= 200 && status < 300) return r;
    if (status == 401) throw NfeMarketException.de(NfeMarketErro.naoAutorizado);
    if (status == 403) throw NfeMarketException.de(NfeMarketErro.vinculoRevogado);
    final corpo = _corpoDeErro(r.data);
    if (status == 409 && corpo['code'] == 'SERVICO_INDEFINIDO') {
      final cot = ((corpo['cotacoes'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Cotacao.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      throw NfeMarketException.de(NfeMarketErro.servicoIndefinido, cotacoes: cot);
    }
    throw NfeMarketException.de(NfeMarketErro.servidor);
  }

  /// Corpo de erro como mapa; com `ResponseType.bytes` o JSON chega em bytes.
  Map<dynamic, dynamic> _corpoDeErro(Object? data) {
    if (data is Map) return data;
    if (data is List<int>) {
      try {
        final d = jsonDecode(utf8.decode(data));
        if (d is Map) return d;
      } catch (_) {}
    }
    return const {};
  }

  Future<Response<T>> _enviar<T>(
    String metodo,
    String caminho, {
    String? token,
    Map<String, dynamic>? query,
    Object? body,
    ResponseType tipo = ResponseType.json,
    Duration? timeout,
  }) async {
    try {
      return await _dio.request<T>(
        '$baseUrl$caminho',
        data: body,
        queryParameters: query,
        options: Options(
          method: metodo,
          responseType: tipo,
          receiveTimeout: timeout,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
          contentType: body == null ? null : Headers.jsonContentType,
        ),
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse && e.response != null) return e.response! as Response<T>;
      throw NfeMarketException.de(NfeMarketErro.rede);
    }
  }
}

import 'dart:convert';
import 'package:dio/dio.dart';
import 'marketplace_session.dart';
import 'models.dart';
import 'nfe_market_api.dart';

class MarketplaceRepository {
  MarketplaceRepository(this.session);
  final MarketplaceSession session;

  static const pacote = {'peso': 0.333, 'altura': 10, 'largura': 20, 'comprimento': 30};
  static const _timeoutLista = Duration(seconds: 45);

  Future<PaginaPedidos> pendentes(String cnpj, {int pagina = 1, int dias = 30, bool todasEmpresas = false}) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/pedidos',
        query: {
          'nfe': 'pendente', 'aprovado': 'PENDENTE', 'page': pagina, 'limit': 20, 'days': dias,
          if (todasEmpresas) 'todasEmpresas': 1,
        },
        timeout: _timeoutLista);
    final d = r.data;
    if (d is! Map) throw NfeMarketException.de(NfeMarketErro.servidor);
    return PaginaPedidos.fromJson(Map<String, dynamic>.from(d));
  }

  Future<void> decidir(String cnpj, Pedido p, {required bool aprovar}) => session.chamar<dynamic>(
        cnpj, 'POST', '/aprovacao',
        body: {
          'marketplace': p.marketplace, 'idPedido': p.id, 'aprovado': aprovar ? 'APROVADO' : 'REPROVADO',
          if (p.empresaCnpj != null) 'cnpj': p.empresaCnpj,
        },
      );

  Future<void> aprovarLote(String cnpj, List<Pedido> pedidos) => session.chamar<dynamic>(
        cnpj, 'POST', '/aprovacao/lote',
        body: {
          'itens': [
            for (final p in pedidos)
              {'marketplace': p.marketplace, 'idPedido': p.id, if (p.empresaCnpj != null) 'cnpj': p.empresaCnpj},
          ],
          'aprovado': 'APROVADO',
        },
      );

  Future<List<EmpresaVinculada>> empresasVinculadas(String cnpj) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/empresas-vinculadas');
    final lista = (r.data is Map ? (r.data as Map)['empresas'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => EmpresaVinculada.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<PaginaEmitidas> emitidas(String cnpj,
      {int pagina = 1, int dias = 15, String? marketplace, String? busca}) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/aprovacao/emitidas', query: {
      'page': pagina,
      'limit': 30,
      'days': dias,
      if (marketplace != null) 'marketplace': marketplace,
      if (busca != null && busca.isNotEmpty) 'busca': busca,
    }, timeout: _timeoutLista);
    final d = r.data;
    if (d is! Map) throw NfeMarketException.de(NfeMarketErro.servidor);
    return PaginaEmitidas.fromJson(Map<String, dynamic>.from(d));
  }

  Future<List<Cotacao>> cotacoes(String cnpj, int idNfe) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/notas/$idNfe/cotacao-frete', query: pacote);
    final lista = (r.data is Map ? (r.data as Map)['cotacoes'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => Cotacao.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<Documento> documento(String cnpj, int idNfe, DocumentoTipo tipo, {String? servicoId}) async {
    final Response<List<int>> r;
    switch (tipo) {
      case DocumentoTipo.etiquetaDanfe:
        r = await session.chamar<List<int>>(cnpj, 'POST', '/notas/$idNfe/documentos-envio',
            body: {...pacote, 'formato': '10x15', if (servicoId != null) 'servico_id': servicoId},
            tipo: ResponseType.bytes, timeout: const Duration(seconds: 60));
        return _doc(r.data, pdf: true, nomeArquivo: 'etiqueta_danfe_$idNfe.pdf', mimeType: 'application/pdf');
      case DocumentoTipo.danfe:
        r = await session.chamar<List<int>>(cnpj, 'GET', '/notas/$idNfe/danfe-oficial', tipo: ResponseType.bytes);
        return _doc(r.data, pdf: true, nomeArquivo: 'danfe_$idNfe.pdf', mimeType: 'application/pdf');
      case DocumentoTipo.xml:
        r = await session.chamar<List<int>>(cnpj, 'GET', '/notas/$idNfe/xml', tipo: ResponseType.bytes);
        return _doc(r.data, pdf: false, nomeArquivo: 'nfe_$idNfe.xml', mimeType: 'application/xml');
    }
  }

  static Documento _doc(List<int>? bytes,
      {required bool pdf, required String nomeArquivo, required String mimeType, String? avisoFalhas}) {
    if (bytes == null || bytes.isEmpty) throw NfeMarketException.de(NfeMarketErro.servidor);
    final ok = pdf
        ? bytes.length >= 4 && bytes[0] == 37 && bytes[1] == 80 && bytes[2] == 68 && bytes[3] == 70
        : _primeiroNaoBranco(bytes) == 60;
    if (!ok) throw NfeMarketException.de(NfeMarketErro.servidor);
    return Documento(bytes: bytes, nomeArquivo: nomeArquivo, mimeType: mimeType, avisoFalhas: avisoFalhas);
  }

  static int? _primeiroNaoBranco(List<int> b) {
    for (final x in b) {
      if (x != 32 && x != 9 && x != 10 && x != 13) return x;
    }
    return null;
  }

  Future<Documento> imprimirLote(String cnpj, List<int> idsNfe, {String formato = '10x15', Map<String, num>? pacote}) async {
    final p = pacote ?? MarketplaceRepository.pacote;
    final r = await session.chamar<List<int>>(cnpj, 'POST', '/notas/etiquetas-bulk',
        body: {'ids': idsNfe, 'formato': formato, ...p},
        tipo: ResponseType.bytes, timeout: const Duration(seconds: 90));
    final falhas = r.headers.value('x-etiquetas-falhas');
    return _doc(r.data,
        pdf: true,
        nomeArquivo: 'etiquetas_lote.pdf',
        mimeType: 'application/pdf',
        avisoFalhas: falhas != null ? Uri.decodeComponent(falhas) : null);
  }

  Future<void> registrarDispositivo(List<String> cnpjs, String fcmToken, String plataforma) async {
    for (final c in cnpjs) {
      try {
        await session.chamar<dynamic>(c, 'POST', '/app/device-token', body: {'fcmToken': fcmToken, 'plataforma': plataforma});
      } catch (_) {
        // CNPJ sem cadastro no NFE_MARKET ou falha pontual: segue para os demais
      }
    }
  }

  Future<void> removerDispositivo(List<String> cnpjs, String fcmToken) async {
    for (final c in cnpjs) {
      try {
        await session.chamar<dynamic>(c, 'DELETE', '/app/device-token', body: {'fcmToken': fcmToken});
      } catch (_) {}
    }
  }

  Future<List<DevolucaoPendente>> devolucoesPendentes(String cnpj) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/devolucoes/pendentes', timeout: _timeoutLista);
    final lista = (r.data is Map ? (r.data as Map)['pendentes'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => DevolucaoPendente.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<ResultadoDevolucao> decidirDevolucao(String cnpj, int id, {required bool aprovar}) async {
    final r = await session.chamar<dynamic>(
      cnpj, 'POST', aprovar ? '/devolucoes/$id/aprovar' : '/devolucoes/$id/rejeitar',
      timeout: const Duration(seconds: 90),
    );
    final d = r.data;
    return ResultadoDevolucao.fromJson(d is Map ? Map<String, dynamic>.from(d) : const {});
  }

  Future<List<TrocaEnvio>> trocas(String cnpj) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/trocas', timeout: _timeoutLista);
    final lista = (r.data is Map ? (r.data as Map)['trocas'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => TrocaEnvio.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<EnvioParaReversa>> buscarEnviosParaReversa(String cnpj, String busca) async {
    final r = await session.chamar<dynamic>(cnpj, 'GET', '/trocas/envios-busca', query: {'busca': busca});
    final lista = (r.data is Map ? (r.data as Map)['envios'] as List? : null) ?? const [];
    return lista.whereType<Map>().map((e) => EnvioParaReversa.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<Documento> etiquetaTroca(String cnpj, int idTroca, {Duration? timeout}) async {
    final r = await session.chamar<List<int>>(cnpj, 'GET', '/trocas/$idTroca/etiqueta',
        tipo: ResponseType.bytes, timeout: timeout);
    return _doc(r.data, pdf: true, nomeArquivo: 'etiqueta_troca_$idTroca.pdf', mimeType: 'application/pdf');
  }

  /// Cada tentativa usa um timeout curto (bem menor que o padrão de 45s) pra
  /// que uma rede lenta/instável não deixe o usuário esperando por minutos —
  /// se uma tentativa travar, ela conta como falha e a próxima começa normalmente.
  Future<Documento> aguardarEtiquetaTroca(String cnpj, int idTroca,
      {int tentativas = 10,
      Duration intervalo = const Duration(seconds: 6),
      Duration timeoutPorTentativa = const Duration(seconds: 10),
      Future<void> Function(Duration)? esperar}) async {
    final espera = esperar ?? Future.delayed;
    for (var i = 0; i < tentativas; i++) {
      try {
        return await etiquetaTroca(cnpj, idTroca, timeout: timeoutPorTentativa);
      } on NfeMarketException catch (_) {
        if (i < tentativas - 1) await espera(intervalo);
      }
    }
    // A troca já existe no servidor (foi criada pelo POST que acionou essa espera) —
    // quem chama não deve tratar isso como "nada aconteceu, tente de novo": é um
    // erro distinto, pra não convidar o usuário a reenviar e gerar uma troca duplicada.
    throw NfeMarketException.de(NfeMarketErro.etiquetaPendente);
  }

  Future<Documento> _gerarOuAguardarTroca(String cnpj, String caminho, Map<String, dynamic> body) async {
    final r = await session.chamar<List<int>>(cnpj, 'POST', caminho,
        body: body, tipo: ResponseType.bytes, timeout: const Duration(seconds: 60));
    final contentType = r.headers.value('content-type') ?? '';
    if (contentType.contains('application/pdf')) {
      return _doc(r.data, pdf: true, nomeArquivo: 'etiqueta_troca.pdf', mimeType: 'application/pdf');
    }
    final corpo = _jsonDeBytes(r.data);
    final idTroca = corpo['idTroca'];
    final idTrocaInt = idTroca is num ? idTroca.toInt() : int.tryParse('$idTroca');
    if (idTrocaInt == null) throw NfeMarketException.de(NfeMarketErro.servidor);
    return aguardarEtiquetaTroca(cnpj, idTrocaInt);
  }

  Future<Documento> gerarEtiquetaTroca(String cnpj,
      {required Map<String, dynamic> destinatario, required Map<String, num> pacote, String? observacao}) {
    return _gerarOuAguardarTroca(cnpj, '/trocas/etiqueta',
        {'destinatario': destinatario, 'pacote': pacote, if (observacao != null) 'observacao': observacao});
  }

  Future<Documento> gerarEtiquetaReversaAvulsa(String cnpj,
      {required Map<String, dynamic> remetente, required Map<String, num> pacote, String? observacao}) {
    return _gerarOuAguardarTroca(cnpj, '/trocas/etiqueta-reversa',
        {'remetente': remetente, 'pacote': pacote, if (observacao != null) 'observacao': observacao});
  }

  Future<Documento> gerarEtiquetaReversaVinculada(String cnpj, {required int idEnvio, required String servicoId}) async {
    final r = await session.chamar<List<int>>(cnpj, 'POST', '/trocas/etiqueta-reversa-vinculada',
        body: {'idEnvio': idEnvio, 'servico_id': servicoId}, tipo: ResponseType.bytes, timeout: const Duration(seconds: 60));
    return _doc(r.data, pdf: true, nomeArquivo: 'etiqueta_reversa_vinculada.pdf', mimeType: 'application/pdf');
  }

  static Map<String, dynamic> _jsonDeBytes(List<int>? bytes) {
    if (bytes == null) return const {};
    try {
      final d = jsonDecode(utf8.decode(bytes));
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return const {};
  }

  Future<void> sair(List<String> cnpjs) async {
    for (final c in cnpjs) {
      await session.esquecer(c);
    }
  }
}

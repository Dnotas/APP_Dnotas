double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.replaceAll(',', '.')) ?? 0;
double? _dOrNull(Object? v) => v == null ? null : _d(v);
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
int? _iOrNull(Object? v) => v == null ? null : _i(v);
String? _s(Object? v) => v == null ? null : '$v';
DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse('$v');

class ItemPedido {
  ItemPedido({required this.nome, this.sku, required this.qty, required this.preco});
  final String nome;
  final String? sku;
  final int qty;
  final double preco;

  factory ItemPedido.fromJson(Map<String, dynamic> j) =>
      ItemPedido(nome: _s(j['nome']) ?? '', sku: _s(j['sku']), qty: _i(j['qty']), preco: _d(j['preco']));
}

class Pedido {
  Pedido({
    required this.id, required this.marketplace, required this.comprador, this.data,
    required this.valor, required this.frete, required this.itens, required this.itensDetalhe, this.aprovado,
    this.ultimoErro, this.ultimoErroEm, this.empresaCnpj, this.empresaNome,
  });
  final String id;
  final String marketplace;
  final String comprador;
  final DateTime? data;
  final double valor;
  final double frete;
  final int itens;
  final List<ItemPedido> itensDetalhe;
  final String? aprovado;
  final String? ultimoErro;
  final DateTime? ultimoErroEm;
  final String? empresaCnpj;
  final String? empresaNome;

  String get chave => '$marketplace|$id';

  factory Pedido.fromJson(Map<String, dynamic> j) {
    final nome = _s(j['buyer_nome']);
    return Pedido(
      id: _s(j['id']) ?? '',
      marketplace: (_s(j['marketplace']) ?? '').toUpperCase(),
      comprador: (nome != null && nome.isNotEmpty) ? nome : (_s(j['buyer']) ?? ''),
      data: _dt(j['data']),
      valor: _d(j['valor']),
      frete: _d(j['frete']),
      itens: _i(j['itens']),
      itensDetalhe: ((j['itens_detalhe'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ItemPedido.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      aprovado: _s(j['aprovado']),
      ultimoErro: _s(j['ultimo_erro']),
      ultimoErroEm: _dt(j['ultimo_erro_em']),
      empresaCnpj: _s(j['empresa_cnpj']),
      empresaNome: _s(j['empresa_nome']),
    );
  }
}

class EmpresaVinculada {
  EmpresaVinculada({required this.cnpj, this.razaoSocial, this.fantasia});
  final String cnpj;
  final String? razaoSocial;
  final String? fantasia;

  String get nome => (fantasia != null && fantasia!.isNotEmpty) ? fantasia! : (razaoSocial ?? cnpj);

  factory EmpresaVinculada.fromJson(Map<String, dynamic> j) => EmpresaVinculada(
        cnpj: _s(j['cnpj']) ?? '',
        razaoSocial: _s(j['razaoSocial']),
        fantasia: _s(j['fantasia']),
      );
}

class ErroMarketplace {
  ErroMarketplace(this.marketplace, this.mensagem);
  final String marketplace;
  final String mensagem;
  factory ErroMarketplace.fromJson(Map<String, dynamic> j) =>
      ErroMarketplace(_s(j['marketplace']) ?? '', _s(j['mensagem']) ?? '');
}

class PaginaPedidos {
  PaginaPedidos({required this.total, required this.pedidos, required this.erros});
  final int total;
  final List<Pedido> pedidos;
  final List<ErroMarketplace> erros;

  factory PaginaPedidos.fromJson(Map<String, dynamic> j) => PaginaPedidos(
        total: _i(j['total']),
        pedidos: ((j['pedidos'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Pedido.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        erros: ((j['erros'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ErroMarketplace.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

enum EtiquetaStatus { pronta, gerando, aguardandoServico, naoIniciada }

EtiquetaStatus etiquetaStatusDe(String? v) => switch (v) {
      'pronta' => EtiquetaStatus.pronta,
      'gerando' => EtiquetaStatus.gerando,
      'aguardando_servico' => EtiquetaStatus.aguardandoServico,
      _ => EtiquetaStatus.naoIniciada,
    };

class NotaEmitida {
  NotaEmitida({
    required this.id, required this.numero, required this.serie, this.emissao, required this.marketplace,
    this.idPedido, required this.destinatario, required this.valor, this.valorFrete, this.servico,
    this.baixadoEm, required this.etiquetaStatus,
  });
  final int id;
  final String numero;
  final String serie;
  final DateTime? emissao;
  final String marketplace;
  final String? idPedido;
  final String destinatario;
  final double valor;
  final double? valorFrete;
  final String? servico;
  final DateTime? baixadoEm;
  final EtiquetaStatus etiquetaStatus;

  factory NotaEmitida.fromJson(Map<String, dynamic> j) => NotaEmitida(
        id: _i(j['ID']),
        numero: _s(j['NNF']) ?? '',
        serie: _s(j['SERIE']) ?? '',
        emissao: _dt(j['DHEMI']),
        marketplace: (_s(j['MARKETPLACE']) ?? '').toUpperCase(),
        idPedido: _s(j['ID_PEDIDO']),
        destinatario: _s(j['DESTINATARIO']) ?? '',
        valor: _d(j['VNF']),
        valorFrete: _dOrNull(j['VALOR_FRETE']),
        servico: _s(j['SERVICO']),
        baixadoEm: _dt(j['BAIXADO_EM']),
        etiquetaStatus: etiquetaStatusDe(_s(j['etiquetaStatus'])),
      );
}

class TrocaEnvio {
  TrocaEnvio({
    required this.id, required this.nomeCliente, this.cep, this.cidade, this.uf, this.servico,
    this.valorFrete, this.codRastreio, this.observacao, required this.status, this.criadoEm,
  });
  final int id;
  final String nomeCliente;
  final String? cep;
  final String? cidade;
  final String? uf;
  final String? servico;
  final double? valorFrete;
  final String? codRastreio;
  final String? observacao;
  final String status;
  final DateTime? criadoEm;

  bool get gerada => status == 'GERADO';
  bool get reversa => RegExp('revers', caseSensitive: false).hasMatch(servico ?? '');

  factory TrocaEnvio.fromJson(Map<String, dynamic> j) => TrocaEnvio(
        id: _i(j['ID']),
        nomeCliente: _s(j['NOME_CLIENTE']) ?? '',
        cep: _s(j['CEP']),
        cidade: _s(j['CIDADE']),
        uf: _s(j['UF']),
        servico: _s(j['SERVICO']),
        valorFrete: _dOrNull(j['VALOR_FRETE']),
        codRastreio: _s(j['COD_RASTREIO']),
        observacao: _s(j['OBSERVACAO']),
        status: _s(j['STATUS']) ?? 'AGUARDANDO',
        criadoEm: _dt(j['DT_CRIACAO']),
      );
}

class EnvioParaReversa {
  EnvioParaReversa({required this.idEnvio, this.codRastreio, this.servico, this.criadoEm, this.nnf, this.destinatario});
  final int idEnvio;
  final String? codRastreio;
  final String? servico;
  final DateTime? criadoEm;
  final String? nnf;
  final String? destinatario;

  factory EnvioParaReversa.fromJson(Map<String, dynamic> j) => EnvioParaReversa(
        idEnvio: _i(j['ID_ENVIO']),
        codRastreio: _s(j['COD_RASTREIO']),
        servico: _s(j['SERVICO']),
        criadoEm: _dt(j['DT_CRIACAO']),
        nnf: _s(j['NNF_B08']),
        destinatario: _s(j['XNOME_E04']),
      );
}

sealed class ItemEmitido {
  DateTime? get data;
}

class ItemNota extends ItemEmitido {
  ItemNota(this.nota);
  final NotaEmitida nota;
  @override
  DateTime? get data => nota.emissao;
}

class ItemTroca extends ItemEmitido {
  ItemTroca(this.troca);
  final TrocaEnvio troca;
  @override
  DateTime? get data => troca.criadoEm;
}

class DevolucaoPendente {
  DevolucaoPendente({
    required this.id, required this.idNfeOriginal, required this.idPedido, required this.marketplace,
    this.motivo, required this.status, this.detectadoEm, this.nnf, this.serie, this.dhemi,
  });
  final int id;
  final int idNfeOriginal;
  final String idPedido;
  final String marketplace;
  final String? motivo;
  final String status;
  final DateTime? detectadoEm;
  final String? nnf;
  final String? serie;
  final DateTime? dhemi;

  bool get aguardando => status == 'AGUARDANDO';

  factory DevolucaoPendente.fromJson(Map<String, dynamic> j) => DevolucaoPendente(
        id: _i(j['ID']),
        idNfeOriginal: _i(j['ID_NFE_ORIGINAL']),
        idPedido: _s(j['ID_PEDIDO']) ?? '',
        marketplace: (_s(j['MARKETPLACE']) ?? '').toUpperCase(),
        motivo: _s(j['MOTIVO']),
        status: _s(j['STATUS']) ?? 'AGUARDANDO',
        detectadoEm: _dt(j['DETECTADO_EM']),
        nnf: _s(j['NNF']),
        serie: _s(j['SERIE']),
        dhemi: _dt(j['DHEMI']),
      );
}

class ResultadoDevolucao {
  ResultadoDevolucao({this.nnf, this.serie});
  final String? nnf;
  final String? serie;

  factory ResultadoDevolucao.fromJson(Map<String, dynamic> j) =>
      ResultadoDevolucao(nnf: _s(j['nnf']), serie: _s(j['serie']));
}

class PaginaEmitidas {
  PaginaEmitidas({required this.total, required this.notas, required this.marketplaces});
  final int total;
  final List<NotaEmitida> notas;
  final List<String> marketplaces;

  factory PaginaEmitidas.fromJson(Map<String, dynamic> j) => PaginaEmitidas(
        total: _i(j['total']),
        notas: ((j['pedidos'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => NotaEmitida.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        marketplaces: ((j['marketplaces'] as List?) ?? const []).whereType<String>().toList(),
      );
}

class Cotacao {
  Cotacao({required this.servicoId, required this.nome, required this.preco, this.prazoDias});
  final String servicoId;
  final String nome;
  final double preco;
  final int? prazoDias;

  factory Cotacao.fromJson(Map<String, dynamic> j) => Cotacao(
        servicoId: _s(j['servico_id']) ?? '',
        nome: _s(j['nome']) ?? '',
        preco: _d(j['preco']),
        prazoDias: _iOrNull(j['prazo_dias']),
      );
}

enum DocumentoTipo { etiquetaDanfe, danfe, xml }

class Documento {
  Documento({required this.bytes, required this.nomeArquivo, required this.mimeType, this.avisoFalhas});
  final List<int> bytes;
  final String nomeArquivo;
  final String mimeType;
  final String? avisoFalhas;
}

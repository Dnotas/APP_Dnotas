import 'dart:convert';
import 'package:http/http.dart' as http;

/// Uma forma de pagamento dentro do resumo do dia (ex.: PIX, Cartao de Debito).
class VendaFormaPagamento {
  const VendaFormaPagamento({required this.formaPagamento, required this.quantidade, required this.total});
  final String formaPagamento;
  final int quantidade;
  final double total;

  factory VendaFormaPagamento.fromJson(Map<String, dynamic> j) => VendaFormaPagamento(
        formaPagamento: j['forma_pagamento'] as String? ?? '',
        quantidade: (j['quantidade'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toDouble() ?? 0,
      );
}

/// Resumo de vendas de balcão (NFC-e/NF-e) de um dia — mesmos dados que
/// `dnotas.com.br/vendas/{data}/{cnpj}` mostra.
class RelatorioVendasDia {
  const RelatorioVendasDia({
    required this.cnpj,
    required this.data,
    required this.totalRegistros,
    required this.totalGeral,
    required this.totaisPorFormaPagamento,
  });
  final String cnpj;
  final String data;
  final int totalRegistros;
  final double totalGeral;
  final List<VendaFormaPagamento> totaisPorFormaPagamento;

  factory RelatorioVendasDia.fromJson(Map<String, dynamic> j) => RelatorioVendasDia(
        cnpj: j['cnpj'] as String? ?? '',
        data: j['data'] as String? ?? '',
        totalRegistros: (j['total_registros'] as num?)?.toInt() ?? 0,
        totalGeral: (j['total_geral'] as num?)?.toDouble() ?? 0,
        totaisPorFormaPagamento: ((j['totais_por_forma_pagamento'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => VendaFormaPagamento.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

/// Saldo do mês (faturamento - compras) — complemento opcional do relatório diário.
class SaldoMensal {
  const SaldoMensal({
    required this.mes,
    required this.faturamentoTotal,
    required this.valorCompras,
    required this.saldo,
    this.percentualCompras,
    this.alerta,
  });
  final String mes;
  final double faturamentoTotal;
  final double valorCompras;
  final double saldo;
  final double? percentualCompras;
  final String? alerta;

  factory SaldoMensal.fromJson(Map<String, dynamic> j) => SaldoMensal(
        mes: j['mes'] as String? ?? '',
        faturamentoTotal: (j['faturamento_total'] as num?)?.toDouble() ?? 0,
        valorCompras: (j['valor_compras'] as num?)?.toDouble() ?? 0,
        saldo: (j['saldo'] as num?)?.toDouble() ?? 0,
        percentualCompras: (j['percentual_compras'] as num?)?.toDouble(),
        alerta: j['alerta'] as String?,
      );
}

class VendasLojaException implements Exception {
  VendasLojaException(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// Relatório de vendas de balcão (mesmo sistema do portal dnotas.com.br/vendas).
class VendasLojaApi {
  static const _base = 'https://api.dnotas.com.br';
  static const _timeout = Duration(seconds: 15);

  static String _ddmmyyyy(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}${d.month.toString().padLeft(2, '0')}${d.year}';

  static String _mmyyyy(DateTime d) => '${d.month.toString().padLeft(2, '0')}${d.year}';

  static Future<RelatorioVendasDia> buscarVendasDoDia(String cnpj, DateTime dia) async {
    final uri = Uri.parse('$_base/api/relatorio/vendas/${_ddmmyyyy(dia)}/$cnpj');
    final http.Response r;
    try {
      r = await http.get(uri).timeout(_timeout);
    } catch (_) {
      throw VendasLojaException('Sem conexão com o servidor. Tente novamente.');
    }
    final Map<String, dynamic> body;
    try {
      body = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    } catch (_) {
      throw VendasLojaException('Não foi possível concluir agora. Tente novamente em instantes.');
    }
    if (r.statusCode == 200 && body['success'] == true) {
      return RelatorioVendasDia.fromJson(Map<String, dynamic>.from(body['data'] as Map));
    }
    throw VendasLojaException((body['message'] ?? body['error']) as String? ?? 'Não foi possível carregar o relatório.');
  }

  /// `null` quando o saldo do mês não está disponível — é um complemento,
  /// não deve derrubar o relatório de vendas do dia (que é o principal).
  static Future<SaldoMensal?> buscarSaldoMensal(String cnpj, DateTime mesReferencia) async {
    try {
      final uri = Uri.parse('$_base/api/relatorio/saldo-mensal/${_mmyyyy(mesReferencia)}/$cnpj');
      final r = await http.get(uri).timeout(_timeout);
      final body = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
      if (r.statusCode == 200 && body['success'] == true) {
        return SaldoMensal.fromJson(Map<String, dynamic>.from(body['data'] as Map));
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

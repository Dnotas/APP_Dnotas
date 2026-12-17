import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import '../core/theme/tokens.dart';
import '../services/vendas_loja_api.dart';
import 'carregando_animado.dart';

enum _Estado { carregando, pronto, vazio, erro }

/// Dashboard de vendas de balcão (NFC-e/NF-e) — mesmos dados e lógica do
/// portal dnotas.com.br/vendas, só que direto no app.
class ResumoVendasLoja extends StatefulWidget {
  const ResumoVendasLoja({super.key, required this.cnpj});
  final String cnpj;

  @override
  State<ResumoVendasLoja> createState() => _ResumoVendasLojaState();
}

class _ResumoVendasLojaState extends State<ResumoVendasLoja> {
  // O dia de hoje normalmente ainda está em processamento fiscal (o próprio
  // backend avisa "Emissões em Andamento") — por padrão mostra o último dia
  // já fechado; dá pra avançar até hoje pelo seletor se quiser conferir.
  DateTime _dia = DateTime.now().subtract(const Duration(days: 1));
  _Estado _estado = _Estado.carregando;
  String _erro = '';
  RelatorioVendasDia? _relatorio;
  SaldoMensal? _saldo;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void didUpdateWidget(covariant ResumoVendasLoja old) {
    super.didUpdateWidget(old);
    if (old.cnpj != widget.cnpj) _carregar();
  }

  Future<void> _carregar() async {
    if (widget.cnpj.isEmpty) {
      setState(() => _estado = _Estado.vazio);
      return;
    }
    setState(() => _estado = _Estado.carregando);
    try {
      final relatorio = await VendasLojaApi.buscarVendasDoDia(widget.cnpj, _dia);
      final saldo = await VendasLojaApi.buscarSaldoMensal(widget.cnpj, _dia);
      if (!mounted) return;
      setState(() {
        _relatorio = relatorio;
        _saldo = saldo;
        _estado = relatorio.totalRegistros == 0 ? _Estado.vazio : _Estado.pronto;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _estado = _Estado.erro;
      });
    }
  }

  void _mudarDia(int delta) {
    setState(() => _dia = _dia.add(Duration(days: delta)));
    _carregar();
  }

  bool _mesmoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _ehHoje => _mesmoDia(_dia, DateTime.now());
  bool get _ehOntem => _mesmoDia(_dia, DateTime.now().subtract(const Duration(days: 1)));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _seletorDeDia(),
        const SizedBox(height: DnSpace.md),
        switch (_estado) {
          _Estado.carregando => const CarregandoAnimado(rotulo: 'Buscando vendas do dia...'),
          _Estado.erro => _caixaInfo(
              icone: CupertinoIcons.wifi_slash,
              titulo: 'Não foi possível carregar',
              mensagem: _erro,
              acao: _carregar,
            ),
          _Estado.vazio => _caixaInfo(
              icone: CupertinoIcons.tray,
              titulo: 'Nenhuma venda nesse dia',
              mensagem: widget.cnpj.isEmpty ? 'Empresa não identificada.' : 'Tente escolher outra data.',
            ),
          _Estado.pronto => _conteudo(),
        },
      ],
    );
  }

  Widget _seletorDeDia() => Row(
        children: [
          _botaoSeta(CupertinoIcons.chevron_left, () => _mudarDia(-1)),
          Expanded(
            child: Center(
              child: Text(
                _ehHoje
                    ? 'Hoje · ${_fmtDia(_dia)}'
                    : (_ehOntem ? 'Ontem · ${_fmtDia(_dia)}' : _fmtDia(_dia)),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DnColors.textPrimary),
              ),
            ),
          ),
          _botaoSeta(CupertinoIcons.chevron_right, _ehHoje ? null : () => _mudarDia(1)),
        ],
      );

  Widget _botaoSeta(IconData icone, VoidCallback? onToque) => Material(
        color: DnColors.surfaceRaised,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onToque,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icone, size: 15, color: onToque == null ? DnColors.border : DnColors.textPrimary),
          ),
        ),
      );

  Widget _caixaInfo({required IconData icone, required String titulo, required String mensagem, VoidCallback? acao}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: DnSpace.xl),
        child: Column(
          children: [
            Icon(icone, size: 40, color: DnColors.textSecondary),
            const SizedBox(height: DnSpace.md),
            Text(titulo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
            const SizedBox(height: 4),
            Text(mensagem, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: DnColors.textSecondary)),
            if (acao != null) ...[
              const SizedBox(height: DnSpace.md),
              OutlinedButton(onPressed: acao, child: const Text('Tentar novamente')),
            ],
          ],
        ),
      );

  Widget _conteudo() {
    final r = _relatorio!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Total do dia — bloco preto, igual ao portal.
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: DnColors.action, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(CupertinoIcons.graph_square, size: 16, color: DnColors.onAction),
                  const SizedBox(width: 6),
                  const Text('Total do Dia', style: TextStyle(color: DnColors.onAction, fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: DnSpace.md),
              Text(
                _fmtMoeda(r.totalGeral),
                style: const TextStyle(color: DnColors.onAction, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.6),
              ),
              Text('Valor total de vendas', style: TextStyle(color: DnColors.onAction.withOpacity(0.6), fontSize: 12.5)),
              const SizedBox(height: DnSpace.lg),
              Row(
                children: [
                  _statMini('Vendas', '${r.totalRegistros}'),
                  const SizedBox(width: DnSpace.xl),
                  _statMini('Formas de Pagamento', '${r.totaisPorFormaPagamento.length}'),
                ],
              ),
              if (r.totaisPorFormaPagamento.isNotEmpty) ...[
                const SizedBox(height: DnSpace.md),
                Container(height: 1, color: Colors.white.withOpacity(0.12)),
                const SizedBox(height: DnSpace.sm),
                for (final item in r.totaisPorFormaPagamento) _linhaFormaPagamento(item),
              ],
            ],
          ),
        ),
        const SizedBox(height: DnSpace.md),
        if (_saldo != null) _cartaoSaldo(_saldo!),
      ],
    );
  }

  Widget _statMini(String rotulo, String valor) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11)),
          const SizedBox(height: 2),
          Text(valor, style: const TextStyle(color: DnColors.onAction, fontSize: 15, fontWeight: FontWeight.w700)),
        ],
      );

  Widget _linhaFormaPagamento(VendaFormaPagamento item) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(_iconeFormaPagamento(item.formaPagamento), size: 15, color: Colors.white.withOpacity(0.7)),
            const SizedBox(width: DnSpace.sm),
            Expanded(
              child: Text(item.formaPagamento, style: const TextStyle(color: DnColors.onAction, fontSize: 13, fontWeight: FontWeight.w500)),
            ),
            Text(
              '${item.quantidade} ${item.quantidade == 1 ? 'venda' : 'vendas'}',
              style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11.5),
            ),
            const SizedBox(width: DnSpace.sm),
            Text(_fmtMoeda(item.total), style: const TextStyle(color: DnColors.onAction, fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _cartaoSaldo(SaldoMensal s) {
    final positivo = s.saldo > 0;
    final negativo = s.saldo < 0;
    final cor = positivo ? DnColors.success : (negativo ? DnColors.danger : DnColors.textPrimary);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: DnColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: DnColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.chart_bar, size: 16, color: DnColors.textPrimary),
              const SizedBox(width: 6),
              Text('Saldo do Mês (${s.mes})', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
            ],
          ),
          const SizedBox(height: DnSpace.md),
          Text(_fmtMoeda(s.saldo), style: TextStyle(color: cor, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
          const Text('Faturamento - Compras do mês', style: TextStyle(color: DnColors.textSecondary, fontSize: 12)),
          const SizedBox(height: DnSpace.md),
          _linhaSaldo('Faturamento Total', 'Vendas NFC-e + NFe (Receita)', s.faturamentoTotal),
          const SizedBox(height: DnSpace.sm),
          _linhaSaldo('Valor de Compras', 'Compras NF-e (Despesas)', s.valorCompras),
          if (s.percentualCompras != null && (positivo || negativo)) ...[
            const SizedBox(height: DnSpace.md),
            Text(
              'Saldo está ${positivo ? 'positivo' : 'negativo'} — Percentual de Compras sobre o Faturamento: '
              '${s.percentualCompras!.toStringAsFixed(2).replaceAll('.', ',')}%',
              style: TextStyle(color: cor, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _linhaSaldo(String rotulo, String desc, double valor) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rotulo, style: const TextStyle(fontSize: 13, color: DnColors.textPrimary)),
                Text(desc, style: const TextStyle(fontSize: 11, color: DnColors.textSecondary)),
              ],
            ),
          ),
          Text(_fmtMoeda(valor), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
        ],
      );

  static IconData _iconeFormaPagamento(String forma) {
    final f = forma.toLowerCase();
    if (f.contains('pix')) return CupertinoIcons.qrcode;
    if (f.contains('dinheiro')) return CupertinoIcons.money_dollar;
    if (f.contains('credito')) return CupertinoIcons.creditcard;
    if (f.contains('debito')) return CupertinoIcons.creditcard_fill;
    if (f.contains('cheque')) return CupertinoIcons.doc_text;
    if (f.contains('boleto')) return CupertinoIcons.barcode;
    if (f.contains('transferencia')) return CupertinoIcons.building_2_fill;
    if (f.contains('vale')) return CupertinoIcons.tag;
    return CupertinoIcons.creditcard;
  }

  static String _fmtDia(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _fmtMoeda(double v) {
    final s = v.toStringAsFixed(2).replaceAll('.', ',');
    final partes = s.split(',');
    final inteiro = partes[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
    return 'R\$ $inteiro,${partes[1]}';
  }
}

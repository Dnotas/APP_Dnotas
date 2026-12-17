import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../widgets/carregando_animado.dart';
import '../../data/marketplace_repository.dart';
import '../../state/pendentes_controller.dart' show CargaEstado, mensagemDe;
import 'estado_view.dart';
import 'estilo.dart';
import 'marketplace_pill.dart';
import 'periodo_chip.dart';

class _TotalMarketplace {
  int qtd = 0;
  double valor = 0;
}

/// Resumo de vendas por marketplace (Shein, Mercado Livre, Shopee…) com
/// filtro de período — usado na aba Relatórios enquanto o relatório da loja
/// (vendas por forma de pagamento) está fora do ar.
class ResumoVendasMarketplace extends StatefulWidget {
  const ResumoVendasMarketplace({super.key, required this.cnpj, required this.repo});
  final String cnpj;
  final MarketplaceRepository repo;

  @override
  State<ResumoVendasMarketplace> createState() => _ResumoVendasMarketplaceState();
}

class _ResumoVendasMarketplaceState extends State<ResumoVendasMarketplace> {
  static const _maxPaginas = 50; // trava de segurança: até 1.500 notas por período

  int _dias = 30;
  CargaEstado _estado = CargaEstado.carregando;
  String _erro = '';
  final Map<String, _TotalMarketplace> _porMarketplace = {};
  double _totalGeral = 0;
  int _qtdGeral = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _estado = CargaEstado.carregando);
    try {
      final porMkt = <String, _TotalMarketplace>{};
      var totalGeral = 0.0;
      var qtdGeral = 0;
      var pagina = 1;
      var totalApi = 1;
      while (qtdGeral < totalApi && pagina <= _maxPaginas) {
        final r = await widget.repo.emitidas(widget.cnpj, pagina: pagina, dias: _dias);
        totalApi = r.total;
        if (r.notas.isEmpty) break;
        for (final n in r.notas) {
          final t = porMkt.putIfAbsent(n.marketplace, _TotalMarketplace.new);
          t.qtd++;
          t.valor += n.valor;
          totalGeral += n.valor;
          qtdGeral++;
        }
        pagina++;
      }
      if (!mounted) return;
      setState(() {
        _porMarketplace
          ..clear()
          ..addAll(porMkt);
        _totalGeral = totalGeral;
        _qtdGeral = qtdGeral;
        _estado = qtdGeral == 0 ? CargaEstado.vazio : CargaEstado.pronto;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = mensagemDe(e);
        _estado = CargaEstado.erro;
      });
    }
  }

  void _mudarDias(int d) {
    if (d == _dias) return;
    setState(() => _dias = d);
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, DnSpace.md),
          child: Row(
            children: [
              const Expanded(
                child: Text('VENDAS POR MARKETPLACE', style: MkTexto.rotulo),
              ),
              PeriodoChip(dias: _dias, onSelecionar: _mudarDias),
            ],
          ),
        ),
        switch (_estado) {
          CargaEstado.carregando => const CarregandoAnimado(rotulo: 'Buscando vendas do marketplace...'),
          CargaEstado.erro => SizedBox(
              height: 260,
              child: EstadoView(icone: Icons.cloud_off_outlined, mensagem: _erro, acao: 'Tentar novamente', onAcao: _carregar),
            ),
          CargaEstado.vazio => const SizedBox(
              height: 260,
              child: EstadoView(
                icone: Icons.inbox_outlined,
                mensagem: 'Nenhuma venda de marketplace no período',
              ),
            ),
          _ => _conteudo(),
        },
      ],
    );
  }

  Widget _conteudo() {
    final itens = _porMarketplace.entries.toList()..sort((a, b) => b.value.valor.compareTo(a.value.valor));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(DnSpace.lg),
          decoration: BoxDecoration(color: DnColors.surface, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total vendido', style: TextStyle(fontSize: 12.5, color: DnColors.textSecondary)),
              const SizedBox(height: 4),
              Text(
                formatarMoeda(_totalGeral),
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -0.7, color: DnColors.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                '$_qtdGeral ${_qtdGeral == 1 ? 'nota emitida' : 'notas emitidas'}',
                style: const TextStyle(fontSize: 13, color: DnColors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: DnSpace.md),
        for (final e in itens) ...[
          Container(
            padding: const EdgeInsets.all(DnSpace.lg),
            margin: const EdgeInsets.only(bottom: DnSpace.sm),
            decoration: BoxDecoration(color: DnColors.surface, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                MarketplacePill(e.key),
                const SizedBox(width: DnSpace.md),
                Expanded(
                  child: Text(
                    '${e.value.qtd} ${e.value.qtd == 1 ? 'nota' : 'notas'}',
                    style: const TextStyle(fontSize: 13, color: DnColors.textSecondary),
                  ),
                ),
                Text(
                  formatarMoeda(e.value.valor),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: DnColors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

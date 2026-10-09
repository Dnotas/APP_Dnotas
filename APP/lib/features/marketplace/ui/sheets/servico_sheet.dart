import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/emitidas_controller.dart';
import '../../state/pendentes_controller.dart' show mensagemDe;
import '../compartilhar.dart';
import '../widgets/estilo.dart';
import 'sheet_base.dart';

/// Abre a escolha de serviço; se a etiqueta for gerada, recarrega as emitidas para atualizar o selo.
Future<void> abrirServico(
  BuildContext context,
  NotaEmitida nota,
  EmitidasController controller, {
  List<Cotacao>? cotacoesIniciais,
}) async {
  final gerou = await abrirSheet<bool>(
    context,
    (_) => ServicoSheet(nota: nota, controller: controller, cotacoesIniciais: cotacoesIniciais),
  );
  if (gerou == true) await controller.carregar();
}

/// Opções fixas quando não há cotação disponível.
final _fixas = [
  Cotacao(servicoId: '03298', nome: 'Correios PAC', preco: 0),
  Cotacao(servicoId: '03220', nome: 'Correios SEDEX', preco: 0),
];

class ServicoSheet extends StatefulWidget {
  const ServicoSheet({super.key, required this.nota, required this.controller, this.cotacoesIniciais});
  final NotaEmitida nota;
  final EmitidasController controller;
  final List<Cotacao>? cotacoesIniciais;

  @override
  State<ServicoSheet> createState() => _ServicoSheetState();
}

class _ServicoSheetState extends State<ServicoSheet> {
  List<Cotacao>? _opcoes;
  bool _semPreco = false;
  String? _escolhido;
  bool _gerando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    final iniciais = widget.cotacoesIniciais;
    if (iniciais != null && iniciais.isNotEmpty) {
      _opcoes = iniciais;
    } else {
      _buscar();
    }
  }

  Future<void> _buscar() async {
    List<Cotacao> lista;
    try {
      lista = await widget.controller.cotacoes(widget.nota.id);
    } catch (_) {
      lista = const [];
    }
    if (!mounted) return;
    setState(() {
      _semPreco = lista.isEmpty;
      _opcoes = lista.isEmpty ? _fixas : lista;
    });
  }

  Future<void> _gerar(BuildContext botaoContext) async {
    final id = _escolhido;
    if (id == null || _gerando) return;
    final origem = origemDe(botaoContext);
    setState(() {
      _gerando = true;
      _erro = null;
    });
    try {
      final doc = await widget.controller.baixar(widget.nota.id, DocumentoTipo.etiquetaDanfe, servicoId: id);
      await compartilharDocumento(doc, origem: origem);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _gerando = false;
        _erro = mensagemDe(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final opcoes = _opcoes;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetCabecalho(titulo: 'Serviço de envio', subtitulo: 'NF ${widget.nota.numero} · ${widget.nota.destinatario}'),
        if (opcoes == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: DnSpace.xxl),
            child: Center(child: SpinnerPequeno(tamanho: 24)),
          )
        else
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
              children: [for (final c in opcoes) _opcao(c)],
            ),
          ),
        if (_erro != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.sm, DnSpace.xl, 0),
            child: Text(_erro!, style: const TextStyle(fontSize: 13, color: DnColors.danger)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.lg, DnSpace.xl, DnSpace.lg),
          child: Builder(
            builder: (botaoContext) => FilledButton(
              onPressed: _escolhido == null || _gerando ? null : () => _gerar(botaoContext),
              style: estiloPrimario(altura: 48),
              child: _gerando
                  ? const SpinnerPequeno(cor: DnColors.textSecondary, tamanho: 18)
                  : const Text('Gerar etiqueta'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _opcao(Cotacao c) {
    final selecionada = _escolhido == c.servicoId;
    final detalhe = _semPreco
        ? null
        : [formatarMoeda(c.preco), if (c.prazoDias != null) '${c.prazoDias} ${c.prazoDias == 1 ? 'dia útil' : 'dias úteis'}']
            .join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: DnSpace.sm),
      child: Material(
        color: DnColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DnRadius.card),
          side: BorderSide(color: selecionada ? DnColors.action : DnColors.border, width: selecionada ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _gerando ? null : () => setState(() => _escolhido = c.servicoId),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.md, DnSpace.sm, DnSpace.md),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.nome,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
                      if (detalhe != null) ...[
                        const SizedBox(height: 2),
                        Text(detalhe, style: MkTexto.mono.copyWith(fontSize: 13, color: DnColors.textSecondary)),
                      ],
                    ],
                  ),
                ),
                Radio<String>(
                  value: c.servicoId,
                  groupValue: _escolhido,
                  onChanged: _gerando ? null : (v) => setState(() => _escolhido = v),
                  fillColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected) ? DnColors.action : DnColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

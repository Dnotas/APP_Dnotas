import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/emitidas_controller.dart';
import '../../state/pendentes_controller.dart' show mensagemDe;
import '../compartilhar.dart';
import '../widgets/estilo.dart';
import 'sheet_base.dart';

/// Abre a busca de um envio já feito para pedir a coleta reversa dos Correios
/// vinculada a ele; se a etiqueta for gerada, recarrega as emitidas.
Future<void> abrirReversaVinculadaSheet(BuildContext context, EmitidasController controller) async {
  final gerou = await abrirSheet<bool>(context, (_) => ReversaVinculadaSheet(controller: controller));
  if (gerou == true) await controller.carregar();
}

class _Servico {
  const _Servico(this.id, this.nome);
  final String id;
  final String nome;
}

const _servicosReversa = [_Servico('03301', 'Correios PAC'), _Servico('03247', 'Correios SEDEX')];

class ReversaVinculadaSheet extends StatefulWidget {
  const ReversaVinculadaSheet({super.key, required this.controller});
  final EmitidasController controller;

  @override
  State<ReversaVinculadaSheet> createState() => _ReversaVinculadaSheetState();
}

class _ReversaVinculadaSheetState extends State<ReversaVinculadaSheet> {
  final _busca = TextEditingController();
  Timer? _debounce;
  bool _buscando = false;
  List<EnvioParaReversa>? _resultados;
  EnvioParaReversa? _escolhido;
  String _servicoId = _servicosReversa.first.id;
  bool _confirmando = false;
  String? _erro;

  @override
  void dispose() {
    _debounce?.cancel();
    _busca.dispose();
    super.dispose();
  }

  void _aoDigitar(String texto) {
    _debounce?.cancel();
    setState(() {
      _escolhido = null;
      _erro = null;
    });
    final alvo = texto.trim();
    if (alvo.length < 2) {
      setState(() => _resultados = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () => _buscar(alvo));
  }

  Future<void> _buscar(String busca) async {
    setState(() => _buscando = true);
    List<EnvioParaReversa> lista;
    try {
      lista = await widget.controller.repo.buscarEnviosParaReversa(widget.controller.cnpj, busca);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buscando = false;
        _erro = mensagemDe(e);
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _buscando = false;
      _resultados = lista;
    });
  }

  Future<void> _confirmar(BuildContext botaoContext) async {
    final envio = _escolhido;
    if (envio == null || _confirmando) return;
    final origem = origemDe(botaoContext);
    setState(() {
      _confirmando = true;
      _erro = null;
    });
    try {
      final doc = await widget.controller.repo
          .gerarEtiquetaReversaVinculada(widget.controller.cnpj, idEnvio: envio.idEnvio, servicoId: _servicoId);
      if (mounted) await compartilharDocumento(doc, origem: origem);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _confirmando = false;
        _erro = 'Não foi possível confirmar agora, mas a coleta reversa pode já ter sido registrada nos Correios — '
            'confira a lista de emitidas antes de tentar de novo. (${mensagemDe(e)})';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final resultados = _resultados;
    final escolhido = _escolhido;
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetCabecalho(
            titulo: 'Coleta reversa de um envio',
            subtitulo: 'Busque pelo destinatário, NF ou código de rastreio já enviado',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DnSpace.xl),
            child: TextField(
              key: const ValueKey('campo_busca_envio'),
              controller: _busca,
              onChanged: _aoDigitar,
              style: const TextStyle(color: DnColors.textPrimary, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Nome, NF ou rastreio',
                hintStyle: const TextStyle(color: DnColors.textSecondary),
                isDense: true,
                filled: true,
                fillColor: DnColors.surfaceRaised,
                prefixIcon: const Icon(Icons.search, color: DnColors.textSecondary, size: 20),
                contentPadding: const EdgeInsets.symmetric(horizontal: DnSpace.md, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(DnRadius.button), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: DnSpace.md),
          if (_buscando)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: DnSpace.lg),
              child: Center(child: SpinnerPequeno(tamanho: 24)),
            )
          else if (resultados != null && resultados.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DnSpace.xl, vertical: DnSpace.md),
              child: Text('Nenhum envio encontrado.', style: MkTexto.secundario),
            )
          else if (resultados != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
              child: Column(children: [for (final e in resultados) _cartaoEnvio(e)]),
            ),
          if (escolhido != null) ...[
            const _Secao('SERVIÇO DE RETORNO'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
              child: Column(children: [for (final s in _servicosReversa) _opcaoServico(s)]),
            ),
          ],
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.sm, DnSpace.xl, 0),
              child: Text(_erro!, style: const TextStyle(fontSize: 13, color: DnColors.danger)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.lg, DnSpace.xl, DnSpace.lg),
            child: Builder(
              builder: (botaoContext) => ElevatedButton(
                onPressed: escolhido == null || _confirmando ? null : () => _confirmar(botaoContext),
                style: estiloPrimario(altura: 48),
                child: _confirmando
                    ? const SpinnerPequeno(cor: DnColors.onAction, tamanho: 18)
                    : const Text('Confirmar coleta reversa'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cartaoEnvio(EnvioParaReversa e) {
    final selecionado = _escolhido?.idEnvio == e.idEnvio;
    final detalhes =
        [if (e.nnf != null) 'NF ${e.nnf}', if (e.codRastreio != null) e.codRastreio, if (e.servico != null) e.servico]
            .join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: DnSpace.sm),
      child: Material(
        color: DnColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DnRadius.card),
          side: selecionado ? const BorderSide(color: DnColors.action, width: 1.5) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _escolhido = e),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.md, DnSpace.lg, DnSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.destinatario ?? 'Destinatário não informado',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
                if (detalhes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(detalhes, style: MkTexto.secundario),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _opcaoServico(_Servico s) {
    final selecionado = _servicoId == s.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: DnSpace.sm),
      child: Material(
        color: DnColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DnRadius.card),
          side: selecionado ? const BorderSide(color: DnColors.action, width: 1.5) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _servicoId = s.id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, DnSpace.md, DnSpace.sm, DnSpace.md),
            child: Row(
              children: [
                Expanded(
                  child:
                      Text(s.nome, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
                ),
                Radio<String>(
                  value: s.id,
                  groupValue: _servicoId,
                  onChanged: (v) => setState(() => _servicoId = v!),
                  fillColor: WidgetStateProperty.resolveWith(
                    (st) => st.contains(WidgetState.selected) ? DnColors.action : DnColors.textSecondary,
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

class _Secao extends StatelessWidget {
  const _Secao(this.titulo);
  final String titulo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.lg, DnSpace.xl, DnSpace.sm),
        child: Text(titulo, style: MkTexto.rotulo),
      );
}

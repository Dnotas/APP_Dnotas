import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/marketplace_repository.dart';
import '../../state/emitidas_controller.dart';
import '../../state/pendentes_controller.dart' show mensagemDe;
import '../compartilhar.dart';
import '../widgets/estilo.dart';
import 'sheet_base.dart';

/// Resultado do `PacoteSheet`: o que avisar depois que ele fecha (aviso de falha
/// parcial, ou erro) — `null` quando tudo saiu bem e sem nenhuma nota com problema.
class _SaidaPacote {
  const _SaidaPacote.sucesso([this.aviso]) : erro = null;
  const _SaidaPacote.erro(String this.erro) : aviso = null;
  final String? aviso;
  final String? erro;
}

/// Abre o sheet de impressão em lote; ao fechar, avisa o usuário se algo deu
/// errado ou se parte das etiquetas não saiu.
Future<void> abrirPacoteSheet(
    BuildContext context, EmitidasController controller) async {
  final saida = await abrirSheet<_SaidaPacote>(
      context, (_) => PacoteSheet(controller: controller));
  if (saida == null || !context.mounted) return;
  final msg = saida.erro ?? saida.aviso;
  if (msg != null)
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class PacoteSheet extends StatefulWidget {
  const PacoteSheet({super.key, required this.controller});
  final EmitidasController controller;

  @override
  State<PacoteSheet> createState() => _PacoteSheetState();
}

class _PacoteSheetState extends State<PacoteSheet> {
  static const _chavePacoteSalvo = 'nfe_market_pacote_lote';
  static const _formatos = [
    ('10x15', 'Etiqueta + DANFE (10x15)', 'PDF para impressora térmica'),
    ('so-etiqueta', 'Só etiqueta', 'Sem o DANFE'),
    ('lado-a-lado', 'Etiqueta e DANFE lado a lado', 'Para impressora comum'),
  ];

  late final _peso =
      TextEditingController(text: _fmt(MarketplaceRepository.pacote['peso']!));
  late final _altura = TextEditingController(
      text: _fmt(MarketplaceRepository.pacote['altura']!));
  late final _largura = TextEditingController(
      text: _fmt(MarketplaceRepository.pacote['largura']!));
  late final _comprimento = TextEditingController(
      text: _fmt(MarketplaceRepository.pacote['comprimento']!));
  String _formato = '10x15';
  bool _processando = false;

  static String _fmt(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void initState() {
    super.initState();
    _carregarPacoteSalvo();
  }

  Future<void> _carregarPacoteSalvo() async {
    final json =
        await widget.controller.repo.session.store.read(_chavePacoteSalvo);
    if (json == null || !mounted) return;
    try {
      final m = Map<String, dynamic>.from(jsonDecode(json) as Map);
      setState(() {
        _peso.text = _fmt(m['peso'] as num);
        _altura.text = _fmt(m['altura'] as num);
        _largura.text = _fmt(m['largura'] as num);
        _comprimento.text = _fmt(m['comprimento'] as num);
      });
    } catch (_) {
      // pacote salvo corrompido/incompleto: mantém o padrão já preenchido
    }
  }

  @override
  void dispose() {
    _peso.dispose();
    _altura.dispose();
    _largura.dispose();
    _comprimento.dispose();
    super.dispose();
  }

  num _numero(TextEditingController c, String chave) =>
      num.tryParse(c.text.replaceAll(',', '.')) ??
      MarketplaceRepository.pacote[chave]!;

  Map<String, num> _lerPacote() => {
        'peso': _numero(_peso, 'peso'),
        'altura': _numero(_altura, 'altura'),
        'largura': _numero(_largura, 'largura'),
        'comprimento': _numero(_comprimento, 'comprimento'),
      };

  Future<void> _confirmar() async {
    if (_processando) return;
    setState(() => _processando = true);
    final pacote = _lerPacote();
    _SaidaPacote saida;
    try {
      await widget.controller.repo.session.store
          .write(_chavePacoteSalvo, jsonEncode(pacote));
      final erro = await widget.controller
          .imprimirSelecionadas(formato: _formato, pacote: pacote);
      if (erro != null) {
        saida = _SaidaPacote.erro(erro);
      } else {
        final doc = widget.controller.ultimoDocumentoGerado;
        if (doc != null && mounted)
          await compartilharDocumento(doc, origem: origemDe(context));
        saida = _SaidaPacote.sucesso(doc?.avisoFalhas);
      }
    } catch (e) {
      saida = _SaidaPacote.erro(mensagemDe(e));
    }
    if (mounted) Navigator.of(context).pop(saida);
  }

  @override
  Widget build(BuildContext context) {
    final qtd = widget.controller.selecionados.length;
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetCabecalho(
            titulo: 'Imprimir em lote',
            subtitulo:
                qtd == 1 ? '1 nota selecionada' : '$qtd notas selecionadas',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DnSpace.xl),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: _CampoNumero(
                            rotulo: 'Peso (kg)', controller: _peso)),
                    const SizedBox(width: DnSpace.md),
                    Expanded(
                        child: _CampoNumero(
                            rotulo: 'Altura (cm)', controller: _altura)),
                  ],
                ),
                const SizedBox(height: DnSpace.md),
                Row(
                  children: [
                    Expanded(
                        child: _CampoNumero(
                            rotulo: 'Largura (cm)', controller: _largura)),
                    const SizedBox(width: DnSpace.md),
                    Expanded(
                        child: _CampoNumero(
                            rotulo: 'Comprimento (cm)',
                            controller: _comprimento)),
                  ],
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
                DnSpace.xl, DnSpace.lg, DnSpace.xl, DnSpace.sm),
            child: Text('FORMATO DA ETIQUETA', style: MkTexto.rotulo),
          ),
          for (final (valor, titulo, subtitulo) in _formatos)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
              child: _OpcaoFormato(
                titulo: titulo,
                subtitulo: subtitulo,
                ativo: _formato == valor,
                habilitado: !_processando,
                onToque: () => setState(() => _formato = valor),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                DnSpace.xl, DnSpace.lg, DnSpace.xl, DnSpace.lg),
            child: ElevatedButton(
              onPressed: _processando ? null : _confirmar,
              style: estiloPrimario(),
              child: _processando
                  ? const SpinnerPequeno(cor: DnColors.onAction)
                  : const Text('Gerar e compartilhar'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CampoNumero extends StatelessWidget {
  const _CampoNumero({required this.rotulo, required this.controller});
  final String rotulo;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo,
              style:
                  const TextStyle(fontSize: 12, color: DnColors.textSecondary)),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: DnColors.textPrimary, fontSize: 15),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: DnColors.surfaceRaised,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: DnSpace.md, vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DnRadius.button),
                  borderSide: BorderSide.none),
            ),
          ),
        ],
      );
}

class _OpcaoFormato extends StatelessWidget {
  const _OpcaoFormato({
    required this.titulo,
    required this.subtitulo,
    required this.ativo,
    required this.habilitado,
    required this.onToque,
  });
  final String titulo;
  final String subtitulo;
  final bool ativo;
  final bool habilitado;
  final VoidCallback onToque;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: habilitado ? 1 : 0.5,
        child: InkWell(
          onTap: habilitado ? onToque : null,
          borderRadius: BorderRadius.circular(DnRadius.card),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo,
                          style: TextStyle(
                              fontSize: 15,
                              color: DnColors.textPrimary,
                              fontWeight:
                                  ativo ? FontWeight.w600 : FontWeight.w400)),
                      const SizedBox(height: 2),
                      Text(subtitulo,
                          style: const TextStyle(
                              fontSize: 12, color: DnColors.textSecondary)),
                    ],
                  ),
                ),
                Icon(
                  ativo
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: ativo ? DnColors.action : DnColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      );
}

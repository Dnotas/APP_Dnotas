import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../data/nfe_market_api.dart';
import '../../state/emitidas_controller.dart';
import '../../state/pendentes_controller.dart' show mensagemDe;
import '../compartilhar.dart';
import '../widgets/estilo.dart';
import 'servico_sheet.dart';
import 'sheet_base.dart';

/// Resultado do sheet de downloads: o que fazer depois que ele fecha.
class _Saida {
  const _Saida.servico([this.cotacoes]) : erro = null, recarregar = false;
  const _Saida.erro(String this.erro) : cotacoes = null, recarregar = false;
  const _Saida.recarregar() : cotacoes = null, erro = null, recarregar = true;
  final List<Cotacao>? cotacoes;
  final String? erro;
  final bool recarregar;
}

/// Abre os downloads da nota. Encaminha para a escolha de serviço ou mostra erro quando preciso;
/// depois de baixar Etiqueta + DANFE, recarrega as emitidas.
Future<void> abrirDownloads(BuildContext context, NotaEmitida nota, EmitidasController controller) async {
  final saida = await abrirSheet<_Saida>(context, (_) => DownloadsSheet(nota: nota, controller: controller));
  if (saida == null) return;
  if (saida.recarregar) {
    // etiqueta gerada agora: atualiza o selo da nota (como no seletor de serviço)
    await controller.carregar();
    return;
  }
  if (!context.mounted) return;
  if (saida.erro != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saida.erro!)));
    return;
  }
  await abrirServico(context, nota, controller, cotacoesIniciais: saida.cotacoes);
}

class DownloadsSheet extends StatefulWidget {
  const DownloadsSheet({super.key, required this.nota, required this.controller});
  final NotaEmitida nota;
  final EmitidasController controller;

  @override
  State<DownloadsSheet> createState() => _DownloadsSheetState();
}

class _DownloadsSheetState extends State<DownloadsSheet> {
  DocumentoTipo? _baixando;

  Future<void> _baixar(DocumentoTipo tipo, BuildContext itemContext) async {
    if (_baixando != null) return;
    setState(() => _baixando = tipo);
    final origem = origemDe(itemContext);
    _Saida? saida;
    try {
      final doc = await widget.controller.baixar(widget.nota.id, tipo);
      await compartilharDocumento(doc, origem: origem);
      if (tipo == DocumentoTipo.etiquetaDanfe) saida = const _Saida.recarregar();
    } on NfeMarketException catch (e) {
      saida = e.tipo == NfeMarketErro.servicoIndefinido ? _Saida.servico(e.cotacoes) : _Saida.erro(e.mensagem);
    } catch (e) {
      saida = _Saida.erro(mensagemDe(e));
    }
    if (mounted) Navigator.of(context).pop(saida);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.nota;
    final ocupado = _baixando != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetCabecalho(titulo: 'NF ${n.numero}', subtitulo: n.destinatario),
        if (n.etiquetaStatus == EtiquetaStatus.aguardandoServico)
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.lg, 0, DnSpace.lg, DnSpace.sm),
            child: _Item(
              icone: Icons.local_post_office_outlined,
              titulo: 'Escolher serviço (PAC/SEDEX)',
              subtitulo: 'Necessário para gerar a etiqueta',
              destaque: true,
              habilitado: !ocupado,
              onToque: (_) => Navigator.of(context).pop(const _Saida.servico()),
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.sm, DnSpace.xl, DnSpace.sm),
          child: Text('DOCUMENTOS', style: MkTexto.rotulo),
        ),
        for (final (tipo, icone, titulo, sub) in const [
          (DocumentoTipo.etiquetaDanfe, Icons.local_shipping_outlined, 'Etiqueta + DANFE (10x15)', 'PDF para impressora térmica'),
          (DocumentoTipo.danfe, Icons.description_outlined, 'Só DANFE', 'PDF da nota fiscal'),
          (DocumentoTipo.xml, Icons.code, 'XML', 'Arquivo da NF-e'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
            child: _Item(
              icone: icone,
              titulo: titulo,
              subtitulo: sub,
              carregando: _baixando == tipo,
              habilitado: !ocupado,
              onToque: (ctx) => _baixar(tipo, ctx),
            ),
          ),
        const SizedBox(height: DnSpace.lg),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    required this.onToque,
    this.carregando = false,
    this.habilitado = true,
    this.destaque = false,
  });
  final IconData icone;
  final String titulo;
  final String subtitulo;
  final void Function(BuildContext itemContext) onToque;
  final bool carregando;
  final bool habilitado;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final raio = BorderRadius.circular(DnRadius.card);
    return Opacity(
      opacity: habilitado || carregando ? 1 : 0.5,
      child: Material(
        color: destaque ? DnColors.surfaceRaised : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: raio,
          side: destaque ? const BorderSide(color: DnColors.warning) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: habilitado ? () => onToque(context) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: DnSpace.sm, vertical: DnSpace.md),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: destaque ? DnColors.surface : DnColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(DnRadius.button),
                  ),
                  child: Icon(icone, size: 20, color: destaque ? DnColors.warning : DnColors.textPrimary),
                ),
                const SizedBox(width: DnSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600, color: DnColors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(subtitulo, style: const TextStyle(fontSize: 12, color: DnColors.textSecondary)),
                    ],
                  ),
                ),
                SizedBox(
                  width: 24,
                  child: carregando
                      ? const SpinnerPequeno(tamanho: 18)
                      : Icon(destaque ? Icons.chevron_right : Icons.ios_share,
                          size: 18, color: DnColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

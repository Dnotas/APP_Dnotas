import 'package:flutter/material.dart';
import '../../../../core/theme/tokens.dart';
import '../../data/cep_service.dart';
import '../../data/nfe_market_api.dart';
import '../../state/emitidas_controller.dart';
import '../../state/pendentes_controller.dart' show mensagemDe;
import '../compartilhar.dart';
import '../widgets/estilo.dart';
import 'sheet_base.dart';

/// O que avisar depois que a sheet fecha: `null` quando o usuário desistiu sem
/// enviar nada (nenhum reload necessário); com resultado quando algo foi
/// efetivamente criado no servidor — em ambos os casos a lista precisa recarregar
/// pra mostrar a troca nova, e `mensagem` (quando não nula) vai num aviso.
class _SaidaTroca {
  const _SaidaTroca.sucesso() : mensagem = null;
  const _SaidaTroca.pendente(String this.mensagem);
  final String? mensagem;
}

/// Abre o formulário de etiqueta de troca (modoReversa: false) ou de coleta
/// reversa avulsa (modoReversa: true) — mesmo formulário dos dois lados,
/// só muda quais campos são obrigatórios e qual endpoint é chamado. Se algo foi
/// gerado (mesmo que a etiqueta ainda esteja pendente nos Correios), recarrega a
/// lista de emitidas pra ela aparecer.
Future<void> abrirTrocaSheet(BuildContext context, EmitidasController controller,
    {required bool modoReversa, CepService? cepService}) async {
  final saida = await abrirSheet<_SaidaTroca>(
      context, (_) => TrocaSheet(controller: controller, modoReversa: modoReversa, cepService: cepService));
  if (saida == null) return;
  await controller.carregar();
  if (saida.mensagem != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saida.mensagem!)));
  }
}

class TrocaSheet extends StatefulWidget {
  const TrocaSheet({super.key, required this.controller, required this.modoReversa, this.cepService});
  final EmitidasController controller;
  final bool modoReversa;
  final CepService? cepService;

  @override
  State<TrocaSheet> createState() => _TrocaSheetState();
}

class _TrocaSheetState extends State<TrocaSheet> {
  late final _cepService = widget.cepService ?? CepService();
  final _nome = TextEditingController();
  final _cpfCnpj = TextEditingController();
  final _email = TextEditingController();
  final _cep = TextEditingController();
  final _numero = TextEditingController();
  final _logradouro = TextEditingController();
  final _complemento = TextEditingController();
  final _bairro = TextEditingController();
  final _cidade = TextEditingController();
  final _uf = TextEditingController();
  final _peso = TextEditingController();
  final _altura = TextEditingController();
  final _largura = TextEditingController();
  final _comprimento = TextEditingController();
  final _observacao = TextEditingController();
  late final _cepFocus = FocusNode()..addListener(_aoMudarFocoDoCep);
  bool _processando = false;

  @override
  void dispose() {
    for (final c in [
      _nome, _cpfCnpj, _email, _cep, _numero, _logradouro, _complemento, _bairro, _cidade, _uf,
      _peso, _altura, _largura, _comprimento, _observacao,
    ]) {
      c.dispose();
    }
    _cepFocus.dispose();
    super.dispose();
  }

  void _aoMudarFocoDoCep() {
    if (_cepFocus.hasFocus) return;
    final digitos = _cep.text.replaceAll(RegExp(r'\D'), '');
    if (digitos.length != 8) return;
    _cepService.buscar(digitos).then((endereco) {
      if (endereco == null || !mounted) return;
      setState(() {
        _logradouro.text = endereco.logradouro;
        if (_complemento.text.trim().isEmpty) _complemento.text = endereco.complemento ?? '';
        _bairro.text = endereco.bairro;
        _cidade.text = endereco.cidade;
        _uf.text = endereco.uf;
      });
    });
  }

  void _avisar(String msg) =>
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));

  num? _valorNumerico(TextEditingController c) => num.tryParse(c.text.trim().replaceAll(',', '.'));

  String? _validar() {
    if (_nome.text.trim().isEmpty || _cep.text.replaceAll(RegExp(r'\D'), '').length != 8) {
      return 'Nome e CEP são obrigatórios.';
    }
    if (widget.modoReversa) {
      if (_cpfCnpj.text.trim().isEmpty) return 'CPF/CNPJ do cliente é obrigatório para coleta reversa.';
      if (_email.text.trim().isEmpty) return 'E-mail do cliente é obrigatório para coleta reversa.';
    }
    final altura = _valorNumerico(_altura);
    final largura = _valorNumerico(_largura);
    final comprimento = _valorNumerico(_comprimento);
    if (altura == null || largura == null || comprimento == null) {
      return 'Altura, largura e comprimento são obrigatórios.';
    }
    final peso = _peso.text.trim().isEmpty ? null : _valorNumerico(_peso);
    if (peso != null && peso > 30) {
      return 'Esse peso parece alto demais — os Correios aceitam pacotes de até 30kg.';
    }
    if (altura > 105 || largura > 105 || comprimento > 105) {
      return 'Altura, largura e comprimento devem ser de até 105cm cada.';
    }
    return null;
  }

  Future<void> _confirmar() async {
    if (_processando) return;
    final erro = _validar();
    if (erro != null) {
      _avisar(erro);
      return;
    }
    setState(() => _processando = true);
    try {
      final pacote = <String, num>{
        if (_peso.text.trim().isNotEmpty) 'peso': _valorNumerico(_peso)!,
        'altura': _valorNumerico(_altura)!,
        'largura': _valorNumerico(_largura)!,
        'comprimento': _valorNumerico(_comprimento)!,
      };
      final pessoa = <String, dynamic>{
        'nome': _nome.text.trim(),
        if (_cpfCnpj.text.trim().isNotEmpty) 'cpfCnpj': _cpfCnpj.text.replaceAll(RegExp(r'\D'), ''),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        'cep': _cep.text.replaceAll(RegExp(r'\D'), ''),
        'logradouro': _logradouro.text.trim(),
        'numero': _numero.text.trim(),
        if (_complemento.text.trim().isNotEmpty) 'complemento': _complemento.text.trim(),
        'bairro': _bairro.text.trim(),
        'cidade': _cidade.text.trim(),
        'uf': _uf.text.trim(),
      };
      final observacao = _observacao.text.trim().isEmpty ? null : _observacao.text.trim();
      final doc = widget.modoReversa
          ? await widget.controller.repo
              .gerarEtiquetaReversaAvulsa(widget.controller.cnpj, remetente: pessoa, pacote: pacote, observacao: observacao)
          : await widget.controller.repo
              .gerarEtiquetaTroca(widget.controller.cnpj, destinatario: pessoa, pacote: pacote, observacao: observacao);
      if (mounted) await compartilharDocumento(doc, origem: origemDe(context));
      if (mounted) Navigator.of(context).pop(const _SaidaTroca.sucesso());
    } on NfeMarketException catch (e) {
      if (!mounted) return;
      if (e.tipo == NfeMarketErro.etiquetaPendente) {
        // A troca já foi criada no servidor — fecha a sheet em vez de deixar o
        // usuário reenviar o formulário e gerar uma troca duplicada.
        Navigator.of(context).pop(_SaidaTroca.pendente(e.mensagem));
      } else {
        _avisar(mensagemDe(e));
        setState(() => _processando = false);
      }
    } catch (e) {
      if (mounted) {
        _avisar(mensagemDe(e));
        setState(() => _processando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetCabecalho(
            titulo: widget.modoReversa ? 'Coleta reversa avulsa' : 'Etiqueta de troca',
            subtitulo: widget.modoReversa
                ? 'Os Correios buscam o produto com o cliente'
                : 'Gera uma etiqueta de envio avulsa, sem nota fiscal',
          ),
          const _Secao('DADOS DO CLIENTE'),
          _campo('Nome', _nome, key: 'nome'),
          _linha([
            _campo('CPF/CNPJ', _cpfCnpj, key: 'cpfCnpj', teclado: TextInputType.number),
            _campo('E-mail', _email, key: 'email', teclado: TextInputType.emailAddress),
          ]),
          const _Secao('ENDEREÇO'),
          _linha([
            _campo('CEP', _cep, key: 'cep', teclado: TextInputType.number, focusNode: _cepFocus),
            _campo('Número', _numero, key: 'numero'),
          ]),
          _campo('Logradouro', _logradouro, key: 'logradouro'),
          _linha([
            _campo('Complemento', _complemento, key: 'complemento'),
            _campo('Bairro', _bairro, key: 'bairro'),
          ]),
          _linha([
            _campo('Cidade', _cidade, key: 'cidade'),
            _campo('UF', _uf, key: 'uf'),
          ]),
          const _Secao('PACOTE'),
          _linha([
            _campo('Peso (kg)', _peso, key: 'peso', teclado: const TextInputType.numberWithOptions(decimal: true)),
            _campo('Altura (cm)', _altura, key: 'altura', teclado: const TextInputType.numberWithOptions(decimal: true)),
          ]),
          _linha([
            _campo('Largura (cm)', _largura, key: 'largura', teclado: const TextInputType.numberWithOptions(decimal: true)),
            _campo('Comprimento (cm)', _comprimento, key: 'comprimento', teclado: const TextInputType.numberWithOptions(decimal: true)),
          ]),
          const _Secao('OBSERVAÇÃO (OPCIONAL)'),
          _campo('Descrição do conteúdo', _observacao, key: 'observacao'),
          Padding(
            padding: const EdgeInsets.fromLTRB(DnSpace.xl, DnSpace.lg, DnSpace.xl, DnSpace.lg),
            child: ElevatedButton(
              onPressed: _processando ? null : _confirmar,
              style: estiloPrimario(),
              child: _processando ? const SpinnerPequeno(cor: DnColors.onAction) : const Text('Gerar etiqueta'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linha(List<Widget> campos) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: DnSpace.xl),
        child: Row(
          children: [
            for (var i = 0; i < campos.length; i++) ...[
              if (i > 0) const SizedBox(width: DnSpace.md),
              Expanded(child: campos[i]),
            ],
          ],
        ),
      );

  Widget _campo(String rotulo, TextEditingController controller,
      {required String key, TextInputType? teclado, FocusNode? focusNode}) {
    final semLinha = !['cpfCnpj', 'email', 'cep', 'numero', 'complemento', 'bairro', 'cidade', 'uf', 'peso', 'altura', 'largura', 'comprimento']
        .contains(key);
    final campo = Padding(
      padding: EdgeInsets.only(bottom: DnSpace.md, left: semLinha ? DnSpace.xl : 0, right: semLinha ? DnSpace.xl : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: const TextStyle(fontSize: 12, color: DnColors.textSecondary)),
          const SizedBox(height: 4),
          TextField(
            key: ValueKey('campo_$key'),
            controller: controller,
            focusNode: focusNode,
            keyboardType: teclado,
            style: const TextStyle(color: DnColors.textPrimary, fontSize: 15),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: DnColors.surfaceRaised,
              contentPadding: const EdgeInsets.symmetric(horizontal: DnSpace.md, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(DnRadius.button), borderSide: BorderSide.none),
            ),
          ),
        ],
      ),
    );
    return campo;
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

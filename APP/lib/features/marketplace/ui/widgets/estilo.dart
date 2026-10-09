import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/tokens.dart';

/// Estilos compartilhados do Marketplace (monocromático, números monoespaçados).
class MkTexto {
  static const mono = TextStyle(fontFamily: 'monospace', fontFeatures: [FontFeature.tabularFigures()]);
  static const rotulo = TextStyle(
    fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: DnColors.textSecondary,
  );
  static const secundario = TextStyle(fontSize: 13, color: DnColors.textSecondary, height: 1.3);
}

final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');

String formatarMoeda(double v) => _moeda.format(v);

String _dois(int n) => n.toString().padLeft(2, '0');

/// `dd/MM HH:mm` no fuso local (não depende de dados de localidade).
String formatarDiaHora(DateTime d) {
  final l = d.toLocal();
  return '${_dois(l.day)}/${_dois(l.month)} ${_dois(l.hour)}:${_dois(l.minute)}';
}

/// `dd/MM/yyyy HH:mm` no fuso local.
String formatarDataHora(DateTime d) {
  final l = d.toLocal();
  return '${_dois(l.day)}/${_dois(l.month)}/${l.year} ${_dois(l.hour)}:${_dois(l.minute)}';
}

/// Duração respeitando "reduzir movimento".
Duration duracaoMovimento(BuildContext context, Duration d) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

ButtonStyle estiloPrimario({double altura = 44}) => FilledButton.styleFrom(
      backgroundColor: DnColors.action,
      foregroundColor: DnColors.onAction,
      disabledBackgroundColor: DnColors.border,
      disabledForegroundColor: DnColors.textSecondary,
      minimumSize: Size(0, altura),
      padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DnRadius.button)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

ButtonStyle estiloContorno({double altura = 44, Color cor = DnColors.textSecondary}) => OutlinedButton.styleFrom(
      foregroundColor: cor,
      minimumSize: Size(0, altura),
      padding: const EdgeInsets.symmetric(horizontal: DnSpace.lg),
      side: const BorderSide(color: DnColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DnRadius.button)),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );

/// Spinner pequeno usado em botões e rodapés.
class SpinnerPequeno extends StatelessWidget {
  const SpinnerPequeno({super.key, this.cor = DnColors.textPrimary, this.tamanho = 16});
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamanho,
        height: tamanho,
        child: CircularProgressIndicator(strokeWidth: 2, color: cor),
      );
}

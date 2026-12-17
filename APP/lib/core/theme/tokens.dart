import 'package:flutter/material.dart';

/// Paleta clara, igual ao portal web (marketplace.dnotas.com.br): fundo quase
/// branco, cartões brancos com borda fina, preto como cor de ação/destaque.
class DnColors {
  static const bg = Color(0xFFF4F3F1);
  static const surface = Color(0xFFFCFBFA);
  /// Barra/Sheet/AppBar do tema — off-white suave, igual ao header do portal.
  static const chrome = Color(0xFFFCFBFA);
  static const surfaceRaised = Color(0xFFEFEDEA);
  static const border = Color(0xFFE3E0DC);
  static const textPrimary = Color(0xFF000000);
  static const textSecondary = Color(0xFF6B7280);
  static const action = Color(0xFF000000);
  static const onAction = Color(0xFFFFFFFF);
  static const success = Color(0xFF16A34A);
  static const danger = Color(0xFFDC2626);
  static const warning = Color(0xFFD97706);
}

class DnRadius {
  static const card = 12.0;
  static const button = 8.0;
  static const pill = 12.0;
}

class DnSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

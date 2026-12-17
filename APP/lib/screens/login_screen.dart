import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../mixins/update_checker_mixin.dart';
import '../core/theme/tokens.dart';
import '../features/marketplace/ui/widgets/estilo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with UpdateCheckerMixin {
  final _formKey = GlobalKey<FormState>();
  final _cnpjController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _cnpjController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _formatCnpj(String value) {
    value = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (value.length > 14) value = value.substring(0, 14);
    
    if (value.length > 12) {
      return '${value.substring(0, 2)}.${value.substring(2, 5)}.${value.substring(5, 8)}/${value.substring(8, 12)}-${value.substring(12)}';
    } else if (value.length > 8) {
      return '${value.substring(0, 2)}.${value.substring(2, 5)}.${value.substring(5, 8)}/${value.substring(8)}';
    } else if (value.length > 5) {
      return '${value.substring(0, 2)}.${value.substring(2, 5)}.${value.substring(5)}';
    } else if (value.length > 2) {
      return '${value.substring(0, 2)}.${value.substring(2)}';
    }
    return value;
  }

  Future<void> _handleLogin() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.entrando) return;
    if (!_formKey.currentState!.validate()) return;

    final cnpj = _cnpjController.text.replaceAll(RegExp(r'[^0-9]'), '');

    final success = await authProvider.signInComNfeMarket(
      cnpj: cnpj,
      senha: _passwordController.text,
    );

    // Sucesso: a raiz (main.dart) observa `isAuthenticated` e troca pra
    // HomeScreen sozinha — mesmo padrão que o logout já usa pro caminho
    // inverso. Nenhuma navegação explícita aqui.
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage ?? 'Erro ao fazer login', style: const TextStyle(color: DnColors.onAction)),
          backgroundColor: DnColors.danger,
        ),
      );
    }
  }

  Widget _campo(
    String rotulo,
    TextEditingController controller, {
    required String key,
    TextInputType? teclado,
    bool obscure = false,
    int? maxLength,
    void Function(String)? onChanged,
    Widget? sufixo,
    required String? Function(String?) validator,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: DnColors.textPrimary),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: ValueKey('campo_$key'),
            controller: controller,
            keyboardType: teclado,
            keyboardAppearance: Brightness.light,
            obscureText: obscure,
            maxLength: maxLength,
            onChanged: onChanged,
            style: const TextStyle(color: DnColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w400),
            cursorColor: DnColors.textPrimary,
            decoration: InputDecoration(
              counterText: '',
              isDense: true,
              filled: true,
              fillColor: DnColors.surface,
              suffixIcon: sufixo,
              contentPadding: const EdgeInsets.symmetric(horizontal: DnSpace.md, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(DnRadius.button), borderSide: const BorderSide(color: DnColors.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(DnRadius.button), borderSide: const BorderSide(color: DnColors.border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(DnRadius.button), borderSide: const BorderSide(color: DnColors.textPrimary, width: 1.5)),
              errorStyle: const TextStyle(color: DnColors.danger),
            ),
            validator: validator,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DnColors.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(DnSpace.xl),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/logo_dnotas.png',
                          height: 32,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'DNOTAS',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.3, color: DnColors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: DnSpace.xxl),
                  const Text(
                    'Bem-vindo de volta',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: DnColors.textPrimary),
                  ),
                  const SizedBox(height: DnSpace.xs),
                  const Text(
                    'Acesse o portal com o CNPJ da sua empresa.',
                    style: TextStyle(fontSize: 14, color: DnColors.textSecondary),
                  ),
                  const SizedBox(height: DnSpace.xxl),
                  _campo(
                    'CNPJ',
                    _cnpjController,
                    key: 'cnpj',
                    teclado: TextInputType.number,
                    onChanged: (value) {
                      final formatted = _formatCnpj(value);
                      if (formatted != value) {
                        _cnpjController.value = TextEditingValue(
                          text: formatted,
                          selection: TextSelection.collapsed(offset: formatted.length),
                        );
                      }
                    },
                    validator: (value) {
                      final digitos = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                      if (digitos.length != 14) return 'CNPJ deve ter 14 dígitos';
                      return null;
                    },
                  ),
                  const SizedBox(height: DnSpace.md),
                  _campo(
                    'Senha',
                    _passwordController,
                    key: 'senha',
                    teclado: TextInputType.number,
                    obscure: !_isPasswordVisible,
                    maxLength: 6,
                    sufixo: IconButton(
                      icon: Icon(
                        _isPasswordVisible ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                        size: 19,
                        color: DnColors.textSecondary,
                      ),
                      onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Informe a senha';
                      return null;
                    },
                  ),
                  const SizedBox(height: DnSpace.xs),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: DnSpace.xs),
                    child: Text(
                      'Senha padrão: 6 primeiros dígitos do CNPJ',
                      style: const TextStyle(fontSize: 12, color: DnColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: DnSpace.xl),
                  Consumer<AuthProvider>(
                    builder: (context, authProvider, child) => ElevatedButton(
                      onPressed: authProvider.entrando ? null : _handleLogin,
                      style: estiloPrimario(altura: 48),
                      child: authProvider.entrando
                          ? const SpinnerPequeno(cor: DnColors.onAction)
                          : const Text('Entrar'),
                    ),
                  ),
                  const SizedBox(height: DnSpace.lg),
                  TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Entre em contato conosco para criar sua conta', style: TextStyle(color: DnColors.onAction)),
                          backgroundColor: DnColors.action,
                        ),
                      );
                    },
                    child: const Text(
                      'Precisa de uma conta? Entre em contato',
                      style: TextStyle(color: DnColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
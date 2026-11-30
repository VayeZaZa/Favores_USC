import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../services/auth_service.dart';
import '../../utils/validators.dart';
import 'favores_brand.dart';
import '../home/home_shell.dart';
import 'register_screen.dart';

/// Pantalla de Inicio de Sesión (RF02)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.correoInicial});

  /// Correo recién registrado para facilitar el primer inicio de sesión.
  final String? correoInicial;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Tono azul noche tomado del fondo de la ilustración del búho.
  static const _navy = Color(0xFF0D1534);
  static const _panelBlue = Color(0xFF28365F);
  static const _softBlue = Color(0xFFA9BDE9);
  static const _gold = Color(0xFFFFD981);

  final _formKey = GlobalKey<FormState>();
  late final _correoController = TextEditingController(
    text: widget.correoInicial ?? '',
  );
  final _passwordController = TextEditingController();
  late final _authService = AuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;
  String? _errorMessage;

  @override
  void dispose() {
    _correoController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final usuario = await _authService.iniciarSesion(
        correo: _correoController.text,
        password: _passwordController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('¡Bienvenido, ${usuario.nombre}!'),
          backgroundColor: AppTheme.successColor,
        ),
      );

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const HomeShell()),
        (_) => false,
      );
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      setState(() {
        _errorMessage = errorStr;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handlePasswordRecovery() async {
    final emailError = Validators.validateEmail(_correoController.text);
    if (emailError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Escribe tu correo primero. $emailError'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    try {
      await _authService.enviarEnlaceRecuperacion(
        correo: _correoController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enviamos un enlace para restablecer tu contraseña.'),
          backgroundColor: AppTheme.successColor,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No pudimos enviar el enlace: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  void _openRegister() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: _pantalla(context),
      );

  Widget _pantalla(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      bottomNavigationBar: _AuthFooter(
        backgroundColor: _navy,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _navy,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 24,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(13, 4, 13, 0),
                          child: Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.maybePop(context),
                                tooltip: 'Volver',
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                padding: EdgeInsets.zero,
                              ),
                              const Spacer(),
                              const FavoresBrand(
                                foregroundColor: Colors.white,
                                accentColor: _gold,
                                surfaceColor: _panelBlue,
                              ),
                            ],
                          ),
                        ),
                        const _LoginHero(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 10, 22, 17),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_errorMessage != null) ...[
                                  _LoginError(message: _errorMessage!),
                                  const SizedBox(height: 10),
                                ],
                                Theme(
                                  data: Theme.of(context).copyWith(
                                    inputDecorationTheme:
                                        const InputDecorationTheme(
                                          filled: true,
                                          fillColor: _panelBlue,
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 15,
                                            vertical: 13,
                                          ),
                                          labelStyle: TextStyle(
                                            color: _softBlue,
                                            fontSize: 12,
                                          ),
                                          hintStyle: TextStyle(
                                            color: _softBlue,
                                            fontSize: 12,
                                          ),
                                          prefixIconColor: Colors.white,
                                          suffixIconColor: Colors.white,
                                          border: BordeCampo(
                                            borderRadius: BorderRadius.all(
                                              Radius.circular(22),
                                            ),
                                            borderSide: BorderSide.none,
                                          ),
                                          enabledBorder: BordeCampo(
                                            borderRadius: BorderRadius.all(
                                              Radius.circular(22),
                                            ),
                                            borderSide: BorderSide.none,
                                          ),
                                          focusedBorder: BordeCampo(
                                            borderRadius: BorderRadius.all(
                                              Radius.circular(22),
                                            ),
                                            borderSide: BorderSide(
                                              color: _softBlue,
                                              width: 1.4,
                                            ),
                                          ),
                                          errorBorder: BordeCampo(
                                            borderRadius: BorderRadius.all(
                                              Radius.circular(22),
                                            ),
                                            borderSide: BorderSide(
                                              color: AppTheme.errorColor,
                                            ),
                                          ),
                                          focusedErrorBorder:
                                              BordeCampo(
                                                borderRadius: BorderRadius.all(
                                                  Radius.circular(22),
                                                ),
                                                borderSide: BorderSide(
                                                  color: AppTheme.errorColor,
                                                  width: 1.4,
                                                ),
                                              ),
                                        ),
                                  ),
                                  child: Column(
                                    children: [
                                      TextFormField(
                                        controller: _correoController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        validator: Validators.validateEmail,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: 'Correo electrónico',
                                          prefixIcon: Icon(
                                            Icons.mail_outline_rounded,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      TextFormField(
                                        controller: _passwordController,
                                        obscureText: _obscurePassword,
                                        validator: Validators.validatePassword,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'Contraseña',
                                          prefixIcon: const Icon(
                                            Icons.lock_outline_rounded,
                                          ),
                                          suffixIcon: IconButton(
                                            tooltip: _obscurePassword
                                                ? 'Mostrar contraseña'
                                                : 'Ocultar contraseña',
                                            icon: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_off
                                                  : Icons.visibility,
                                              size: 18,
                                            ),
                                            onPressed: () => setState(
                                              () => _obscurePassword =
                                                  !_obscurePassword,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      height: 30,
                                      child: Checkbox(
                                        value: _rememberMe,
                                        onChanged: (value) => setState(
                                          () => _rememberMe = value ?? false,
                                        ),
                                        activeColor: const Color(0xFF748DBF),
                                        side: const BorderSide(
                                          color: _softBlue,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Text(
                                      'Recordarme',
                                      style: TextStyle(
                                        color: _softBlue,
                                        fontSize: 11,
                                      ),
                                    ),
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: _handlePasswordRecovery,
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            padding: EdgeInsets.zero,
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle: const TextStyle(
                                              fontSize: 10,
                                            ),
                                          ),
                                          child: const Text(
                                            '¿Olvidaste tu contraseña?',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                                SizedBox(
                                  height: 46,
                                  child: ElevatedButton(
                                    onPressed: _isLoading ? null : _handleLogin,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _gold,
                                      foregroundColor: _navy,
                                      shape: const StadiumBorder(),
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    child: _isLoading
                                        ? const SizedBox(
                                            width: 19,
                                            height: 19,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: _navy,
                                            ),
                                          )
                                        : const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text('Entrar'),
                                              SizedBox(width: 9),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 17,
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 9),
                                Row(
                                  children: [
                                    Expanded(
                                      child: const SizedBox.shrink(),
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 9,
                                      ),
                                      child: Text(
                                        '¿No tienes cuenta?',
                                        style: TextStyle(
                                          color: _softBlue,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 40,
                                  child: OutlinedButton(
                                    onPressed: _openRegister,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _softBlue,
                                      side: BorderSide.none,
                                      backgroundColor: Colors.white
                                          .withValues(alpha: 0.08),
                                      shape: const StadiumBorder(),
                                      textStyle: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text('Regístrate'),
                                        SizedBox(width: 8),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 15,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LoginHero extends StatelessWidget {
  const _LoginHero();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/icon arriba para inicio de sesion.png',
      width: double.infinity,
      fit: BoxFit.fitWidth,
      alignment: Alignment.topCenter,
    );
  }
}

class _AuthFooter extends StatelessWidget {
  const _AuthFooter({required this.backgroundColor});

  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColor,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 112,
          width: double.infinity,
        ),
      ),
    );
  }
}

class _LoginError extends StatelessWidget {
  const _LoginError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppTheme.errorColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: const TextStyle(color: Color(0xFFFFC3C9), fontSize: 12),
      ),
    );
  }
}

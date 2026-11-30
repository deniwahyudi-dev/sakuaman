import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../theme/saku_theme.dart';
import '../widgets/ambient_mesh_background.dart';
import '../widgets/bouncy_touch_wrapper.dart';
import '../widgets/saku_logo.dart';
import 'main_tab_screen.dart';

class AuthScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onThemeChanged;

  const AuthScreen({super.key, required this.isDark, required this.onThemeChanged});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Future<void> _submit() async {
    setState(() => _isLoading = true);
    HapticFeedback.lightImpact();

    String? error;
    if (_isLogin) {
      error = await AuthService.instance.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      error = await AuthService.instance.signUp(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    }

    if (error == null) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        CupertinoPageRoute(builder: (_) => MainTabScreen(initialIsDark: widget.isDark)),
      );
    } else {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: SakuTheme.crimsonRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = widget.isDark;
    final textColor = isDark ? Colors.white : SakuTheme.lightTextPrimary;
    final secondaryTextColor =
        isDark ? SakuTheme.darkTextSecondary : SakuTheme.lightTextSecondary;

    return Scaffold(
      backgroundColor: isDark ? SakuTheme.darkBg : SakuTheme.lightBg,
      body: AmbientMeshBackground(
        isDark: isDark,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 36),
                          SakuLogo(size: 52, isDark: isDark),
                          const SizedBox(height: 18),
                          Text(
                            _isLogin ? "Selamat datang\nkembali" : "Buat akun\nSakuAman",
                            style: TextStyle(
                              color: textColor,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.0,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _isLogin
                                ? "Masuk ke brankas keuangan lokal Anda"
                                : "Data tersimpan aman 100% di perangkat Anda",
                            style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 30),
                          if (!_isLogin) ...[
                            _buildField("NAMA LENGKAP", _nameController, false),
                            const SizedBox(height: 16),
                          ],
                          _buildField(
                            "EMAIL",
                            _emailController,
                            false,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: 16),
                          _buildField(
                            "KATA SANDI",
                            _passwordController,
                            true,
                            textInputAction: TextInputAction.done,
                          ),
                          const SizedBox(height: 28),
                          BouncyTouchWrapper(
                            scaleFactor: 0.97,
                            onTap: _isLoading ? null : _submit,
                            child: Container(
                              width: double.infinity,
                              height: 52,
                              decoration: BoxDecoration(
                                color: SakuTheme.electricBlue,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: SakuTheme.electricBlue.withValues(alpha: 0.30),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: _isLoading
                                    ? const CupertinoActivityIndicator(color: Colors.white)
                                    : Text(
                                        _isLogin ? "Masuk" : "Daftar Akun",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(height: 24),
                          Center(
                            child: BouncyTouchWrapper(
                              scaleFactor: 0.96,
                              onTap: () => setState(() => _isLogin = !_isLogin),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: RichText(
                                  text: TextSpan(
                                    style: TextStyle(
                                      color: secondaryTextColor,
                                      fontSize: 14,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: _isLogin
                                            ? "Belum punya akun? "
                                            : "Sudah punya akun? ",
                                      ),
                                      TextSpan(
                                        text: _isLogin ? "Daftar" : "Masuk",
                                        style: const TextStyle(
                                          color: SakuTheme.electricBlue,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller,
    bool isPassword, {
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
  }) {
    final bool isDark = widget.isDark;
    final secondaryColor =
        isDark ? SakuTheme.darkTextSecondary : SakuTheme.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            label,
            style: TextStyle(
              color: secondaryColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Container(
          decoration: SakuTheme.groupedCardDecoration(
            isDark: isDark,
            borderRadius: 16,
            darkOpacity: 0.85,
            lightOpacity: 0.88,
          ),
          child: TextField(
            controller: controller,
            obscureText: isPassword && _obscurePassword,
            keyboardType: keyboardType,
            textInputAction: textInputAction ?? TextInputAction.next,
            style: TextStyle(
              color: isDark ? Colors.white : SakuTheme.lightTextPrimary,
              fontSize: 15,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(
                        _obscurePassword ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
                        color: secondaryColor,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

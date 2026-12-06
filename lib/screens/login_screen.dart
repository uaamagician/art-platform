import 'package:material_ui/material_ui.dart';



import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/mascot.dart';
import '../widgets/seal_logo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  Future<void> _handleGoogleSignIn() async {
    setState(() {
      _isLoading = true;
    });
    final user = await _authService.signInWithGoogle();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
    if (user == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('登入失敗，請再試一次')));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: Navigator.of(context).canPop()
          ? AppBar(
              leading: TextButton(
                style: cancelButtonStyle(context),
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
              leadingWidth: 72,
            )
          : null,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SealLogo(size: 112),
              const SizedBox(height: 24),
              const HualaWordmark(height: 56),
              const SizedBox(height: 10),
              const HualaWordmark(height: 22, chinese: false),
              const SizedBox(height: 8),
              Text(
                '藝術投稿平台',
                style: TextStyle(
                  fontSize: 13,
                  letterSpacing: 4,
                  color: context.appColors.muted,
                ),
              ),
              const SizedBox(height: 56),
              _isLoading
                  ? const MascotLoading(size: 72)
                  : ElevatedButton(
                      onPressed: _handleGoogleSignIn,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('使用 Google 登入'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

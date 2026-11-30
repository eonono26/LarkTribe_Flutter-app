import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Google OAuth button. The app sends Google's signed ID token to the
/// Django API; the API verifies it and returns LarkTribe JWTs.
class GoogleAuthButton extends StatefulWidget {
  final VoidCallback onSuccess;
  final ValueChanged<String> onError;

  const GoogleAuthButton({
    super.key,
    required this.onSuccess,
    required this.onError,
  });

  @override
  State<GoogleAuthButton> createState() => _GoogleAuthButtonState();
}

class _GoogleAuthButtonState extends State<GoogleAuthButton> {
  bool _loading = false;

  Future<void> _continueWithGoogle() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
      final google = GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: serverClientId.isEmpty ? null : serverClientId,
      );
      final account = await google.signIn();
      if (account == null) return;
      final authentication = await account.authentication;
      final idToken = authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        widget.onError('Google did not return an ID token. Check the Android OAuth client configuration.');
        return;
      }
      final ok = await ApiService.instance.socialLogin('google', idToken);
      if (!ok) {
        widget.onError('Google sign-in could not be completed. Please try again.');
        return;
      }
      widget.onSuccess();
    } catch (_) {
      widget.onError('Google sign-in failed. Please check your connection and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _loading ? null : _continueWithGoogle,
      icon: _loading
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.g_mobiledata, size: 25),
      label: Text(_loading ? 'Connecting…' : 'Continue with Google'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.line),
        minimumSize: const Size(double.infinity, 50),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        textStyle: AppType.labelCaps(AppColors.ink),
      ),
    );
  }
}

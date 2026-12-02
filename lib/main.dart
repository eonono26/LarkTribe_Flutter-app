import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/api_service.dart';
import 'services/cart_provider.dart';
import 'services/wishlist_provider.dart';
import 'theme/app_theme.dart';
import 'screens/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.instance.init();
  await ApiService.instance.me(); // warms avatar / name if a session exists
  runApp(const LarktribeApp());
}

class LarktribeApp extends StatelessWidget {
  const LarktribeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartProvider()..refresh()),
        ChangeNotifierProvider(create: (_) => WishlistProvider()..refresh()),
      ],
      child: MaterialApp(
        title: 'LarkTribe',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        // Flutter web can lay out its very first frame in a ~1px-wide
        // viewport while the tab is still sizing, which throws a burst of
        // RenderFlex overflow errors. Give the app a sane minimum layout
        // width (clipped, state preserved) so that frame is harmless.
        builder: (context, child) {
          final w = MediaQuery.of(context).size.width;
          if (w >= 280 || child == null) return child ?? const SizedBox.shrink();
          return ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 320,
              maxWidth: 320,
              child: child,
            ),
          );
        },
        home: const _PrelaunchGate(),
      ),
    );
  }
}


class _PrelaunchGate extends StatefulWidget {
  const _PrelaunchGate();

  @override
  State<_PrelaunchGate> createState() => _PrelaunchGateState();
}

class _PrelaunchGateState extends State<_PrelaunchGate> {
  static const _seenKey = 'larktribe_prelaunch_explored_v1';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showWelcome());
  }

  Future<void> _showWelcome() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || prefs.getBool(_seenKey) == true) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'LarkTribe coming soon',
      barrierColor: Colors.black.withOpacity(.78),
      transitionDuration: const Duration(milliseconds: 550),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return SafeArea(
          child: Center(
            child: Material(
              color: const Color(0xFFF7F4EF),
              child: Container(
                width: 520,
                margin: const EdgeInsets.symmetric(horizontal: 22),
                padding: const EdgeInsets.fromLTRB(28, 42, 28, 38),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'A NEW WAY TO EXPERIENCE FASHION',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 9, letterSpacing: 2.6, color: Color(0xFF98744D)),
                    ),
                    const SizedBox(height: 24),
                    const Text('LarkTribe', style: TextStyle(fontFamily: 'serif', fontSize: 18, fontStyle: FontStyle.italic)),
                    const SizedBox(height: 12),
                    const Text(
                      'Coming soon.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'serif', fontSize: 42, height: 1.05, color: Color(0xFF171512)),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'We’re preparing a more considered way to discover, explore and experience the collection. Take a look around while we get ready.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, height: 1.7, color: Color(0xFF625C54)),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF171512),
                          foregroundColor: Colors.white,
                          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                        ),
                        onPressed: () async {
                          await prefs.setBool(_seenKey, true);
                          if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                        },
                        child: const Text('EXPLORE  →', style: TextStyle(fontSize: 11, letterSpacing: 2.2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'PREVIEW THE EXPERIENCE · OFFICIAL LAUNCH COMING SOON',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 8, letterSpacing: 1.2, color: Color(0xFF91877B)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween<double>(begin: .94, end: 1).animate(curved), child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => const MainShell();
}

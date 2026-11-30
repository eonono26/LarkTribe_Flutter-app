import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:larktribe/widgets/google_auth_button.dart';

void main() {
  testWidgets('Google sign-in action is available on the app auth screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GoogleAuthButton(
            onSuccess: () {},
            onError: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
  });
}

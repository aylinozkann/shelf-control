import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelfcontrol/main.dart';

class _UnusedFirebaseAuth implements FirebaseAuth {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Login and register screen test', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(
          auth: _UnusedFirebaseAuth(),
          onRegistering: (value) {},
        ),
      ),
    );

    expect(find.text('Log In'), findsNWidgets(2));
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    final registerButton =
        find.text("Don't have an account? Create Account");

    await tester.ensureVisible(registerButton);
    await tester.tap(registerButton);
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsNWidgets(2));
    expect(find.text('First Name'), findsOneWidget);
    expect(find.text('Last Name'), findsOneWidget);
    expect(find.text('Confirm Password'), findsOneWidget);
    expect(
      find.text('Already have an account? Log In'),
      findsOneWidget,
    );
  });
}
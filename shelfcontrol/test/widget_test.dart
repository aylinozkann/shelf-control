import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelfcontrol/main.dart';

class _UnusedFirebaseAuth implements FirebaseAuth {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('login screen can switch to account creation', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AuthScreen(auth: _UnusedFirebaseAuth())),
    );

    expect(find.text('Giriş yap'), findsNWidgets(2));
    expect(find.text('E-posta'), findsOneWidget);
    expect(find.text('Şifre'), findsOneWidget);

    await tester.tap(find.text('Hesabın yok mu? Hesap oluştur'));
    await tester.pump();

    expect(find.text('Hesap oluştur'), findsNWidgets(2));
    expect(find.text('Zaten hesabın var mı? Giriş yap'), findsOneWidget);
  });
}

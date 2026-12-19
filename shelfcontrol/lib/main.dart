import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'auth_screen.dart';
import 'firebase_options.dart';
import 'home_screen.dart';

export 'auth_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF152D28)),
      ),
      home: AuthGate(auth: FirebaseAuth.instance),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.auth});

  final FirebaseAuth auth;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<User?> _authStream;
  final _isRegistering = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _authStream = widget.auth.authStateChanges();
  }

  @override
  void dispose() {
    _isRegistering.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _isRegistering,
      builder: (context, isRegistering, _) {
        return StreamBuilder<User?>(
          stream: _authStream,
          builder: (context, authSnapshot) {
            if (authSnapshot.hasError) {
              return const _AuthErrorScreen();
            }
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final user = authSnapshot.data;
            if (user == null || isRegistering) {
              return AuthScreen(
                auth: widget.auth,
                isRegistering: _isRegistering,
              );
            }

            return const HomeScreen();
          },
        );
      },
    );
  }
}

class _AuthErrorScreen extends StatelessWidget {
  const _AuthErrorScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Unable to load your session. Please restart the app and try again.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'user_code_service.dart';
import 'firebase_options.dart';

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
  bool isRegistering = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: widget.auth.authStateChanges(),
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
        if (user == null) {
          return AuthScreen(
            auth: widget.auth,
            onRegistering: (value) {
          setState(() {
             isRegistering = value;
          });
         },
        );
        }

        // Authentication alone is not enough. Wait until the Firestore
        // profile exists before opening HomeScreen.
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Text('Profile error: ${profileSnapshot.error}'),
                ),
              );
            }
            if (!profileSnapshot.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (!profileSnapshot.data!.exists) {
        if (isRegistering) {
          return const Scaffold(
         body: Center(child: CircularProgressIndicator()),
         );
          }

  return _CompleteProfileScreen(user: user);
}
            return HomeScreen();
          },
        );
      },
    );
  }
}

// Also repairs existing test accounts that have an Authentication account
// but no Firestore user profile, without deleting or registering again.
class _CompleteProfileScreen extends StatefulWidget {
  const _CompleteProfileScreen({required this.user});

  final User user;

  @override
  State<_CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<_CompleteProfileScreen> {
  final nameController = TextEditingController();
  final surnameController = TextEditingController();
  bool saving = false;
  String? errorText;

  @override
  void dispose() {
    nameController.dispose();
    surnameController.dispose();
    super.dispose();
  }

  Future<void> saveProfile() async {
    final name = nameController.text.trim();
    final surname = surnameController.text.trim();
    if (name.isEmpty || surname.isEmpty) {
      setState(() => errorText = 'Enter your name and surname.');
      return;
    }
    setState(() {
      saving = true;
      errorText = null;
    });
    try {
      await UserCodeService.createUserProfile(
        uid: widget.user.uid,
        email: widget.user.email ?? '',
        name: name,
        surname: surname,
      );
      // AuthGate's profile stream will switch to HomeScreen automatically.
    } on StateError catch (e) {
      // A simultaneous registration request may have created the profile.
      final profile = await FirebaseFirestore.instance
          .collection('users').doc(widget.user.uid).get();
      if (!profile.exists && mounted) {
        setState(() => errorText = e.message);
      }
    } catch (e) {
      if (mounted) setState(() => errorText = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complete profile')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Your account exists, but your Firestore profile '
                    'is missing. Complete it to continue.'),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: surnameController,
                  decoration: const InputDecoration(labelText: 'Surname'),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 12),
                  Text(errorText!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving ? null : saveProfile,
                  child: Text(saving ? 'Saving...' : 'Save profile'),
                ),
                
                TextButton(
                  onPressed: saving
                      ? null
                      : () => FirebaseAuth.instance.signOut(),
                  child: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.auth,
    required this.onRegistering,
  });

  final FirebaseAuth auth;
  final ValueChanged<bool> onRegistering;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _surnameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isCreatingAccount = false;
  bool _isSubmitting = false;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  String? _errorMessage;


  @override
  void dispose() {
    _emailController.dispose();
    _nameController.dispose();
    _surnameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
  final email = _emailController.text.trim();

  if (email.isEmpty || !email.contains('@')) {
    setState(() {
      _errorMessage = 'Please enter a valid email address first.';
    });
    return;
  }

  setState(() {
    _isSubmitting = true;
    _errorMessage = null;
  });

  try {
    await widget.auth.sendPasswordResetEmail(email: email); //Firebase'e şifre sıfırlama isteği gönderiyor.

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar( //İşlem başarılı olursa ekranda bilgilendirme mesajı gösteriyor.
        content: Text(
          'Password reset email sent. Please check your inbox.',
        ),
      ),
    );
  } on FirebaseAuthException catch (error) {
    if (mounted) {
      setState(() {
        _errorMessage = _authErrorMessage(error);
      });
    }
  } finally {
    if (mounted) {
      setState(() {
        _isSubmitting = false; // İşlem sürerken butonlara tekrar tekrar basılmasını önlemek için kullanılıyor.
      });
    }
  }
}

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    final isRegister = _isCreatingAccount;
    final onRegistering = widget.onRegistering;
    try {
      final email = _emailController.text.trim();
      final name = _isCreatingAccount ? _nameController.text.trim() : '';
      final surname = _isCreatingAccount ? _surnameController.text.trim() : '';
      final password = _passwordController.text;
      if (isRegister) {
       onRegistering(true);

       final credential = await widget.auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final user = credential.user;
        if (user == null) {
          throw StateError('Unable to create the user account.');
        }

        await UserCodeService.createUserProfile(
          uid: user.uid,
          email: email,
          name: name,
          surname: surname,
        );
      } else {
        await widget.auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = _authErrorMessage(error));
      }
    } on FirebaseException catch (error) {
      debugPrint('REGISTER FIREBASE ERROR: ${error.code} - ${error.message}');
      if (mounted) {
        setState(() => _errorMessage = error.message ?? error.code);
      }
    } catch (error) {
      debugPrint('REGISTER ERROR: $error');
      if (mounted) {
        setState(() => _errorMessage = error.toString());
      }
    } finally {
     if (isRegister) {
    onRegistering(false);
      }

      if (mounted) {
    setState(() => _isSubmitting = false);
     }
    }
   }

  String _authErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'An account with this email address already exists.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'Incorrect email or password.';
      case 'network-request-failed':
        return 'Unable to connect. Please check your internet connection.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase Console.';
      default:
        return 'The operation could not be completed (${error.code}). Please try again.';
    }
  }

  @override
  Widget build(BuildContext context) {
    const deepGreen = Color(0xFF187A62);
    const darkText = Color(0xFF193C36);
    const paleMint = Color(0xFFEAF7F1);
    const mutedText = Color(0xFF64827B);
    final title = _isCreatingAccount ? 'Create Account' : 'Log In';

    InputDecoration fieldDecoration(String label, IconData icon, {Widget? suffix}) {
      return InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: mutedText),
        prefixIcon: Icon(icon, color: deepGreen, size: 21),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFF7FBF9),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD1E7DD)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD1E7DD)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: deepGreen, width: 1.7),
        ),
      );
    }

    return Scaffold(
      backgroundColor: paleMint,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFBCEDDF), Color(0xFF81CCBF), Color(0xFFE4F6EF)],
            stops: [0, 0.52, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.88),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Icon(Icons.inventory_2_rounded,
                            color: deepGreen, size: 34),
                      ),
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'Shelf Control',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.1,
                        color: darkText,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Your home, organized.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF37695F), fontSize: 14),
                    ),
                    const SizedBox(height: 30),
                    Container(
                      padding: const EdgeInsets.fromLTRB(23, 27, 23, 22),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.96),
                        borderRadius: BorderRadius.circular(27),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1C176A57),
                            blurRadius: 26,
                            offset: Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 26,
                                color: darkText,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _isCreatingAccount
                                  ? 'Let’s get your home organized.'
                                  : 'Welcome back!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: mutedText, fontSize: 14),
                            ),
                            const SizedBox(height: 26),
                            if (_isCreatingAccount) ...[
                              TextFormField(
                                controller: _nameController,
                                autofillHints: const [AutofillHints.givenName],
                                decoration: fieldDecoration('First Name', Icons.person_outline_rounded),
                                validator: (value) => (value?.trim() ?? '').isEmpty
                                    ? 'Please enter your first name.' : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _surnameController,
                                autofillHints: const [AutofillHints.familyName],
                                decoration: fieldDecoration('Last Name', Icons.person_outline_rounded),
                                validator: (value) => (value?.trim() ?? '').isEmpty
                                    ? 'Please enter your last name.' : null,
                              ),
                              const SizedBox(height: 14),
                            ],
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              decoration: fieldDecoration('Email', Icons.mail_outline_rounded),
                              validator: (value) {
                                final email = value?.trim() ?? '';
                                return email.isEmpty || !email.contains('@')
                                    ? 'Please enter a valid email address.' : null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: !_isPasswordVisible,
                              autofillHints: const [AutofillHints.password],
                              decoration: fieldDecoration(
                                'Password', Icons.lock_outline_rounded,
                                suffix: IconButton(
                                  icon: Icon(_isPasswordVisible
                                      ? Icons.visibility_rounded
                                      : Icons.visibility_off_rounded,
                                      color: mutedText),
                                  onPressed: () => setState(
                                    () => _isPasswordVisible = !_isPasswordVisible,
                                  ),
                                ),
                              ),
                              validator: (value) => (value ?? '').length < 6
                                  ? 'Password must be at least 6 characters long.' : null,
                            ),
                            if (_isCreatingAccount) ...[
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _confirmPasswordController,
                                obscureText: !_isConfirmPasswordVisible,
                                decoration: fieldDecoration(
                                  'Confirm Password',
                                  Icons.lock_outline_rounded,
                                  suffix: IconButton(
                                    icon: Icon(
                                      _isConfirmPasswordVisible
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                      color: mutedText,
                                    ),
                                    onPressed: () => setState(() {
                                      _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                                    }),
                                  ),
                                ),
                                validator: (value) => value != _passwordController.text
                                    ? 'Passwords do not match.' : null,
                              ),
                            ] else ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isSubmitting ? null : _resetPassword,
                                  child: const Text('Forgot Password?',
                                      style: TextStyle(color: deepGreen, fontWeight: FontWeight.w600)),
                                ),
                              ),
                            ],
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 8),
                              Text(_errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Color(0xFFBC4141))),
                            ],
                            const SizedBox(height: 18),
                            SizedBox(
                              height: 51,
                              child: FilledButton(
                                onPressed: _isSubmitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  backgroundColor: deepGreen,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: _isSubmitting
                                    ? const SizedBox(
                                        width: 22, height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white,
                                        ),
                                      )
                                    : Text(title, style: const TextStyle(
                                        fontSize: 16, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(height: 13),
                            TextButton(
                              onPressed: _isSubmitting ? null : () {
                                setState(() {
                                  _isCreatingAccount = !_isCreatingAccount;
                                  _errorMessage = null;
                                });
                              },
                              child: Text(
                                _isCreatingAccount
                                    ? 'Already have an account? Log In'
                                    : "Don't have an account? Create Account",
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: deepGreen,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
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

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'firebase_options.dart';
import 'user_code_service.dart';

final registrationInProgress = ValueNotifier<bool>(false);
//Uygulamaya kayıt işleminin devam edip etmediğini söyleyecek:
//- true → Kullanıcı şu anda kayıt oluyor.
//- false → Kayıt işlemi devam etmiyor.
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

 
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.auth});

  final FirebaseAuth auth;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: registrationInProgress,
      builder: (context, isRegistering, child) {
        return StreamBuilder<User?>(
          stream: auth.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const _AuthErrorScreen();
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final user = snapshot.data;

            // Kayıt sürüyorsa kullanıcıyı kayıt ekranında tut.
            if (user == null || isRegistering) {
              return AuthScreen(auth: auth);
            }

            // Kayıt tamamlandıysa Firestore profilini kontrol et.
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, profileSnapshot) {
                if (profileSnapshot.hasError) {
                  return const Scaffold(
                    body: Center(
                      child: Text(
                        'Could not load your profile. Please try again.',
                      ),
                    ),
                  );
                }

                if (!profileSnapshot.hasData) {
                  return const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  );
                }

                final profile = profileSnapshot.data!;

                if (!profile.exists ||
                    profile.data()?['userCode'] == null) {
                  return Scaffold(
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Your account setup is incomplete.'),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: () => auth.signOut(),
                            child: const Text('Back to Login'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return HomeScreen();
              },
            );
          },
        );
      },
    );
  }
}



class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.auth});

  final FirebaseAuth auth;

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
    if (_isCreatingAccount) {
  registrationInProgress.value = true;
  }   

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final email = _emailController.text.trim();
      final name = _isCreatingAccount ? _nameController.text.trim() : '';
      final surname = _isCreatingAccount ? _surnameController.text.trim() : '';
      final password = _passwordController.text;
      if (_isCreatingAccount) {
        final credential = await widget.auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final user = credential.user;
        if (user == null) {
          throw StateError('Kullanıcı hesabı oluşturulamadı.');
        }



        
      try {
        // Önce kullanıcı profilini ve User Code'u kaydetmeyi deniyor.
        //Hata olursa Firebase'de profilin aslında kaydedilip kaydedilmediğini kontrol ediyor.
        //Profil başarıyla kaydedilmişse hesabı silmiyor.
        //Profil yoksa yeni oluşturulan Authentication hesabını silmeyi deniyor.
        //Silme başarılıysa giriş bilgilerini temizliyor ve kullanıcıya yeniden kayıt olmasını söylüyor.
        //Silme işlemi başarısızsa hesabın tamamen temizlendiğini varsaymıyor.
        await UserCodeService.createUserProfile(
          uid: user.uid,
          email: email,
          name: name,
          surname: surname,
        );
      } catch (error) {
        try {
          final profile = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get(const GetOptions(source: Source.server));

          if (profile.exists && profile.data()?['userCode'] != null) {
            return;
          }

          await user.delete();
          await widget.auth.signOut();

          if (mounted) {
            setState(() {
              _isCreatingAccount = true;
              _formKey.currentState?.reset();
              _emailController.clear();
              _nameController.clear();
              _surnameController.clear();
              _passwordController.clear();
              _confirmPasswordController.clear();
              _errorMessage =
                  'Registration failed. Please create your account again.';
            });
          }
        } catch (cleanupError) {
          await widget.auth.signOut();

          if (mounted) {
            setState(() {
              _errorMessage =
                  'Account setup could not be completed. Please contact support before registering again.';
            });
          }
        }
      }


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
      if (mounted) {
        setState(() {
          _errorMessage =
              'Could not save your profile (${error.code}). Please try again.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Something went wrong. Please try again.';
        });
      }
    } finally {
  registrationInProgress.value = false;

  if (mounted) {
    setState(() => _isSubmitting = false);
  }
}}

  String _authErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'Bu e-posta adresiyle zaten bir hesap var.';
      case 'invalid-email':
        return 'Geçerli bir e-posta adresi girin.';
      case 'weak-password':
        return 'Şifre en az 6 karakter olmalıdır.';
      case 'invalid-credential':
      case 'user-not-found':
      case 'wrong-password':
        return 'E-posta veya şifre hatalı.';
      case 'network-request-failed':
        return 'Bağlantı kurulamadı. İnternet bağlantınızı kontrol edin.';
      case 'operation-not-allowed':
        return 'E-posta/şifre girişi Firebase Console’da etkin değil.';
      default:
        return 'İşlem tamamlanamadı (${error.code}). Lütfen tekrar deneyin.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isCreatingAccount ? 'Hesap oluştur' : 'Giriş yap';
    return Scaffold(
      appBar: AppBar(
        title: SizedBox(
          height: kToolbarHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Text(
              'ShelfControl',
              style: const TextStyle(
                fontSize: 40, 
                fontWeight: FontWeight.bold
              ),
            ),
          ),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_isCreatingAccount) ...[
                    TextFormField(
                      controller: _nameController,
                      autofillHints: const [AutofillHints.givenName],
                      decoration: const InputDecoration(
                        labelText: 'Ad',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if ((value?.trim() ?? '').isEmpty) {
                          return 'Adınızı girin.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _surnameController,
                      autofillHints: const [AutofillHints.familyName],
                      decoration: const InputDecoration(
                        labelText: 'Soyad',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if ((value?.trim() ?? '').isEmpty) {
                          return 'Soyadınızı girin.';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'E-posta',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty || !email.contains('@')) {
                        return 'Geçerli bir e-posta adresi girin.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: !_isPasswordVisible,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                    labelText: 'Şifre',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isPasswordVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () {
                        setState(() {
                          _isPasswordVisible = !_isPasswordVisible;
                        });
                      },
                    ),
                  ),
            
                    validator: (value) {
                      if ((value ?? '').length < 6) {
                        return 'Şifre en az 6 karakter olmalıdır.';
                      }
                      return null;
                    },
                  ),
                  if (_isCreatingAccount) ...[
                    const SizedBox(height: 16),
                    
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: !_isConfirmPasswordVisible,
                      decoration: InputDecoration(
                        labelText: 'Şifre tekrar',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _isConfirmPasswordVisible
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                          onPressed: () {
                            setState(() {
                              _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                            });
                          },
                        ),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'Şifreler eşleşmiyor.';
                        }
                        return null;
                      },
                    ),
                  ],


                  if (!_isCreatingAccount)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isSubmitting ? null : _resetPassword,
                      child: const Text('Forgot Password?'),
                    ),
                  ),

                  if (_errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _isSubmitting ? null : _submit,
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(title),
                  ),
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _isCreatingAccount = !_isCreatingAccount;
                              _errorMessage = null;
                            });
                          },
                    child: Text(
                      _isCreatingAccount
                          ? 'Zaten hesabın var mı? Giriş yap'
                          : 'Hesabın yok mu? Hesap oluştur',
                    ),
                  ),
                ],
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
            'Oturum bilgisi alınamadı. Uygulamayı yeniden başlatıp tekrar deneyin.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}


import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

class _CodeAlreadyTaken implements Exception {}

class UserCodeService {
  static String generateUserCode() {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();

    final code = List.generate(
      10,
      (_) => characters[random.nextInt(characters.length)],
    ).join();

    return '#U$code';
  }

  static Future<void> createUserProfile({
    required String uid,
    required String email,
    required String name,
    required String surname,
  }) async {
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(uid);

    for (int attempt = 0; attempt < 10; attempt++) {
      final userCode = generateUserCode();
      final codeId = userCode.substring(1);
      final codeRef = db.collection('userCodes').doc(codeId);

      try {
        await db.runTransaction((transaction) async {
          final userSnapshot = await transaction.get(userRef);
          final codeSnapshot = await transaction.get(codeRef);

          if (userSnapshot.exists) {
            throw StateError(
              'This user profile already exists.',
            );
          }

          if (codeSnapshot.exists) {
            throw _CodeAlreadyTaken();
          }

          transaction.set(userRef, {
            'userMail': email,
            'userName': name,
            'userSurname': surname,
            'userCode': userCode,
            'familyInvolved': '',
          });

          transaction.set(codeRef, {
            'userId': uid,
          });
        });

        return;
      } on _CodeAlreadyTaken {
        continue;
      }
    }

    throw StateError(
      'Could not generate a unique user code.',
    );
  }
}

//createUserProfile()	Kullanıcının profilini oluşturur
//uid	Firebase'in verdiği kalıcı kullanıcı kimliği
//generateUserCode()	Rastgele kullanıcı kodu üretir
//codeRef	Kodun Firebase'deki kaydının adresi
//transaction.get()	Kayıt var mı diye bakar
//transaction.set()	Yeni kayıt oluşturur
//attempt <escape><</escape> 10   	Kod çakışırsa en fazla 10 farklı kod dener
//familyInvolved: ''	Kullanıcı henüz bir household'a bağlı değil

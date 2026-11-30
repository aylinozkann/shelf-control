
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'household_code_service.dart';

class _HouseholdCodeTaken implements Exception {}

class HouseholdService {
  static Future<String> createHousehold({
    required String householdName,
  }) async {
    final name = householdName.trim();

    if (name.isEmpty || name.length > 30) {
      throw StateError(
        'Household name must be between 1 and 30 characters.',
      );
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('Please log in first.');
    }

    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(user.uid);
    final familyRef = db.collection('families').doc();
    final memberRef =
        familyRef.collection('members').doc(user.uid);

    for (int attempt = 0; attempt < 10; attempt++) {
      final householdCode =
          HouseholdCodeService.generateHouseholdCode();

      final codeId = householdCode.substring(1);
      final codeRef =
          db.collection('householdCodes').doc(codeId);

      try {
        await db.runTransaction((transaction) async {
          final userSnapshot = await transaction.get(userRef);
          final codeSnapshot = await transaction.get(codeRef);

          if (!userSnapshot.exists) {
            throw StateError('User profile was not found.');
          }

          final currentFamily =
              userSnapshot.data()?['familyInvolved'];

          if (currentFamily != '') {
            throw StateError(
              'You already belong to a household '
              'or your profile is incomplete.',
            );
          }

          if (codeSnapshot.exists) {
            throw _HouseholdCodeTaken();
          }

          transaction.set(familyRef, {
            'familyName': name,
            'householdCode': householdCode,
            'leaderID': user.uid,
            'membersCount': 1,
            'createdAt': FieldValue.serverTimestamp(),
          });

          transaction.set(codeRef, {
            'familyId': familyRef.id,
          });

          transaction.set(memberRef, {
            'userId': user.uid,
            'role': 'leader',
            'joinedAt': FieldValue.serverTimestamp(),
          });

          transaction.update(userRef, {
            'familyInvolved': familyRef.id,
          });
        });

        return householdCode;
      } on _HouseholdCodeTaken {
        continue;
      }
    }

    throw StateError(
      'Could not generate a unique Household Code.',
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'household_code_service.dart';

class _HouseholdCodeTaken implements Exception {}

class HouseholdService {
  static final _db = FirebaseFirestore.instance;

  static User _requireUser() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Please log in first.');
    }
    return user;
  }

  // Create a new household and register the creator as its leader with full name.
  static Future<String> createHousehold({
    required String householdName,
  }) async {
    final name = householdName.trim();
    if (name.isEmpty || name.length > 30) {
      throw StateError(
        'Household name must be between 1 and 30 characters.',
      );
    }

    final user = _requireUser();
    final userRef = _db.collection('users').doc(user.uid);
    final familyRef = _db.collection('families').doc();
    final memberRef = familyRef.collection('members').doc(user.uid);

    for (int attempt = 0; attempt < 10; attempt++) {
      final householdCode = HouseholdCodeService.generateHouseholdCode();
      final codeId = householdCode.substring(1);
      final codeRef = _db.collection('householdCodes').doc(codeId);

      try {
        await _db.runTransaction((transaction) async {
          final userSnapshot = await transaction.get(userRef);
          final codeSnapshot = await transaction.get(codeRef);

          if (!userSnapshot.exists) {
            throw StateError('User profile was not found.');
          }

          final userData = userSnapshot.data()!;
          final currentFamily = (userData['familyInvolved'] as String? ?? '');
          if (currentFamily.isNotEmpty) {
            throw StateError('You already belong to a household.');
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
            'userName': userData['userName'] ?? '',
            'userSurname': userData['userSurname'] ?? '',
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

    throw StateError('Could not generate a unique Household Code.');
  }

  // Send (or re-send after rejection/leaving) a join request using #H... code.
  static Future<void> sendJoinRequest({
    required String householdCode,
  }) async {
    final code = householdCode.trim().toUpperCase();
    if (!RegExp(r'^#H[A-HJ-NP-Z2-9]{10}$').hasMatch(code)) {
      throw StateError('Please enter a valid Household Code.');
    }

    final user = _requireUser();
    final userDoc = await _db.collection('users').doc(user.uid).get();
    if (!userDoc.exists) {
      throw StateError('User profile was not found.');
    }

    final userData = userDoc.data()!;
    final currentFamily = (userData['familyInvolved'] as String? ?? '').trim();
    if (currentFamily.isNotEmpty) {
      throw StateError('You already belong to a household.');
    }

    final codeDoc = await _db
        .collection('householdCodes')
        .doc(code.substring(1))
        .get();
    if (!codeDoc.exists) {
      throw StateError('Household not found. Check the code.');
    }

    final familyId = codeDoc.data()?['familyId'];
    if (familyId is! String || familyId.isEmpty) {
      throw StateError('Invalid household information.');
    }

    final familyRef = _db.collection('families').doc(familyId);
    final familyDoc = await familyRef.get();
    if (!familyDoc.exists) {
      throw StateError('Household not found.');
    }

    if (familyDoc.data()?['leaderID'] == user.uid) {
      throw StateError('You are already the leader of this household.');
    }

    final requestRef = familyRef.collection('joinRequests').doc(user.uid);
    final existing = await requestRef.get();

    final payload = {
      'userId': user.uid,
      'userName': userData['userName'] ?? '',
      'userSurname': userData['userSurname'] ?? '',
      'userCode': userData['userCode'] ?? '',
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    };

    if (existing.exists) {
      final status = existing.data()?['status'];
      if (status == 'pending') {
        throw StateError('Your join request is already pending.');
      }
      // Allow re-sending if previously rejected or after leaving the household.
      await requestRef.update(payload);
    } else {
      await requestRef.set(payload);
    }
  }

  // Leader accepts a pending join request.
  static Future<void> acceptJoinRequest({
    required String familyId,
    required String userId,
  }) async {
    final currentUser = _requireUser();
    final familyRef = _db.collection('families').doc(familyId);
    final userRef = _db.collection('users').doc(userId);
    final requestRef = familyRef.collection('joinRequests').doc(userId);
    final memberRef = familyRef.collection('members').doc(userId);

    await _db.runTransaction((transaction) async {
      final familyDoc = await transaction.get(familyRef);
      final requestDoc = await transaction.get(requestRef);
      final memberDoc = await transaction.get(memberRef);

      if (!familyDoc.exists || !requestDoc.exists) {
        throw StateError('Required information was not found.');
      }

      if (familyDoc.data()?['leaderID'] != currentUser.uid) {
        throw StateError('Only the household leader can accept requests.');
      }

      final requestData = requestDoc.data()!;
      if (requestData['status'] != 'pending' ||
          requestData['userId'] != userId) {
        throw StateError('This request is no longer pending.');
      }

      if (memberDoc.exists) {
        throw StateError('This user is already a member.');
      }

      transaction.update(userRef, {'familyInvolved': familyId});
      transaction.update(requestRef, {'status': 'accepted'});
      transaction.set(memberRef, {
        'userId': userId,
        'userName': requestData['userName'] ?? '',
        'userSurname': requestData['userSurname'] ?? '',
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(familyRef, {
        'membersCount': FieldValue.increment(1),
        'lastApprovedUserId': userId,
      });
    });
  }

  // Leader rejects a pending join request.
  static Future<void> rejectJoinRequest({
    required String familyId,
    required String userId,
  }) async {
    final currentUser = _requireUser();
    final familyRef = _db.collection('families').doc(familyId);
    final requestRef = familyRef.collection('joinRequests').doc(userId);

    await _db.runTransaction((transaction) async {
      final familyDoc = await transaction.get(familyRef);
      final requestDoc = await transaction.get(requestRef);

      if (!familyDoc.exists || !requestDoc.exists) {
        throw StateError('Required information was not found.');
      }

      if (familyDoc.data()?['leaderID'] != currentUser.uid) {
        throw StateError('Only the household leader can reject requests.');
      }

      if (requestDoc.data()?['status'] != 'pending' ||
          requestDoc.data()?['userId'] != userId) {
        throw StateError('This request is no longer pending.');
      }

      transaction.update(requestRef, {'status': 'rejected'});
    });
  }

  // Leader invites a user to the household using their #U... User Code.
  static Future<void> sendInvitation({
    required String familyId,
    required String userCode,
  }) async {
    final code = userCode.trim().toUpperCase();
    if (!RegExp(r'^#U[A-HJ-NP-Z2-9]{10}$').hasMatch(code)) {
      throw StateError('Please enter a valid User Code (e.g. #UXXXXXXXXXX).');
    }

    final leader = _requireUser();
    final leaderDoc = await _db.collection('users').doc(leader.uid).get();
    final familyDoc = await _db.collection('families').doc(familyId).get();

    if (!familyDoc.exists) {
      throw StateError('Household not found.');
    }

    final familyData = familyDoc.data()!;
    if (familyData['leaderID'] != leader.uid) {
      throw StateError('Only the household leader can send invitations.');
    }

    final codeDoc = await _db
        .collection('userCodes')
        .doc(code.substring(1))
        .get();
    if (!codeDoc.exists) {
      throw StateError('User not found. Check the User Code.');
    }

    final targetUserId = codeDoc.data()?['userId'];
    if (targetUserId is! String || targetUserId.isEmpty) {
      throw StateError('Invalid user information.');
    }

    if (targetUserId == leader.uid) {
      throw StateError('You cannot invite yourself.');
    }

    final memberDoc = await _db
        .collection('families')
        .doc(familyId)
        .collection('members')
        .doc(targetUserId)
        .get();
    if (memberDoc.exists) {
      throw StateError('This user is already a member of your household.');
    }

    final leaderData = leaderDoc.data() ?? {};
    final leaderName =
        '${leaderData['userName'] ?? ''} ${leaderData['userSurname'] ?? ''}'
            .trim();

    final inviteRef = _db
        .collection('users')
        .doc(targetUserId)
        .collection('invitations')
        .doc(familyId);

    final existingInvite = await inviteRef.get();
    final payload = {
      'familyId': familyId,
      'familyName': familyData['familyName'] ?? 'Unnamed Household',
      'householdCode': familyData['householdCode'] ?? '',
      'invitedBy': leader.uid,
      'invitedByName': leaderName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      if (existingInvite.exists) {
        if (existingInvite.data()?['status'] == 'pending') {
          throw StateError('An invitation is already pending for this user.');
        }
        await inviteRef.update(payload);
      } else {
        await inviteRef.set(payload);
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw StateError(
          'Could not send invitation. This user may already belong to a household.',
        );
      }
      rethrow;
    }
  }

  // User accepts a received household invitation.
  static Future<void> acceptInvitation({
    required String familyId,
  }) async {
    final user = _requireUser();
    final userRef = _db.collection('users').doc(user.uid);
    final inviteRef = userRef.collection('invitations').doc(familyId);
    final familyRef = _db.collection('families').doc(familyId);
    final memberRef = familyRef.collection('members').doc(user.uid);

    await _db.runTransaction((transaction) async {
      final userDoc = await transaction.get(userRef);
      final inviteDoc = await transaction.get(inviteRef);
      final familyDoc = await transaction.get(familyRef);
      final memberDoc = await transaction.get(memberRef);

      if (!userDoc.exists || !inviteDoc.exists || !familyDoc.exists) {
        throw StateError('Invitation or household was not found.');
      }

      final userData = userDoc.data()!;
      if ((userData['familyInvolved'] as String? ?? '').isNotEmpty) {
        throw StateError('You already belong to a household.');
      }

      if (inviteDoc.data()?['status'] != 'pending') {
        throw StateError('This invitation is no longer pending.');
      }

      if (memberDoc.exists) {
        throw StateError('You are already a member of this household.');
      }

      transaction.update(userRef, {'familyInvolved': familyId});
      transaction.update(inviteRef, {'status': 'accepted'});
      transaction.set(memberRef, {
        'userId': user.uid,
        'userName': userData['userName'] ?? '',
        'userSurname': userData['userSurname'] ?? '',
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(familyRef, {
        'membersCount': FieldValue.increment(1),
        'lastApprovedUserId': user.uid,
      });
    });
  }

  // User rejects a received household invitation.
  static Future<void> rejectInvitation({
    required String familyId,
  }) async {
    final user = _requireUser();
    final inviteRef = _db
        .collection('users')
        .doc(user.uid)
        .collection('invitations')
        .doc(familyId);

    await _db.runTransaction((transaction) async {
      final inviteDoc = await transaction.get(inviteRef);
      if (!inviteDoc.exists || inviteDoc.data()?['status'] != 'pending') {
        throw StateError('This invitation is no longer pending.');
      }
      transaction.update(inviteRef, {'status': 'rejected'});
    });
  }

  // Member leaves the household (or solo leader deletes the empty household).
  static Future<void> leaveHousehold({
    required String familyId,
  }) async {
    final user = _requireUser();
    final userRef = _db.collection('users').doc(user.uid);
    final familyRef = _db.collection('families').doc(familyId);
    final memberRef = familyRef.collection('members').doc(user.uid);

    await _db.runTransaction((transaction) async {
      final familyDoc = await transaction.get(familyRef);
      final memberDoc = await transaction.get(memberRef);
      final userDoc = await transaction.get(userRef);

      if (!familyDoc.exists || !memberDoc.exists || !userDoc.exists) {
        throw StateError('Household membership was not found.');
      }

      final familyData = familyDoc.data()!;
      final isLeader = familyData['leaderID'] == user.uid;
      final membersCount = (familyData['membersCount'] as int?) ?? 1;

      if (isLeader) {
        if (membersCount > 1) {
          throw StateError(
            'Transfer leadership to another member before leaving.',
          );
        }

        // Solo leader leaving: delete the empty household and its code.
        final householdCode = familyData['householdCode'] as String? ?? '';
        if (householdCode.startsWith('#')) {
          final codeRef = _db
              .collection('householdCodes')
              .doc(householdCode.substring(1));
          transaction.delete(codeRef);
        }

        transaction.delete(memberRef);
        transaction.delete(familyRef);
        transaction.update(userRef, {'familyInvolved': ''});
      } else {
        transaction.delete(memberRef);
        transaction.update(userRef, {'familyInvolved': ''});
        transaction.update(familyRef, {
          'membersCount': FieldValue.increment(-1),
          'lastRemovedUserId': user.uid,
        });
      }
    });
  }

  // Leader removes a member from the household.
  static Future<void> removeMember({
    required String familyId,
    required String memberUserId,
  }) async {
    final leader = _requireUser();
    if (memberUserId == leader.uid) {
      throw StateError('You cannot remove yourself. Use Leave Household.');
    }

    final familyRef = _db.collection('families').doc(familyId);
    final memberRef = familyRef.collection('members').doc(memberUserId);
    final targetUserRef = _db.collection('users').doc(memberUserId);

    await _db.runTransaction((transaction) async {
      final familyDoc = await transaction.get(familyRef);
      final memberDoc = await transaction.get(memberRef);

      if (!familyDoc.exists || !memberDoc.exists) {
        throw StateError('Member or household was not found.');
      }

      if (familyDoc.data()?['leaderID'] != leader.uid) {
        throw StateError('Only the household leader can remove members.');
      }

      if (memberDoc.data()?['role'] != 'member') {
        throw StateError('Cannot remove the household leader.');
      }

      transaction.delete(memberRef);
      transaction.update(targetUserRef, {'familyInvolved': ''});
      transaction.update(familyRef, {
        'membersCount': FieldValue.increment(-1),
        'lastRemovedUserId': memberUserId,
      });
    });
  }

  // Leader transfers leadership to another existing member.
  static Future<void> transferLeadership({
    required String familyId,
    required String newLeaderId,
  }) async {
    final currentLeader = _requireUser();
    if (newLeaderId == currentLeader.uid) {
      throw StateError('You are already the leader.');
    }

    final familyRef = _db.collection('families').doc(familyId);
    final currentMemberRef =
        familyRef.collection('members').doc(currentLeader.uid);
    final newLeaderMemberRef =
        familyRef.collection('members').doc(newLeaderId);

    await _db.runTransaction((transaction) async {
      final familyDoc = await transaction.get(familyRef);
      final currentMemberDoc = await transaction.get(currentMemberRef);
      final newLeaderDoc = await transaction.get(newLeaderMemberRef);

      if (!familyDoc.exists || !currentMemberDoc.exists || !newLeaderDoc.exists) {
        throw StateError('Household or member was not found.');
      }

      if (familyDoc.data()?['leaderID'] != currentLeader.uid) {
        throw StateError('Only the household leader can transfer leadership.');
      }

      transaction.update(familyRef, {'leaderID': newLeaderId});
      transaction.update(currentMemberRef, {'role': 'member'});
      transaction.update(newLeaderMemberRef, {'role': 'leader'});
    });
  }

  // Fallback for any legacy member doc that is missing its name fields.
  static Future<void> syncOwnMemberName({
    required String familyId,
    required String uid,
    required Map<String, dynamic> userData,
  }) async {
    try {
      final memberRef = _db
          .collection('families')
          .doc(familyId)
          .collection('members')
          .doc(uid);
      final member = await memberRef.get();
      if (!member.exists) return;

      final firstName = (userData['userName'] as String? ?? '').trim();
      final lastName = (userData['userSurname'] as String? ?? '').trim();
      if (firstName.isEmpty && lastName.isEmpty) return;

      if (member.data()?['userName'] == firstName &&
          member.data()?['userSurname'] == lastName) {
        return;
      }

      await memberRef.update({
        'userName': firstName,
        'userSurname': lastName,
      });
    } on FirebaseException catch (error) {
      debugPrint('Member name sync failed: ${error.code}');
    }
  }
}

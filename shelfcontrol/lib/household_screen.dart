
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'household_service.dart';
import 'package:flutter/services.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  final TextEditingController familyIdController = TextEditingController();

  bool isLoading = false;
  bool membersExpanded = false;
  String? _lastNameSyncKey;

  
  Future<void> acceptJoinRequest(
    String familyId,
    String userId,
  ) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      showMessage('Please log in first.');
      return;
    }

    try {
      final db = FirebaseFirestore.instance;

      final familyRef = db.collection('families').doc(familyId);
      final userRef = db.collection('users').doc(userId);

      final requestRef =
          familyRef.collection('joinRequests').doc(userId);

      final memberRef =
          familyRef.collection('members').doc(userId);

      await db.runTransaction((transaction) async {
        // First, read all required documents.
        final familyDoc = await transaction.get(familyRef);
        final requestDoc = await transaction.get(requestRef);
        final memberDoc = await transaction.get(memberRef);

        if (!familyDoc.exists || !requestDoc.exists) {
          throw Exception('Required information was not found.');
        }

        // Only the leader can accept requests.
        if (familyDoc.data()?['leaderID'] != currentUser.uid) {
          throw Exception(
            'Only the household leader can accept requests.',
          );
        }

        // Request must still be pending.
        if (requestDoc.data()?['status'] != 'pending' ||
            requestDoc.data()?['userId'] != userId) {
          throw Exception('This request is no longer pending.');
        }

        // Prevent duplicate memberships.
        if (memberDoc.exists) {
          throw Exception('This user is already a member.');
        }

        // 1. Link user to household.
        transaction.update(userRef, {
          'familyInvolved': familyId,
        });

        // 2. Mark request as accepted.
        transaction.update(requestRef, {
          'status': 'accepted',
        });

        // 3. Register user as a member.
        transaction.set(memberRef, {
          'userId': userId,
          'userName': requestDoc.data()?['userName'] ?? '',
          'userSurname': requestDoc.data()?['userSurname'] ?? '',
          'role': 'member',
          'joinedAt': FieldValue.serverTimestamp(),
        });

        // 4. Increase member count.
        transaction.update(familyRef, {
          'membersCount': FieldValue.increment(1),
          'lastApprovedUserId': userId,
        });
      });

      showMessage('Join request accepted!');
    } on FirebaseException catch (e) {
      showMessage('Firebase error: ${e.message ?? e.code}');
    } catch (e) {
      showMessage(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // Each user publishes only their own name to the household's member record.
  // The security rules verify both fields against that user's private profile.
  Future<void> _syncOwnMemberName(
    String familyId,
    String uid,
    Map<String, dynamic> userData,
  ) async {
    try {
      final memberRef = FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('members')
          .doc(uid);
      final member = await memberRef.get();
      if (!member.exists) return;

      final firstName = userData['userName'] as String? ?? '';
      final lastName = userData['userSurname'] as String? ?? '';
      if (firstName.isEmpty || lastName.isEmpty) return;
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

  Widget buildHouseholdMembers(String familyId) {
    const purple = Color(0xFF8872CF);
    const darkText = Color(0xFF152D28);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('members')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Could not load household members.');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final members = snapshot.data!.docs.toList()
          ..sort((a, b) {
            final aLeader = a.data()['role'] == 'leader';
            final bLeader = b.data()['role'] == 'leader';
            if (aLeader != bLeader) return aLeader ? -1 : 1;
            return a.id.compareTo(b.id);
          });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Household members',
              style: TextStyle(
                color: darkText,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ...members.map((member) {
              final data = member.data();
              final name =
                  '${data['userName'] ?? ''} ${data['userSurname'] ?? ''}'
                      .trim();
              final isLeader = data['role'] == 'leader';
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFF0EBFF),
                    child: Icon(
                      isLeader ? Icons.person : Icons.person_outline,
                      color: purple,
                    ),
                  ),
                  title: Text(name.isEmpty ? 'Name not available yet' : name),
                  subtitle: Text(isLeader ? 'Leader' : 'Member'),
                ),
              );
            }),
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }

Future<void> rejectJoinRequest(
  String familyId,
  String userId,
) async {
  final currentUser = FirebaseAuth.instance.currentUser;

  if (currentUser == null) {
    showMessage('Please log in first.');
    return;
  }

  try {
    final db = FirebaseFirestore.instance;

    final familyRef = db.collection('families').doc(familyId);

    final requestRef =
        familyRef.collection('joinRequests').doc(userId);

    await db.runTransaction((transaction) async {
      // Read household and request information.
      final familyDoc = await transaction.get(familyRef);
      final requestDoc = await transaction.get(requestRef);

      if (!familyDoc.exists || !requestDoc.exists) {
        throw Exception('Required information was not found.');
      }

      // Only the household leader can reject requests.
      if (familyDoc.data()?['leaderID'] != currentUser.uid) {
        throw Exception(
          'Only the household leader can reject requests.',
        );
      }

      // Only pending requests can be rejected.
      if (requestDoc.data()?['status'] != 'pending' ||
          requestDoc.data()?['userId'] != userId) {
        throw Exception('This request is no longer pending.');
      }

      // Reject the request.
      transaction.update(requestRef, {
        'status': 'rejected',
      });
    });

    showMessage('Join request rejected!');
  } on FirebaseException catch (e) {
    showMessage('Firebase error: ${e.message ?? e.code}');
  } catch (e) {
    showMessage(e.toString().replaceFirst('Exception: ', ''));
  }
}



  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> sendJoinRequest() async {
    final householdCode = familyIdController.text.trim().toUpperCase();
    final user = FirebaseAuth.instance.currentUser;

    if (!RegExp(r'^#H[A-HJ-NP-Z2-9]{10}$').hasMatch(householdCode)) {
    showMessage('Please enter a valid Household Code.');
    return;
  }

    if (user == null) {
      showMessage('Please log in first.');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final db = FirebaseFirestore.instance;

      // Check the user's household
      final userDoc = await db.collection('users').doc(user.uid).get();
      final userData = userDoc.data();

      if (!userDoc.exists) {
        showMessage('User information was not found.');
        return;
      }

      final currentFamily = userData?['familyInvolved'];

      if (currentFamily is String &&
          currentFamily.trim().isNotEmpty) {
        showMessage('You already belong to a household.');
        return;
      }

      
      // Find the household using its Household Code
      final codeId = householdCode.substring(1);

      final codeDoc = await db
          .collection('householdCodes')
          .doc(codeId)
          .get();

      if (!codeDoc.exists) {
        showMessage('Household not found. Check the code.');
        return;
      }

      final familyId = codeDoc.data()?['familyId'];

      if (familyId is! String || familyId.isEmpty) {
        showMessage('Invalid Household information.');
        return;
      }

      final familyRef =
          db.collection('families').doc(familyId);

      final familyDoc = await familyRef.get();


      if (!familyDoc.exists) {
        showMessage('Household not found. Check the ID.');
        return;
      }

      final familyData = familyDoc.data();

      if (familyData?['leaderID'] == user.uid) {
        showMessage('You are already the leader of this household.');
        return;
      }

      // Each user can have one request per household
      final requestRef =
          familyRef.collection('joinRequests').doc(user.uid);

      final existingRequest = await requestRef.get();

      if (existingRequest.exists) {
        final status = existingRequest.data()?['status'];

        if (status == 'pending') {
          showMessage('Your join request is already pending.');
        } else {
          showMessage(
            'A previous request already exists for this household.',
          );
        }
        return;
      }

      // Save the join request
      await requestRef.set({
        'userId': user.uid,
        'userName': userData?['userName'] ?? '',
        'userSurname': userData?['userSurname'] ?? '',
        'userCode': userData?['userCode'] ?? '',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      familyIdController.clear();
      showMessage('Join request sent successfully!');
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        showMessage('Firestore permission denied. Check the rules.');
      } else {
        showMessage('Firebase error: ${e.message ?? e.code}');
      }
    } catch (e) {
      showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }
  
  @override
  void dispose() {
    familyIdController.dispose();
    super.dispose();
  }
  
  Widget buildHouseholdDetails(
    Map<String, dynamic> familyData,
    String currentUserId,
    String familyId,
    Map<String, dynamic> currentUserData,
  ) {
    const purple = Color(0xFF8872CF);

    final familyName =
        familyData['familyName'] ?? 'Unnamed Household';

    final householdCode =
        familyData['householdCode'] ?? 'Not available';

    final membersCount =
        familyData['membersCount'] ?? 1;

    final isLeader =
        familyData['leaderID'] == currentUserId;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Household',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 24),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.home_rounded,
                        color: purple,
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          familyName,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (isLeader)
                        const Chip(
                          label: Text('Leader'),
                        ),
                    ],
                  ),

                  const SizedBox(height: 25),

                  const Text(
                    'HOUSEHOLD CODE',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: purple,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          householdCode,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy Household Code',
                        onPressed: householdCode ==
                                'Not available'
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(
                                    text: householdCode,
                                  ),
                                );

                                if (!mounted) return;

                                showMessage(
                                  'Household Code copied!',
                                );
                              },
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: purple,
                        ),
                      ),
                    ],
                  ),

                  const Divider(height: 35),

                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() => membersExpanded = !membersExpanded);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.people_outline),
                          const SizedBox(width: 10),
                          const Text('Members'),
                          const Spacer(),
                          Text('$membersCount'),
                          const SizedBox(width: 8),
                          Icon(membersExpanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down),
                        ],
                      ),
                    ),
                  ),
                  if (membersExpanded) ...[
                    const SizedBox(height: 12),
                    buildHouseholdMembers(familyId),
                  ],

                if (isLeader) ...[
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),

                  const Text(
                    'Pending Join Requests',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 12),

                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('families')
                        .doc(familyId)
                        .collection('joinRequests')
                        .where('status', isEqualTo: 'pending')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('Could not load join requests.');
                      }

                      if (!snapshot.hasData) {
                        return const CircularProgressIndicator();
                      }

                      final requests = snapshot.data!.docs;

                      if (requests.isEmpty) {
                        return const Text('No pending requests.');
                      }

                      return Column(
                        children: requests.map((request) {
                          final data = request.data();

                          final name = data['userName'] ?? '';
                          final surname = data['userSurname'] ?? '';
                          final userCode =
                              data['userCode'] ?? 'Code unavailable';

                          
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.person_outline),
                                    title: Text('$name $surname'),
                                    subtitle: Text(userCode),
                                  ),

                                  const SizedBox(height: 8),

                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: isLoading
                                              ? null
                                              : () async {
                                                  setState(() {
                                                    isLoading = true;
                                                  });

                                                  try {
                                                    await acceptJoinRequest(
                                                      familyId,
                                                      request.id,
                                                    );
                                                  } finally {
                                                    if (mounted) {
                                                      setState(() {
                                                        isLoading = false;
                                                      });
                                                    }
                                                  }
                                                },
                                          child: const Text('Accept'),
                                        ),
                                      ),

                                      const SizedBox(width: 10),

                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: isLoading
                                              ? null
                                              : () async {
                                                  setState(() {
                                                    isLoading = true;
                                                  });

                                                  try {
                                                    await rejectJoinRequest(
                                                      familyId,
                                                      request.id,
                                                    );
                                                  } finally {
                                                    if (mounted) {
                                                      setState(() {
                                                        isLoading = false;
                                                      });
                                                    }
                                                  }
                                                },
                                          child: const Text('Reject'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );

                        }).toList(),
                      );
                    },
                  ),
                ],

                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  


  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(
        child: Text('Please log in first.'),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, userSnapshot) {
        if (userSnapshot.hasError) {
          return const Center(
            child: Text('Could not load user information.'),
          );
        }

        if (!userSnapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (!userSnapshot.data!.exists) {
          return const Center(
            child: Text('User profile not found.'),
          );
        }

        final userData = userSnapshot.data!.data()!;
        final familyId = userData['familyInvolved'];

        // User has no household.
        if (familyId is! String || familyId.isEmpty) {
          return buildNoHousehold(context);
        }

        // User belongs to a household.
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('families')
              .doc(familyId)
              .snapshots(),
          builder: (context, familySnapshot) {
            if (familySnapshot.hasError) {
              return const Center(
                child: Text('Could not load household information.'),
              );
            }

            if (!familySnapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (!familySnapshot.data!.exists) {
              return const Center(
                child: Text('Household not found.'),
              );
            }

            final syncKey = '$familyId:${user.uid}';
            if (_lastNameSyncKey != syncKey) {
              _lastNameSyncKey = syncKey;
              _syncOwnMemberName(familyId, user.uid, userData);
            }

            return buildHouseholdDetails(
              familySnapshot.data!.data()!,
              user.uid,
              familyId,
              userData,
            );
          },
        );
      },
    );
  }


  Widget buildNoHousehold(BuildContext context) { //mevcut Create / Join / Invitations ekranına verdiğimiz yeni isim
    const purple = Color(0xFF8872CF);
    const lightPurple = Color(0xFFF0EBFF);
    const darkText = Color(0xFF152D28);
    const secondaryText = Color(0xFF75837C);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'HOUSEHOLD',
              style: TextStyle(
                color: purple,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),

            const Text(
              'My Household',
              style: TextStyle(
                color: darkText,
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),

            const Text(
              'Manage your home together.',
              style: TextStyle(
                color: secondaryText,
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 28),

            // CREATE HOUSEHOLD
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: purple,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.home_work_outlined,
                    color: Colors.white,
                    size: 36,
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Create a Household',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),

                  const Text(
                    'Create a shared space for your family '
                    'or roommates.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        final name = await showDialog<String>(
                          context: context,
                          builder: (context) {
                            return const CreateHouseholdDialog();
                          },
                        );

                        if (name != null && mounted) {
                          setState(() {
                            isLoading = true;
                          });

                          try {
                            final householdCode =
                                await HouseholdService.createHousehold(
                              householdName: name,
                            );

                            if (!mounted) return;

                            showMessage(
                              'Household created! Code: $householdCode',
                            );
                          } on FirebaseException catch (e) {
                            if (!mounted) return;

                            showMessage(
                              'Firebase error: ${e.message ?? e.code}',
                            );
                          } catch (e) {
                            if (!mounted) return;

                            showMessage(
                              e.toString().replaceFirst('Bad state: ', ''),
                            );
                          } finally {
                            if (mounted) {
                              setState(() {
                                isLoading = false;
                              });
                            }
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: purple,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Create Household',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // JOIN HOUSEHOLD
            const Text(
              'Join a Household',
              style: TextStyle(
                color: darkText,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),

            const Text(
              'Enter the Household Code shared with you.',
              style: TextStyle(
                color: secondaryText,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 15),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: familyIdController,
                    enabled: !isLoading,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      hintText: '#HXXXXXXXXXX',
                      labelText: 'Household Code',
                      prefixIcon: const Icon(
                        Icons.key_rounded,
                        color: purple,
                      ),
                      filled: true,
                      fillColor: lightPurple.withValues(alpha: 0.4),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : sendJoinRequest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: purple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Send Join Request',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                         ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
           
            

          

            const SizedBox(height: 15),

            // Information card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: lightPurple,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.people_outline_rounded,
                    color: purple,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Manage household members and keep everyone connected.',
                      style: TextStyle(
                        color: Color(0xFF65548E),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),

            // RECEIVED INVITATIONS
            const Text(
              'Invitations',
              style: TextStyle(
                color: darkText,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    backgroundColor: lightPurple,
                    child: Icon(
                      Icons.mail_outline_rounded,
                      color: purple,
                    ),
                  ),
                  SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Received Invitations',
                          style: TextStyle(
                            color: darkText,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Your household invitations will '
                          'appear here.',
                          style: TextStyle(
                            color: secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }
}
class CreateHouseholdDialog extends StatefulWidget {
  const CreateHouseholdDialog({super.key});

  @override
  State<CreateHouseholdDialog> createState() =>
      _CreateHouseholdDialogState();
}

class _CreateHouseholdDialogState
    extends State<CreateHouseholdDialog> {

  final TextEditingController nameController =
      TextEditingController();

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return AlertDialog(
      title: const Text('Create a Household'),
      content: TextField(
        controller: nameController,
        maxLength: 30,
        decoration: const InputDecoration(
          labelText: 'Household Name',
          hintText: 'e.g. Our Home',
          prefixIcon: Icon(Icons.home_outlined),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = nameController.text.trim();

            if (name.isEmpty) {
              return;
            }

            Navigator.pop(context, name);
          },
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
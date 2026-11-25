
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  final TextEditingController familyIdController = TextEditingController();

  bool isLoading = false;

  Future<void> acceptJoinRequest(String familyId, String userId) async {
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

      await db.runTransaction((transaction) async {
        final familyDoc = await transaction.get(familyRef);
        final requestDoc = await transaction.get(requestRef);

        if (!familyDoc.exists || !requestDoc.exists) {
          throw Exception('Required information was not found.');
        }

        if (familyDoc.data()?['leaderID'] != currentUser.uid) {
          throw Exception('Only the household leader can accept requests.');
        }

        if (requestDoc.data()?['status'] != 'pending') {
          throw Exception('This request is no longer pending.');
        }

        transaction.update(userRef, {
          'familyInvolved': familyId,
        });

        transaction.update(requestRef, {
          'status': 'accepted',
        });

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

  // The leader can list approved requests using the existing Firestore rules.
  // The leader's own details come from their user document.
  Widget buildHouseholdMembers(
    String familyId,
    Map<String, dynamic> leaderData,
  ) {
    const purple = Color(0xFF8872CF);
    const darkText = Color(0xFF152D28);

    final leaderName =
        '${leaderData['userName'] ?? ''} ${leaderData['userSurname'] ?? ''}'
            .trim();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('joinRequests')
          .where('status', isEqualTo: 'accepted')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('Could not load household members.');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final acceptedRequests = snapshot.data!.docs;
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
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF0EBFF),
                  child: Icon(Icons.person, color: purple),
                ),
                title: Text(leaderName.isEmpty ? 'Household leader' : leaderName),
                subtitle: const Text('Leader'),
              ),
            ),
            ...acceptedRequests.map((request) {
              final data = request.data();
              final name =
                  '${data['userName'] ?? ''} ${data['userSurname'] ?? ''}'
                      .trim();
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF0EBFF),
                    child: Icon(Icons.person_outline, color: purple),
                  ),
                  title: Text(name.isEmpty ? 'Household member' : name),
                  subtitle: const Text('Member'),
                ),
              );
            }),
            const SizedBox(height: 20),
          ],
        );
      },
    );
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> sendJoinRequest() async {
    final familyId = familyIdController.text.trim();
    final user = FirebaseAuth.instance.currentUser;

    if (familyId.isEmpty) {
      showMessage('Please enter a household ID.');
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

      // Find the household by its document ID
      final familyRef = db.collection('families').doc(familyId);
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

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF8872CF);
    const lightPurple = Color(0xFFF0EBFF);
    const darkText = Color(0xFF152D28);
    const green = Color(0xFF237C60);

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
                color: Color(0xFF75837C),
                fontSize: 13,
              ),
            ),

            const SizedBox(height: 25),

            // Household overview
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: purple,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.people_rounded,
                    color: Colors.white,
                    size: 35,
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your household',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Share your kitchen with family or roommates.',
                          style: TextStyle(
                            color: Colors.white,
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

            const Text(
              'Household details',
              style: TextStyle(
                color: darkText,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),

            // Empty household state
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 35,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: lightPurple,
                    child: Icon(
                      Icons.home_outlined,
                      color: purple,
                      size: 30,
                    ),
                  ),
                  SizedBox(height: 15),
                  Text(
                    'Your household space',
                    style: TextStyle(
                      color: darkText,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'Your household information\nwill appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF75837C),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // Join household
            const Text(
              'Join a household',
              style: TextStyle(
                color: darkText,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter a household ID to send a join request.',
              style: TextStyle(
                color: Color(0xFF75837C),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 15),

            TextField(
              controller: familyIdController,
              enabled: !isLoading,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: 'Household ID',
                prefixIcon: const Icon(
                  Icons.home_outlined,
                  color: purple,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: lightPurple),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: purple,
                    width: 2,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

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
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Send Join Request',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 20),
            // Pending join requests for the household leader

            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseAuth.instance.currentUser == null
                  ? null
                  : FirebaseFirestore.instance
                      .collection('users')
                      .doc(FirebaseAuth.instance.currentUser!.uid)
                      .snapshots(),
              builder: (context, userSnapshot) {
                if (userSnapshot.hasError) {
                  return const Text('Could not load user information.');
                }

                if (!userSnapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final familyId =
                    userSnapshot.data!.data()?['familyInvolved'];

                if (familyId is! String || familyId.isEmpty) {
                  return const SizedBox.shrink();
                }

                return StreamBuilder<
                    DocumentSnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('families')
                      .doc(familyId)
                      .snapshots(),
                  builder: (context, familySnapshot) {
                    if (familySnapshot.hasError) {
                      return const Text('Could not load household.');
                    }

                    if (!familySnapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    final familyData = familySnapshot.data!.data();
                    final currentUser =
                        FirebaseAuth.instance.currentUser;

                    if (familyData == null ||
                        currentUser == null ||
                        familyData['leaderID'] != currentUser.uid) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        buildHouseholdMembers(
                          familyId,
                          userSnapshot.data!.data() ?? {},
                        ),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('families')
                          .doc(familyId)
                          .collection('joinRequests')
                          .where('status', isEqualTo: 'pending')
                          .snapshots(),
                      builder: (context, requestSnapshot) {
                        if (requestSnapshot.hasError) {
                          return const Text(
                            'Could not load join requests.',
                          );
                        }

                        if (!requestSnapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final requests = requestSnapshot.data!.docs;

                        if (requests.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pending requests',
                              style: TextStyle(
                                color: darkText,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...requests.map((request) {
                              final data = request.data();
                              final name =
                                  '${data['userName'] ?? ''} '
                                  '${data['userSurname'] ?? ''}'
                                      .trim();

                              return Card(
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.person_outline,
                                    color: purple,
                                  ),
                                  title: Text(
                                    name.isEmpty
                                        ? 'Unknown user'
                                        : name,
                                  ),
                                  subtitle: const Text(
                                    'Waiting for approval',
                                  ),
                                  trailing: TextButton(
                                    onPressed: () => acceptJoinRequest(
                                      familyId,
                                      request.id,
                                    ),
                                    child: const Text(
                                      'Accept',
                                      style: TextStyle(
                                        color: purple,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                            const SizedBox(height: 20),
                          ],
                        );
                      },
                        ),
                      ],
                    );
                  },
                );
              },
            ),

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

            const SizedBox(height: 15),

            // Shared inventory information
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Color(0xFFE6F3EA),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    color: green,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Household members will share the same inventory and shopping list.',
                      style: TextStyle(
                        color: Color(0xFF376B55),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

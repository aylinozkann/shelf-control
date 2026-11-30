
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

class ProfileDrawer extends StatelessWidget {
  const ProfileDrawer({super.key});

  static const primaryGreen = Color(0xFF237C60);
  static const darkText = Color(0xFF152D28);

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Drawer(
        child: Center(child: Text('Please sign in.')),
      );
    }

    return Drawer(
      backgroundColor: const Color(0xFFF5F7FB),
      child: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (!snapshot.hasData || !snapshot.data!.exists) {
              return const Center(
                child: Text('Profile information not found.'),
              );
            }

            final data = snapshot.data!.data()!;
            final name = data['userName'] ?? '';
            final surname = data['userSurname'] ?? '';
            final email = data['userMail'] ?? user.email ?? '';
            final userCode = data['userCode'] ?? '';
            final familyId = data['familyInvolved'] ?? '';

            return SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),

                  // Profile photo placeholder
                  Center(
                    child: CircleAvatar(
                      radius: 43,
                      backgroundColor: const Color(0xFFE0F0E8),
                      child: const Icon(
                        Icons.person_rounded,
                        size: 48,
                        color: primaryGreen,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Username
                  Center(
                    child: Text(
                      '$name $surname'.trim(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Email
                  Center(
                    child: Text(
                      email,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.grey,
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),
                  const Divider(),

                  const SizedBox(height: 18),

                  // Household information
                  const Text(
                    'HOUSEHOLD',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: primaryGreen,
                      letterSpacing: 1,
                    ),
                  ),

                  const SizedBox(height: 12),

                  if (familyId.toString().isEmpty)
                    const Text(
                      'Not a member of any household yet.',
                      style: TextStyle(color: Colors.grey),
                    )
                  else
                    FutureBuilder<
                        DocumentSnapshot<Map<String, dynamic>>>(
                      future: FirebaseFirestore.instance
                          .collection('families')
                          .doc(familyId)
                          .get(),
                      builder: (context, familySnapshot) {
                        if (familySnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Text('Loading household...');
                        }

                        if (!familySnapshot.hasData ||
                            !familySnapshot.data!.exists) {
                          return const Text(
                            'Household information unavailable.',
                          );
                        }

                        final familyData =
                            familySnapshot.data!.data()!;

                        return Row(
                          children: [
                            const Icon(
                              Icons.home_rounded,
                              color: primaryGreen,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                familyData['familyName'] ??
                                    'Unnamed Household',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: darkText,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),

                  const SizedBox(height: 22),
                  const Divider(),

                  const SizedBox(height: 18),

                  // User Code
                  const Text(
                    'MY USER CODE',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: primaryGreen,
                      letterSpacing: 1,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            userCode,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Copy User Code',
                          icon: const Icon(
                            Icons.copy_rounded,
                            color: primaryGreen,
                          ),
                          onPressed: userCode.toString().isEmpty
                              ? null
                              : () async {
                                  await Clipboard.setData(
                                    ClipboardData(
                                      text: userCode.toString(),
                                    ),
                                  );

                                  if (!context.mounted) return;

                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'User Code copied!',
                                      ),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Share your User Code to receive household invitations.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

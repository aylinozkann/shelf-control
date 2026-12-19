import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'household_service.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key});

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  final TextEditingController familyCodeController = TextEditingController();
  final TextEditingController inviteCodeController = TextEditingController();

  bool isLoading = false;
  bool membersExpanded = true;
  String? _lastNameSyncKey;

  static const turquoise = Color(0xFF2B9E98);
  static const cardGreen = Color(0xFF4F6B63);
  static const darkBg = Color(0xFF364B45);
  static const dangerRed = Color(0xFFFF7A6B);

  @override
  void dispose() {
    familyCodeController.dispose();
    inviteCodeController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    setState(() => isLoading = true);
    try {
      await action();
      if (successMessage != null) {
        _showMessage(successMessage);
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        _showMessage('Firestore permission denied. Check your rules.');
      } else {
        _showMessage('Firebase error: ${e.message ?? e.code}');
      }
    } catch (e) {
      _showMessage(
        e
            .toString()
            .replaceFirst('Bad state: ', '')
            .replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<bool> _confirmDialog({
    required String title,
    required String content,
    required String confirmLabel,
    bool isDestructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive ? Colors.red : turquoise,
              foregroundColor: Colors.white,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  InputDecoration _darkInputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      labelText: label,
      hintStyle: const TextStyle(color: Colors.white60),
      labelStyle: const TextStyle(color: Colors.white),
      prefixIcon: Icon(icon, color: Colors.white),
      filled: true,
      fillColor: darkBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: turquoise, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Center(
        child: Text(
          'Please log in first.',
          style: TextStyle(color: Colors.white),
        ),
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
            child: Text(
              'Could not load user information.',
              style: TextStyle(color: Colors.white),
            ),
          );
        }
        if (!userSnapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        if (!userSnapshot.data!.exists) {
          return const Center(
            child: Text(
              'User profile not found.',
              style: TextStyle(color: Colors.white),
            ),
          );
        }

        final userData = userSnapshot.data!.data()!;
        final familyId = (userData['familyInvolved'] as String? ?? '').trim();

        if (familyId.isEmpty) {
          return _buildNoHousehold(context, user.uid);
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('families')
              .doc(familyId)
              .snapshots(),
          builder: (context, familySnapshot) {
            if (familySnapshot.hasError) {
              return const Center(
                child: Text(
                  'Could not load household information.',
                  style: TextStyle(color: Colors.white),
                ),
              );
            }
            if (!familySnapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            }
            if (!familySnapshot.data!.exists) {
              return const Center(
                child: Text(
                  'Household not found.',
                  style: TextStyle(color: Colors.white),
                ),
              );
            }

            // Fallback sync for legacy member records missing names.
            final syncKey = '$familyId:${user.uid}';
            if (_lastNameSyncKey != syncKey) {
              _lastNameSyncKey = syncKey;
              HouseholdService.syncOwnMemberName(
                familyId: familyId,
                uid: user.uid,
                userData: userData,
              );
            }

            return _buildHouseholdDetails(
              familyData: familySnapshot.data!.data()!,
              currentUserId: user.uid,
              familyId: familyId,
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // SCREEN 1: USER BELONGS TO A HOUSEHOLD
  // ===========================================================================

  Widget _buildHouseholdDetails({
    required Map<String, dynamic> familyData,
    required String currentUserId,
    required String familyId,
  }) {
    final familyName = familyData['familyName'] ?? 'Unnamed Household';
    final householdCode = familyData['householdCode'] ?? 'Not available';
    final membersCount = (familyData['membersCount'] as int?) ?? 1;
    final isLeader = familyData['leaderID'] == currentUserId;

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
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: turquoise,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.home_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          familyName,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (isLeader)
                        const Chip(
                          backgroundColor: turquoise,
                          side: BorderSide.none,
                          label: Text(
                            'Leader',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'HOUSEHOLD CODE',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 12,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          householdCode,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy Household Code',
                        onPressed: householdCode == 'Not available'
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: householdCode),
                                );
                                _showMessage('Household Code copied!');
                              },
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 32, color: Colors.white24),

                  // Members toggle + list
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() => membersExpanded = !membersExpanded);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.people_outline, color: Colors.white),
                          const SizedBox(width: 10),
                          const Text(
                            'Members',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$membersCount',
                            style: const TextStyle(color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            membersExpanded
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (membersExpanded) ...[
                    const SizedBox(height: 8),
                    _buildMembersList(
                      familyId: familyId,
                      currentUserId: currentUserId,
                      isCurrentUserLeader: isLeader,
                    ),
                  ],

                  // Leader-only sections: Invite by User Code & Join Requests
                  if (isLeader) ...[
                    const Divider(height: 32, color: Colors.white24),
                    _buildInviteMemberSection(familyId),
                    const Divider(height: 32, color: Colors.white24),
                    _buildPendingJoinRequests(familyId),
                  ],

                  const Divider(height: 32, color: Colors.white24),

                  // Leave household button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: isLoading
                          ? null
                          : () => _handleLeaveHousehold(
                                familyId: familyId,
                                isLeader: isLeader,
                                membersCount: membersCount,
                              ),
                      icon: const Icon(Icons.logout_rounded, color: dangerRed),
                      label: Text(
                        isLeader && membersCount == 1
                            ? 'Delete & Leave Household'
                            : 'Leave Household',
                        style: const TextStyle(
                          color: dangerRed,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: dangerRed),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMembersList({
    required String familyId,
    required String currentUserId,
    required bool isCurrentUserLeader,
  }) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('families')
          .doc(familyId)
          .collection('members')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Could not load household members.',
            style: TextStyle(color: Colors.white),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        final members = snapshot.data!.docs.toList()
          ..sort((a, b) {
            final aLeader = a.data()['role'] == 'leader';
            final bLeader = b.data()['role'] == 'leader';
            if (aLeader != bLeader) return aLeader ? -1 : 1;
            return a.id.compareTo(b.id);
          });

        return Column(
          children: members.map((member) {
            final data = member.data();
            final name =
                '${data['userName'] ?? ''} ${data['userSurname'] ?? ''}'.trim();
            final displayName = name.isEmpty ? 'Unnamed Member' : name;
            final isRowLeader = data['role'] == 'leader';
            final isMe = member.id == currentUserId;

            return Card(
              elevation: 0,
              color: darkBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: turquoise,
                  child: Icon(
                    isRowLeader ? Icons.star_rounded : Icons.person_outline,
                    color: Colors.white,
                  ),
                ),
                title: Text(
                  isMe ? '$displayName (You)' : displayName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                subtitle: Text(
                  isRowLeader ? 'Leader' : 'Member',
                  style: const TextStyle(color: Colors.white70),
                ),
                trailing: isCurrentUserLeader && !isRowLeader
                    ? PopupMenuButton<String>(
                        enabled: !isLoading,
                        iconColor: Colors.white,
                        onSelected: (choice) {
                          if (choice == 'make_leader') {
                            _handleTransferLeadership(
                              familyId: familyId,
                              memberId: member.id,
                              memberName: displayName,
                            );
                          } else if (choice == 'remove') {
                            _handleRemoveMember(
                              familyId: familyId,
                              memberId: member.id,
                              memberName: displayName,
                            );
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'make_leader',
                            child: Row(
                              children: [
                                Icon(Icons.star_outline, size: 18),
                                SizedBox(width: 8),
                                Text('Make Leader'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'remove',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.person_remove_outlined,
                                  size: 18,
                                  color: Colors.red,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Remove',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : null,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildInviteMemberSection(String familyId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Invite Member',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Enter a user code to send a household invitation.',
          style: TextStyle(color: Colors.white, fontSize: 12),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: inviteCodeController,
          enabled: !isLoading,
          style: const TextStyle(color: Colors.white),
          textCapitalization: TextCapitalization.characters,
          decoration: _darkInputDecoration(
            label: 'User Code',
            hint: '#UXXXXXXXXXX',
            icon: Icons.person_add_outlined,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: isLoading
                ? null
                : () async {
                    final code = inviteCodeController.text;
                    await _runAction(
                      () async {
                        await HouseholdService.sendInvitation(
                          familyId: familyId,
                          userCode: code,
                        );
                        inviteCodeController.clear();
                      },
                      successMessage: 'Invitation sent successfully!',
                    );
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: turquoise,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Send Invitation',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPendingJoinRequests(String familyId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pending Join Requests',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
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
              return const Text(
                'Could not load join requests.',
                style: TextStyle(color: Colors.white),
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: Colors.white),
              );
            }

            final requests = snapshot.data!.docs;
            if (requests.isEmpty) {
              return const Text(
                'No pending requests.',
                style: TextStyle(color: Colors.white),
              );
            }

            return Column(
              children: requests.map((request) {
                final data = request.data();
                final name =
                    '${data['userName'] ?? ''} ${data['userSurname'] ?? ''}'
                        .trim();
                final userCode = data['userCode'] ?? 'Code unavailable';

                return Card(
                  elevation: 0,
                  color: darkBg,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.person_outline,
                            color: Colors.white,
                          ),
                          title: Text(
                            name.isEmpty ? 'Unnamed User' : name,
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            userCode,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: isLoading
                                    ? null
                                    : () => _runAction(
                                          () => HouseholdService
                                              .acceptJoinRequest(
                                            familyId: familyId,
                                            userId: request.id,
                                          ),
                                          successMessage:
                                              'Join request accepted!',
                                        ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: turquoise,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Accept'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isLoading
                                    ? null
                                    : () => _runAction(
                                          () => HouseholdService
                                              .rejectJoinRequest(
                                            familyId: familyId,
                                            userId: request.id,
                                          ),
                                          successMessage:
                                              'Join request rejected.',
                                        ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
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
    );
  }

  Future<void> _handleLeaveHousehold({
    required String familyId,
    required bool isLeader,
    required int membersCount,
  }) async {
    if (isLeader && membersCount > 1) {
      _showMessage(
        'Assign another member as leader before leaving the household.',
      );
      return;
    }

    final confirmed = await _confirmDialog(
      title: isLeader ? 'Delete & Leave Household' : 'Leave Household',
      content: isLeader
          ? 'You are the only member. Leaving will delete this household.'
          : 'Are you sure you want to leave this household?',
      confirmLabel: 'Leave',
      isDestructive: true,
    );
    if (!confirmed) return;

    await _runAction(
      () => HouseholdService.leaveHousehold(familyId: familyId),
      successMessage: 'You left the household.',
    );
  }

  Future<void> _handleRemoveMember({
    required String familyId,
    required String memberId,
    required String memberName,
  }) async {
    final confirmed = await _confirmDialog(
      title: 'Remove Member',
      content: 'Remove $memberName from this household?',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!confirmed) return;

    await _runAction(
      () => HouseholdService.removeMember(
        familyId: familyId,
        memberUserId: memberId,
      ),
      successMessage: '$memberName was removed.',
    );
  }

  Future<void> _handleTransferLeadership({
    required String familyId,
    required String memberId,
    required String memberName,
  }) async {
    final confirmed = await _confirmDialog(
      title: 'Assign New Leader',
      content:
          'Make $memberName the new leader? You will become a regular member.',
      confirmLabel: 'Assign Leader',
    );
    if (!confirmed) return;

    await _runAction(
      () => HouseholdService.transferLeadership(
        familyId: familyId,
        newLeaderId: memberId,
      ),
      successMessage: '$memberName is now the household leader.',
    );
  }

  // ===========================================================================
  // SCREEN 2: USER DOES NOT BELONG TO A HOUSEHOLD YET
  // ===========================================================================

  Widget _buildNoHousehold(BuildContext context, String userId) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'HOUSEHOLD',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'My Household',
              style: TextStyle(
                color: Colors.white,
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Manage your home together.',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 24),

            // CREATE HOUSEHOLD
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardGreen,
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
                    'Create a shared space for your family or roommates.',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () async {
                              final name = await showDialog<String>(
                                context: context,
                                builder: (_) => const CreateHouseholdDialog(),
                              );
                              if (name == null || !mounted) return;
                              await _runAction(() async {
                                final code =
                                    await HouseholdService.createHousehold(
                                  householdName: name,
                                );
                                _showMessage('Household created! Code: $code');
                              });
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: turquoise,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Create Household',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // JOIN HOUSEHOLD BY CODE
            const Text(
              'Join a Household',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter the Household Code shared with you.',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: familyCodeController,
                    enabled: !isLoading,
                    style: const TextStyle(color: Colors.white),
                    textCapitalization: TextCapitalization.characters,
                    decoration: _darkInputDecoration(
                      label: 'Household Code',
                      hint: '#HXXXXXXXXXX',
                      icon: Icons.key_rounded,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () async {
                              final code = familyCodeController.text;
                              await _runAction(
                                () async {
                                  await HouseholdService.sendJoinRequest(
                                    householdCode: code,
                                  );
                                  familyCodeController.clear();
                                },
                                successMessage:
                                    'Join request sent successfully!',
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: turquoise,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Send Join Request',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // RECEIVED INVITATIONS (LIVE)
            const Text(
              'Received Invitations',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildReceivedInvitations(userId),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildReceivedInvitations(String userId) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('invitations')
          .where('status', isEqualTo: 'pending')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Invitations error: ${snapshot.error}');
        }

        if (!snapshot.hasError && !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        final invites = snapshot.data?.docs ?? [];
        if (invites.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardGreen,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  backgroundColor: turquoise,
                  child: Icon(Icons.mail_outline_rounded, color: Colors.white),
                ),
                SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No invitations yet.',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Invitations sent to your User Code will appear here.',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          children: invites.map((invite) {
            final data = invite.data();
            final familyId = invite.id;
            final familyName = data['familyName'] ?? 'Unnamed Household';
            final invitedByName =
                (data['invitedByName'] as String? ?? '').trim();
            final householdCode = data['householdCode'] ?? '';

            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: turquoise,
                        child: Icon(Icons.home_rounded, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              familyName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              invitedByName.isNotEmpty
                                  ? 'Invited by $invitedByName • $householdCode'
                                  : householdCode,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isLoading
                              ? null
                              : () => _runAction(
                                    () => HouseholdService.acceptInvitation(
                                      familyId: familyId,
                                    ),
                                    successMessage: 'Joined $familyName!',
                                  ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: turquoise,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Accept'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isLoading
                              ? null
                              : () => _runAction(
                                    () => HouseholdService.rejectInvitation(
                                      familyId: familyId,
                                    ),
                                    successMessage: 'Invitation declined.',
                                  ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                          child: const Text('Decline'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class CreateHouseholdDialog extends StatefulWidget {
  const CreateHouseholdDialog({super.key});

  @override
  State<CreateHouseholdDialog> createState() => _CreateHouseholdDialogState();
}

class _CreateHouseholdDialogState extends State<CreateHouseholdDialog> {
  final TextEditingController nameController = TextEditingController();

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
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, name);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2B9E98),
            foregroundColor: Colors.white,
          ),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}


import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'stock_screen.dart';
import 'shopping_list_screen.dart';
import 'household_screen.dart';
import 'profile_drawer.dart';

const primaryGreen = Color(0xFF4F6B63); // Matte dark green (cards)
const backgroundColor = Color(0xFF364B45); // 1-2 shades darker green (background)
const darkCabinetGreen = Color(0xFF2B3C37); // Deepest green (AppBar & NavBar)
const darkText = Color(0xFF152D28);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;

  void openPage(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,

      appBar: AppBar(
        backgroundColor: darkCabinetGreen,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primaryGreen,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.favorite_rounded,
                color: Color(0xFFA81E27),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Shelf Control',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Your home, organized.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(
              Icons.logout_rounded,
              color: Colors.white,
            ),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),

      drawer: const ProfileDrawer(),

      body: IndexedStack(
        index: selectedIndex,
        children: [
          _buildDashboard(),
          const StockScreen(),
          const ShoppingListScreen(),
          const HouseholdScreen(),
        ],
      ),

      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: darkCabinetGreen,
          indicatorColor: primaryGreen,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final isSelected = states.contains(WidgetState.selected);
            return TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            );
          }),
          iconTheme: const WidgetStatePropertyAll(
            IconThemeData(color: Colors.white),
          ),
        ),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: openPage,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Stock',
            ),
            NavigationDestination(
              icon: Icon(Icons.shopping_cart_outlined),
              selectedIcon: Icon(Icons.shopping_cart),
              label: 'Shopping',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Household',
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildStats(DocumentReference<Map<String, dynamic>> baseRef) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: baseRef.collection('products').snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return Row(
                  children: [
                    Expanded(child: _statItem('--', 'in stock')),
                    Expanded(
                      child: _statItem(
                        '--',
                        'on low stock',
                        labelColor: const Color(0xFFFF6B6B),
                      ),
                    ),
                  ],
                );
              }

              final products = snapshot.data!.docs;
              int lowStock = 0;

              for (final product in products) {
                final data = product.data();
                final qty = data['quantity'];
                final minStock = data['minimumStock'];
                if (qty is num && minStock is num && qty <= minStock) {
                  lowStock++;
                }
              }

              return Row(
                children: [
                  Expanded(child: _statItem('${products.length}', 'in stock')),
                  Expanded(
                    child: _statItem(
                      '$lowStock',
                      'on low stock',
                      labelColor: const Color(0xFFFF6B6B),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: baseRef.collection('shoppingList').snapshots(),
            builder: (context, snapshot) {
              final count = snapshot.data?.docs.length;
              return _statItem(count?.toString() ?? '--', 'to buy');
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDashboard() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox();

    final db = FirebaseFirestore.instance;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('users').doc(user.uid).snapshots(),
      builder: (context, userSnapshot) {
        final userData = userSnapshot.data?.data();
        final name = (userData?['userName'] as String? ?? '').trim();
        final familyId = (userData?['familyInvolved'] as String? ?? '').trim();

        final baseRef = familyId.isEmpty
            ? db.collection('users').doc(user.uid)
            : db.collection('families').doc(familyId);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'WELCOME HOME',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  name.isEmpty ? 'Welcome home! 👋' : 'Hello, $name! 👋',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Here's what's happening in your kitchen.",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 25),
                // Kitchen overview
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: primaryGreen,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: double.infinity,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              'Kitchen Overview',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                Icons.home_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildStats(baseRef),
                      const SizedBox(height: 14),
                      const Text(
                        'Your kitchen summary.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'At a glance',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _quickCard(
                        'My Stock',
                        'Manage inventory',
                        Icons.inventory_2_rounded,
                        primaryGreen,
                        const Color(0xFF54321B),
                        () => openPage(1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _quickCard(
                        'Shopping List',
                        'Things to buy',
                        Icons.shopping_cart_rounded,
                        primaryGreen,
                        const Color(0xFF55B06E),
                        () => openPage(2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _quickCard(
                        'Household',
                        'Shared home',
                        Icons.people_rounded,
                        primaryGreen,
                        const Color(0xFF2B9E98),
                        () => openPage(3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _quickCard(
                        'Low Stock',
                        'Needs attention',
                        Icons.warning_amber_rounded,
                        primaryGreen,
                        const Color(0xFFFF7A6B),
                        () => openPage(1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statItem(
    String number,
    String label, {
    Color labelColor = Colors.white,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          number,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 29,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: labelColor,
            fontSize: 12,
            fontWeight:
                labelColor != Colors.white ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _quickCard(
    String title,
    String subtitle,
    IconData icon,
    Color cardColor,
    Color iconColor,
    VoidCallback onTap,
  ) {
    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 170,
          padding: const EdgeInsets.fromLTRB(18, 18, 22, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Larger icon centered on the left inside the cutout badge
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 36,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.left,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      textAlign: TextAlign.left,
                      style: const TextStyle(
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
      ),
    );
  }
}

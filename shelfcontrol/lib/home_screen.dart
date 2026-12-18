
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'stock_screen.dart';
import 'shopping_list_screen.dart';
import 'household_screen.dart';
import 'profile_drawer.dart';

const primaryGreen = Color(0xFF237C60);
const backgroundColor = Color(0xFFF5F7FB);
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
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFE7F3EB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.inventory_2_rounded,
                color: primaryGreen,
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
                    color: darkText,
                  ),
                ),
                Text(
                  'Your home, organized.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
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
              color: darkText,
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

      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE0F2E8),
        selectedIndex: selectedIndex,
        onDestinationSelected: openPage,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(
              Icons.home,
              color: primaryGreen,
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(
              Icons.inventory_2,
              color: primaryGreen,
            ),
            label: 'Stock',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(
              Icons.shopping_cart,
              color: primaryGreen,
            ),
            label: 'Shopping',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(
              Icons.people,
              color: primaryGreen,
            ),
            label: 'Household',
          ),
        ],
      ),
    );
  }
Widget _buildStats() {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return const SizedBox();

  final db = FirebaseFirestore.instance;

  return StreamBuilder(
    stream: db.collection('users').doc(user.uid).snapshots(),
    builder: (context, userSnapshot) {
      if (userSnapshot.hasError) {
        return const Text('Could not load profile.');
      }

      if (!userSnapshot.hasData) {
        return const CircularProgressIndicator();
      }

      final familyId =
          userSnapshot.data?.data()?['familyInvolved'] ?? '';

      final ref = familyId.isEmpty
          ? db.collection('users').doc(user.uid)
          : db.collection('families').doc(familyId);

      return StreamBuilder(
        stream: ref.collection('products').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text('Could not load products.');
          }

          if (!snapshot.hasData) {
            return const CircularProgressIndicator();
          }

          final products = snapshot.data!.docs;
          int lowStock = 0;

          for (final product in products) {
            final data = product.data();

            if (data['quantity'] <= data['minimumStock']) {
              lowStock++;
            }
          }

          return StreamBuilder(
  stream: ref.collection('shoppingList').snapshots(),
  builder: (context, shoppingSnapshot) {
    final count = shoppingSnapshot.data?.docs.length;

    return Row(
      children: [
        _statItem('${products.length}', 'Products'),
        _statItem('$lowStock', 'Low stock'),
        _statItem(count?.toString() ?? '--', 'To buy'),
      ],
    );
  },
);
        },
      );
    },
  );
}
  Widget _buildDashboard() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'WELCOME HOME',
              style: TextStyle(
                color: primaryGreen,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder(
  stream: FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser?.uid)
      .snapshots(),
  builder: (context, snapshot) {
    final name = snapshot.data?.data()?['userName'] ?? '';

    return Text(
      name.isEmpty ? 'Welcome home! 👋' : 'Hello, $name! 👋',
      style: const TextStyle(
        color: darkText,
        fontSize: 25,
        fontWeight: FontWeight.bold,
      ),
    );
  },
),
            const SizedBox(height: 6),
            const Text(
              "Here's what's happening in your kitchen.",
              style: TextStyle(
                color: Color(0xFF75837C),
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
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Kitchen overview',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(
                        Icons.home_rounded,
                        color: Colors.white70,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildStats(),
                  const SizedBox(height: 14),
                  const Text(
                    'Your kitchen summary.',
                    style: TextStyle(
                      color: Color(0xFFD5F2E5),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Quick access',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: darkText,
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
                    const Color(0xFFE6F3EA),
                    const Color(0xFF26865B),
                    () => openPage(1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _quickCard(
                    'Shopping List',
                    'Things to buy',
                    Icons.shopping_cart_rounded,
                    const Color(0xFFFFF0E2),
                    const Color(0xFFD88735),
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
                    const Color(0xFFE8EDFF),
                    const Color(0xFF6576D5),
                    () => openPage(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _quickCard(
                    'Low Stock',
                    'Needs attention',
                    Icons.warning_amber_rounded,
                    const Color(0xFFFFE9E7),
                    const Color(0xFFD66A60),
                    () => openPage(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Low stock alerts',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: darkText,
                  ),
                ),
                TextButton(
                  onPressed: () => openPage(1),
                  child: const Text(
                    'View all',
                    style: TextStyle(
                      color: primaryGreen,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5E8),
                borderRadius: BorderRadius.circular(17),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFC78232),
                    size: 30,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Running low on essentials?',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF493A28),
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Check your inventory and shopping list.',
                          style: TextStyle(
                            color: Color(0xFF816B4E),
                            fontSize: 11,
                          ),
                        ),
                      ],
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

 

  Widget _statItem(String number, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFD5F2E5),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickCard(
    String title,
    String subtitle,
    IconData icon,
    Color background,
    Color iconColor,
    VoidCallback onTap,
  ) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 135,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: iconColor,
                size: 28,
              ),
              const Spacer(),
              Text(
                title,
                style: const TextStyle(
                  color: darkText,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF68766D),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

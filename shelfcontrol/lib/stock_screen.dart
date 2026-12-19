import 'package:flutter/material.dart';

import 'product_list_page.dart';

class StockScreen extends StatelessWidget {
  const StockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProductListPage(
      collectionName: 'products',
      accentColor: Color(0xFF54321B),
      lightAccentColor: Color(0xFFF3EAE4),
      eyebrow: 'MY INVENTORY',
      pageTitle: 'My Stock',
      pageSubtitle: 'Keep track of everything in your kitchen.',
      overviewIcon: Icons.inventory_2_rounded,
      overviewTitle: 'Your inventory',
      overviewSubtitle: 'All your household products in one place.',
      listSectionTitle: 'Products',
      emptyIcon: Icons.inventory_2_outlined,
      emptyTitle: 'No products yet',
      emptySubtitle: 'Your products will appear here\nonce you add them.',
      tipBackgroundColor: Color(0xFF4F6B63),
      tipIconColor: Colors.white,
      tipText:
          'Tip: Keep your inventory updated to avoid running out of essentials.',
      tipTextColor: Colors.white,
      addButtonLabel: 'Add Product',
      darkTheme: true,
    );
  }
}

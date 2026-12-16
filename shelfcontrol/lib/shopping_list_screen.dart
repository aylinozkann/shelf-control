import 'package:flutter/material.dart';

import 'product_list_page.dart';

class ShoppingListScreen extends StatelessWidget {
  const ShoppingListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ProductListPage(
      collectionName: 'shoppingList',
      accentColor: Color(0xFFD65A91),
      lightAccentColor: Color(0xFFFFE8F1),
      eyebrow: 'SHOPPING',
      pageTitle: 'Shopping List',
      pageSubtitle: 'Everything you need, all in one place.',
      overviewIcon: Icons.shopping_cart_rounded,
      overviewTitle: 'Your shopping list',
      overviewSubtitle: 'Keep track of what you need to buy.',
      listSectionTitle: 'Items to buy',
      emptyIcon: Icons.shopping_basket_outlined,
      emptyTitle: 'Your shopping list is empty',
      emptySubtitle: 'Items you need to buy\nwill appear here.',
      tipBackgroundColor: Color(0xFFFFE8F1),
      tipIconColor: Color(0xFFD65A91),
      tipText:
          'Tip: Add items to your shopping list so you never forget what to buy.',
      tipTextColor: Color(0xFF96516F),
      addButtonLabel: 'Add to List',
    );
  }
}

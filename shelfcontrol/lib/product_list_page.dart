import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'add_product.dart';

class ProductListPage extends StatelessWidget {
  const ProductListPage({
    super.key,
    required this.collectionName,
    required this.accentColor,
    required this.lightAccentColor,
    required this.eyebrow,
    required this.pageTitle,
    required this.pageSubtitle,
    required this.overviewIcon,
    required this.overviewTitle,
    required this.overviewSubtitle,
    required this.listSectionTitle,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.tipBackgroundColor,
    required this.tipIconColor,
    required this.tipText,
    required this.tipTextColor,
    required this.addButtonLabel,
    this.showMinimumStock = true,
    this.darkTheme = false,
  });

  final String collectionName;
  final Color accentColor;
  final Color lightAccentColor;
  final String eyebrow;
  final String pageTitle;
  final String pageSubtitle;
  final IconData overviewIcon;
  final String overviewTitle;
  final String overviewSubtitle;
  final String listSectionTitle;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final Color tipBackgroundColor;
  final Color tipIconColor;
  final String tipText;
  final Color tipTextColor;
  final String addButtonLabel;
  final bool showMinimumStock;
  final bool darkTheme;

  static const darkText = Color(0xFF152D28);
  static const mutedText = Color(0xFF75837C);
  static const darkCardColor = Color(0xFF4F6B63);

  Color get _titleColor => darkTheme ? Colors.white : darkText;
  Color get _subtitleColor => darkTheme ? Colors.white : mutedText;
  Color get _cardBackground => darkTheme ? darkCardColor : Colors.white;

  // Opens AddProduct for creating a new product or editing an existing one.
  Future<void> _openProductDialog(
    BuildContext context, {
    String? productId,
    Map<String, dynamic>? existingProduct,
  }) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AddProduct(
        collectionName: collectionName,
        accentColor: accentColor,
        lightAccentColor: lightAccentColor,
        addTitle: addButtonLabel,
        addButtonLabel: addButtonLabel,
        showMinimumStock: showMinimumStock,
        productId: productId,
        existingProduct: existingProduct,
      ),
    );

    if (result != null && context.mounted) {
      final isDeleted = result['deleted'] == true;
      final isEditing = productId != null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isDeleted
                ? 'Product deleted!'
                : isEditing
                    ? 'Product updated!'
                    : 'Product added!',
          ),
        ),
      );
    }
  }

  // Opens a popup with a search bar and the filtered product list.
  Future<void> _openSearchPopup(
    BuildContext context,
    CollectionReference<Map<String, dynamic>> itemsRef,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _SearchProductsDialog(
        itemsRef: itemsRef,
        title: 'Search $listSectionTitle',
        accentColor: accentColor,
        emptyText: emptyTitle,
        showMinimumStock: showMinimumStock,
        onSelectProduct: (id, data) => _openProductDialog(
          context,
          productId: id,
          existingProduct: data,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const SafeArea(
        child: Center(child: Text('Please log in first.')),
      );
    }

    final db = FirebaseFirestore.instance;

    // Listen to the user's profile to check if they belong to a household.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: db.collection('users').doc(user.uid).snapshots(),
      builder: (context, userSnapshot) {
        final familyId =
            (userSnapshot.data?.data()?['familyInvolved'] as String? ?? '')
                .trim();

        // Use the family's collection if in a household; otherwise the user's own.
        final itemsRef = familyId.isNotEmpty
            ? db
                .collection('families')
                .doc(familyId)
                .collection(collectionName)
            : db
                .collection('users')
                .doc(user.uid)
                .collection(collectionName);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 20),
                _buildListHeader(
                  context,
                  onSearch: userSnapshot.hasData
                      ? () => _openSearchPopup(context, itemsRef)
                      : null,
                ),
                const SizedBox(height: 10),
                // The list fills the center of the screen and scrolls inside.
                Expanded(
                  child: _buildProductListCard(
                    context,
                    itemsRef: itemsRef,
                    isUserLoading:
                        userSnapshot.connectionState == ConnectionState.waiting,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTipCard(),
                const SizedBox(height: 16),
                _buildAddButton(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: TextStyle(
                  color: darkTheme ? Colors.white : accentColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                pageTitle,
                style: TextStyle(
                  color: _titleColor,
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                pageSubtitle,
                style: TextStyle(color: _subtitleColor, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          flex: 3,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(overviewIcon, color: Colors.white, size: 35),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        overviewTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        overviewSubtitle,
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
      ],
    );
  }

  Widget _buildListHeader(
    BuildContext context, {
    required VoidCallback? onSearch,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          listSectionTitle,
          style: TextStyle(
            color: _titleColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        TextButton.icon(
          onPressed: onSearch,
          icon: Icon(
            Icons.search,
            color: darkTheme ? Colors.white : accentColor,
            size: 18,
          ),
          label: Text(
            'Search',
            style: TextStyle(color: darkTheme ? Colors.white : accentColor),
          ),
        ),
      ],
    );
  }

  Widget _buildProductListCard(
    BuildContext context, {
    required CollectionReference<Map<String, dynamic>> itemsRef,
    required bool isUserLoading,
  }) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      // Oldest added item first, newest at the bottom.
      stream: itemsRef.orderBy('addedAt', descending: false).snapshots(),
      builder: (context, snapshot) {
        if (isUserLoading ||
            snapshot.connectionState == ConnectionState.waiting) {
          return _whiteCard(
            child: Center(
              child: CircularProgressIndicator(
                color: darkTheme ? Colors.white : accentColor,
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return _whiteCard(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text(
                'Error: ${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return _buildEmptyCard();
        }

        return _whiteCard(
          child: _ProductTilesList(
            docs: docs,
            accentColor: accentColor,
            showMinimumStock: showMinimumStock,
            useWhiteText: darkTheme,
            onTap: (id, data) => _openProductDialog(
              context,
              productId: id,
              existingProduct: data,
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyCard() {
    return _whiteCard(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: darkTheme ? accentColor : lightAccentColor,
                child: Icon(
                  emptyIcon,
                  color: darkTheme ? Colors.white : accentColor,
                  size: 30,
                ),
              ),
              const SizedBox(height: 15),
              Text(
                emptyTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _titleColor,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: _subtitleColor, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTipCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tipBackgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.lightbulb_outline_rounded, color: tipIconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tipText,
              style: TextStyle(color: tipTextColor, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 55,
      child: ElevatedButton.icon(
        onPressed: () => _openProductDialog(context),
        icon: const Icon(Icons.add_circle, color: Colors.white, size: 20),
        label: Text(
          addButtonLabel,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  Widget _whiteCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      width: double.infinity,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _cardBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }
}

// Simple scrollable list of products shared by the page and the search popup.
class _ProductTilesList extends StatelessWidget {
  const _ProductTilesList({
    required this.docs,
    required this.accentColor,
    required this.showMinimumStock,
    required this.onTap,
    this.useWhiteText = false,
  });

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
  final Color accentColor;
  final bool showMinimumStock;
  final void Function(String id, Map<String, dynamic> data) onTap;
  final bool useWhiteText;

  String _formatNumber(dynamic value) {
    if (value is num && value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value?.toString() ?? '0';
  }

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: docs.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        color: useWhiteText ? Colors.white24 : null,
      ),
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data();
        final name = data['name'] ?? '';
        final category = data['category'] ?? 'Other';
        final unit = data['unit'] ?? 'pcs';
        final quantity = _formatNumber(data['quantity']);
        final minStock = _formatNumber(data['minimumStock']);

        return ListTile(
          title: Text(
            name,
            style: TextStyle(
              color: useWhiteText ? Colors.white : ProductListPage.darkText,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            showMinimumStock
                ? '$category • Min: $minStock $unit'
                : category,
            style: TextStyle(
              color: useWhiteText ? Colors.white : ProductListPage.mutedText,
              fontSize: 12,
            ),
          ),
          trailing: Text(
            '$quantity $unit',
            style: TextStyle(
              color: useWhiteText ? Colors.white : accentColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          onTap: () => onTap(doc.id, data),
        );
      },
    );
  }
}

// Search popup showing a search bar at the top and a scrollable list below.
class _SearchProductsDialog extends StatefulWidget {
  const _SearchProductsDialog({
    required this.itemsRef,
    required this.title,
    required this.accentColor,
    required this.emptyText,
    required this.showMinimumStock,
    required this.onSelectProduct,
  });

  final CollectionReference<Map<String, dynamic>> itemsRef;
  final String title;
  final Color accentColor;
  final String emptyText;
  final bool showMinimumStock;
  final void Function(String id, Map<String, dynamic> data) onSelectProduct;

  @override
  State<_SearchProductsDialog> createState() => _SearchProductsDialogState();
}

class _SearchProductsDialogState extends State<_SearchProductsDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 460),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ProductListPage.darkText,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: true,
                onChanged: (value) {
                  setState(() => _query = value.trim().toLowerCase());
                },
                decoration: InputDecoration(
                  hintText: 'Search...',
                  prefixIcon: Icon(Icons.search, color: widget.accentColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: widget.itemsRef
                      .orderBy('addedAt', descending: false)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: widget.accentColor,
                        ),
                      );
                    }

                    final allDocs = snapshot.data?.docs ?? [];
                    final filtered = allDocs.where((doc) {
                      final data = doc.data();
                      final name =
                          (data['name'] as String? ?? '').toLowerCase();
                      final category =
                          (data['category'] as String? ?? '').toLowerCase();
                      return name.contains(_query) ||
                          category.contains(_query);
                    }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          _query.isEmpty
                              ? widget.emptyText
                              : 'No matching items found.',
                          style: const TextStyle(
                            color: ProductListPage.mutedText,
                          ),
                        ),
                      );
                    }

                    return _ProductTilesList(
                      docs: filtered,
                      accentColor: widget.accentColor,
                      showMinimumStock: widget.showMinimumStock,
                      onTap: widget.onSelectProduct,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

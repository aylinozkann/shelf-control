import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AddProduct extends StatefulWidget {
  const AddProduct({
    super.key,
    this.collectionName = 'products',
    this.accentColor = const Color(0xFF237C60),
    this.lightAccentColor = const Color(0xFFEAF7F1),
    this.addTitle = 'Add Product',
    this.addButtonLabel = 'Add Product',
    this.showMinimumStock = true,
    this.productId,
    this.existingProduct,
  });

  final String collectionName;
  final Color accentColor;
  final Color lightAccentColor;
  final String addTitle;
  final String addButtonLabel;
  final bool showMinimumStock;
  final String? productId;
  final Map<String, dynamic>? existingProduct;

  bool get isEditing => productId != null && existingProduct != null;

  @override
  State<AddProduct> createState() => _AddProductState();
}

class _AddProductState extends State<AddProduct> {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final quantityController = TextEditingController();
  final minimumController = TextEditingController();

  String category = 'Other';
  String unit = 'pcs';
  bool isSaving = false;
  String? errorText;

  static const categories = [
    'Dairy',
    'Meat',
    'Fruits',
    'Vegetables',
    'Grains',
    'Beverages',
    'Snacks',
    'Other',
  ];

  static const units = ['pcs', 'kg', 'g', 'L', 'mL'];

  static const darkText = Color(0xFF152D28);

  @override
  void initState() {
    super.initState();
    final existing = widget.existingProduct;
    if (existing != null) {
      nameController.text = (existing['name'] as String? ?? '').trim();

      final existingCategory = existing['category'] as String?;
      if (existingCategory != null && categories.contains(existingCategory)) {
        category = existingCategory;
      }

      final existingUnit = existing['unit'] as String?;
      if (existingUnit != null && units.contains(existingUnit)) {
        unit = existingUnit;
      }

      final existingQty = existing['quantity'];
      if (existingQty is num) {
        quantityController.text = _formatNumber(existingQty);
      }

      final existingMin = existing['minimumStock'];
      if (existingMin is num) {
        minimumController.text = _formatNumber(existingMin);
      }
    }
  }

  String _formatNumber(num value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  @override
  void dispose() {
    nameController.dispose();
    quantityController.dispose();
    minimumController.dispose();
    super.dispose();
  }

  String? checkNumber(String? value) {
    final number = double.tryParse(
      (value ?? '').trim().replaceAll(',', '.'),
    );

    if (number == null) {
      return 'Please enter a valid number.';
    }

    if (number < 0) {
      return 'Quantity cannot be negative.';
    }

    if (unit == 'pcs' && number != number.roundToDouble()) {
      return 'Pieces must be a whole number.';
    }

    return null;
  }

  Future<void> addProduct() async {
    if (!formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => errorText = 'Please log in first.');
      return;
    }

    setState(() {
      isSaving = true;
      errorText = null;
    });

    try {
      final editableFields = <String, dynamic>{
        'name': nameController.text.trim(),
        'category': category,
        'quantity': double.parse(
          quantityController.text.trim().replaceAll(',', '.'),
        ),
        'unit': unit,
        'minimumStock': widget.showMinimumStock
            ? double.parse(
                minimumController.text.trim().replaceAll(',', '.'),
              )
            : 0.0,
      };

      final db = FirebaseFirestore.instance;
      final userDoc = await db.collection('users').doc(user.uid).get();
      final familyId =
          (userDoc.data()?['familyInvolved'] as String? ?? '').trim();

      final batch = db.batch();

      if (widget.isEditing) {
        final productId = widget.productId!;
        final userProductRef = db
            .collection('users')
            .doc(user.uid)
            .collection(widget.collectionName)
            .doc(productId);

        final userProductSnap = await userProductRef.get();
        bool hasWrite = false;
        if (userProductSnap.exists) {
          batch.update(userProductRef, editableFields);
          hasWrite = true;
        }

        if (familyId.isNotEmpty) {
          final familyProductRef = db
              .collection('families')
              .doc(familyId)
              .collection(widget.collectionName)
              .doc(productId);
          final familyProductSnap = await familyProductRef.get();
          if (familyProductSnap.exists) {
            batch.update(familyProductRef, editableFields);
            hasWrite = true;
          }
        }

        if (!hasWrite) {
          throw StateError('Product record could not be found.');
        }

        await batch.commit();

        if (!mounted) return;
        Navigator.pop(context, {
          'id': productId,
          ...editableFields,
        });
      } else {
        final product = <String, dynamic>{
          ...editableFields,
          'addedBy': user.uid,
          'addedAt': FieldValue.serverTimestamp(),
        };

        final userProductRef = db
            .collection('users')
            .doc(user.uid)
            .collection(widget.collectionName)
            .doc();

        batch.set(userProductRef, product);

        if (familyId.isNotEmpty) {
          final familyProductRef = db
              .collection('families')
              .doc(familyId)
              .collection(widget.collectionName)
              .doc(userProductRef.id);
          batch.set(familyProductRef, product);
        }

        await batch.commit();

        if (!mounted) return;
        Navigator.pop(context, {
          'id': userProductRef.id,
          ...product,
        });
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() => errorText = e.message ?? e.code);
      }
    } catch (e) {
      if (mounted) {
        setState(() => errorText = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> deleteProduct() async {
    final productId = widget.productId;
    if (productId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product'),
        content: const Text('Are you sure you want to remove this product?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => errorText = 'Please log in first.');
      return;
    }

    setState(() {
      isSaving = true;
      errorText = null;
    });

    try {
      final db = FirebaseFirestore.instance;
      final userDoc = await db.collection('users').doc(user.uid).get();
      final familyId =
          (userDoc.data()?['familyInvolved'] as String? ?? '').trim();

      final batch = db.batch();
      final userProductRef = db
          .collection('users')
          .doc(user.uid)
          .collection(widget.collectionName)
          .doc(productId);
      batch.delete(userProductRef);

      if (familyId.isNotEmpty) {
        final familyProductRef = db
            .collection('families')
            .doc(familyId)
            .collection(widget.collectionName)
            .doc(productId);
        batch.delete(familyProductRef);
      }

      await batch.commit();

      if (!mounted) return;
      Navigator.pop(context, {
        'id': productId,
        'deleted': true,
      });
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(() => errorText = e.message ?? e.code);
      }
    } catch (e) {
      if (mounted) {
        setState(() => errorText = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  InputDecoration inputStyle(String label, IconData icon) {
    final accent = widget.accentColor;
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF64827B)),
      prefixIcon: Icon(icon, color: accent),
      filled: true,
      fillColor: const Color(0xFFF7FBF9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor;
    final lightAccent = widget.lightAccentColor;
    final isEditing = widget.isEditing;
    final titleText = isEditing ? 'Edit Product' : widget.addTitle;
    final subtitleText = isEditing
        ? 'Update the details of this product.'
        : 'Enter the details of your new product.';
    final actionLabel = isEditing ? 'Edit' : widget.addButtonLabel;
    final savingLabel = isEditing ? 'Saving...' : 'Adding...';

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: lightAccent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isEditing ? Icons.edit_rounded : Icons.add_box_rounded,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        titleText,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: isSaving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),

                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        subtitleText,
                        style: const TextStyle(
                          color: Color(0xFF75837C),
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (isEditing)
                      IconButton(
                        tooltip: 'Delete',
                        onPressed: isSaving ? null : deleteProduct,
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),

                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 50,
                  decoration: inputStyle(
                    'Product Name',
                    Icons.inventory_2_outlined,
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Please enter a product name.';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: inputStyle(
                    'Category',
                    Icons.category_outlined,
                  ),
                  items: categories.map((item) {
                    return DropdownMenuItem(
                      value: item,
                      child: Text(item),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => category = value ?? 'Other');
                  },
                ),

                const SizedBox(height: 18),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: quantityController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9.,]'),
                          ),
                        ],
                        decoration: inputStyle(
                          'Quantity',
                          Icons.numbers,
                        ),
                        validator: checkNumber,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: unit,
                        decoration: inputStyle(
                          'Unit',
                          Icons.scale_outlined,
                        ),
                        items: units.map((item) {
                          return DropdownMenuItem(
                            value: item,
                            child: Text(item),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            unit = value ?? 'pcs';
                            formKey.currentState?.validate();
                          });
                        },
                      ),
                    ),
                  ],
                ),

                if (widget.showMinimumStock) ...[
                  const SizedBox(height: 18),

                  TextFormField(
                    controller: minimumController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[0-9.,]'),
                      ),
                    ],
                    decoration: inputStyle(
                      'Minimum Stock Level',
                      Icons.notifications_active_outlined,
                    ),
                    validator: checkNumber,
                  ),

                  const SizedBox(height: 7),
                  const Text(
                    'Set the minimum amount you want to keep in stock.',
                    style: TextStyle(
                      color: Color(0xFF75837C),
                      fontSize: 12,
                    ),
                  ),
                ],

                if (errorText != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    errorText!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ],

                const SizedBox(height: 26),

                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: isSaving ? null : addProduct,
                    icon: isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            isEditing
                                ? Icons.edit_outlined
                                : Icons.add_circle_outline,
                          ),
                    label: Text(
                      isSaving ? savingLabel : actionLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: Color(0xFF64827B)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

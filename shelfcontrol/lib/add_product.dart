
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AddProduct extends StatefulWidget {
  const AddProduct({super.key});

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

  final categories = [
    'Dairy',
    'Meat',
    'Fruits',
    'Vegetables',
    'Grains',
    'Beverages',
    'Snacks',
    'Other',
  ];

  static const green = Color(0xFF237C60);
  static const darkText = Color(0xFF152D28);
  static const lightMint = Color(0xFFEAF7F1);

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
      final product = <String, dynamic>{
        'name': nameController.text.trim(),
        'category': category,
        'quantity': double.parse(
          quantityController.text.trim().replaceAll(',', '.'),
        ),
        'unit': unit,
        'minimumStock': double.parse(
          minimumController.text.trim().replaceAll(',', '.'),
        ),
        'addedBy': user.uid,
        'addedAt': FieldValue.serverTimestamp(),
      };

      final db = FirebaseFirestore.instance;
      final userDoc = await db.collection('users').doc(user.uid).get();
      final familyId =
          (userDoc.data()?['familyInvolved'] as String? ?? '').trim();

      final batch = db.batch();
      final userProductRef = db
          .collection('users')
          .doc(user.uid)
          .collection('products')
          .doc();

      batch.set(userProductRef, product);

      if (familyId.isNotEmpty) {
        final familyProductRef = db
            .collection('families')
            .doc(familyId)
            .collection('products')
            .doc(userProductRef.id);
        batch.set(familyProductRef, product);
      }

      await batch.commit();

      if (!mounted) return;
      Navigator.pop(context, {
        'id': userProductRef.id,
        ...product,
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
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF64827B)),
      prefixIcon: Icon(icon, color: green),
      filled: true,
      fillColor: const Color(0xFFF7FBF9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: green, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                        color: lightMint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.add_box_rounded,
                        color: green,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Add Product',
                        style: TextStyle(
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

                const SizedBox(height: 8),
                const Text(
                  'Enter the details of your new product.',
                  style: TextStyle(
                    color: Color(0xFF75837C),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),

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
                        items: const [
                          DropdownMenuItem(value: 'pcs', child: Text('pcs')),
                          DropdownMenuItem(value: 'kg', child: Text('kg')),
                          DropdownMenuItem(value: 'g', child: Text('g')),
                          DropdownMenuItem(value: 'L', child: Text('L')),
                          DropdownMenuItem(value: 'mL', child: Text('mL')),
                        ],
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
                        : const Icon(Icons.add_circle_outline),
                    label: Text(
                      isSaving ? 'Adding...' : 'Add Product',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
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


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

  void addProduct() {
    if (!formKey.currentState!.validate()) return;

    final product = {
      'name': nameController.text.trim(),
      'category': category,
      'quantity': double.parse(
        quantityController.text.replaceAll(',', '.'),
      ),
      'unit': unit,
      'minimumStock': double.parse(
        minimumController.text.replaceAll(',', '.'),
      ),
    };

    Navigator.pop(context, product);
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
                      onPressed: () => Navigator.pop(context),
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

                const SizedBox(height: 26),

                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: addProduct,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text(
                      'Add Product',
                      style: TextStyle(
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
                  onPressed: () => Navigator.pop(context),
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

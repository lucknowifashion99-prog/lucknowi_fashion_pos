import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:lucknowi_fashion_pos/models/product_variant.dart';
import 'package:lucknowi_fashion_pos/providers/color_provider.dart';
import 'package:lucknowi_fashion_pos/providers/size_provider.dart';

class VariantDialog extends StatefulWidget {
  final int productId;
  final ProductVariant? variant;
  final Future<void> Function(ProductVariant) onSave;

  const VariantDialog({
    super.key,
    required this.productId,
    required this.onSave,
    this.variant,
  });

  @override
  State<VariantDialog> createState() => _VariantDialogState();
}

class _VariantDialogState extends State<VariantDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _skuController;
  late final TextEditingController _barcodeController;
  late final TextEditingController _purchasePriceController;
  late final TextEditingController _sellingPriceController;
  late final TextEditingController _stockController;

  String? _selectedColor;
  String? _selectedSize;

  bool _saving = false;

  @override
  void initState() {
    super.initState();

    _skuController = TextEditingController(
      text: widget.variant?.sku ?? '',
    );

    _barcodeController = TextEditingController(
      text: widget.variant?.barcode ?? '',
    );

    _purchasePriceController = TextEditingController(
      text: widget.variant?.purchasePrice.toString() ?? '',
    );

    _sellingPriceController = TextEditingController(
      text: widget.variant?.sellingPrice.toString() ?? '',
    );

    _stockController = TextEditingController(
      text: widget.variant?.stock.toString() ?? '',
    );

    _selectedColor = widget.variant?.color;
    _selectedSize = widget.variant?.size;
  }

  @override
  void dispose() {
    _skuController.dispose();
    _barcodeController.dispose();
    _purchasePriceController.dispose();
    _sellingPriceController.dispose();
    _stockController.dispose();

    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedColor == null ||
        _selectedColor!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select color'),
        ),
      );
      return;
    }

    if (_selectedSize == null ||
        _selectedSize!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select size'),
        ),
      );
      return;
    }

    final double purchasePrice =
        double.tryParse(
          _purchasePriceController.text.trim(),
        ) ??
            0;

    final double sellingPrice =
        double.tryParse(
          _sellingPriceController.text.trim(),
        ) ??
            0;

    final int stock =
        int.tryParse(
          _stockController.text.trim(),
        ) ??
            0;

    final ProductVariant variant = ProductVariant(
      id: widget.variant?.id,
      productId: widget.productId,
      sku: _skuController.text.trim(),
      barcode: _barcodeController.text.trim(),
      color: _selectedColor!.trim(),
      size: _selectedSize!.trim(),
      purchasePrice: purchasePrice,
      sellingPrice: sellingPrice,
      stock: stock,
      image: widget.variant?.image,
      isActive: widget.variant?.isActive ?? true,
    );

    setState(() {
      _saving = true;
    });

    try {
      debugPrint('======================================');
      debugPrint('SAVE VARIANT START');
      debugPrint('Product ID: ${variant.productId}');
      debugPrint('SKU: ${variant.sku}');
      debugPrint('Barcode: ${variant.barcode}');
      debugPrint('Color: ${variant.color}');
      debugPrint('Size: ${variant.size}');
      debugPrint('Purchase Price: ${variant.purchasePrice}');
      debugPrint('Selling Price: ${variant.sellingPrice}');
      debugPrint('Stock: ${variant.stock}');
      debugPrint('======================================');

      await widget.onSave(variant);

      debugPrint('VARIANT SAVED SUCCESSFULLY');

      if (!mounted) return;

      Navigator.of(context).pop();
    } catch (e, stackTrace) {
      debugPrint('======================================');
      debugPrint('SAVE VARIANT ERROR');
      debugPrint('$e');
      debugPrint('$stackTrace');
      debugPrint('======================================');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to save variant:\n$e',
          ),
          duration: const Duration(seconds: 5),
        ),
      );

      setState(() {
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorProvider = context.watch<ColorProvider>();
    final sizeProvider = context.watch<SizeProvider>();

    return AlertDialog(
      title: Text(
        widget.variant == null
            ? 'Add Variant'
            : 'Edit Variant',
      ),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _selectedColor,
                  decoration: const InputDecoration(
                    labelText: 'Color',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.palette),
                  ),
                  items: colorProvider.colors.map((color) {
                    return DropdownMenuItem<String>(
                      value: color.name,
                      child: Text(color.name),
                    );
                  }).toList(),
                  onChanged: _saving
                      ? null
                      : (value) {
                    setState(() {
                      _selectedColor = value;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please select color';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  initialValue: _selectedSize,
                  decoration: const InputDecoration(
                    labelText: 'Size',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.straighten),
                  ),
                  items: sizeProvider.sizes.map((size) {
                    return DropdownMenuItem<String>(
                      value: size.name,
                      child: Text(size.name),
                    );
                  }).toList(),
                  onChanged: _saving
                      ? null
                      : (value) {
                    setState(() {
                      _selectedSize = value;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please select size';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _skuController,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'SKU',
                    hintText: 'Enter SKU',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.qr_code_2),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter SKU';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _barcodeController,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Barcode',
                    hintText: 'Enter barcode',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.barcode_reader),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter barcode';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _purchasePriceController,
                  enabled: !_saving,
                  keyboardType:
                  const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Purchase Price',
                    hintText: '0.00',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.shopping_cart),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter purchase price';
                    }

                    final price =
                    double.tryParse(value.trim());

                    if (price == null) {
                      return 'Enter a valid price';
                    }

                    if (price < 0) {
                      return 'Price cannot be negative';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _sellingPriceController,
                  enabled: !_saving,
                  keyboardType:
                  const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Selling Price',
                    hintText: '0.00',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.sell),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter selling price';
                    }

                    final price =
                    double.tryParse(value.trim());

                    if (price == null) {
                      return 'Enter a valid price';
                    }

                    if (price < 0) {
                      return 'Price cannot be negative';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _stockController,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Stock',
                    hintText: '0',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.inventory_2),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter stock';
                    }

                    final stock =
                    int.tryParse(value.trim());

                    if (stock == null) {
                      return 'Enter a valid stock number';
                    }

                    if (stock < 0) {
                      return 'Stock cannot be negative';
                    }

                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () {
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),

        const SizedBox(width: 8),

        ElevatedButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          )
              : const Icon(Icons.save),
          label: Text(
            _saving ? 'Saving...' : 'Save',
          ),
        ),
      ],
    );
  }
}
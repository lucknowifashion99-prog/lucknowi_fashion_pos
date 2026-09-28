import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/purchase_return_provider.dart';
import '../../providers/purchase_provider.dart';
import '../../providers/staff_provider.dart';
import '../../repositories/purchase_return_repository.dart';

import 'purchase_return_history_screen.dart';

class PurchaseReturnScreen extends StatefulWidget {
  const PurchaseReturnScreen({super.key});

  @override
  State<PurchaseReturnScreen> createState() =>
      _PurchaseReturnScreenState();
}

class _PurchaseReturnScreenState
    extends State<PurchaseReturnScreen> {
  bool _loading = true;

  List<Map<String, dynamic>> _purchases = [];

  Map<String, dynamic>? _selectedPurchase;

  List<Map<String, dynamic>> _purchaseItems = [];

  final TextEditingController _searchController =
  TextEditingController();

  final TextEditingController _reasonController =
  TextEditingController();

  String _refundMethod = 'Cash';

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  // =========================================================
  // LOAD PURCHASES
  // =========================================================

  Future<void> _loadPurchases() async {
    setState(() {
      _loading = true;
    });

    try {
      final provider =
      context.read<PurchaseProvider>();

      await provider.loadPurchases();

      if (!mounted) return;

      setState(() {
        _purchases =
        List<Map<String, dynamic>>.from(
          provider.purchases,
        );
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Purchase load error: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =========================================================
  // LOAD PURCHASE ITEMS
  // =========================================================

  Future<void> _loadPurchaseItems(
      Map<String, dynamic> purchase) async {
    final purchaseId =
    _toInt(purchase['id']);

    if (purchaseId == null) {
      _showMessage(
        'Invalid purchase ID',
        isError: true,
      );
      return;
    }

    setState(() {
      _selectedPurchase = purchase;
      _purchaseItems = [];
      _loading = true;
    });

    try {
      final provider =
      context.read<PurchaseReturnProvider>();

      final items =
      await provider.getPurchaseItemsWithReturnInfo(
        purchaseId,
      );

      if (!mounted) return;

      setState(() {
        _purchaseItems =
        List<Map<String, dynamic>>.from(items);
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Purchase items load error: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =========================================================
  // RETURN QUANTITY
  // =========================================================

  Future<void> _editReturnQuantity(
      int index) async {
    final item = _purchaseItems[index];

    final available =
        _toInt(item['availableQuantity']) ?? 0;

    if (available <= 0) {
      _showMessage(
        'Is item ki return quantity available nahi hai.',
        isError: true,
      );
      return;
    }

    final current =
        _toInt(item['returnQuantity']) ?? 0;

    final controller =
    TextEditingController(
      text: current > 0 ? current.toString() : '1',
    );

    final quantity =
    await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Return Quantity',
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType:
            TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Quantity',
              hintText: 'Max $available',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final value =
                int.tryParse(
                  controller.text.trim(),
                );

                if (value == null ||
                    value <= 0 ||
                    value > available) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(
                    SnackBar(
                      content: Text(
                        'Quantity 1 se $available ke beech honi chahiye.',
                      ),
                    ),
                  );
                  return;
                }

                Navigator.pop(
                  context,
                  value,
                );
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (quantity == null) return;

    setState(() {
      _purchaseItems[index] = {
        ..._purchaseItems[index],
        'returnQuantity': quantity,
      };
    });
  }

  // =========================================================
  // TOTAL RETURN
  // =========================================================

  double get _returnTotal {
    double total = 0;

    for (final item in _purchaseItems) {
      final quantity =
          _toInt(item['returnQuantity']) ?? 0;

      if (quantity <= 0) continue;

      final purchasePrice =
      _toDouble(item['purchasePrice']);

      final gst =
      _toDouble(item['gst']);

      final purchasedQuantity =
          _toInt(item['quantity']) ?? 0;

      if (purchasedQuantity <= 0) {
        continue;
      }

      final unitGst =
          gst / purchasedQuantity;

      final unitTotal =
          purchasePrice + unitGst;

      total += unitTotal * quantity;
    }

    return _roundMoney(total);
  }

  // =========================================================
  // PROCESS RETURN
  // =========================================================

  Future<void> _processReturn() async {
    if (_selectedPurchase == null) {
      _showMessage(
        'Pehle purchase select karo.',
        isError: true,
      );
      return;
    }

    final returnItems =
    <PurchaseReturnItemData>[];

    for (final item in _purchaseItems) {
      final quantity =
          _toInt(item['returnQuantity']) ?? 0;

      if (quantity <= 0) continue;

      final purchaseItemId =
      _toInt(
        item['purchaseItemId'] ??
            item['id'],
      );

      final variantId =
      _toInt(
        item['variantId'],
      );

      if (purchaseItemId == null ||
          purchaseItemId <= 0 ||
          variantId == null ||
          variantId <= 0) {
        _showMessage(
          'Invalid purchase item/variant.',
          isError: true,
        );
        return;
      }

      final purchaseQuantity =
          _toInt(
            item['quantity'] ??
                item['purchasedQuantity'],
          ) ??
              0;

      final purchasePrice =
      _toDouble(item['purchasePrice']);

      final gst =
      _toDouble(item['gst']);

      final unitGst =
      purchaseQuantity > 0
          ? gst / purchaseQuantity
          : 0;

      final double total =
      ((purchasePrice + unitGst) *
          quantity)
          .toDouble();

      returnItems.add(
        PurchaseReturnItemData(
          purchaseItemId: purchaseItemId,
          variantId: variantId,
          productName:
          item['productName']
              ?.toString() ??
              '',
          color:
          item['color']?.toString(),
          size:
          item['size']?.toString(),
          sku:
          item['sku']?.toString(),
          barcode:
          item['barcode']?.toString(),
          quantity: quantity,
          purchasePrice: purchasePrice.toDouble(),
          gst: (unitGst * quantity).toDouble(),
          discount: 0.0,
          total: total.toDouble(),
        ),
      );
    }

    if (returnItems.isEmpty) {
      _showMessage(
        'Kam se kam ek item ki return quantity select karo.',
        isError: true,
      );
      return;
    }

    final purchaseId =
    _toInt(_selectedPurchase!['id']);

    if (purchaseId == null) {
      _showMessage(
        'Invalid purchase ID.',
        isError: true,
      );
      return;
    }

    final staff =
        context
            .read<StaffProvider>()
            .loggedInStaff;

    final staffId = staff?.id;

    final confirmed =
    await _confirmReturn(
      returnItems,
    );

    if (!confirmed) return;

    setState(() {
      _loading = true;
    });

    try {
      final provider =
      context.read<PurchaseReturnProvider>();

      final returnId =
      await provider.createPurchaseReturn(
        purchaseId: purchaseId,
        supplierId:
        _toInt(
          _selectedPurchase!['supplierId'],
        ),
        staffId: staffId,
        totalAmount: _returnTotal,
        refundMethod: _refundMethod,
        reason:
        _reasonController.text.trim(),
        createdAt: DateTime.now().toIso8601String(),
        items: returnItems,
      );

      if (!mounted) return;

      _showMessage(
        'Purchase return successfully save ho gaya. Return ID: $returnId',
      );

      setState(() {
        _selectedPurchase = null;
        _purchaseItems = [];
        _reasonController.clear();
        _refundMethod = 'Cash';
      });

      await _loadPurchases();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Return save nahi hua: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =========================================================
  // CONFIRM
  // =========================================================

  Future<bool> _confirmReturn(
      List<PurchaseReturnItemData> items) async {
    return await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Confirm Purchase Return',
          ),
          content: Text(
            '${items.length} item(s) return karne hain.\n\n'
                'Return Amount: ₹${_returnTotal.toStringAsFixed(2)}',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                    context,
                    false,
                  ),
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(
                    context,
                    true,
                  ),
              child: const Text(
                'Confirm Return',
              ),
            ),
          ],
        );
      },
    ) ??
        false;
  }

  // =========================================================
  // SEARCH
  // =========================================================

  List<Map<String, dynamic>>
  get _filteredPurchases {
    final query =
    _searchController.text
        .trim()
        .toLowerCase();

    if (query.isEmpty) {
      return _purchases;
    }

    return _purchases.where((purchase) {
      final invoice =
          purchase['invoiceNumber']
              ?.toString()
              .toLowerCase() ??
              '';

      final supplierId =
          purchase['supplierId']
              ?.toString()
              .toLowerCase() ??
              '';

      return invoice.contains(query) ||
          supplierId.contains(query);
    }).toList();
  }

  // =========================================================
  // HELPERS
  // =========================================================

  int? _toInt(dynamic value) {
    if (value == null) return null;

    if (value is int) return value;

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value.toString(),
    );
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0;

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString(),
    ) ??
        0;
  }

  double _roundMoney(double value) {
    return double.parse(
      value.toStringAsFixed(2),
    );
  }

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError ? Colors.red : null,
        ),
      );
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    final date =
    DateTime.tryParse(
      value.toString(),
    );

    if (date == null) {
      return value.toString();
    }

    return DateFormat(
      'dd-MM-yyyy HH:mm',
    ).format(date);
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final selected =
        _selectedPurchase != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Purchase Return',
        ),
        actions: [
          // =====================================================
          // RETURN HISTORY
          // =====================================================

          IconButton(
            onPressed: _loading
                ? null
                : () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                  const PurchaseReturnHistoryScreen(),
                ),
              );
            },
            icon: const Icon(
              Icons.history,
            ),
            tooltip: 'Return History',
          ),

          // =====================================================
          // REFRESH
          // =====================================================

          IconButton(
            onPressed:
            _loading
                ? null
                : _loadPurchases,
            icon: const Icon(
              Icons.refresh,
            ),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _loading &&
          _purchases.isEmpty
          ? const Center(
        child:
        CircularProgressIndicator(),
      )
          : Padding(
        padding:
        const EdgeInsets.all(16),
        child: Column(
          children: [
            // SEARCH
            TextField(
              controller:
              _searchController,
              onChanged: (_) =>
                  setState(() {}),
              decoration:
              InputDecoration(
                labelText:
                'Search Purchase',
                hintText:
                'Invoice number / Supplier ID',
                prefixIcon:
                const Icon(
                  Icons.search,
                ),
                suffixIcon:
                _searchController
                    .text
                    .isEmpty
                    ? null
                    : IconButton(
                  onPressed: () {
                    _searchController
                        .clear();
                    setState(
                            () {});
                  },
                  icon:
                  const Icon(
                    Icons.clear,
                  ),
                ),
                border:
                const OutlineInputBorder(),
              ),
            ),

            const SizedBox(
              height: 16,
            ),

            Expanded(
              child: Row(
                crossAxisAlignment:
                CrossAxisAlignment
                    .stretch,
                children: [
                  // =================================================
                  // PURCHASE LIST
                  // =================================================

                  SizedBox(
                    width: 360,
                    child: Card(
                      child: Column(
                        children: [
                          const Padding(
                            padding:
                            EdgeInsets.all(
                              16,
                            ),
                            child: Align(
                              alignment:
                              Alignment
                                  .centerLeft,
                              child: Text(
                                'Purchase History',
                                style:
                                TextStyle(
                                  fontSize: 18,
                                  fontWeight:
                                  FontWeight
                                      .bold,
                                ),
                              ),
                            ),
                          ),
                          const Divider(
                            height: 1,
                          ),
                          Expanded(
                            child: _filteredPurchases
                                .isEmpty
                                ? const Center(
                              child: Text(
                                'No purchases found',
                              ),
                            )
                                : ListView
                                .builder(
                              itemCount:
                              _filteredPurchases
                                  .length,
                              itemBuilder:
                                  (
                                  context,
                                  index,
                                  ) {
                                final purchase =
                                _filteredPurchases[
                                index];

                                final id =
                                _toInt(
                                  purchase[
                                  'id'],
                                );

                                final selectedId =
                                _toInt(
                                  _selectedPurchase?[
                                  'id'],
                                );

                                final isSelected =
                                    id !=
                                        null &&
                                        id ==
                                            selectedId;

                                return ListTile(
                                  selected:
                                  isSelected,
                                  leading:
                                  CircleAvatar(
                                    child:
                                    Text(
                                      '${index + 1}',
                                    ),
                                  ),
                                  title:
                                  Text(
                                    purchase[
                                    'invoiceNumber']
                                        ?.toString() ??
                                        'Purchase',
                                    style:
                                    const TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                    ),
                                  ),
                                  subtitle:
                                  Text(
                                    'Date: ${_formatDate(purchase['purchaseDate'] ?? purchase['createdAt'])}\n'
                                        'Supplier ID: ${purchase['supplierId'] ?? '-'}',
                                  ),
                                  trailing:
                                  Text(
                                    '₹${_toDouble(purchase['grandTotal']).toStringAsFixed(2)}',
                                    style:
                                    const TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                    ),
                                  ),
                                  onTap:
                                      () =>
                                      _loadPurchaseItems(
                                        purchase,
                                      ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(
                    width: 16,
                  ),

                  // =================================================
                  // RETURN ITEMS
                  // =================================================

                  Expanded(
                    child: Card(
                      child:
                      selected
                          ? _buildReturnPanel()
                          : const Center(
                        child: Text(
                          'Purchase select karo\n'
                              'return items dekhne ke liye',
                          textAlign:
                          TextAlign
                              .center,
                          style:
                          TextStyle(
                            fontSize:
                            18,
                          ),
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

  // =========================================================
  // RETURN PANEL
  // =========================================================

  Widget _buildReturnPanel() {
    final purchase =
    _selectedPurchase!;

    return Column(
      children: [
        Padding(
          padding:
          const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      purchase[
                      'invoiceNumber']
                          ?.toString() ??
                          'Purchase',
                      style:
                      const TextStyle(
                        fontSize: 20,
                        fontWeight:
                        FontWeight.bold,
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      'Supplier ID: ${purchase['supplierId'] ?? '-'}',
                    ),
                    Text(
                      'Date: ${_formatDate(purchase['purchaseDate'] ?? purchase['createdAt'])}',
                    ),
                  ],
                ),
              ),
              Chip(
                label: Text(
                  'Return: ₹${_returnTotal.toStringAsFixed(2)}',
                ),
              ),
            ],
          ),
        ),

        const Divider(
          height: 1,
        ),

        // =====================================================
        // ITEMS
        // =====================================================

        Expanded(
          child: _purchaseItems.isEmpty
              ? const Center(
            child: Text(
              'Is purchase me koi item nahi mila.',
            ),
          )
              : ListView.builder(
            padding:
            const EdgeInsets.all(12),
            itemCount:
            _purchaseItems.length,
            itemBuilder:
                (context, index) {
              final item =
              _purchaseItems[index];

              final purchased =
                  _toInt(
                    item[
                    'quantity'],
                  ) ??
                      0;

              final returned =
                  _toInt(
                    item[
                    'returnedQuantity'],
                  ) ??
                      0;

              final available =
                  _toInt(
                    item[
                    'availableQuantity'],
                  ) ??
                      0;

              final returnQty =
                  _toInt(
                    item[
                    'returnQuantity'],
                  ) ??
                      0;

              return Card(
                margin:
                const EdgeInsets.only(
                  bottom: 10,
                ),
                child: Padding(
                  padding:
                  const EdgeInsets.all(
                    12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.inventory_2,
                        size: 36,
                      ),
                      const SizedBox(
                        width: 12,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                          children: [
                            Text(
                              item[
                              'productName']
                                  ?.toString() ??
                                  'Product',
                              style:
                              const TextStyle(
                                fontWeight:
                                FontWeight.bold,
                                fontSize:
                                16,
                              ),
                            ),
                            const SizedBox(
                              height: 4,
                            ),
                            Text(
                              'Color: ${item['color'] ?? '-'}   '
                                  'Size: ${item['size'] ?? '-'}',
                            ),
                            Text(
                              'SKU: ${item['sku'] ?? '-'}',
                            ),
                            Text(
                              'Purchase Price: ₹${_toDouble(item['purchasePrice']).toStringAsFixed(2)}',
                            ),
                            const SizedBox(
                              height: 4,
                            ),
                            Text(
                              'Purchased: $purchased   '
                                  'Returned: $returned   '
                                  'Available: $available',
                              style:
                              TextStyle(
                                color:
                                available >
                                    0
                                    ? Colors.green
                                    : Colors.grey,
                                fontWeight:
                                FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(
                        width: 12,
                      ),
                      Column(
                        children: [
                          const Text(
                            'Return Qty',
                          ),
                          const SizedBox(
                            height: 6,
                          ),
                          SizedBox(
                            width: 100,
                            child:
                            OutlinedButton(
                              onPressed:
                              available >
                                  0
                                  ? () =>
                                  _editReturnQuantity(
                                    index,
                                  )
                                  : null,
                              child:
                              Text(
                                returnQty
                                    .toString(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // =====================================================
        // BOTTOM
        // =====================================================

        const Divider(
          height: 1,
        ),

        Padding(
          padding:
          const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child:
                    DropdownButtonFormField<
                        String>(
                      initialValue:
                      _refundMethod,
                      decoration:
                      const InputDecoration(
                        labelText:
                        'Refund Method',
                        border:
                        OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Cash',
                          child:
                          Text('Cash'),
                        ),
                        DropdownMenuItem(
                          value:
                          'Bank',
                          child:
                          Text(
                              'Bank'),
                        ),
                        DropdownMenuItem(
                          value:
                          'UPI',
                          child:
                          Text('UPI'),
                        ),
                      ],
                      onChanged:
                          (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _refundMethod =
                              value;
                        });
                      },
                    ),
                  ),
                  const SizedBox(
                    width: 12,
                  ),
                  Expanded(
                    child: TextField(
                      controller:
                      _reasonController,
                      decoration:
                      const InputDecoration(
                        labelText:
                        'Return Reason',
                        hintText:
                        'Optional',
                        border:
                        OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 12,
              ),

              Row(
                mainAxisAlignment:
                MainAxisAlignment
                    .spaceBetween,
                children: [
                  Text(
                    'Return Total',
                    style:
                    const TextStyle(
                      fontSize: 20,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                  Text(
                    '₹${_returnTotal.toStringAsFixed(2)}',
                    style:
                    const TextStyle(
                      fontSize: 22,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: 12,
              ),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed:
                  _loading
                      ? null
                      : _processReturn,
                  icon: const Icon(
                    Icons.assignment_return,
                  ),
                  label: const Text(
                    'PROCESS PURCHASE RETURN',
                    style:
                    TextStyle(
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

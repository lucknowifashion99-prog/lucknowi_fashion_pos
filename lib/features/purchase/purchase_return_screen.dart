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

  // =========================================================
  // INIT
  // =========================================================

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
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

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
      Map<String, dynamic> purchase,
      ) async {
    final purchaseId =
    _toInt(purchase['id']);

    if (purchaseId == null) {
      _showMessage(
        'Invalid purchase ID.',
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
        List<Map<String, dynamic>>.from(
          items,
        );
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
  // BACK TO PURCHASE HISTORY
  // =========================================================

  void _backToPurchaseHistory() {
    setState(() {
      _selectedPurchase = null;
      _purchaseItems = [];
      _reasonController.clear();
      _refundMethod = 'Cash';
    });
  }

  // =========================================================
  // RETURN QUANTITY
  // =========================================================

  Future<void> _editReturnQuantity(
      int index,
      ) async {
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
      text: current > 0
          ? current.toString()
          : '1',
    );

    int? quantity;

    try {
      quantity = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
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
                hintText:
                'Max $available',
                border:
                const OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(
                    dialogContext,
                  ).pop();
                },
                child: const Text(
                  'Cancel',
                ),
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
                    ScaffoldMessenger.of(
                      dialogContext,
                    ).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Quantity 1 se $available ke beech honi chahiye.',
                        ),
                      ),
                    );
                    return;
                  }

                  Navigator.of(
                    dialogContext,
                  ).pop(value);
                },
                child: const Text(
                  'OK',
                ),
              ),
            ],
          );
        },
      );
    } finally {
      WidgetsBinding.instance
          .addPostFrameCallback((_) {
        controller.dispose();
      });
    }

    if (!mounted ||
        quantity == null) {
      return;
    }

    setState(() {
      _purchaseItems[index] = {
        ..._purchaseItems[index],
        'returnQuantity': quantity,
      };
    });
  }

  // =========================================================
  // RETURN TOTAL
  // =========================================================

  double get _returnTotal {
    double total = 0;

    for (final item in _purchaseItems) {
      final quantity =
          _toInt(
            item['returnQuantity'],
          ) ??
              0;

      if (quantity <= 0) {
        continue;
      }

      final purchasePrice =
      _toDouble(
        item['purchasePrice'],
      );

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

      total +=
          unitTotal * quantity;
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
          _toInt(
            item['returnQuantity'],
          ) ??
              0;

      if (quantity <= 0) {
        continue;
      }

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
      _toDouble(
        item['purchasePrice'],
      );

      final gst =
      _toDouble(item['gst']);

      final unitGst =
      purchaseQuantity > 0
          ? gst / purchaseQuantity
          : 0.0;

      final double total =
          (purchasePrice + unitGst) *
              quantity;

      returnItems.add(
        PurchaseReturnItemData(
          purchaseItemId:
          purchaseItemId,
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

          purchasePrice:
          purchasePrice,

          gst:
          unitGst * quantity,

          discount: 0.0,

          total: total,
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
    _toInt(
      _selectedPurchase!['id'],
    );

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

    if (!confirmed) {
      return;
    }

    if (!mounted) return;

    setState(() {
      _loading = true;
    });

    try {
      final provider =
      context.read<PurchaseReturnProvider>();

      final returnId =
      await provider.createPurchaseReturn(
        purchaseId: purchaseId,

        supplierId: _toInt(
          _selectedPurchase![
          'supplierId'],
        ),

        staffId: staffId,

        totalAmount:
        _returnTotal,

        refundMethod:
        _refundMethod,

        reason:
        _reasonController.text
            .trim(),

        createdAt:
        DateTime.now()
            .toIso8601String(),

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
  // CONFIRM RETURN
  // =========================================================

  Future<bool> _confirmReturn(
      List<PurchaseReturnItemData> items,
      ) async {
    final result =
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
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
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(false);
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(
                  dialogContext,
                ).pop(true);
              },
              child: const Text(
                'Confirm Return',
              ),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  // =========================================================
  // FILTERED PURCHASES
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

    return _purchases
        .where(
          (purchase) {
        final invoice =
            purchase[
            'invoiceNumber']
                ?.toString()
                .toLowerCase() ??
                '';

        final supplierId =
            purchase[
            'supplierId']
                ?.toString()
                .toLowerCase() ??
                '';

        return invoice
            .contains(query) ||
            supplierId
                .contains(query);
      },
    )
        .toList();
  }

  // =========================================================
  // HELPERS
  // =========================================================

  int? _toInt(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value.toString(),
    );
  }

  double _toDouble(
      dynamic value,
      ) {
    if (value == null) {
      return 0.0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value.toString(),
    ) ??
        0.0;
  }

  double _roundMoney(
      double value,
      ) {
    return double.parse(
      value.toStringAsFixed(2),
    );
  }

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError
              ? Colors.red
              : null,
        ),
      );
  }

  String _formatDate(
      dynamic value,
      ) {
    if (value == null) {
      return '';
    }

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
    final selected = _selectedPurchase != null;

    return PopScope(
      canPop: !selected,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (_selectedPurchase != null) {
          _backToPurchaseHistory();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,

        appBar: AppBar(
          leading: IconButton(
            onPressed: _loading
                ? null
                : selected
                ? _backToPurchaseHistory
                : () {
              Navigator.pop(context);
            },
            icon: const Icon(
              Icons.arrow_back,
            ),
          ),

          title: const Text(
            'Purchase Return',
          ),

          actions: [
            if (!selected)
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

            if (!selected)
              IconButton(
                onPressed: _loading
                    ? null
                    : _loadPurchases,
                icon: const Icon(
                  Icons.refresh,
                ),
                tooltip: 'Refresh',
              ),
          ],
        ),

        body: _loading && _purchases.isEmpty
            ? const Center(
          child: CircularProgressIndicator(),
        )
            : selected
            ? _buildReturnDetails()
            : _buildPurchaseHistory(),
      ),
    );
  }

  // =========================================================
  // PURCHASE HISTORY
  // =========================================================

  Widget _buildPurchaseHistory() {
    return SafeArea(
      child: Padding(
        padding:
        const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller:
              _searchController,
              onChanged: (_) {
                setState(() {});
              },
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
                          () {},
                    );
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
              child:
              _buildPurchaseList(),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // PURCHASE LIST
  // =========================================================

  Widget _buildPurchaseList() {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          const Padding(
            padding:
            EdgeInsets.all(16),
            child: Align(
              alignment:
              Alignment.centerLeft,
              child: Text(
                'Purchase History',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight:
                  FontWeight.bold,
                ),
              ),
            ),
          ),

          const Divider(
            height: 1,
          ),

          Expanded(
            child:
            _filteredPurchases
                .isEmpty
                ? const Center(
              child: Text(
                'No purchases found',
              ),
            )
                : ListView.builder(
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

                return ListTile(
                  leading:
                  CircleAvatar(
                    child: Text(
                      '${index + 1}',
                    ),
                  ),

                  title: Text(
                    purchase[
                    'invoiceNumber']
                        ?.toString() ??
                        purchase[
                        'purchaseNumber']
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
                    'Date: ${_formatDate(
                      purchase[
                      'purchaseDate'] ??
                          purchase[
                          'createdAt'],
                    )}\n'
                        'Supplier ID: '
                        '${purchase['supplierId'] ?? '-'}',
                  ),

                  trailing:
                  Text(
                    '₹${_toDouble(
                      purchase[
                      'grandTotal'],
                    ).toStringAsFixed(2)}',
                    style:
                    const TextStyle(
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),

                  onTap: () {
                    _loadPurchaseItems(
                      purchase,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // RETURN DETAILS
  // =========================================================

  Widget _buildReturnDetails() {
    return SafeArea(
      child:
      SingleChildScrollView(
        keyboardDismissBehavior:
        ScrollViewKeyboardDismissBehavior
            .onDrag,
        padding:
        const EdgeInsets.all(16),
        child:
        _buildReturnPanel(),
      ),
    );
  }

  // =========================================================
  // RETURN PANEL
  // =========================================================

  Widget _buildReturnPanel() {
    final purchase =
    _selectedPurchase!;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding:
        const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment
              .stretch,
          children: [
            // =================================================
            // PURCHASE HEADER
            // =================================================

            Row(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Text(
                        purchase[
                        'invoiceNumber']
                            ?.toString() ??
                            purchase[
                            'purchaseNumber']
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
                        height: 6,
                      ),

                      Text(
                        'Supplier ID: '
                            '${purchase['supplierId'] ?? '-'}',
                      ),

                      Text(
                        'Date: '
                            '${_formatDate(
                          purchase[
                          'purchaseDate'] ??
                              purchase[
                              'createdAt'],
                        )}',
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  width: 8,
                ),

                Chip(
                  label: Text(
                    'Return: ₹${_returnTotal.toStringAsFixed(2)}',
                  ),
                ),
              ],
            ),

            const SizedBox(
              height: 12,
            ),

            const Divider(),

            // =================================================
            // ITEMS
            // =================================================

            if (_purchaseItems.isEmpty)
              const Padding(
                padding:
                EdgeInsets.all(30),
                child: Center(
                  child: Text(
                    'Is purchase me koi item nahi mila.',
                  ),
                ),
              )
            else
              ..._purchaseItems
                  .asMap()
                  .entries
                  .map(
                    (entry) {
                  final index =
                      entry.key;

                  final item =
                      entry.value;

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
                    const EdgeInsets
                        .only(
                      bottom: 12,
                    ),
                    child: Padding(
                      padding:
                      const EdgeInsets
                          .all(12),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons
                                    .inventory_2,
                                size: 36,
                              ),

                              const SizedBox(
                                width: 12,
                              ),

                              Expanded(
                                child:
                                Text(
                                  item[
                                  'productName']
                                      ?.toString() ??
                                      'Product',
                                  style:
                                  const TextStyle(
                                    fontSize:
                                    17,
                                    fontWeight:
                                    FontWeight
                                        .bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(
                            height: 8,
                          ),

                          Text(
                            'Color: '
                                '${item['color'] ?? '-'}',
                          ),

                          Text(
                            'Size: '
                                '${item['size'] ?? '-'}',
                          ),

                          Text(
                            'SKU: '
                                '${item['sku'] ?? '-'}',
                          ),

                          Text(
                            'Purchase Price: '
                                '₹${_toDouble(
                              item[
                              'purchasePrice'],
                            ).toStringAsFixed(2)}',
                          ),

                          const SizedBox(
                            height: 6,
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
                                  ? Colors
                                  .green
                                  : Colors
                                  .grey,
                              fontWeight:
                              FontWeight
                                  .w600,
                            ),
                          ),

                          const SizedBox(
                            height: 10,
                          ),

                          Row(
                            children: [
                              const Expanded(
                                child:
                                Text(
                                  'Return Quantity',
                                  style:
                                  TextStyle(
                                    fontWeight:
                                    FontWeight
                                        .w600,
                                  ),
                                ),
                              ),

                              SizedBox(
                                width: 110,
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

            const SizedBox(
              height: 8,
            ),

            const Divider(),

            // =================================================
            // REFUND METHOD
            // =================================================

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
                  value: 'Bank',
                  child:
                  Text('Bank'),
                ),
                DropdownMenuItem(
                  value: 'UPI',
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

            const SizedBox(
              height: 12,
            ),

            // =================================================
            // REASON
            // =================================================

            TextField(
              controller:
              _reasonController,
              maxLines: 2,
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

            const SizedBox(
              height: 16,
            ),

            // =================================================
            // RETURN TOTAL
            // =================================================

            Row(
              mainAxisAlignment:
              MainAxisAlignment
                  .spaceBetween,
              children: [
                const Text(
                  'Return Total',
                  style:
                  TextStyle(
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
              height: 16,
            ),

            // =================================================
            // PROCESS RETURN BUTTON
            // =================================================

            SizedBox(
              width: double.infinity,
              height: 52,
              child:
              ElevatedButton.icon(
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

            const SizedBox(
              height: 8,
            ),
          ],
        ),
      ),
    );
  }
}
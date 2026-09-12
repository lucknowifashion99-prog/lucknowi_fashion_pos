import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/purchase_return_provider.dart';

class PurchaseReturnHistoryScreen extends StatefulWidget {
  const PurchaseReturnHistoryScreen({super.key});

  @override
  State<PurchaseReturnHistoryScreen> createState() =>
      _PurchaseReturnHistoryScreenState();
}

class _PurchaseReturnHistoryScreenState
    extends State<PurchaseReturnHistoryScreen> {
  String _search = '';

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<PurchaseReturnProvider>()
          .loadPurchaseReturns();
    });
  }

  // =========================================================
  // REFRESH
  // =========================================================

  Future<void> _refresh() async {
    await context
        .read<PurchaseReturnProvider>()
        .loadPurchaseReturns();
  }

  // =========================================================
  // DATE
  // =========================================================

  String _formatDate(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.tryParse(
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
  // NUMBER HELPERS
  // =========================================================

  int? _toInt(dynamic value) {
    if (value == null) return null;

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

  // =========================================================
  // FILTER
  // =========================================================

  List<Map<String, dynamic>> _filteredReturns(
      List<Map<String, dynamic>> returns) {
    final query = _search.trim().toLowerCase();

    if (query.isEmpty) {
      return returns;
    }

    return returns.where((item) {
      final returnNumber =
          item['returnNumber']
              ?.toString()
              .toLowerCase() ??
              '';

      final purchaseId =
          item['purchaseId']
              ?.toString()
              .toLowerCase() ??
              '';

      final supplierId =
          item['supplierId']
              ?.toString()
              .toLowerCase() ??
              '';

      final refundMethod =
          item['refundMethod']
              ?.toString()
              .toLowerCase() ??
              '';

      return returnNumber.contains(query) ||
          purchaseId.contains(query) ||
          supplierId.contains(query) ||
          refundMethod.contains(query);
    }).toList();
  }

  // =========================================================
  // DETAILS
  // =========================================================

  Future<void> _showDetails(
      Map<String, dynamic> returnData) async {
    final returnId =
    _toInt(returnData['id']);

    if (returnId == null) {
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _PurchaseReturnDetailsDialog(
          returnId: returnId,
          returnData: returnData,
        );
      },
    );
  }

  // =========================================================
  // MESSAGE
  // =========================================================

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

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Consumer<PurchaseReturnProvider>(
      builder: (
          context,
          provider,
          child,
          ) {
        final returns =
        _filteredReturns(
          provider.returns,
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Purchase Return History',
            ),
            centerTitle: true,
            actions: [
              IconButton(
                onPressed:
                provider.loading
                    ? null
                    : _refresh,
                icon: const Icon(
                  Icons.refresh,
                ),
                tooltip: 'Refresh',
              ),
            ],
          ),
          body: Padding(
            padding:
            const EdgeInsets.all(16),
            child: Column(
              children: [
                // =================================================
                // SEARCH
                // =================================================

                TextField(
                  onChanged: (value) {
                    setState(() {
                      _search = value;
                    });
                  },
                  decoration:
                  InputDecoration(
                    prefixIcon:
                    const Icon(
                      Icons.search,
                    ),
                    labelText:
                    'Search Return',
                    hintText:
                    'Return No / Purchase ID / Supplier ID',
                    border:
                    const OutlineInputBorder(),
                    suffixIcon:
                    _search.isEmpty
                        ? null
                        : IconButton(
                      onPressed: () {
                        setState(() {
                          _search = '';
                        });
                      },
                      icon:
                      const Icon(
                        Icons.clear,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 16,
                ),

                // =================================================
                // SUMMARY
                // =================================================

                Row(
                  children: [
                    Expanded(
                      child: _summaryCard(
                        title: 'Returns',
                        value:
                        '${returns.length}',
                        icon:
                        Icons.assignment_return,
                      ),
                    ),
                    const SizedBox(
                      width: 12,
                    ),
                    Expanded(
                      child: _summaryCard(
                        title: 'Total Refund',
                        value:
                        '₹${returns.fold<double>(0, (sum, item) => sum + _toDouble(item['totalAmount'])).toStringAsFixed(2)}',
                        icon:
                        Icons.currency_rupee,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 16,
                ),

                // =================================================
                // LIST
                // =================================================

                Expanded(
                  child: provider.loading &&
                      provider.returns.isEmpty
                      ? const Center(
                    child:
                    CircularProgressIndicator(),
                  )
                      : returns.isEmpty
                      ? const Center(
                    child: Text(
                      'No purchase returns found.',
                      style:
                      TextStyle(
                        fontSize: 16,
                      ),
                    ),
                  )
                      : RefreshIndicator(
                    onRefresh:
                    _refresh,
                    child:
                    ListView.builder(
                      itemCount:
                      returns.length,
                      itemBuilder:
                          (
                          context,
                          index,
                          ) {
                        final item =
                        returns[
                        index];

                        return _returnCard(
                          item,
                          index,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // SUMMARY CARD
  // =========================================================

  Widget _summaryCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Card(
      elevation: 2,
      child: Padding(
        padding:
        const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              child: Icon(icon),
            ),
            const SizedBox(
              width: 12,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color:
                      Colors.grey.shade600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(
                    height: 4,
                  ),
                  Text(
                    value,
                    style:
                    const TextStyle(
                      fontSize: 18,
                      fontWeight:
                      FontWeight.bold,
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
  // RETURN CARD
  // =========================================================

  Widget _returnCard(
      Map<String, dynamic> item,
      int index,
      ) {
    final returnNumber =
        item['returnNumber']
            ?.toString() ??
            'Return';

    final purchaseId =
    item['purchaseId'];

    final supplierId =
    item['supplierId'];

    final staffId =
    item['staffId'];

    final amount =
    _toDouble(
      item['totalAmount'],
    );

    final refundMethod =
        item['refundMethod']
            ?.toString() ??
            'Cash';

    final reason =
        item['reason']
            ?.toString() ??
            '';

    final createdAt =
    item['createdAt'];

    return Card(
      margin:
      const EdgeInsets.only(
        bottom: 12,
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.all(14),
        leading: CircleAvatar(
          radius: 24,
          child: Text(
            '${index + 1}',
          ),
        ),
        title: Text(
          returnNumber,
          style:
          const TextStyle(
            fontWeight:
            FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Padding(
          padding:
          const EdgeInsets.only(
            top: 6,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Text(
                'Purchase ID: ${purchaseId ?? '-'}',
              ),
              Text(
                'Supplier ID: ${supplierId ?? '-'}',
              ),
              Text(
                'Staff ID: ${staffId ?? '-'}',
              ),
              Text(
                'Date: ${_formatDate(createdAt)}',
              ),
              Text(
                'Refund: $refundMethod',
              ),
              if (reason.isNotEmpty)
                Text(
                  'Reason: $reason',
                ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '₹${amount.toStringAsFixed(2)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right,
            ),
          ],
        ),
        onTap: () =>
            _showDetails(item),
      ),
    );
  }
}

// =============================================================
// DETAILS DIALOG
// =============================================================

class _PurchaseReturnDetailsDialog
    extends StatefulWidget {
  final int returnId;
  final Map<String, dynamic> returnData;

  const _PurchaseReturnDetailsDialog({
    required this.returnId,
    required this.returnData,
  });

  @override
  State<_PurchaseReturnDetailsDialog>
  createState() =>
      _PurchaseReturnDetailsDialogState();
}

class _PurchaseReturnDetailsDialogState
    extends State<_PurchaseReturnDetailsDialog> {
  bool _loading = true;

  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();

    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final provider =
      context.read<
          PurchaseReturnProvider>();

      final items =
      await provider
          .getPurchaseReturnItems(
        widget.returnId,
      );

      if (!mounted) return;

      setState(() {
        _items =
        List<Map<String, dynamic>>.from(
          items,
        );
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    }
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

  @override
  Widget build(BuildContext context) {
    final data =
        widget.returnData;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(
            Icons.assignment_return,
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Text(
              data['returnNumber']
                  ?.toString() ??
                  'Purchase Return',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 600,
        child: _loading
            ? const SizedBox(
          height: 180,
          child: Center(
            child:
            CircularProgressIndicator(),
          ),
        )
            : _items.isEmpty
            ? const SizedBox(
          height: 120,
          child: Center(
            child: Text(
              'No return items found.',
            ),
          ),
        )
            : SingleChildScrollView(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment
                .stretch,
            children: [
              _infoRow(
                'Purchase ID',
                '${data['purchaseId'] ?? '-'}',
              ),
              _infoRow(
                'Supplier ID',
                '${data['supplierId'] ?? '-'}',
              ),
              _infoRow(
                'Staff ID',
                '${data['staffId'] ?? '-'}',
              ),
              _infoRow(
                'Refund Method',
                '${data['refundMethod'] ?? 'Cash'}',
              ),
              if ((data['reason']
                  ?.toString() ??
                  '')
                  .isNotEmpty)
                _infoRow(
                  'Reason',
                  data['reason']
                      .toString(),
                ),
              const Divider(
                height: 24,
              ),
              const Text(
                'Returned Items',
                style:
                TextStyle(
                  fontWeight:
                  FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(
                height: 10,
              ),
              ..._items.map(
                    (item) {
                  final quantity =
                      item['quantity']
                          ?.toString() ??
                          '0';

                  final price =
                  _toDouble(
                    item[
                    'purchasePrice'],
                  );

                  final total =
                  _toDouble(
                    item['total'],
                  );

                  return Card(
                    child:
                    Padding(
                      padding:
                      const EdgeInsets
                          .all(10),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Text(
                            item['productName']
                                ?.toString() ??
                                'Product',
                            style:
                            const TextStyle(
                              fontWeight:
                              FontWeight.bold,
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
                            'Qty: $quantity   '
                                'Purchase Price: ₹${price.toStringAsFixed(2)}',
                          ),
                          Text(
                            'Total: ₹${total.toStringAsFixed(2)}',
                            style:
                            const TextStyle(
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const Divider(
                height: 24,
              ),
              Align(
                alignment:
                Alignment
                    .centerRight,
                child: Text(
                  'Total Refund: ₹${_toDouble(data['totalAmount']).toStringAsFixed(2)}',
                  style:
                  const TextStyle(
                    fontSize: 18,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text(
            'CLOSE',
          ),
        ),
      ],
    );
  }

  Widget _infoRow(
      String title,
      String value,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 5,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              title,
              style:
              const TextStyle(
                fontWeight:
                FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}
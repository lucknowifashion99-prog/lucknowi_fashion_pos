import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/customer.dart';
import '../../models/sale.dart';
import '../../models/sale_item.dart';
import '../returns/sales_return_screen.dart';

class BillPreview extends StatefulWidget {
  final Sale sale;
  final List<SaleItem> items;
  final Customer? customer;

  const BillPreview({
    super.key,
    required this.sale,
    required this.items,
    this.customer,
  });

  @override
  State<BillPreview> createState() => _BillPreviewState();
}

class _BillPreviewState extends State<BillPreview> {
  // =========================================================
  // SHOP SETTINGS
  // =========================================================

  String _shopName = 'Lucknowi Fashion';
  String _shopMobile = '';
  String _shopAddress = '';
  String _shopInstagram = 'lucknowi_fashion99';
  String _shopGstin = '';
  String _shopBillFooter = 'Thank You! Visit Again';

  // =========================================================
  // BILL SETTINGS
  // =========================================================

  bool _showGst = true;
  bool _showSku = true;
  bool _showBarcode = true;
  bool _showCustomerDetails = true;

  String _returnPolicy =
      'Return accepted within 24 hours of purchase.';

  String _exchangePolicy =
      'Exchange accepted within 7 days of purchase.';

  bool _settingsLoaded = false;

  Sale get sale => widget.sale;
  List<SaleItem> get items => widget.items;
  Customer? get customer => widget.customer;

  @override
  void initState() {
    super.initState();
    _loadAllSettings();
  }

  // =========================================================
  // LOAD ALL SETTINGS
  // =========================================================

  Future<void> _loadAllSettings() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      // -------------------------
      // SHOP SETTINGS
      // -------------------------

      final shopName =
          prefs.getString('shop_name')?.trim() ?? '';

      final mobile =
          prefs.getString('shop_mobile')?.trim() ?? '';

      final address =
          prefs.getString('shop_address')?.trim() ?? '';

      final instagram =
          prefs.getString('shop_instagram')?.trim() ?? '';

      final gstin =
          prefs.getString('shop_gstin')?.trim() ?? '';

      final footer =
          prefs.getString('shop_bill_footer')?.trim() ?? '';

      _shopName =
      shopName.isNotEmpty ? shopName : 'Lucknowi Fashion';

      _shopMobile = mobile;
      _shopAddress = address;

      _shopInstagram = instagram.isNotEmpty
          ? instagram
          : 'lucknowi_fashion99';

      _shopGstin = gstin;

      _shopBillFooter = footer.isNotEmpty
          ? footer
          : 'Thank You! Visit Again';

      // -------------------------
      // BILL SETTINGS
      // -------------------------

      _showGst =
          prefs.getBool('bill_show_gst') ?? true;

      _showSku =
          prefs.getBool('bill_show_sku') ?? true;

      _showBarcode =
          prefs.getBool('bill_show_barcode') ?? true;

      _showCustomerDetails =
          prefs.getBool('bill_show_customer_details') ?? true;

      _returnPolicy =
          prefs.getString('bill_return_policy') ??
              'Return accepted within 24 hours of purchase.';

      _exchangePolicy =
          prefs.getString('bill_exchange_policy') ??
              'Exchange accepted within 7 days of purchase.';

      _settingsLoaded = true;
    });
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bill Preview'),
        centerTitle: true,
      ),
      body: !_settingsLoaded
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 700,
            ),
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    // =================================================
                    // SHOP HEADER
                    // =================================================

                    Center(
                      child: Column(
                        children: [
                          Text(
                            _shopName.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),

                          if (_hasText(_shopMobile)) ...[
                            const SizedBox(height: 5),
                            Text(
                              'Mobile: $_shopMobile',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                Colors.grey.shade700,
                              ),
                            ),
                          ],

                          if (_hasText(_shopAddress)) ...[
                            const SizedBox(height: 4),
                            Text(
                              _shopAddress,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                Colors.grey.shade700,
                              ),
                            ),
                          ],

                          // INSTAGRAM
                          if (_hasText(_shopInstagram)) ...[
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment:
                              MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  'assets/images/instagram_logo.png',
                                  width: 20,
                                  height: 20,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _instagramText,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color:
                                    Colors.grey.shade700,
                                    fontWeight:
                                    FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],

                          if (_hasText(_shopGstin)) ...[
                            const SizedBox(height: 5),
                            Text(
                              'GSTIN: $_shopGstin',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color:
                                Colors.grey.shade700,
                              ),
                            ),
                          ],

                          const SizedBox(height: 12),
                          const Divider(),
                        ],
                      ),
                    ),

                    // =================================================
                    // BILL DETAILS
                    // =================================================

                    Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'BILL NUMBER',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                sale.billNumber,
                                style: const TextStyle(
                                  fontWeight:
                                  FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'DATE',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                                fontWeight:
                                FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _formatDate(
                                sale.createdAt,
                              ),
                              style: const TextStyle(
                                fontWeight:
                                FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // =================================================
                    // CUSTOMER
                    // =================================================

                    if (_showCustomerDetails) ...[
                      const Text(
                        'CUSTOMER',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                          FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Container(
                        width: double.infinity,
                        padding:
                        const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color:
                            Colors.grey.shade300,
                          ),
                          borderRadius:
                          BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              customer?.name ??
                                  'Walk-in Customer',
                              style:
                              const TextStyle(
                                fontWeight:
                                FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),

                            if (_hasText(
                              customer?.phone,
                            )) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Phone: ${customer!.phone}',
                              ),
                            ],

                            if (_hasText(
                              customer?.email,
                            )) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Email: ${customer!.email}',
                              ),
                            ],

                            if (_hasText(
                              customer?.address,
                            )) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Address: ${customer!.address}',
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],

                    // =================================================
                    // ITEMS
                    // =================================================

                    const Text(
                      'ITEMS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                        FontWeight.bold,
                        color: Colors.grey,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color:
                          Colors.grey.shade300,
                        ),
                        borderRadius:
                        BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding:
                            const EdgeInsets
                                .symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            decoration:
                            BoxDecoration(
                              color:
                              Colors.grey.shade100,
                              borderRadius:
                              const BorderRadius
                                  .vertical(
                                top:
                                Radius.circular(8),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    'ITEM',
                                    style:
                                    TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'QTY',
                                    textAlign:
                                    TextAlign.center,
                                    style:
                                    TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'PRICE',
                                    textAlign:
                                    TextAlign.right,
                                    style:
                                    TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'TOTAL',
                                    textAlign:
                                    TextAlign.right,
                                    style:
                                    TextStyle(
                                      fontWeight:
                                      FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          ...items.asMap().entries.map(
                                (entry) {
                              return _itemRow(
                                entry.value,
                                entry.key,
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // =================================================
                    // PAYMENT
                    // =================================================

                    Row(
                      children: [
                        const Text(
                          'Payment Method:',
                          style: TextStyle(
                            fontWeight:
                            FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),

                        Container(
                          padding:
                          const EdgeInsets
                              .symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration:
                          BoxDecoration(
                            borderRadius:
                            BorderRadius.circular(
                              20,
                            ),
                            color:
                            Colors.grey.shade200,
                          ),
                          child: Text(
                            sale.paymentMethod,
                            style:
                            const TextStyle(
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                        ),

                        const Spacer(),

                        const Text(
                          'PAID',
                          style: TextStyle(
                            fontWeight:
                            FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    const Divider(),

                    // =================================================
                    // SUMMARY
                    // =================================================

                    _summaryRow(
                      'Subtotal',
                      sale.subtotal,
                    ),

                    if (_showGst) ...[
                      const SizedBox(height: 6),
                      _summaryRow(
                        'GST',
                        sale.gst,
                      ),
                    ],

                    const SizedBox(height: 6),

                    _summaryRow(
                      'Discount',
                      sale.discount,
                    ),

                    const Divider(),

                    _summaryRow(
                      'GRAND TOTAL',
                      sale.grandTotal,
                      bold: true,
                    ),

                    const SizedBox(height: 20),

                    // =================================================
                    // TERMS
                    // =================================================

                    Container(
                      width: double.infinity,
                      padding:
                      const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color:
                          Colors.grey.shade300,
                        ),
                        borderRadius:
                        BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TERMS & CONDITIONS',
                            style: TextStyle(
                              fontWeight:
                              FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Text(
                            '1. $_returnPolicy',
                            style:
                            const TextStyle(
                              fontSize: 12,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            '2. $_exchangePolicy',
                            style:
                            const TextStyle(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // =================================================
                    // FOOTER
                    // =================================================

                    Center(
                      child: Text(
                        _shopBillFooter,
                        textAlign:
                        TextAlign.center,
                        style:
                        const TextStyle(
                          fontSize: 18,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // =================================================
                    // BUTTONS
                    // =================================================

                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SalesReturnScreen(
                                      sale: sale,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.assignment_return),
                              label: const Text(
                                'RETURN SALE',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                side: const BorderSide(color: Colors.red),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () => _printBill(context),
                              icon: const Icon(Icons.print),
                              label: const Text(
                                'PRINT',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: _canSendWhatsApp
                                  ? () => _sendBillOnWhatsApp(context)
                                  : null,
                              icon: const FaIcon(FontAwesomeIcons.whatsapp),
                              label: const Text(
                                'SEND ON WHATSAPP',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.green,
                                side: const BorderSide(color: Colors.green),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.done),
                              label: const Text(
                                'DONE',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!_canSendWhatsApp) ...[
                      const SizedBox(height: 8),
                      Text(
                        'WhatsApp: customer mobile number is required.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // WHATSAPP
  // =========================================================

  bool get _canSendWhatsApp {
    final rawPhone = customer?.phone?.trim() ?? '';
    if (rawPhone.isEmpty) return false;
    var digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0') && digits.length == 11) {
      digits = digits.substring(1);
    }
    return digits.length == 10 ||
        (digits.length == 12 && digits.startsWith('91'));
  }

  String _whatsappNumber(String rawPhone) {
    var digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0') && digits.length == 11) {
      digits = digits.substring(1);
    }
    if (digits.length == 10) return '91$digits';
    return digits;
  }

  String _buildWhatsAppMessage() {
    final buffer = StringBuffer();
    buffer.writeln('🧾 *$_shopName*');
    buffer.writeln();
    buffer.writeln('Bill No: ${sale.billNumber}');
    buffer.writeln('Date: ${_formatDate(sale.createdAt)}');
    if (_hasText(customer?.name)) {
      buffer.writeln('Customer: ${customer!.name}');
    }
    if (_hasText(customer?.phone)) {
      buffer.writeln('Mobile: ${customer!.phone}');
    }
    buffer.writeln();
    buffer.writeln('*ITEMS*');
    for (final item in items) {
      buffer.writeln('• ${_buildItemName(item)}');
      buffer.writeln(
        '  Qty: ${item.quantity} × ₹${item.sellingPrice.toStringAsFixed(2)} = ₹${item.total.toStringAsFixed(2)}',
      );
    }
    buffer.writeln();
    buffer.writeln('Subtotal: ₹${sale.subtotal.toStringAsFixed(2)}');
    if (_showGst) {
      buffer.writeln('GST: ₹${sale.gst.toStringAsFixed(2)}');
    }
    if (sale.discount > 0) {
      buffer.writeln('Discount: ₹${sale.discount.toStringAsFixed(2)}');
    }
    buffer.writeln('*Grand Total: ₹${sale.grandTotal.toStringAsFixed(2)}*');
    buffer.writeln('Payment: ${sale.paymentMethod}');
    buffer.writeln();
    buffer.writeln('Thank you for shopping with $_shopName ❤️');
    return buffer.toString();
  }

  Future<void> _sendBillOnWhatsApp(BuildContext context) async {
    final rawPhone = customer?.phone?.trim() ?? '';
    if (rawPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer mobile number is not available.')),
      );
      return;
    }
    final phone = _whatsappNumber(rawPhone);
    if (phone.length != 12 || !phone.startsWith('91')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 10-digit Indian mobile number.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final message = _buildWhatsAppMessage();
    final uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(message)}',
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WhatsApp could not be opened.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('WhatsApp open failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // =========================================================
  // PRINT
  // =========================================================

  Future<void> _printBill(
      BuildContext context,
      ) async {
    try {
      final pdf = await _buildPdf();

      await Printing.layoutPdf(
        onLayout:
            (PdfPageFormat format) async {
          return pdf;
        },
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text('Print failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // =========================================================
  // BUILD PDF
  // =========================================================

  Future<Uint8List> _buildPdf() async {
    final document = pw.Document();

    final logoData = await rootBundle.load(
      'assets/images/instagram_logo.png',
    );

    final instagramLogo = pw.MemoryImage(
      logoData.buffer.asUint8List(),
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // =================================================
            // SHOP HEADER
            // =================================================

            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    _shopName.toUpperCase(),
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight:
                      pw.FontWeight.bold,
                    ),
                  ),

                  if (_hasText(_shopMobile))
                    pw.Padding(
                      padding:
                      const pw.EdgeInsets.only(
                        top: 4,
                      ),
                      child: pw.Text(
                        'Mobile: $_shopMobile',
                        textAlign:
                        pw.TextAlign.center,
                        style:
                        const pw.TextStyle(
                          fontSize: 9,
                          color:
                          PdfColors.grey700,
                        ),
                      ),
                    ),

                  if (_hasText(_shopAddress))
                    pw.Padding(
                      padding:
                      const pw.EdgeInsets.only(
                        top: 3,
                      ),
                      child: pw.Text(
                        _shopAddress,
                        textAlign:
                        pw.TextAlign.center,
                        style:
                        const pw.TextStyle(
                          fontSize: 9,
                          color:
                          PdfColors.grey700,
                        ),
                      ),
                    ),

                  // INSTAGRAM
                  if (_hasText(_shopInstagram))
                    pw.Padding(
                      padding:
                      const pw.EdgeInsets.only(
                        top: 5,
                      ),
                      child: pw.Row(
                        mainAxisAlignment:
                        pw.MainAxisAlignment
                            .center,
                        children: [
                          pw.Image(
                            instagramLogo,
                            width: 14,
                            height: 14,
                          ),
                          pw.SizedBox(width: 5),
                          pw.Text(
                            _instagramText,
                            style:
                            const pw.TextStyle(
                              fontSize: 9,
                              color:
                              PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (_hasText(_shopGstin))
                    pw.Padding(
                      padding:
                      const pw.EdgeInsets.only(
                        top: 4,
                      ),
                      child: pw.Text(
                        'GSTIN: $_shopGstin',
                        textAlign:
                        pw.TextAlign.center,
                        style:
                        const pw.TextStyle(
                          fontSize: 9,
                          color:
                          PdfColors.grey700,
                        ),
                      ),
                    ),

                  pw.SizedBox(height: 10),
                  pw.Divider(),
                ],
              ),
            ),

            pw.SizedBox(height: 12),

            // =================================================
            // BILL DETAILS
            // =================================================

            pw.Row(
              mainAxisAlignment:
              pw.MainAxisAlignment
                  .spaceBetween,
              crossAxisAlignment:
              pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment:
                  pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'BILL NUMBER',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color:
                        PdfColors.grey700,
                        fontWeight:
                        pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      sale.billNumber,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight:
                        pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                pw.Column(
                  crossAxisAlignment:
                  pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'DATE',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color:
                        PdfColors.grey700,
                        fontWeight:
                        pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      _formatDate(
                        sale.createdAt,
                      ),
                      style:
                      const pw.TextStyle(
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 16),

            // =================================================
            // CUSTOMER
            // =================================================

            if (_showCustomerDetails) ...[
              pw.Text(
                'CUSTOMER',
                style: pw.TextStyle(
                  fontSize: 10,
                  color:
                  PdfColors.grey700,
                  fontWeight:
                  pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 5),

              pw.Container(
                width: double.infinity,
                padding:
                const pw.EdgeInsets.all(10),
                decoration:
                pw.BoxDecoration(
                  border: pw.Border.all(
                    color:
                    PdfColors.grey300,
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment:
                  pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      customer?.name ??
                          'Walk-in Customer',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight:
                        pw.FontWeight.bold,
                      ),
                    ),

                    if (_hasText(
                      customer?.phone,
                    ))
                      pw.Padding(
                        padding:
                        const pw.EdgeInsets
                            .only(top: 3),
                        child: pw.Text(
                          'Phone: ${customer!.phone}',
                          style:
                          const pw.TextStyle(
                            fontSize: 9,
                          ),
                        ),
                      ),

                    if (_hasText(
                      customer?.email,
                    ))
                      pw.Padding(
                        padding:
                        const pw.EdgeInsets
                            .only(top: 3),
                        child: pw.Text(
                          'Email: ${customer!.email}',
                          style:
                          const pw.TextStyle(
                            fontSize: 9,
                          ),
                        ),
                      ),

                    if (_hasText(
                      customer?.address,
                    ))
                      pw.Padding(
                        padding:
                        const pw.EdgeInsets
                            .only(top: 3),
                        child: pw.Text(
                          'Address: ${customer!.address}',
                          style:
                          const pw.TextStyle(
                            fontSize: 9,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              pw.SizedBox(height: 16),
            ],

            // =================================================
            // ITEMS
            // =================================================

            pw.Table(
              border:
              pw.TableBorder.all(
                color:
                PdfColors.grey300,
              ),
              columnWidths: {
                0: const pw.FlexColumnWidth(4),
                1: const pw.FlexColumnWidth(1),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration:
                  const pw.BoxDecoration(
                    color:
                    PdfColors.grey200,
                  ),
                  children: [
                    _pdfCell(
                      'ITEM',
                      bold: true,
                    ),
                    _pdfCell(
                      'QTY',
                      bold: true,
                      align:
                      pw.TextAlign.center,
                    ),
                    _pdfCell(
                      'PRICE',
                      bold: true,
                      align:
                      pw.TextAlign.right,
                    ),
                    _pdfCell(
                      'TOTAL',
                      bold: true,
                      align:
                      pw.TextAlign.right,
                    ),
                  ],
                ),

                ...items.map(
                      (item) {
                    return pw.TableRow(
                      children: [
                        _pdfItemCell(item),
                        _pdfCell(
                          '${item.quantity}',
                          align:
                          pw.TextAlign.center,
                        ),
                        _pdfCell(
                          'Rs. ${item.sellingPrice.toStringAsFixed(2)}',
                          align:
                          pw.TextAlign.right,
                        ),
                        _pdfCell(
                          'Rs. ${item.total.toStringAsFixed(2)}',
                          bold: true,
                          align:
                          pw.TextAlign.right,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),

            pw.SizedBox(height: 16),

            // =================================================
            // PAYMENT
            // =================================================

            pw.Row(
              mainAxisAlignment:
              pw.MainAxisAlignment
                  .spaceBetween,
              children: [
                pw.Text(
                  'Payment Method: ${sale.paymentMethod}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight:
                    pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'PAID',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight:
                    pw.FontWeight.bold,
                    color:
                    PdfColors.green,
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 12),
            pw.Divider(),

            // =================================================
            // SUMMARY
            // =================================================

            _pdfSummaryRow(
              'Subtotal',
              sale.subtotal,
            ),

            if (_showGst)
              _pdfSummaryRow(
                'GST',
                sale.gst,
              ),

            _pdfSummaryRow(
              'Discount',
              sale.discount,
            ),

            pw.Divider(),

            _pdfSummaryRow(
              'GRAND TOTAL',
              sale.grandTotal,
              bold: true,
            ),

            pw.SizedBox(height: 18),

            // =================================================
            // TERMS
            // =================================================

            pw.Container(
              width: double.infinity,
              padding:
              const pw.EdgeInsets.all(10),
              decoration:
              pw.BoxDecoration(
                border: pw.Border.all(
                  color:
                  PdfColors.grey300,
                ),
              ),
              child: pw.Column(
                crossAxisAlignment:
                pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'TERMS & CONDITIONS',
                    style:
                    pw.TextStyle(
                      fontSize: 9,
                      fontWeight:
                      pw.FontWeight.bold,
                    ),
                  ),

                  pw.SizedBox(height: 6),

                  pw.Text(
                    '1. $_returnPolicy',
                    style:
                    const pw.TextStyle(
                      fontSize: 8,
                    ),
                  ),

                  pw.SizedBox(height: 3),

                  pw.Text(
                    '2. $_exchangePolicy',
                    style:
                    const pw.TextStyle(
                      fontSize: 8,
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 22),

            // =================================================
            // FOOTER
            // =================================================

            pw.Center(
              child: pw.Text(
                _shopBillFooter,
                textAlign:
                pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight:
                  pw.FontWeight.bold,
                ),
              ),
            ),
          ];
        },
      ),
    );

    return document.save();
  }

  // =========================================================
  // PDF CELL
  // =========================================================

  pw.Widget _pdfCell(
      String text, {
        bool bold = false,
        pw.TextAlign align =
            pw.TextAlign.left,
      }) {
    return pw.Padding(
      padding:
      const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: bold
              ? pw.FontWeight.bold
              : null,
        ),
      ),
    );
  }

  // =========================================================
  // PDF ITEM CELL
  // =========================================================

  pw.Widget _pdfItemCell(
      SaleItem item,
      ) {
    final details = <String>[
      _buildItemName(item),
      if (_showSku && _hasText(item.sku))
        'SKU: ${item.sku}',
      if (_showBarcode && _hasText(item.barcode))
        'Barcode: ${item.barcode}',
    ];

    return pw.Padding(
      padding:
      const pw.EdgeInsets.all(6),
      child: pw.Column(
        crossAxisAlignment:
        pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            details.first,
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight:
              pw.FontWeight.bold,
            ),
          ),

          for (final detail
          in details.skip(1))
            pw.Text(
              detail,
              style: pw.TextStyle(
                fontSize: 7,
                color:
                PdfColors.grey700,
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // PDF SUMMARY
  // =========================================================

  pw.Widget _pdfSummaryRow(
      String title,
      double amount, {
        bool bold = false,
      }) {
    return pw.Padding(
      padding:
      const pw.EdgeInsets.symmetric(
        vertical: 3,
      ),
      child: pw.Row(
        mainAxisAlignment:
        pw.MainAxisAlignment
            .spaceBetween,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize:
              bold ? 12 : 9,
              fontWeight: bold
                  ? pw.FontWeight.bold
                  : null,
            ),
          ),
          pw.Text(
            'Rs. ${amount.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontSize:
              bold ? 13 : 9,
              fontWeight: bold
                  ? pw.FontWeight.bold
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // UI ITEM ROW
  // =========================================================

  Widget _itemRow(
      SaleItem item,
      int index,
      ) {
    final itemName =
    _buildItemName(item);

    return Container(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color:
            Colors.grey.shade200,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  itemName,
                  style:
                  const TextStyle(
                    fontWeight:
                    FontWeight.w600,
                    fontSize: 13,
                  ),
                ),

                if (_showSku &&
                    _hasText(item.sku))
                  Text(
                    'SKU: ${item.sku}',
                    style: TextStyle(
                      fontSize: 10,
                      color:
                      Colors.grey.shade600,
                    ),
                  ),

                if (_showBarcode &&
                    _hasText(item.barcode))
                  Text(
                    'Barcode: ${item.barcode}',
                    style: TextStyle(
                      fontSize: 10,
                      color:
                      Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            flex: 2,
            child: Text(
              '${item.quantity}',
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                fontWeight:
                FontWeight.w600,
              ),
            ),
          ),

          Expanded(
            flex: 2,
            child: Text(
              '₹${item.sellingPrice.toStringAsFixed(2)}',
              textAlign:
              TextAlign.right,
            ),
          ),

          Expanded(
            flex: 2,
            child: Text(
              '₹${item.total.toStringAsFixed(2)}',
              textAlign:
              TextAlign.right,
              style:
              const TextStyle(
                fontWeight:
                FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ITEM NAME
  // =========================================================

  String _buildItemName(
      SaleItem item,
      ) {
    final parts = <String>[
      item.productName,
    ];

    if (_hasText(item.color)) {
      parts.add(item.color!);
    }

    if (_hasText(item.size)) {
      parts.add(item.size!);
    }

    return parts.join(' • ');
  }

  // =========================================================
  // SUMMARY
  // =========================================================

  Widget _summaryRow(
      String title,
      double amount, {
        bool bold = false,
      }) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize:
            bold ? 18 : 14,
            fontWeight: bold
                ? FontWeight.bold
                : FontWeight.normal,
          ),
        ),
        const Spacer(),
        Text(
          '₹${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize:
            bold ? 20 : 14,
            fontWeight: bold
                ? FontWeight.bold
                : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // INSTAGRAM TEXT
  // =========================================================

  String get _instagramText {
    return _shopInstagram.startsWith('@')
        ? _shopInstagram
        : '@$_shopInstagram';
  }

  // =========================================================
  // TEXT CHECK
  // =========================================================

  bool _hasText(String? value) {
    return value != null &&
        value.trim().isNotEmpty;
  }

  // =========================================================
  // DATE
  // =========================================================

  String _formatDate(
      String value,
      ) {
    try {
      final date =
      DateTime.parse(value);

      final day = date.day
          .toString()
          .padLeft(2, '0');

      final month = date.month
          .toString()
          .padLeft(2, '0');

      final year =
      date.year.toString();

      final hour = date.hour
          .toString()
          .padLeft(2, '0');

      final minute = date.minute
          .toString()
          .padLeft(2, '0');

      return '$day/$month/$year  '
          '$hour:$minute';
    } catch (_) {
      return value;
    }
  }
}
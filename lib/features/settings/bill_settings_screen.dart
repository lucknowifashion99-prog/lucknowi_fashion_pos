import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BillSettingsScreen extends StatefulWidget {
  const BillSettingsScreen({super.key});

  @override
  State<BillSettingsScreen> createState() =>
      _BillSettingsScreenState();
}

class _BillSettingsScreenState
    extends State<BillSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _returnPolicyController =
  TextEditingController();

  final TextEditingController _exchangePolicyController =
  TextEditingController();

  bool _showGst = true;
  bool _showSku = true;
  bool _showBarcode = true;
  bool _showCustomerDetails = true;

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _returnPolicyController.dispose();
    _exchangePolicyController.dispose();
    super.dispose();
  }

  // =========================================================
  // LOAD SETTINGS
  // =========================================================

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      _returnPolicyController.text =
          prefs.getString('bill_return_policy') ??
              'Return accepted within 24 hours of purchase.';

      _exchangePolicyController.text =
          prefs.getString('bill_exchange_policy') ??
              'Exchange accepted within 7 days of purchase.';

      _showGst =
          prefs.getBool('bill_show_gst') ?? true;

      _showSku =
          prefs.getBool('bill_show_sku') ?? true;

      _showBarcode =
          prefs.getBool('bill_show_barcode') ?? true;

      _showCustomerDetails =
          prefs.getBool('bill_show_customer_details') ?? true;

      _loading = false;
    });
  }

  // =========================================================
  // SAVE SETTINGS
  // =========================================================

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'bill_return_policy',
      _returnPolicyController.text.trim(),
    );

    await prefs.setString(
      'bill_exchange_policy',
      _exchangePolicyController.text.trim(),
    );

    await prefs.setBool(
      'bill_show_gst',
      _showGst,
    );

    await prefs.setBool(
      'bill_show_sku',
      _showSku,
    );

    await prefs.setBool(
      'bill_show_barcode',
      _showBarcode,
    );

    await prefs.setBool(
      'bill_show_customer_details',
      _showCustomerDetails,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bill settings saved successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // =========================================================
  // RESET SETTINGS
  // =========================================================

  Future<void> _resetSettings() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Reset Bill Settings?'),
          content: const Text(
            'All bill settings will be restored to default values.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('RESET'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('bill_return_policy');
    await prefs.remove('bill_exchange_policy');
    await prefs.remove('bill_show_gst');
    await prefs.remove('bill_show_sku');
    await prefs.remove('bill_show_barcode');
    await prefs.remove('bill_show_customer_details');

    if (!mounted) return;

    setState(() {
      _returnPolicyController.text =
      'Return accepted within 24 hours of purchase.';

      _exchangePolicyController.text =
      'Exchange accepted within 7 days of purchase.';

      _showGst = true;
      _showSku = true;
      _showBarcode = true;
      _showCustomerDetails = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bill settings reset successfully'),
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bill Settings'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Reset',
            onPressed: _loading ? null : _resetSettings,
            icon: const Icon(Icons.restore),
          ),
        ],
      ),
      body: _loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints:
              const BoxConstraints(maxWidth: 700),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // =================================================
                  // HEADER
                  // =================================================

                  const Text(
                    'Bill Settings',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    'Customize what information appears on your bills.',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // =================================================
                  // BILL CONTENT
                  // =================================================

                  Card(
                    child: Padding(
                      padding:
                      const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.receipt_long,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Bill Content',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          _buildSwitchTile(
                            title: 'Show GST',
                            subtitle:
                            'Show GST amount in the bill summary.',
                            value: _showGst,
                            onChanged: (value) {
                              setState(() {
                                _showGst = value;
                              });
                            },
                          ),

                          const Divider(),

                          _buildSwitchTile(
                            title: 'Show SKU',
                            subtitle:
                            'Show product SKU below item name.',
                            value: _showSku,
                            onChanged: (value) {
                              setState(() {
                                _showSku = value;
                              });
                            },
                          ),

                          const Divider(),

                          _buildSwitchTile(
                            title: 'Show Barcode',
                            subtitle:
                            'Show product barcode below item name.',
                            value: _showBarcode,
                            onChanged: (value) {
                              setState(() {
                                _showBarcode = value;
                              });
                            },
                          ),

                          const Divider(),

                          _buildSwitchTile(
                            title:
                            'Show Customer Details',
                            subtitle:
                            'Show customer information on the bill.',
                            value:
                            _showCustomerDetails,
                            onChanged: (value) {
                              setState(() {
                                _showCustomerDetails =
                                    value;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // =================================================
                  // RETURN POLICY
                  // =================================================

                  Card(
                    child: Padding(
                      padding:
                      const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.assignment_return,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Return Policy',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          TextFormField(
                            controller:
                            _returnPolicyController,
                            maxLines: 3,
                            decoration:
                            const InputDecoration(
                              labelText:
                              'Return Policy',
                              hintText:
                              'Enter return policy',
                              border:
                              OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'Return policy cannot be empty';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // =================================================
                  // EXCHANGE POLICY
                  // =================================================

                  Card(
                    child: Padding(
                      padding:
                      const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.swap_horiz,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Exchange Policy',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          TextFormField(
                            controller:
                            _exchangePolicyController,
                            maxLines: 3,
                            decoration:
                            const InputDecoration(
                              labelText:
                              'Exchange Policy',
                              hintText:
                              'Enter exchange policy',
                              border:
                              OutlineInputBorder(),
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'Exchange policy cannot be empty';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // =================================================
                  // SAVE BUTTON
                  // =================================================

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _saveSettings,
                      icon: const Icon(
                        Icons.save,
                      ),
                      label: const Text(
                        'SAVE BILL SETTINGS',
                        style: TextStyle(
                          fontWeight:
                          FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // =================================================
                  // INFO
                  // =================================================

                  Container(
                    width: double.infinity,
                    padding:
                    const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color:
                      Colors.blue.withValues(
                        alpha: 0.08,
                      ),
                      borderRadius:
                      BorderRadius.circular(10),
                      border: Border.all(
                        color:
                        Colors.blue.withValues(
                          alpha: 0.2,
                        ),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'These settings are saved locally and will be used when generating future bills.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =========================================================
  // SWITCH TILE
  // =========================================================

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(subtitle),
      value: value,
      onChanged: onChanged,
    );
  }
}
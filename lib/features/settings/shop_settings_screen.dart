import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ShopSettingsScreen extends StatefulWidget {
  const ShopSettingsScreen({super.key});

  @override
  State<ShopSettingsScreen> createState() =>
      _ShopSettingsScreenState();
}

class _ShopSettingsScreenState
    extends State<ShopSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _shopNameController =
  TextEditingController();

  final TextEditingController _mobileController =
  TextEditingController();

  final TextEditingController _addressController =
  TextEditingController();

  final TextEditingController _instagramController =
  TextEditingController();

  final TextEditingController _gstinController =
  TextEditingController();

  final TextEditingController _footerController =
  TextEditingController();

  bool _loading = true;
  bool _saving = false;

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  // =========================================================
  // LOAD SETTINGS
  // =========================================================

  Future<void> _loadSettings() async {
    try {
      final prefs =
      await SharedPreferences.getInstance();

      _shopNameController.text =
          prefs.getString('shop_name') ??
              'Lucknowi Fashion';

      _mobileController.text =
          prefs.getString('shop_mobile') ?? '';

      _addressController.text =
          prefs.getString('shop_address') ?? '';

      _instagramController.text =
          prefs.getString('shop_instagram') ??
              'lucknowi_fashion99';

      _gstinController.text =
          prefs.getString('shop_gstin') ?? '';

      _footerController.text =
          prefs.getString('shop_bill_footer') ??
              'Thank You! Visit Again';

    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Settings load nahi ho payi.',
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
  // SAVE SETTINGS
  // =========================================================

  Future<void> _saveSettings() async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final prefs =
      await SharedPreferences.getInstance();

      await prefs.setString(
        'shop_name',
        _shopNameController.text.trim(),
      );

      await prefs.setString(
        'shop_mobile',
        _mobileController.text.trim(),
      );

      await prefs.setString(
        'shop_address',
        _addressController.text.trim(),
      );

      await prefs.setString(
        'shop_instagram',
        _instagramController.text.trim(),
      );

      await prefs.setString(
        'shop_gstin',
        _gstinController.text.trim(),
      );

      await prefs.setString(
        'shop_bill_footer',
        _footerController.text.trim(),
      );

      if (!mounted) return;

      _showMessage(
        'Shop Settings successfully save ho gayi.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Settings save nahi ho payi:\n$e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // =========================================================
  // RESET DEFAULT
  // =========================================================

  Future<void> _resetDefaults() async {
    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Reset Settings?',
          ),
          content: const Text(
            'Shop Settings ko default values par '
                'reset karna hai?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
              child: const Text(
                'Reset',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    _shopNameController.text =
    'Lucknowi Fashion';

    _mobileController.clear();

    _addressController.clear();

    _instagramController.text =
    'lucknowi_fashion99';

    _gstinController.clear();

    _footerController.text =
    'Thank You! Visit Again';

    await _saveSettings();
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError ? Colors.red : Colors.green,
        ),
      );
  }

  // =========================================================
  // TEXT FIELD
  // =========================================================

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 16,
      ),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(12),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(12),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius:
            BorderRadius.circular(12),
            borderSide: const BorderSide(
              width: 2,
            ),
          ),
        ),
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
        title: const Text(
          'Shop Settings',
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Reset Defaults',
            onPressed:
            _loading || _saving
                ? null
                : _resetDefaults,
            icon: const Icon(
              Icons.restart_alt,
            ),
          ),
        ],
      ),

      body: _loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // =================================================
            // HEADER
            // =================================================

            Card(
              elevation: 2,
              child: Padding(
                padding:
                const EdgeInsets.all(18),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      child: const Icon(
                        Icons.store,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Shop Information',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ye details bill/receipt '
                                'me use ki ja sakti hain.',
                            style: TextStyle(
                              color: Colors
                                  .grey
                                  .shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // =================================================
            // SHOP NAME
            // =================================================

            _textField(
              controller:
              _shopNameController,
              label: 'Shop Name',
              hint: 'Lucknowi Fashion',
              icon: Icons.store,
              validator: (value) {
                if (value == null ||
                    value.trim().isEmpty) {
                  return 'Shop name enter karein';
                }

                return null;
              },
            ),

            // =================================================
            // MOBILE
            // =================================================

            _textField(
              controller:
              _mobileController,
              label: 'Mobile Number',
              hint: '9876543210',
              icon: Icons.phone,
              keyboardType:
              TextInputType.phone,
              validator: (value) {
                final mobile =
                    value?.trim() ?? '';

                if (mobile.isEmpty) {
                  return null;
                }

                if (!RegExp(
                  r'^[0-9]{10}$',
                ).hasMatch(mobile)) {
                  return '10 digit mobile number enter karein';
                }

                return null;
              },
            ),

            // =================================================
            // ADDRESS
            // =================================================

            _textField(
              controller:
              _addressController,
              label: 'Shop Address',
              hint:
              'Shop ka complete address',
              icon: Icons.location_on,
              maxLines: 3,
            ),

            // =================================================
            // INSTAGRAM
            // =================================================

            _textField(
              controller:
              _instagramController,
              label: 'Instagram Username',
              hint: 'lucknowi_fashion99',
              icon: Icons.camera_alt,
            ),

            // =================================================
            // GSTIN
            // =================================================

            _textField(
              controller:
              _gstinController,
              label: 'GSTIN (Optional)',
              hint: 'GSTIN number',
              icon: Icons.receipt_long,
              validator: (value) {
                final gstin =
                    value?.trim() ?? '';

                if (gstin.isEmpty) {
                  return null;
                }

                if (gstin.length != 15) {
                  return 'GSTIN 15 characters ka hota hai';
                }

                return null;
              },
            ),

            // =================================================
            // BILL FOOTER
            // =================================================

            _textField(
              controller:
              _footerController,
              label: 'Bill Footer Message',
              hint:
              'Thank You! Visit Again',
              icon: Icons.message,
              maxLines: 2,
            ),

            const SizedBox(height: 8),

            // =================================================
            // SAVE BUTTON
            // =================================================

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                _saving
                    ? null
                    : _saveSettings,
                icon: _saving
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Icon(
                  Icons.save,
                ),
                label: Padding(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    vertical: 13,
                  ),
                  child: Text(
                    _saving
                        ? 'Saving...'
                        : 'Save Settings',
                    style:
                    const TextStyle(
                      fontSize: 16,
                      fontWeight:
                      FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // =================================================
            // INFO
            // =================================================

            Container(
              padding:
              const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                Colors.blue.withValues(
                  alpha: 0.08,
                ),
                borderRadius:
                BorderRadius.circular(10),
              ),
              child: const Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.blue,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Settings app ke local storage '
                          'me save hoti hain aur app restart '
                          'ke baad bhi available rahengi.',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _shopNameController.dispose();
    _mobileController.dispose();
    _addressController.dispose();
    _instagramController.dispose();
    _gstinController.dispose();
    _footerController.dispose();

    super.dispose();
  }
}
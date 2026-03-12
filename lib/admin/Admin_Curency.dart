import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class CurrencyPage extends StatefulWidget {
  final String topbarname;
  final String selectedaddrole;

  const CurrencyPage({required this.topbarname, required this.selectedaddrole});

  @override
  State<CurrencyPage> createState() => _CurrencyPageState();
}

class _CurrencyPageState extends State<CurrencyPage> {
  final TextEditingController _currencyCodeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  List<Map<String, dynamic>> _savedCurrencies = [];

  @override
  void initState() {
    super.initState();
    _fetchCurrencies();
  }

  @override
  void dispose() {
    _currencyCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          widget.topbarname,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.blue[800],
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Form Section
                  Card(
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add Currency Code',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Enter a 3-letter currency code',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _buildChipInputField(),
                                ),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 120,
                                  child: OutlinedButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () {
                                            if (_formKey.currentState!
                                                .validate()) {
                                              _saveCurrency();
                                            }
                                          },
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      side: BorderSide(
                                        color: Colors.blue[700]!,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      'ADD CURRENCY',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.blue[700],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Saved Currencies Section
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Row(
                      children: [
                        Text(
                          "Saved Currencies",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _savedCurrencies.length.toString(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _savedCurrencies.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.currency_exchange,
                                  size: 40,
                                  color: Colors.grey[300],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  "No currencies saved yet",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: _savedCurrencies.length,
                            itemBuilder: (context, index) {
                              final currency = _savedCurrencies[index];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 4),
                                  leading: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: Colors.blue[50],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.currency_exchange,
                                        size: 18, color: Colors.blue[700]),
                                  ),
                                  title: Text(
                                    currency["code"],
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    "ID: ${currency["id"]}",
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: Icon(Icons.delete_outline,
                                        size: 18, color: Colors.grey[500]),
                                    onPressed: () {
                                      _showDeleteConfirmationDialog(currency);
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildChipInputField() {
    return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: TextFormField(
          controller: _currencyCodeController,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            letterSpacing: 1.2,
          ),
          textAlign: TextAlign.center,
          maxLength: 3,
          decoration: InputDecoration(
            counterText: '',
            hintText: 'e.g. USD',
            hintStyle: TextStyle(
              fontSize: 13,
              color: Colors.grey[400],
              letterSpacing: 1.2,
            ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: Container(
              margin: const EdgeInsets.only(left: 12, right: 6),
              child: Icon(Icons.currency_exchange,
                  size: 18, color: Colors.blue[700]),
            ),
            suffixIcon: _currencyCodeController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.cancel, size: 16, color: Colors.grey[500]),
                    onPressed: () {
                      setState(() {
                        _currencyCodeController.clear();
                      });
                    },
                  )
                : null,
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter a currency code';
            }
            if (value.length != 3) {
              return 'Currency code must be 3 letters';
            }

            // Check if currency already exists
            final currencyCode = value.toUpperCase();
            if (_savedCurrencies.any((currency) =>
                currency["code"]?.toString().toUpperCase() == currencyCode)) {
              return 'Currency already saved';
            }

            return null;
          },
          onChanged: (value) => setState(() {}),
        ));
  }

  Future<void> _saveCurrency() async {
    final currencyCode = _currencyCodeController.text.toUpperCase();

    // Check if currency already exists locally before making API call
    if (_savedCurrencies.any((currency) =>
        currency["code"]?.toString().toUpperCase() == currencyCode)) {
      _showConfirmationDialog(
          false, "Currency '$currencyCode' is already saved");
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final Map<String, dynamic> requestData = {
        "Currency": currencyCode,
      };
      final IpAddress = await getActiveInbound_IpAddress();

      final response = await http.post(
        Uri.parse('$IpAddress/save_currency/'),
        headers: {"Content-Type": "application/json; charset=UTF-8"},
        body: jsonEncode(requestData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);

        // Check if server also indicates it's a duplicate
        if (responseData["message"]
                ?.toString()
                .toLowerCase()
                .contains("already") ==
            true) {
          _showConfirmationDialog(
              false, responseData["message"] ?? "Currency already exists");
        } else {
          _showConfirmationDialog(true, "Currency saved successfully!");
          _currencyCodeController.clear();
          _fetchCurrencies();
        }
      } else if (response.statusCode == 409) {
        // Conflict - usually means duplicate
        _showConfirmationDialog(
            false, "Currency '$currencyCode' already exists");
      } else {
        _showConfirmationDialog(
            false, "Failed to save currency: ${response.statusCode}");
      }
    } catch (e) {
      _showConfirmationDialog(false, "Network error: $e");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteCurrency(int currencyId, String currencyCode) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final response = await http.delete(
        Uri.parse('$IpAddress/delete_currency/$currencyId/'),
        headers: {"Content-Type": "application/json; charset=UTF-8"},
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData["success"] == true) {
          _showConfirmationDialog(
              true, "Currency '$currencyCode' deleted successfully!");
          _fetchCurrencies(); // Refresh the list
        } else {
          _showConfirmationDialog(
              false, "Failed to delete currency: ${responseData["message"]}");
        }
      } else {
        _showConfirmationDialog(
            false, "Failed to delete currency: ${response.statusCode}");
      }
    } catch (e) {
      _showConfirmationDialog(false, "Network error: $e");
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchCurrencies() async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final response = await http.get(Uri.parse('$IpAddress/get_currencies/'));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true) {
          setState(() {
            _savedCurrencies =
                List<Map<String, dynamic>>.from(data["currencies"]);
          });
        }
      }
    } catch (e) {
      print("Error fetching currencies: $e");
    }
  }

  void _showDeleteConfirmationDialog(Map<String, dynamic> currency) {
    final currencyCode = currency["code"];
    final currencyId = currency["id"];

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          contentPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.warning,
                color: Colors.orange[600],
                size: 40,
              ),
              const SizedBox(height: 16),
              Text(
                'Delete Currency',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Are you sure you want to delete $currencyCode?",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        side: BorderSide(
                          color: Colors.grey[400]!,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        'CANCEL',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _deleteCurrency(currencyId, currencyCode);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        side: BorderSide(
                          color: Colors.red[600]!,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        'DELETE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.red[600],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showConfirmationDialog(bool success, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          contentPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                success ? Icons.check_circle : Icons.error,
                color: success ? Colors.green : Colors.red,
                size: 40,
              ),
              const SizedBox(height: 16),
              Text(
                success ? 'Success' : 'Error',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: success ? Colors.green : Colors.red,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    side: BorderSide(
                      color: success ? Colors.green[600]! : Colors.red[600]!,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    success ? 'OK' : 'TRY AGAIN',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: success ? Colors.green[600] : Colors.red[600],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

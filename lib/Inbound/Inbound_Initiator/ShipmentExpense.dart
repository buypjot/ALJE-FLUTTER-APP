import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/constaints.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/components/Style.dart';
import 'package:iconsax/iconsax.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BayanExpense extends StatefulWidget {
  const BayanExpense({super.key});

  @override
  State<BayanExpense> createState() => _BayanExpenseState();
}

class _BayanExpenseState extends State<BayanExpense> {
  final List<Map<String, String>> _expenses = [];
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _conversionRateController =
      TextEditingController();
  final TextEditingController _finalAmountController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();
  final TextEditingController _DocNoController = TextEditingController();
  final TextEditingController _CurrencyController = TextEditingController();

  final FocusNode _categoryFocus = FocusNode();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _currencyFocus = FocusNode();
  final FocusNode _conversionRateFocus = FocusNode();
  final FocusNode _amountFocus = FocusNode();
  final FocusNode _finalAmountFocus = FocusNode();
  final FocusNode _remarksFocus = FocusNode();
  final FocusNode _DocNoFocus = FocusNode();
  final FocusNode AddFocus = FocusNode();

  final _formKey = GlobalKey<FormState>();

  // Currency list
  List<String> currencyList = [];
  String? selectedCurrency;

  // Expense form data
  TextEditingController expenseCatController = TextEditingController();
  TextEditingController expenseNameController = TextEditingController();

  List<String> expenseCatList = [];
  List<String> expenseNameList = [];

  bool _filterEnabledCat = false;
  bool _filterEnabledName = false;
  bool _filterEnabledCurrency = false;

  int? _selectedIndexCat;
  int? _hoveredIndexCat;

  String? selectedCat;
  String? selectedName;

  String token = '';
  bool isLoading = false;

  // Supplier information variables
  String supplierNo = '';
  String supplierName = '';
  String supplierSite = '';
  bool isFetchingSupplier = false;
  bool hasValidDocNo = false; // Add this flag

  @override
  void initState() {
    super.initState();
    fetchExpenseCats();
    _fetchCurrencies();
    _fetchExistingDocNumbers();
    _loadUserData(); // Load user data
    _conversionRateController.text = '';

    // Add listeners to calculate final amount automatically
    _amountController.addListener(_calculateFinalAmount);
    _conversionRateController.addListener(_calculateFinalAmount);

    // Listen to Bayan No changes with debouncing
    _DocNoController.addListener(() {
      final text = _DocNoController.text.trim();
      if (text.isNotEmpty) {
        // Use a delay to avoid too many API calls
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_DocNoController.text.trim() == text) {
            _fetchSupplierByDocNo(text);
          }
        });
      } else {
        // Clear supplier info if bayan no is empty
        _clearSupplierInfo();
      }
    });

    _DocNoFocus.addListener(() {
      if (!_DocNoFocus.hasFocus) {
        _validateDocNo();
      }
    });
  }

  Future<void> _loadUserData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown User';
      saveloginrole = prefs.getString('saveloginrole') ?? 'Unknown Role';
      saveloginno = prefs.getString('saveloginno') ?? 'N/A';
    });
  }

  List<String> existingBayanNumbers = [];

  Future<void> _fetchExistingDocNumbers() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/get_existing_dOC_numbers/'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          existingBayanNumbers = List<String>.from(data['data']);
        });
      }
    } catch (e) {
      // Handle error
    }
  }

  Future<void> _fetchSupplierByDocNo(String docno) async {
    if (docno.isEmpty) {
      _clearSupplierInfo();
      return;
    }

    // Verify doc number exists in the list
    // if (!existingBayanNumbers.contains(docno)) {
    //   _clearSupplierInfo();
    //   return;
    // }

    setState(() {
      isFetchingSupplier = true;
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/get_supplier_by_DocNo/$docno/'),
      );

      setState(() {
        isFetchingSupplier = false;
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final supplierData = data['data'];
          setState(() {
            supplierNo = supplierData['SUPPLIER_NO'] ?? '';
            supplierName = supplierData['SUPPLIER_NAME'] ?? '';
            supplierSite = supplierData['SUPPLIER_SITE'] ?? '';
            hasValidDocNo = true;
          });
        } else {
          // Clear supplier info if no data found
          _clearSupplierInfo();
        }
      } else {
        // Clear supplier info on error
        _clearSupplierInfo();
      }
    } catch (e) {
      setState(() {
        isFetchingSupplier = false;
      });
      _clearSupplierInfo();
      print("Error fetching supplier: $e");
    }
  }

  void _clearSupplierInfo() {
    setState(() {
      supplierNo = '';
      supplierName = '';
      supplierSite = '';
      hasValidDocNo = false;
    });
  }

  void _validateDocNo() {
    // Validation disabled to allow server-side check
    // String DocNo = _DocNoController.text.trim();
    // if (DocNo.isNotEmpty && !existingBayanNumbers.contains(DocNo)) {
    //   _showErrorDialog('Kindly enter a correct Doc No');
    //   _DocNoController.clear();
    //   _clearSupplierInfo();
    //   FocusScope.of(context).requestFocus(_DocNoFocus);
    // }
  }

  Future<void> _fetchCurrencies() async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final response = await http.get(Uri.parse('$IpAddress/get_currencies/'));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data["success"] == true) {
          setState(() {
            // Extract only "code" field into a List<String>
            currencyList = List<String>.from(
              data["currencies"].map((c) => c["code"].toString()),
            );
          });
        }
      }
    } catch (e) {
      print("Error fetching currencies: $e");
    }
  }

  void _calculateFinalAmount() {
    if (_amountController.text.isNotEmpty &&
        _conversionRateController.text.isNotEmpty) {
      double amount = double.tryParse(_amountController.text) ?? 0.0;
      double conversionRate =
          double.tryParse(_conversionRateController.text) ?? 1.0;
      double finalAmount = amount * conversionRate;

      setState(() {
        _finalAmountController.text = finalAmount.toStringAsFixed(2);
      });
    } else {
      setState(() {
        _finalAmountController.text = '';
      });
    }
  }

  // Improved _addExpense with validation
  void _addExpense() {
    if (_formKey.currentState!.validate()) {
      if (expenseCatController.text.isEmpty ||
          expenseNameController.text.isEmpty ||
          _amountController.text.isEmpty ||
          _DocNoController.text.isEmpty) {
        _showErrorDialog('Kindly fill all required fields');
        return;
      }

      // Check if bayan no is valid
      String DocNo = _DocNoController.text.trim();
      if (!existingBayanNumbers.contains(DocNo)) {
        _showErrorDialog('Please enter a valid Doc No');
        return;
      }

      // Calculate final amount
      double amount = double.tryParse(_amountController.text) ?? 0.0;
      double conversionRate =
          double.tryParse(_conversionRateController.text) ?? 1.0;
      double finalAmount = amount * conversionRate;

      setState(() {
        _expenses.add({
          'Doc No': _DocNoController.text,
          'Category': expenseCatController.text,
          'Name': expenseNameController.text,
          'Currency': selectedCurrency.toString(),
          'Conversion Rate': conversionRate.toStringAsFixed(4),
          'Amount': amount.toStringAsFixed(2),
          'Final Amount': finalAmount.toStringAsFixed(2),
          'Remarks': _remarksController.text,
        });

        // Clear controllers (except Bayan No)
        expenseCatController.clear();
        expenseNameController.clear();
        _amountController.clear();
        _conversionRateController.text = '';
        _finalAmountController.clear();
        _remarksController.clear();
        selectedCurrency = '';
      });
    }
  }

  double get _totalAmount {
    return _expenses.fold(
      0.0,
      (sum, item) =>
          sum + (double.tryParse(item['Final Amount'] ?? '0') ?? 0.0),
    );
  }

  Future<void> fetchExpenseCats() async {
    final IpAddress = await getActiveInbound_IpAddress();
    final response = await http.get(Uri.parse("$IpAddress/get_expense_cat/"));
    if (response.statusCode == 200) {
      List<dynamic> data = jsonDecode(response.body)['expense_categories'];
      setState(() {
        expenseCatList = List<String>.from(data);
      });
    }
  }

  Future<void> fetchExpenseNames(String cat) async {
    final IpAddress = await getActiveInbound_IpAddress();
    final response =
        await http.get(Uri.parse("$IpAddress/get_names_by_cat/$cat/"));
    if (response.statusCode == 200) {
      List<dynamic> data = jsonDecode(response.body)['names'];
      setState(() {
        expenseNameList = List<String>.from(data);
      });
    }
  }

  // New method to show save confirmation dialog
  Future<void> _showSaveConfirmationDialog() async {
    if (_expenses.isEmpty) {
      _showErrorDialog('Please add at least one expense before saving');
      return;
    }

    if (_DocNoController.text.isEmpty) {
      _showErrorDialog('Please enter a Doc No');
      return;
    }

    String DocNo = _DocNoController.text.trim();
    if (!existingBayanNumbers.contains(DocNo)) {
      _showErrorDialog('Please enter a valid Doc No');
      return;
    }

    // If we don't have supplier info, ask generic confirmation
    if (!hasValidDocNo || supplierName.isEmpty) {
      bool confirm = await _showConfirmationDialog(
        title: 'Confirm Save',
        message: 'Do you want to save these expenses?',
      );
      if (confirm) {
        _saveExpenses();
      }
      return;
    }

    // If we have supplier info, ask specific confirmation
    bool confirm = await _showConfirmationDialog(
      title: 'Save Under Supplier',
      message: 'Do you want to save these expenses under supplier:\n\n'
          'Supplier: $supplierName\n'
          'Supplier No: $supplierNo\n'
          'Site: $supplierSite\n\n'
          'Site: $supplierSite\n\n'
          'Doc No: $DocNo',
      confirmText: 'Yes, Save',
      cancelText: 'Cancel',
    );

    if (confirm) {
      _saveExpenses();
    }
  }

  Future<bool> _showConfirmationDialog({
    required String title,
    required String message,
    String confirmText = 'Yes',
    String cancelText = 'No',
  }) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Row(
                children: [
                  Icon(
                    Iconsax.info_circle,
                    color: Colors.blue[700],
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.blue[800],
                    ),
                  ),
                ],
              ),
              content: Text(
                message,
                style: const TextStyle(fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    cancelText,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: buttonColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    confirmText,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = Responsive.isMobile(context);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.file_open, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                isMobile ? '' : 'Shipment Expenses',
                style: TextStyle(
                  fontSize: isMobile ? 13 : 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: Colors.white,
        actions: [
          Flexible(
            // Allow actions to wrap/scroll
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: Row(
                      children: [
                        Image.asset(
                          "assets/images/user.png",
                          height: 30,
                          width: 30,
                          fit: BoxFit.cover,
                        ),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              saveloginname ?? 'Loading...',
                              style: const TextStyle(fontSize: 12),
                              overflow:
                                  TextOverflow.ellipsis, // Handle long text
                            ),
                            Text(
                              "$saveloginrole ( $saveloginno )" ?? 'Loading...',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.grey),
                              overflow:
                                  TextOverflow.ellipsis, // Handle long text
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 12.0 : 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bayan No Input Field with Supplier Info
              Container(
                padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 12 : 16,
                    vertical: isMobile ? 8 : 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.blue[100],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Iconsax.document,
                            color: Colors.blue[700],
                            size: isMobile ? 16 : 18,
                          ),
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        Text(
                          'Doc No:',
                          style: TextStyle(
                            fontSize: isMobile ? 12 : 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey[700],
                          ),
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        SizedBox(
                          height: isMobile ? 32 : 35,
                          width: isMobile ? 120 : 150,
                          child: TextFormField(
                            controller: _DocNoController,
                            focusNode: _DocNoFocus,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                  vertical: isMobile ? 8 : 10,
                                  horizontal: isMobile ? 10 : 12),
                              border: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(isMobile ? 6 : 0),
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(isMobile ? 6 : 0),
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(isMobile ? 6 : 0),
                                borderSide: BorderSide(
                                    color: Colors.blue[700]!, width: 1.5),
                              ),
                              suffixIcon: isFetchingSupplier
                                  ? Padding(
                                      padding:
                                          EdgeInsets.all(isMobile ? 8.0 : 10.0),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      ),
                                    )
                                  : _DocNoController.text.isNotEmpty
                                      ? IconButton(
                                          icon: Icon(
                                            Iconsax.refresh,
                                            size: isMobile ? 16 : 18,
                                            color: Colors.blue[700],
                                          ),
                                          onPressed: () {
                                            _DocNoController.clear();
                                            _clearSupplierInfo();
                                          },
                                        )
                                      : null,
                            ),
                            style: TextStyle(
                              fontSize: isMobile ? 12 : 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Supplier Information Display - ONLY when hasValidDocNo is true
                    if (hasValidDocNo && supplierName.isNotEmpty)
                      Container(
                        margin: EdgeInsets.only(top: isMobile ? 12 : 16),
                        padding: EdgeInsets.all(isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(isMobile ? 6 : 8),
                          border: Border.all(color: Colors.blue[100]!),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Iconsax.building,
                              size: isMobile ? 14 : 16,
                              color: Colors.blue[700],
                            ),
                            SizedBox(width: isMobile ? 8 : 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    supplierName,
                                    style: TextStyle(
                                      fontSize: isMobile ? 12 : 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue[800],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  SizedBox(height: isMobile ? 2 : 4),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Supplier No: ',
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                            Text(
                                              supplierNo,
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.grey[800],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      SizedBox(width: isMobile ? 12 : 16),
                                      Flexible(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Site: ',
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                            Text(
                                              supplierSite,
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.grey[800],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              SizedBox(height: isMobile ? 16 : 20),

              // Input Form - Table Style
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.all(isMobile ? 12.0 : 16.0),
                  child: Form(
                    key: _formKey,
                    child: isMobile ? _buildMobileForm() : _buildDesktopForm(),
                  ),
                ),
              ),

              SizedBox(height: isMobile ? 16 : 20),

              // Expenses Table - This was missing in your code
              if (_expenses.isNotEmpty) ...[
                Container(
                  padding: EdgeInsets.symmetric(
                      vertical: isMobile ? 10 : 12,
                      horizontal: isMobile ? 12 : 16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(isMobile ? 6 : 4),
                      topRight: Radius.circular(isMobile ? 6 : 4),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Expenses List',
                        style: TextStyle(
                          fontSize: isMobile ? 13 : 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[800],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue[100],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _expenses.length.toString(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue[800],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Table Header
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    border: Border(
                      bottom: BorderSide(color: Colors.grey[300]!),
                    ),
                  ),
                  child: isMobile
                      ? _buildMobileTableHeader()
                      : _buildDesktopTableHeader(),
                ),
                // Table Rows
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _expenses.length,
                  padding: EdgeInsets.zero,
                  itemBuilder: (context, index) {
                    return _buildExpenseTableRow(
                        _expenses[index], index, isMobile);
                  },
                ),
                // Table Footer
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    border: Border(
                      top: BorderSide(color: Colors.grey[300]!),
                    ),
                  ),
                  padding: EdgeInsets.symmetric(
                      vertical: isMobile ? 10 : 12,
                      horizontal: isMobile ? 12 : 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Total: ${_totalAmount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: isMobile ? 14 : 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[800],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Image.asset(
                        'assets/images/sar.png',
                        height: isMobile ? 16 : 20,
                        width: isMobile ? 16 : 20,
                        color: Colors.blue[800],
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  height: MediaQuery.of(context).size.height * 0.3,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      )
                    ],
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Iconsax.receipt,
                            size: 48,
                            color: Colors.grey[400],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No expenses added yet',
                          style:
                              TextStyle(color: Colors.grey[600], fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add expenses using the form above',
                          style:
                              TextStyle(color: Colors.grey[500], fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // Save Button - This was missing in your code
              if (_expenses.isNotEmpty)
                Container(
                  margin: EdgeInsets.only(
                      top: isMobile ? 12 : 16, bottom: isMobile ? 16 : 0),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      icon: Icon(Iconsax.save_2, size: isMobile ? 14 : 16),
                      label: Text(isMobile ? 'Save' : 'Save Expenses'),
                      onPressed: () => _showSaveConfirmationDialog(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: buttonColor,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(
                            horizontal: isMobile ? 16 : 24,
                            vertical: isMobile ? 12 : 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(isMobile ? 8 : 4),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileForm() {
    return Column(
      children: [
        CategoryDropdown(),
        const SizedBox(height: 12),
        NameDropdown(),
        const SizedBox(height: 12),
        _buildCurrencyDropdown(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildCompactTextField(
                focusNode: _conversionRateFocus,
                nextFocus: _amountFocus,
                'Conversion Rate',
                _conversionRateController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                isMobile: true,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildCompactTextField(
                focusNode: _amountFocus,
                nextFocus: _finalAmountFocus,
                'Amount',
                _amountController,
                assetIconPath: 'assets/images/sar.png',
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                isMobile: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildCompactTextField(
          focusNode: _finalAmountFocus,
          nextFocus: _remarksFocus,
          'Final Amount',
          _finalAmountController,
          assetIconPath: 'assets/images/sar.png',
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          readOnly: true,
          isMobile: true,
        ),
        const SizedBox(height: 12),
        _buildRemarksField(true),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            icon: const Icon(Iconsax.add, size: 18),
            label: const Text('Add Expense'),
            onPressed: _addExpense,
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopForm() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: CategoryDropdown()),
            const SizedBox(width: 8),
            Expanded(child: NameDropdown()),
            const SizedBox(width: 8),
            Expanded(child: _buildCurrencyDropdown()),
            const SizedBox(width: 8),
            Expanded(
              child: _buildCompactTextField(
                focusNode: _amountFocus,
                nextFocus: _conversionRateFocus,
                'Amount',
                _amountController,
                assetIconPath: 'assets/images/sar.png',
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                isMobile: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildCompactTextField(
                focusNode: _conversionRateFocus,
                nextFocus: _finalAmountFocus,
                'Conversion Rate',
                _conversionRateController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                isMobile: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            SizedBox(
              width: 235,
              child: _buildCompactTextField(
                focusNode: _finalAmountFocus,
                nextFocus: _remarksFocus,
                'Final Amount',
                _finalAmountController,
                assetIconPath: 'assets/images/sar.png',
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                readOnly: true,
                isMobile: false,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 865,
              child: _buildRemarksField(false),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 35,
              child: ElevatedButton.icon(
                icon: const Icon(Iconsax.add, size: 18),
                label: const Text('Add'),
                onPressed: _addExpense,
                style: ElevatedButton.styleFrom(
                  backgroundColor: buttonColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileTableHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'Details',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Amount',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              'Action',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Colors.grey[700],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTableHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              'Category',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Name',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              'Currency',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              'Amount',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              'Rate',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              'Final Amount',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              'Action',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseTableRow(
      Map<String, String> item, int index, bool isMobile) {
    return Container(
      decoration: BoxDecoration(
        color: index.isEven ? Colors.white : Colors.grey[50],
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: isMobile
          ? _buildMobileTableRow(item, index)
          : _buildDesktopTableRow(item, index),
    );
  }

  Widget _buildMobileTableRow(Map<String, String> item, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['Name']!,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  item['Category']!,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Doc No: ${item['Doc No']}',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  item['Final Amount']!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(width: 4),
                Image.asset(
                  'assets/images/sar.png',
                  height: 14,
                  width: 14,
                  color: Colors.blue,
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: IconButton(
              icon: Icon(
                Iconsax.close_circle,
                size: 16,
                color: Colors.red[500],
              ),
              onPressed: () => _removeExpense(index),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTableRow(Map<String, String> item, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 5),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              item['Category']!,
              style: const TextStyle(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              item['Name']!,
              style: const TextStyle(fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              item['Currency']!,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.left,
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              item['Amount']!,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.left,
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              item['Conversion Rate']!,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.left,
            ),
          ),
          Expanded(
            flex: 1,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  item['Final Amount']!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Colors.blue,
                  ),
                  textAlign: TextAlign.left,
                ),
                const SizedBox(width: 4),
                Image.asset(
                  'assets/images/sar.png',
                  height: 16,
                  width: 16,
                  color: Colors.blue,
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: IconButton(
              icon: Icon(
                Iconsax.close_circle,
                size: 18,
                color: Colors.red[500],
              ),
              onPressed: () => _removeExpense(index),
            ),
          ),
        ],
      ),
    );
  }

  void _removeExpense(int index) {
    setState(() {
      _expenses.removeAt(index);
    });
  }

  Widget _buildCompactTextField(
    String label,
    TextEditingController controller, {
    String? hint,
    IconData? icon,
    String? assetIconPath,
    FocusNode? focusNode,
    FocusNode? nextFocus,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool numbersOnly = true,
    bool readOnly = false,
    required bool isMobile,
  }) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: numbersOnly
          ? const TextInputType.numberWithOptions(decimal: true)
          : keyboardType ?? TextInputType.text,
      inputFormatters: numbersOnly
          ? [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,4}'))]
          : null,
      readOnly: readOnly,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
            fontSize: 12, color: Color.fromARGB(255, 83, 82, 82)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Colors.grey[400]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Colors.grey[400]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Colors.blue[700]!, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        isDense: true,
        hintText: hint,
      ),
      validator: validator ??
          (value) {
            if (numbersOnly && value != null && value.isNotEmpty) {
              if (double.tryParse(value) == null) {
                return 'Enter a valid number';
              }
            }
            return null;
          },
      textInputAction:
          nextFocus != null ? TextInputAction.next : TextInputAction.done,
      onFieldSubmitted: (_) {
        if (nextFocus != null) {
          FocusScope.of(context).requestFocus(nextFocus);
        }
      },
      style: const TextStyle(fontSize: 14),
    );
  }

  Widget _buildRemarksField(bool bool) {
    return TextFormField(
      controller: _remarksController,
      focusNode: _remarksFocus,
      decoration: InputDecoration(
        labelText: 'Remarks (Optional)',
        labelStyle: const TextStyle(
            fontSize: 12, color: Color.fromARGB(255, 83, 82, 82)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Colors.grey[400]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Colors.grey[400]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: Colors.blue[700]!, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        isDense: true,
      ),
      textInputAction: TextInputAction.done,
      style: const TextStyle(fontSize: 14),
    );
  }

  int? _hoveredIndexCurrency;
  int? _selectedIndexCurrency;

  Widget _buildCurrencyDropdown() {
    return TypeAheadFormField<String>(
      textFieldConfiguration: TextFieldConfiguration(
        focusNode: _currencyFocus,
        controller: _CurrencyController,
        decoration: InputDecoration(
          labelText: 'Currency',
          labelStyle: const TextStyle(
              fontSize: 12, color: Color.fromARGB(255, 83, 82, 82)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.grey[400]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.grey[400]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.blue[700]!, width: 1.5),
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          isDense: true,
          suffixIcon: Icon(Icons.keyboard_arrow_down, color: Colors.grey[600]),
        ),
        style: const TextStyle(fontSize: 12),
        onChanged: (text) {
          setState(() {
            _filterEnabledCurrency = true;
            selectedCurrency = text.isEmpty ? null : text;
          });
        },
      ),
      suggestionsCallback: (pattern) {
        if (_filterEnabledCurrency && pattern.isNotEmpty) {
          return currencyList.where(
              (item) => item.toLowerCase().contains(pattern.toLowerCase()));
        } else {
          return currencyList;
        }
      },
      itemBuilder: (context, suggestion) {
        final index = currencyList.indexOf(suggestion);

        return MouseRegion(
          onEnter: (_) => setState(() {
            _hoveredIndexCurrency = index;
          }),
          onExit: (_) => setState(() {
            _hoveredIndexCurrency = null;
          }),
          child: Container(
            color: _selectedIndexCurrency == index
                ? Colors.grey.withOpacity(0.3)
                : _selectedIndexCurrency == null &&
                        currencyList.indexOf(expenseCatController.text) == index
                    ? Colors.grey.withOpacity(0.1)
                    : Colors.transparent,
            height: 28,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10.0,
              ),
              dense: true,
              title: Padding(
                padding: const EdgeInsets.only(bottom: 5.0),
                child: Text(suggestion, style: TextStyle(fontSize: 12)),
              ),
            ),
          ),
        );
      },
      suggestionsBoxDecoration: const SuggestionsBoxDecoration(
        constraints: BoxConstraints(maxHeight: 150),
      ),
      onSuggestionSelected: (suggestion) {
        setState(() {
          _CurrencyController.text = suggestion;
          selectedCurrency = suggestion;

          // Reset conversion rate to 1.0 when SAR is selected
          if (selectedCurrency == 'SAR') {
            _conversionRateController.text = '1.0';
            _calculateFinalAmount();
          }
        });
        FocusScope.of(context).requestFocus(_amountFocus);
      },
      noItemsFoundBuilder: (context) => const Padding(
        padding: EdgeInsets.all(12.0),
        child: Text('No Items Found', style: TextStyle(fontSize: 14)),
      ),
    );
  }

  Widget CategoryDropdown() {
    return TypeAheadFormField<String>(
      textFieldConfiguration: TextFieldConfiguration(
        focusNode: _categoryFocus,
        controller: expenseCatController,
        decoration: InputDecoration(
          labelText: 'Expense Category',
          suffixIcon: Icon(
            Icons.keyboard_arrow_down,
            color: Color.fromARGB(255, 83, 82, 82),
          ),
          labelStyle: const TextStyle(
              fontSize: 12, color: Color.fromARGB(255, 83, 82, 82)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.grey[400]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.grey[400]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.blue[700]!, width: 1.5),
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          isDense: true,
        ),
        style: const TextStyle(fontSize: 12),
        onChanged: (text) {
          setState(() {
            _filterEnabledCat = true;
            selectedCat = text.isEmpty ? null : text;
          });
        },
      ),
      suggestionsCallback: (pattern) {
        if (_filterEnabledCat && pattern.isNotEmpty) {
          return expenseCatList.where(
              (item) => item.toLowerCase().contains(pattern.toLowerCase()));
        } else {
          return expenseCatList;
        }
      },
      itemBuilder: (context, suggestion) {
        final index = expenseCatList.indexOf(suggestion);

        return MouseRegion(
          onEnter: (_) => setState(() {
            _hoveredIndexCat = index;
          }),
          onExit: (_) => setState(() {
            _hoveredIndexCat = null;
          }),
          child: Container(
            color: _selectedIndexCat == index
                ? Colors.grey.withOpacity(0.3)
                : _selectedIndexCat == null &&
                        expenseCatList.indexOf(expenseCatController.text) ==
                            index
                    ? Colors.grey.withOpacity(0.1)
                    : Colors.transparent,
            height: 28,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10.0,
              ),
              dense: true,
              title: Padding(
                padding: const EdgeInsets.only(bottom: 5.0),
                child: Text(suggestion, style: TextStyle(fontSize: 12)),
              ),
            ),
          ),
        );
      },
      suggestionsBoxDecoration: const SuggestionsBoxDecoration(
        constraints: BoxConstraints(maxHeight: 150),
      ),
      onSuggestionSelected: (suggestion) async {
        expenseCatController.text = suggestion;
        selectedCat = suggestion;
        await fetchExpenseNames(suggestion);
        Future.delayed(const Duration(milliseconds: 100), () {
          FocusScope.of(context).requestFocus(_nameFocus);
        });
      },
      noItemsFoundBuilder: (context) => const Padding(
        padding: EdgeInsets.all(12.0),
        child: Text('No Items Found', style: TextStyle(fontSize: 14)),
      ),
    );
  }

  int? _hoveredIndexname;
  int? _selectedIndexname;

  Widget NameDropdown() {
    return TypeAheadFormField<String>(
      textFieldConfiguration: TextFieldConfiguration(
        focusNode: _nameFocus,
        controller: expenseNameController,
        decoration: InputDecoration(
          labelText: 'Expense Name',
          suffixIcon: Icon(
            Icons.keyboard_arrow_down,
            color: Color.fromARGB(255, 83, 82, 82),
          ),
          labelStyle: const TextStyle(
              fontSize: 12, color: Color.fromARGB(255, 83, 82, 82)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.grey[400]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.grey[400]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(4),
            borderSide: BorderSide(color: Colors.blue[700]!, width: 1.5),
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          isDense: true,
        ),
        style: const TextStyle(fontSize: 12),
        onChanged: (text) {
          setState(() {
            _filterEnabledName = true;
            selectedName = text.isEmpty ? null : text;
          });
        },
      ),
      suggestionsCallback: (pattern) {
        if (_filterEnabledName && pattern.isNotEmpty) {
          return expenseNameList.where(
              (item) => item.toLowerCase().contains(pattern.toLowerCase()));
        } else {
          return expenseNameList;
        }
      },
      itemBuilder: (context, suggestion) {
        final index = expenseNameList.indexOf(suggestion);

        return MouseRegion(
          onEnter: (_) => setState(() {
            _hoveredIndexname = index;
          }),
          onExit: (_) => setState(() {
            _hoveredIndexname = null;
          }),
          child: Container(
            color: _selectedIndexname == index
                ? Colors.grey.withOpacity(0.3)
                : _selectedIndexname == null &&
                        expenseNameList.indexOf(expenseNameController.text) ==
                            index
                    ? Colors.grey.withOpacity(0.1)
                    : Colors.transparent,
            height: 28,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10.0,
              ),
              dense: true,
              title: Padding(
                padding: const EdgeInsets.only(bottom: 5.0),
                child: Text(suggestion, style: TextStyle(fontSize: 12)),
              ),
            ),
          ),
        );
      },
      suggestionsBoxDecoration: const SuggestionsBoxDecoration(
        constraints: BoxConstraints(maxHeight: 150),
      ),
      onSuggestionSelected: (suggestion) {
        expenseNameController.text = suggestion;
        selectedName = suggestion;
        FocusScope.of(context).requestFocus(_currencyFocus);
      },
      noItemsFoundBuilder: (context) => const Padding(
        padding: EdgeInsets.all(12.0),
        child: Text('No Items Found', style: TextStyle(fontSize: 14)),
      ),
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.warning,
              color: Colors.orange,
            ),
            const Text(
              'Warning',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
        content: Text(message, style: const TextStyle(fontSize: 12)),
        actions: [
          TextButton(
            child: const Text('OK'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  Future<void> _saveExpenses() async {
    if (_expenses.isEmpty) {
      _showErrorDialog('Please add at least one expense before saving');
      return;
    }

    if (_DocNoController.text.isEmpty) {
      _showErrorDialog('Please enter a Doc No');
      return;
    }

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final IpAddress = await getActiveInbound_IpAddress();
      final response = await http.post(
        Uri.parse("$IpAddress/save_expense_details/"),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "expense_data": _expenses
              .map((expense) => {
                    "BAYAN_NO": expense['Doc No'],
                    "EXPENSE_CAT": expense['Category'],
                    "NAME": expense['Name'],
                    "CURRENCY": expense['Currency'],
                    "CONVERSION_RATE": expense['Conversion Rate'],
                    "AMOUNT": expense['Amount'],
                    "FINAL_AMOUNT": expense['Final Amount'],
                    "REMARKS": expense['Remarks'],
                  })
              .toList()
        }),
      );

      Navigator.of(context).pop();

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        if (responseData['status'] == 'success') {
          _showSuccessDialog();
          setState(() => _expenses.clear());
        } else {
          _showErrorDialog(
              responseData['message'] ?? 'Failed to save expenses');
        }
      } else {
        _showErrorDialog('Server error: ${response.statusCode}');
      }
    } catch (e) {
      Navigator.of(context).pop();
      _showErrorDialog('Error: ${e.toString()}');
    }
  }

  Future<bool> _showSuccessDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: const [
                  Icon(Icons.check_circle, color: Colors.green, size: 26),
                  SizedBox(width: 8),
                  Text(
                    'Success',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Your expenses have been saved successfully!',
                    style: TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  if (supplierName.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green[100]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saved under supplier:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.green[800],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            supplierName,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[900],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Supplier No: $supplierNo',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Site: $supplierSite',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_DocNoController.text.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Doc No: ${_DocNoController.text}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ],
              ),
              actionsAlignment: MainAxisAlignment.center,
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                  ),
                  onPressed: () {
                    _DocNoController.clear();
                    _clearSupplierInfo();
                    Navigator.of(ctx).pop(true);
                  },
                  child: const Text("OK"),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  @override
  void dispose() {
    expenseCatController.dispose();
    expenseNameController.dispose();
    _amountController.dispose();
    _conversionRateController.dispose();
    _remarksController.dispose();
    _categoryFocus.dispose();
    _nameFocus.dispose();
    _currencyFocus.dispose();
    _conversionRateFocus.dispose();
    _amountFocus.dispose();
    _remarksFocus.dispose();
    super.dispose();
  }
}

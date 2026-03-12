import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

class ExpenseReport extends StatefulWidget {
  const ExpenseReport({super.key});

  @override
  State<ExpenseReport> createState() => _ExpenseReportState();
}

class _ExpenseReportState extends State<ExpenseReport> {
  List<dynamic> _expenses = [];
  List<dynamic> _filteredExpenses = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String _searchQuery = '';
  final _searchController = TextEditingController();
  final NumberFormat _currencyFormat =
      NumberFormat.currency(symbol: '﷼', decimalDigits: 2);
  final Map<String, bool> _expandedGroups = {};

  // Pagination variables
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalItems = 0;
  final int _itemsPerPage = 20;
  final ScrollController _scrollController = ScrollController();

  // Filter variables
  DateTime? _fromDate;
  DateTime? _toDate;
  String _selectedCategory = 'All';
  String _selectedCurrency = 'All';
  String _selectedName = 'All';
  String _selectedBayanNo = 'All';
  List<String> _categories = ['All'];
  List<String> _currencies = ['All'];
  List<String> _names = ['All'];
  List<String> _bayanNos = ['All'];

  // Column sorting
  String _sortColumn = 'DATE';
  bool _sortAscending = false;

  // Controllers for TypeAhead
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _currencyController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bayanNoController = TextEditingController();

  // Focus nodes for TypeAhead
  final FocusNode _categoryFocus = FocusNode();
  final FocusNode _currencyFocus = FocusNode();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _bayanNoFocus = FocusNode();

  // Hover and selection indices
  int? _hoveredIndexCategory;
  int? _hoveredIndexCurrency;
  int? _hoveredIndexName;
  int? _hoveredIndexBayanNo;
  int? _selectedIndexCategory;
  int? _selectedIndexCurrency;
  int? _selectedIndexName;
  int? _selectedIndexBayanNo;
  bool _filterEnabledCat = true;
  bool _filterEnabledBayanNo = true;
  bool _filterEnabledCateName = true;

  @override
  void initState() {
    super.initState();

    // Initialize controllers with 'All' values
    _categoryController.text = 'All';
    _currencyController.text = 'All';
    _nameController.text = 'All';
    _bayanNoController.text = 'All';

    _fetchExpenses();
    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isLoadingMore &&
        _currentPage < _totalPages) {
      _fetchExpenses(loadMore: true);
    }
  }

  Future<void> _fetchExpenses({bool loadMore = false}) async {
    if (loadMore) {
      if (_currentPage >= _totalPages) return;
      setState(() => _isLoadingMore = true);
      _currentPage++;
    } else {
      setState(() {
        _isLoading = true;
        _currentPage = 1;
        _expandedGroups.clear();
      });
    }

    final ipAddress = await getActiveInbound_IpAddress();
    final fromDateStr =
        _fromDate != null ? DateFormat('yyyy-MM-dd').format(_fromDate!) : '';
    final toDateStr =
        _toDate != null ? DateFormat('yyyy-MM-dd').format(_toDate!) : '';

    // Build the API URL with proper filtering
    String apiUrl =
        '$ipAddress/get_inbound-expenses/?page=$_currentPage&per_page=$_itemsPerPage'
        '&from_date=$fromDateStr&to_date=$toDateStr'
        '&sort_by=$_sortColumn&sort_order=${_sortAscending ? 'asc' : 'desc'}'
        '&search=$_searchQuery';

    // Only add category filter if it's not 'All'
    if (_selectedCategory != 'All') {
      apiUrl += '&category=$_selectedCategory';
    }

    // Only add currency filter if it's not 'All'
    if (_selectedCurrency != 'All') {
      apiUrl += '&currency=$_selectedCurrency';
    }

    // Only add name filter if it's not 'All'
    if (_selectedName != 'All') {
      apiUrl += '&name=$_selectedName';
    }

    // Only add bayan no filter if it's not 'All'
    if (_selectedBayanNo != 'All') {
      apiUrl += '&bayan_no=$_selectedBayanNo';
    }

    try {
      final response = await http.get(Uri.parse(apiUrl));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          if (loadMore) {
            _expenses.addAll(data['data'] ?? []);
          } else {
            _expenses = data['data'] ?? [];

            // Extract unique categories, currencies, names, and bayan nos
            _categories = ['All'];
            _currencies = ['All'];
            _names = ['All'];
            _bayanNos = ['All'];

            final uniqueCats = _expenses
                .map((e) => e['EXPENSE_CAT']?.toString() ?? 'Unknown')
                .where((value) => value.isNotEmpty)
                .toSet()
                .toList();
            final uniqueCurrencies = _expenses
                .map((e) => e['CURRENCY']?.toString() ?? 'Unknown')
                .where((value) => value.isNotEmpty)
                .toSet()
                .toList();
            final uniqueNames = _expenses
                .map((e) => e['NAME']?.toString() ?? 'Unknown')
                .where((value) => value.isNotEmpty)
                .toSet()
                .toList();
            final uniqueBayanNos = _expenses
                .map((e) => e['BAYAN_NO']?.toString() ?? 'Unknown')
                .where((value) => value.isNotEmpty)
                .toSet()
                .toList();

            _categories.addAll(uniqueCats);
            _currencies.addAll(uniqueCurrencies);
            _names.addAll(uniqueNames);
            _bayanNos.addAll(uniqueBayanNos);
          }

          // Handle null values for total and total_pages
          _totalItems = (data['total'] as num?)?.toInt() ?? 0;
          _totalPages = (data['total_pages'] as num?)?.toInt() ?? 1;

          _isLoading = false;
          _isLoadingMore = false;

          // Apply local filters
          _applyFilters();
        });
      } else {
        throw Exception('Failed to load expenses: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
      print('Error: ${e.toString()}');
    }
  }

  void _applyFilters() {
    _filteredExpenses = List.from(_expenses);

    // Apply date range filter
    if (_fromDate != null || _toDate != null) {
      _filteredExpenses = _filteredExpenses.where((expense) {
        if (expense['DATE'] == null) return false;

        final expenseDate = DateTime.parse(expense['DATE']);
        final fromValid = _fromDate == null ||
            expenseDate.isAfter(_fromDate!.subtract(const Duration(days: 1)));
        final toValid = _toDate == null ||
            expenseDate.isBefore(_toDate!.add(const Duration(days: 1)));

        return fromValid && toValid;
      }).toList();
    }

    // Apply category filter only if not 'All'
    if (_selectedCategory != 'All') {
      _filteredExpenses = _filteredExpenses
          .where((expense) => expense['EXPENSE_CAT'] == _selectedCategory)
          .toList();
    }

    // Apply currency filter only if not 'All'
    if (_selectedCurrency != 'All') {
      _filteredExpenses = _filteredExpenses
          .where((expense) => expense['CURRENCY'] == _selectedCurrency)
          .toList();
    }

    // Apply name filter only if not 'All'
    if (_selectedName != 'All') {
      _filteredExpenses = _filteredExpenses
          .where((expense) => expense['NAME'] == _selectedName)
          .toList();
    }

    // Apply bayan no filter only if not 'All'
    if (_selectedBayanNo != 'All') {
      _filteredExpenses = _filteredExpenses
          .where((expense) => expense['BAYAN_NO'] == _selectedBayanNo)
          .toList();
    }

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      _filteredExpenses = _filteredExpenses.where((expense) {
        final bayanNo = expense['BAYAN_NO']?.toString().toLowerCase() ?? '';
        final category = expense['EXPENSE_CAT']?.toString().toLowerCase() ?? '';
        final name = expense['NAME']?.toString().toLowerCase() ?? '';
        final currency = expense['CURRENCY']?.toString().toLowerCase() ?? '';
        final remarks = expense['REMARKS']?.toString().toLowerCase() ?? '';

        return bayanNo.contains(_searchQuery.toLowerCase()) ||
            category.contains(_searchQuery.toLowerCase()) ||
            name.contains(_searchQuery.toLowerCase()) ||
            currency.contains(_searchQuery.toLowerCase()) ||
            remarks.contains(_searchQuery.toLowerCase());
      }).toList();
    }
  }

  void _sortExpenses(String column) {
    setState(() {
      if (_sortColumn == column) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = column;
        _sortAscending = true;
      }
      _fetchExpenses();
    });
  }

  Future<void> _selectDate(BuildContext context, bool isFromDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate:
          isFromDate ? _fromDate ?? DateTime.now() : _toDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isFromDate) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
        _fetchExpenses();
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _fromDate = null;
      _toDate = null;
      _selectedCategory = 'All';
      _selectedCurrency = 'All';
      _selectedName = 'All';
      _selectedBayanNo = 'All';
      _categoryController.text = 'All';
      _currencyController.text = 'All';
      _nameController.text = 'All';
      _bayanNoController.text = 'All';
      _searchQuery = '';
      _searchController.clear();

      // Reset selection indices
      _selectedIndexCategory = null;
      _selectedIndexCurrency = null;
      _selectedIndexName = null;
      _selectedIndexBayanNo = null;

      _fetchExpenses();
    });
  }

  // Delete expense function with modern dialog design
  Future<void> _deleteExpense(Map<String, dynamic> expense) async {
    final expenseId = expense['id']?.toString() ?? '';
    final bayanNo = expense['BAYAN_NO']?.toString() ?? '';
    final name = expense['NAME']?.toString() ?? '';
    final amount = expense['FINAL_AMOUNT']?.toString() ?? '';
    final date = expense['DATE'] != null
        ? DateFormat('dd MMM yyyy').format(DateTime.parse(expense['DATE']))
        : 'N/A';

    // Show confirmation dialog with modern design
    final TextEditingController confirmController = TextEditingController();
    bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(builder: (context, setState) {
          return Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(16),
              constraints: const BoxConstraints(maxWidth: 500),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child:
                            Icon(Icons.delete_outline, color: Colors.red[700]),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Delete Expense',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Expense details
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDetailRow('Bayan No:', bayanNo),
                        _buildDetailRow('Name:', name),
                        _buildDetailRow('Amount:', '﷼$amount'),
                        _buildDetailRow('Date:', date),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'This action cannot be undone. To confirm deletion, please enter the Bayan No below:',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 16),

                  // Confirmation input
                  TextField(
                    controller: confirmController,
                    decoration: InputDecoration(
                      labelText: 'Enter Bayan No',
                      labelStyle: TextStyle(fontSize: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.blue[700]!),
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {});
                    },
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 24),

                  // Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.grey[700],
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: confirmController.text == bayanNo
                            ? () => Navigator.of(context).pop(true)
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red[700],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
      },
    );

    if (confirmed == true) {
      try {
        final ipAddress = await getActiveInbound_IpAddress();
        final response = await http.post(
          Uri.parse('$ipAddress/delete_expense/'),
          body: {
            'id': expenseId,
          },
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Expense $bayanNo deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );

          // Remove the deleted item from the local list immediately
          setState(() {
            _expenses
                .removeWhere((item) => item['id']?.toString() == expenseId);
            _applyFilters(); // Reapply filters to update the displayed list
          });

          // Also refresh from server to ensure consistency
          _fetchExpenses();
        } else {
          throw Exception('Failed to delete expense: ${response.statusCode}');
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  // Edit expense function with modern dialog design
// Edit expense function with compact, professional design
  Future<void> _editExpense(Map<String, dynamic> expense) async {
    final expenseId = expense['id']?.toString() ?? '';

    final bayanNo = expense['BAYAN_NO']?.toString() ?? '';
    final TextEditingController nameController =
        TextEditingController(text: expense['NAME']?.toString() ?? '');
    final TextEditingController categoryController =
        TextEditingController(text: expense['EXPENSE_CAT']?.toString() ?? '');
    final TextEditingController currencyController =
        TextEditingController(text: expense['CURRENCY']?.toString() ?? '');
    final TextEditingController rateController = TextEditingController(
        text: expense['CONVERSION_RATE']?.toString() ?? '');
    final TextEditingController amountController =
        TextEditingController(text: expense['AMOUNT']?.toString() ?? '');
    final TextEditingController finalAmountController =
        TextEditingController(text: expense['FINAL_AMOUNT']?.toString() ?? '');
    final TextEditingController dateController = TextEditingController(
        text: expense['DATE'] != null
            ? DateFormat('yyyy-MM-dd').format(DateTime.parse(expense['DATE']))
            : '');
    final TextEditingController remarksController =
        TextEditingController(text: expense['REMARKS']?.toString() ?? '');

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          insetPadding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header with icon and title
                  Row(
                    children: [
                      Icon(Icons.edit, size: 18, color: Colors.blue[700]),
                      const SizedBox(width: 8),
                      Text(
                        'Edit Expense - Bayan No: $bayanNo',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Compact form in two columns
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      // Bayan No (read-only)
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: TextEditingController(text: bayanNo),
                          decoration: const InputDecoration(
                            labelText: 'Bayan No',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                          readOnly: true,
                        ),
                      ),

                      // Name
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: nameController,
                          decoration: const InputDecoration(
                            labelText: 'Name',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),

                      // Category
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: categoryController,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),

                      // Currency
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: currencyController,
                          decoration: const InputDecoration(
                            labelText: 'Currency',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),

                      // Conversion Rate
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: rateController,
                          decoration: const InputDecoration(
                            labelText: 'Rate',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                          keyboardType: TextInputType.number,
                        ),
                      ),

                      // Amount
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: TextEditingController(
                              text: '﷼${amountController.text}'),
                          decoration: const InputDecoration(
                            labelText: 'Amount',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                          keyboardType: TextInputType.number,
                        ),
                      ),

                      // Final Amount
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: TextEditingController(
                              text: '﷼${finalAmountController.text}'),
                          decoration: const InputDecoration(
                            labelText: 'Final Amount',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                          keyboardType: TextInputType.number,
                        ),
                      ),

                      // Date
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: dateController,
                          decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Remarks (full width)
                  TextFormField(
                    controller: remarksController,
                    decoration: const InputDecoration(
                      labelText: 'Remarks',
                      labelStyle: TextStyle(fontSize: 12),
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    style: const TextStyle(fontSize: 12),
                    maxLines: 2,
                  ),

                  const SizedBox(height: 16),

                  // Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.grey[700],
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          minimumSize: const Size(0, 0),
                        ),
                        child: const Text('Cancel',
                            style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          try {
                            final ipAddress =
                                await getActiveInbound_IpAddress();
                            final response = await http.post(
                              Uri.parse('$ipAddress/update_expense/'),
                              body: {
                                'id': expenseId, // Add ID to the request
                                'bayan_no': bayanNo,
                                'name': nameController.text,
                                'expense_cat': categoryController.text,
                                'currency': currencyController.text,
                                'conversion_rate': rateController.text,
                                'amount': amountController.text,
                                'final_amount': finalAmountController.text,
                                'date': dateController.text,
                                'remarks': remarksController.text,
                              },
                            );

                            if (response.statusCode == 200) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Expense $bayanNo updated successfully'),
                                  backgroundColor: Colors.green,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                              Navigator.of(context).pop();
                              _fetchExpenses(); // Refresh the list
                            } else {
                              throw Exception(
                                  'Failed to update expense: ${response.statusCode}');
                            }
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: ${e.toString()}'),
                                backgroundColor: Colors.red,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[700],
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          minimumSize: const Size(0, 0),
                          shape: const RoundedRectangleBorder(
                            // ✅ no radius
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                        child:
                            const Text('Save', style: TextStyle(fontSize: 13)),
                      )
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _categoryController.dispose();
    _currencyController.dispose();
    _nameController.dispose();
    _bayanNoController.dispose();
    _categoryFocus.dispose();
    _currencyFocus.dispose();
    _nameFocus.dispose();
    _bayanNoFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildCategoryDropdown() {
    return RawKeyboardListener(
      focusNode: FocusNode(),
      onKey: (RawKeyEvent event) {
        if (event is RawKeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            // Handle arrow down event
            int currentIndex = _categories.indexOf(_categoryController.text);
            if (currentIndex < _categories.length - 1) {
              setState(() {
                _selectedIndexCategory = currentIndex + 1;
                // Take only the customer number part before the colon
                _categoryController.text =
                    _categories[currentIndex + 1].split(':')[0];
                _filterEnabledCat = false;
              });
            }
          } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            // Handle arrow up event
            int currentIndex = _categories.indexOf(_categoryController.text);
            if (currentIndex > 0) {
              setState(() {
                _selectedIndexCategory = currentIndex - 1;
                // Take only the customer number part before the colon
                _categoryController.text =
                    _categories[currentIndex - 1].split(':')[0];
                _filterEnabledCat = false;
              });
            }
          }
        }
      },
      child: TypeAheadFormField<String>(
        textFieldConfiguration: TextFieldConfiguration(
          focusNode: _categoryFocus,
          controller: _categoryController,
          decoration: InputDecoration(
            labelText: 'Category',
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
            suffixIcon:
                Icon(Icons.keyboard_arrow_down, color: Colors.grey[600]),
          ),
          style: const TextStyle(fontSize: 12),
          onChanged: (text) {
            setState(() {
              _filterEnabledCat = true;
              _selectedCategory = text.isEmpty ? 'All' : text;
            });
          },
        ),
        suggestionsCallback: (pattern) {
          if (_filterEnabledCat && pattern.isNotEmpty) {
            return _categories.where(
                (item) => item.toLowerCase().contains(pattern.toLowerCase()));
          } else {
            return _categories;
          }
        },
        itemBuilder: (context, suggestion) {
          final index = _categories.indexOf(suggestion);

          return MouseRegion(
            onEnter: (_) => setState(() {
              _hoveredIndexCategory = index;
            }),
            onExit: (_) => setState(() {
              _hoveredIndexCategory = null;
            }),
            child: Container(
              color: _selectedIndexCategory == index
                  ? Colors.grey.withOpacity(0.3)
                  : _selectedIndexCategory == null &&
                          _categories.indexOf(_categoryController.text) == index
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
            _filterEnabledCat = false;
            _categoryController.text = suggestion;
            _selectedCategory = suggestion;
            _selectedIndexCategory = _categories.indexOf(suggestion);
          });
          FocusScope.of(context).requestFocus(_currencyFocus);
          _fetchExpenses();
        },
        noItemsFoundBuilder: (context) => const Padding(
          padding: EdgeInsets.all(12.0),
          child: Text('No Items Found', style: TextStyle(fontSize: 14)),
        ),
      ),
    );
  }

  Widget _buildNameDropdown() {
    return RawKeyboardListener(
      focusNode: FocusNode(),
      onKey: (RawKeyEvent event) {
        if (event is RawKeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            // Handle arrow down event
            int currentIndex = _names.indexOf(_nameController.text);
            if (currentIndex < _names.length - 1) {
              setState(() {
                _selectedIndexName = currentIndex + 1;
                // Take only the customer number part before the colon
                _nameController.text = _names[currentIndex + 1].split(':')[0];
                _filterEnabledCateName = false;
              });
            }
          } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            // Handle arrow up event
            int currentIndex = _names.indexOf(_nameController.text);
            if (currentIndex > 0) {
              setState(() {
                _selectedIndexName = currentIndex - 1;
                // Take only the customer number part before the colon
                _nameController.text = _names[currentIndex - 1].split(':')[0];
                _filterEnabledCateName = false;
              });
            }
          }
        }
      },
      child: TypeAheadFormField<String>(
        textFieldConfiguration: TextFieldConfiguration(
          focusNode: _nameFocus,
          controller: _nameController,
          decoration: InputDecoration(
            labelText: 'Name',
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
            suffixIcon:
                Icon(Icons.keyboard_arrow_down, color: Colors.grey[600]),
          ),
          style: const TextStyle(fontSize: 12),
          onChanged: (text) {
            setState(() {
              _filterEnabledCateName = true;
              _selectedName = text.isEmpty ? 'All' : text;
            });
          },
        ),
        suggestionsCallback: (pattern) {
          if (_filterEnabledCateName && pattern.isNotEmpty) {
            return _names.where(
                (item) => item.toLowerCase().contains(pattern.toLowerCase()));
          } else {
            return _names;
          }
        },
        itemBuilder: (context, suggestion) {
          final index = _names.indexOf(suggestion);

          return MouseRegion(
            onEnter: (_) => setState(() {
              _hoveredIndexName = index;
            }),
            onExit: (_) => setState(() {
              _hoveredIndexName = null;
            }),
            child: Container(
              color: _selectedIndexName == index
                  ? Colors.grey.withOpacity(0.3)
                  : _selectedIndexName == null &&
                          _names.indexOf(_nameController.text) == index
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
            _filterEnabledCateName = false;
            _nameController.text = suggestion;
            _selectedName = suggestion;
            _selectedIndexName = _names.indexOf(suggestion);
          });
          FocusScope.of(context).requestFocus(_bayanNoFocus);
          _fetchExpenses();
        },
        noItemsFoundBuilder: (context) => const Padding(
          padding: EdgeInsets.all(12.0),
          child: Text('No Items Found', style: TextStyle(fontSize: 14)),
        ),
      ),
    );
  }

  Widget _buildBayanNoDropdown() {
    return RawKeyboardListener(
      focusNode: FocusNode(),
      onKey: (RawKeyEvent event) {
        if (event is RawKeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            // Handle arrow down event
            int currentIndex = _bayanNos.indexOf(_bayanNoController.text);
            if (currentIndex < _bayanNos.length - 1) {
              setState(() {
                _selectedIndexBayanNo = currentIndex + 1;
                // Take only the customer number part before the colon
                _bayanNoController.text =
                    _bayanNos[currentIndex + 1].split(':')[0];
                _filterEnabledBayanNo = false;
              });
            }
          } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            // Handle arrow up event
            int currentIndex = _bayanNos.indexOf(_bayanNoController.text);
            if (currentIndex > 0) {
              setState(() {
                _selectedIndexBayanNo = currentIndex - 1;
                // Take only the customer number part before the colon
                _bayanNoController.text =
                    _bayanNos[currentIndex - 1].split(':')[0];
                _filterEnabledBayanNo = false;
              });
            }
          }
        }
      },
      child: TypeAheadFormField<String>(
        textFieldConfiguration: TextFieldConfiguration(
          focusNode: _bayanNoFocus,
          controller: _bayanNoController,
          decoration: InputDecoration(
            labelText: 'Bayan No',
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
            suffixIcon:
                Icon(Icons.keyboard_arrow_down, color: Colors.grey[600]),
          ),
          style: const TextStyle(fontSize: 12),
          onChanged: (text) {
            setState(() {
              _filterEnabledBayanNo = true;
              _selectedBayanNo = text.isEmpty ? 'All' : text;
            });
          },
        ),
        suggestionsCallback: (pattern) {
          if (_filterEnabledBayanNo && pattern.isNotEmpty) {
            return _bayanNos.where(
                (item) => item.toLowerCase().contains(pattern.toLowerCase()));
          } else {
            return _bayanNos;
          }
        },
        itemBuilder: (context, suggestion) {
          final index = _bayanNos.indexOf(suggestion);

          return MouseRegion(
            onEnter: (_) => setState(() {
              _hoveredIndexBayanNo = index;
            }),
            onExit: (_) => setState(() {
              _hoveredIndexBayanNo = null;
            }),
            child: Container(
              color: _selectedIndexBayanNo == index
                  ? Colors.grey.withOpacity(0.3)
                  : _selectedIndexBayanNo == null &&
                          _bayanNos.indexOf(_bayanNoController.text) == index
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
            _filterEnabledBayanNo = false;
            _bayanNoController.text = suggestion;
            _selectedBayanNo = suggestion;
            _selectedIndexBayanNo = _bayanNos.indexOf(suggestion);
          });
          _fetchExpenses();
        },
        noItemsFoundBuilder: (context) => const Padding(
          padding: EdgeInsets.all(12.0),
          child: Text('No Items Found', style: TextStyle(fontSize: 14)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDarkMode = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.analytics, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Expense Report',
                style: TextStyle(
                  fontSize: Responsive.isMobile(context) ? 13 : 16,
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
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchExpenses,
            tooltip: 'Refresh',
          ),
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
      body: Column(
        children: [
          // Compact Filters Section (always visible)
          _buildCompactFiltersSection(theme, colorScheme),

          // Search and Summary Section
          _buildHeaderSection(theme, colorScheme),

          // Table Header
          if (!_isLoading && _filteredExpenses.isNotEmpty)
            _buildTableHeader(theme),

          // Expense Table
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredExpenses.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long,
                                size: 48,
                                color: colorScheme.onSurface.withOpacity(0.3)),
                            const SizedBox(height: 16),
                            Text(
                              'No expenses found',
                              style: TextStyle(
                                color: colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                            if (_fromDate != null ||
                                _toDate != null ||
                                _selectedCategory != 'All' ||
                                _selectedCurrency != 'All' ||
                                _selectedName != 'All' ||
                                _selectedBayanNo != 'All')
                              TextButton(
                                onPressed: _clearFilters,
                                child: const Text('Clear Filters'),
                              ),
                          ],
                        ),
                      )
                    : _buildExpenseTable(theme, isDarkMode),
          ),

          // Pagination and Loading
          _buildFooterSection(colorScheme),
        ],
      ),
    );
  }

  Widget _buildCompactFiltersSection(ThemeData theme, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: colorScheme.outline.withOpacity(0.5),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // Date Filters
          Expanded(
            flex: 2,
            child: Row(
              children: [
                const Text('Date:',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, true),
                    child: Container(
                      height: 35,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, size: 14),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _fromDate != null
                                  ? DateFormat('dd-MMM').format(_fromDate!)
                                  : 'From',
                              style: const TextStyle(fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: () => _selectDate(context, false),
                    child: Container(
                      height: 35,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today, size: 14),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _toDate != null
                                  ? DateFormat('dd-MMM').format(_toDate!)
                                  : 'To',
                              style: const TextStyle(fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Category Filter
          Expanded(
            flex: 1,
            child: _buildCategoryDropdown(),
          ),

          const SizedBox(width: 8),

          // Name Filter
          Expanded(
            flex: 1,
            child: _buildNameDropdown(),
          ),

          const SizedBox(width: 8),

          // Bayan No Filter
          Expanded(
            flex: 1,
            child: _buildBayanNoDropdown(),
          ),

          const SizedBox(width: 8),

          // Clear Filters Button
          IconButton(
            icon: const Icon(Icons.clear, size: 18),
            onPressed: _clearFilters,
            tooltip: 'Clear All Filters',
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderSection(ThemeData theme, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: colorScheme.outline.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // Search Bar
          // Summary Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSummaryChip(
                icon: Icons.list_alt,
                value: '${_filteredExpenses.length}/$_totalItems',
                label: 'Records',
                color: Colors.blue,
                theme: theme,
              ),
              _buildSummaryChip(
                icon: Icons.currency_rupee,
                value: _currencyFormat.format(_calculateTotal()),
                label: 'Total Amount',
                color: Colors.green,
                theme: theme,
              ),
              _buildSummaryChip(
                icon: Icons.category,
                value: _selectedCategory == 'All' ? 'All' : _selectedCategory,
                label: 'Category',
                color: Colors.purple,
                theme: theme,
              ),
              _buildSummaryChip(
                icon: Icons.confirmation_number,
                value: _selectedBayanNo == 'All' ? 'All' : _selectedBayanNo,
                label: 'Bayan No',
                color: Colors.orange,
                theme: theme,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryChip({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(width: 2),
          Text('-'),
          const SizedBox(width: 2),
          Text(
            value.length > 12 ? '${value.substring(0, 10)}...' : value,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterSection(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: colorScheme.outline.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Showing ${_filteredExpenses.length} of $_totalItems records',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.chevron_left,
                    color: _currentPage > 1
                        ? colorScheme.primary
                        : colorScheme.onSurface.withOpacity(0.3)),
                onPressed: _currentPage > 1
                    ? () {
                        setState(() => _currentPage--);
                        _fetchExpenses();
                      }
                    : null,
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Page $_currentPage of $_totalPages',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.chevron_right,
                    color: _currentPage < _totalPages
                        ? colorScheme.primary
                        : colorScheme.onSurface.withOpacity(0.3)),
                onPressed: _currentPage < _totalPages
                    ? () {
                        setState(() => _currentPage++);
                        _fetchExpenses();
                      }
                    : null,
                iconSize: 20,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  double _calculateTotal() {
    return _filteredExpenses.fold(
        0.0, (sum, expense) => sum + (expense['FINAL_AMOUNT'] ?? 0.0));
  }

  Widget _buildTableHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: buttonColor,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          _buildSortableHeader('BAYAN_NO', 'Bayan No', 2, theme),
          _buildSortableHeader('NAME', 'Name', 2, theme),
          _buildSortableHeader('EXPENSE_CAT', 'Category', 2, theme),
          _buildSortableHeader('CURRENCY', 'Currency', 1, theme),
          _buildSortableHeader('CONVERSION_RATE', 'Rate', 1, theme),
          _buildSortableHeader('AMOUNT', 'Amount', 1, theme),
          _buildSortableHeader('FINAL_AMOUNT', 'Final Amount', 1, theme),
          _buildSortableHeader('DATE', 'Date', 2, theme),
          const Expanded(
            flex: 1,
            child: Text(
              'Actions',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.white,
              ),
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSortableHeader(
      String column, String title, int flex, ThemeData theme) {
    final isSorted = _sortColumn == column;

    return Expanded(
      flex: flex,
      child: InkWell(
        onTap: () => _sortExpenses(column),
        child: Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.white,
              ),
              textAlign: TextAlign.left,
            ),
            if (isSorted)
              Icon(
                _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                size: 14,
                color: Colors.white,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseTable(ThemeData theme, bool isDarkMode) {
    return Scrollbar(
      controller: _scrollController,
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _filteredExpenses.length + (_isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= _filteredExpenses.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.primaryColor,
                  ),
                ),
              ),
            );
          }

          final expense = _filteredExpenses[index];
          final date = expense['DATE'] != null
              ? DateFormat('dd-MMM-yyyy')
                  .format(DateTime.parse(expense['DATE']))
              : 'N/A';

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
            decoration: BoxDecoration(
              color: index.isEven
                  ? theme.colorScheme.surfaceVariant.withOpacity(0.3)
                  : theme.colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outline.withOpacity(0.1),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    expense['BAYAN_NO']?.toString() ?? 'N/A',
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    expense['NAME']?.toString() ?? 'N/A',
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color:
                          _getCategoryColor(expense['EXPENSE_CAT']?.toString()),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      expense['EXPENSE_CAT']?.toString() ?? 'N/A',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDarkMode ? Colors.black : Colors.black87,
                      ),
                      textAlign: TextAlign.left,
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    expense['CURRENCY']?.toString() ?? 'N/A',
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    expense['CONVERSION_RATE']?.toString() ?? 'N/A',
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    _currencyFormat.format(expense['AMOUNT'] ?? 0.0),
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    _currencyFormat.format(expense['FINAL_AMOUNT'] ?? 0.0),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryColor,
                    ),
                    textAlign: TextAlign.left,
                  ),
                ),
                SizedBox(
                  width: 10,
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    date,
                    style: const TextStyle(fontSize: 11),
                    textAlign: TextAlign.left,
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit, size: 18, color: Colors.blue),
                        onPressed: () => _editExpense(expense),
                        tooltip: 'Edit',
                      ),
                      IconButton(
                        icon: Icon(Icons.delete, size: 18, color: Colors.red),
                        onPressed: () => _deleteExpense(expense),
                        tooltip: 'Delete',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Color _getCategoryColor(String? category) {
    if (category == null) return Colors.grey.shade100;

    final categoryColors = {
      'Transport': Colors.blue.shade100,
      'Food': Colors.green.shade100,
      'Lodging': Colors.purple.shade100,
      'Materials': Colors.red.shade100,
      'Services': Colors.teal.shade100,
    };

    return categoryColors[category] ?? Colors.orange.shade100;
  }
}

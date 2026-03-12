import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:http/http.dart' as http;

class ExpenseSetting extends StatefulWidget {
  final String topbarname;
  final String selectedaddrole;

  const ExpenseSetting({
    required this.topbarname,
    required this.selectedaddrole,
  });

  @override
  State<ExpenseSetting> createState() => _ExpenseSettingState();
}

class _ExpenseSettingState extends State<ExpenseSetting> {
  final _categoryFormKey = GlobalKey<FormState>();
  final _nameFormKey = GlobalKey<FormState>();
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _expenseNames = [];
  int? _selectedCategoryId;
  bool _isLoading = true;
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _fetchExpenseNames() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/expense-names/'),
      );

      print('GET /expense-names/ status: ${response.statusCode}');
      print('Response body: ${response.body}'); // Add this for debugging

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('Expense names parsed: $responseData'); // Add this

        setState(() {
          _expenseNames = List<Map<String, dynamic>>.from(responseData);
        });
      } else {
        print('Failed to fetch expense names: ${response.statusCode}');
        print('Response body: ${response.body}');
      }
    } catch (e) {
      print('Error fetching expense names: $e');
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    await _fetchCategories(); // Load categories first
    await _fetchExpenseNames(); // Then load expense names
    setState(() => _isLoading = false);
  }

  Future<void> _fetchCategories() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/expense-categories/'),
      );

      if (response.statusCode == 200) {
        setState(() {
          _categories =
              List<Map<String, dynamic>>.from(json.decode(response.body));
          if (_categories.isNotEmpty && _selectedCategoryId == null) {
            _selectedCategoryId = _categories[0]['ID'];
          }
        });
      }
    } catch (e) {
      print('Error fetching categories: $e');
    }
  }

  Future<void> _addCategory() async {
    if (_categoryFormKey.currentState!.validate()) {
      try {
        final ipAddress = await getActiveInbound_IpAddress();
        final response = await http.post(
          Uri.parse('$ipAddress/expense-categories/'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'EXPENSE_CAT': _categoryController.text}),
        );

        if (response.statusCode == 201) {
          _categoryController.clear();
          _fetchCategories();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✓ Category added successfully'),
              backgroundColor: Color(0xFF2E7D32),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          );
        }
      } catch (e) {
        print('Error adding category: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding category'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    }
  }

  Future<void> _addExpenseName() async {
    if (_nameFormKey.currentState!.validate() && _selectedCategoryId != null) {
      try {
        final ipAddress = await getActiveInbound_IpAddress();

        // Get the selected category name instead of ID
        final selectedCategory = _categories.firstWhere(
          (cat) => cat['ID'] == _selectedCategoryId,
          orElse: () => {},
        );

        if (selectedCategory.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Selected category not found'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        final String categoryName = selectedCategory['EXPENSE_CAT'];

        final response = await http.post(
          Uri.parse('$ipAddress/expense-names/'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'EXPENSE_CAT': categoryName, // Send the category NAME, not ID
            'NAME': _nameController.text,
          }),
        );

        if (response.statusCode == 201) {
          _nameController.clear();
          _categoryDropdownController.clear();
          _selectedCategoryId = null;
          _fetchExpenseNames();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✓ Expense name added successfully'),
              backgroundColor: Color(0xFF2E7D32),
            ),
          );
        } else {
          final errorResponse = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${errorResponse['error']}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        print('Error adding expense name: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Network error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } else if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select a category'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _deleteCategory(int id, String name) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.delete(
        Uri.parse('$ipAddress/expense-categories/$id/'),
      );

      if (response.statusCode == 200) {
        _fetchCategories();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ "$name" deleted successfully'),
            backgroundColor: Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    } catch (e) {
      print('Error deleting category: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting category'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );
    }
  }

  Future<void> _deleteExpenseName(int id, String name) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.delete(
        Uri.parse('$ipAddress/expense-names/$id/'),
      );

      if (response.statusCode == 200) {
        _fetchExpenseNames();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ "$name" deleted successfully'),
            backgroundColor: Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    } catch (e) {
      print('Error deleting expense name: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting expense name'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF5F7FA),
      appBar: AppBar(
        title: SingleChildScrollView(
          // Make title scrollable
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.money, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Add Expense Details',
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
                              saveloginrole ?? 'Loading...',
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
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF344955)),
              ),
            )
          : Column(
              children: [
                // Header with Tabs
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        _buildTabButton(0, 'Categories', Icons.category),
                        SizedBox(width: 12),
                        _buildTabButton(1, 'Expense Names', Icons.list_alt),
                      ],
                    ),
                  ),
                ),

                // Content based on selected tab
                Expanded(
                  child: _currentTabIndex == 0
                      ? _buildCategoriesTab()
                      : _buildExpenseNamesTab(),
                ),
              ],
            ),
    );
  }

  Widget _buildTabButton(int index, String title, IconData icon) {
    final isSelected = _currentTabIndex == index;
    return Expanded(
      child: Material(
        color: isSelected ? buttonColor : Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () {
            setState(() {
              _currentTabIndex = index;
            });
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isSelected ? Colors.white : Color(0xFF344955),
                ),
                SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : Color(0xFF344955),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoriesTab() {
    return Column(
      children: [
        // Add Category Card
        Padding(
          padding: EdgeInsets.all(16),
          child: Material(
            elevation: 2,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              padding: EdgeInsets.all(16),
              child: Form(
                key: _categoryFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.add_circle_outline,
                            size: 18, color: Color(0xFF344955)),
                        SizedBox(width: 8),
                        Text(
                          'Add New Category',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF344955),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 180, // Fixed width
                          height: 35, // Taller height
                          child: TextFormField(
                            controller: _categoryController,
                            style: TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Enter category name',
                              hintStyle: TextStyle(fontSize: 13),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              border: OutlineInputBorder(
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                                borderRadius: BorderRadius.circular(0),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide:
                                    BorderSide(color: Color(0xFF344955)),
                                borderRadius: BorderRadius.circular(0),
                              ),
                              isDense: true,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Required';
                              }
                              return null;
                            },
                          ),
                        ),
                        SizedBox(width: 10),
                        Container(
                          height: 30, // Match textbox height
                          child: ElevatedButton(
                            onPressed: _addCategory,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: buttonColor,
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(0),
                              ),
                            ),
                            child: Text('Add',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Categories List Header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(
                'Existing Categories',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Color(0xFF344955).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_categories.length}',
                  style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF344955),
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 8),

        // Categories List
        Expanded(
          child: _categories.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.category_outlined,
                          size: 48, color: Colors.grey[400]),
                      SizedBox(height: 12),
                      Text(
                        'No categories yet',
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Add your first category to get started',
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    return Container(
                      margin: EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 2,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: ListTile(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(0xFF344955).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF344955),
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          category['EXPENSE_CAT'] ??
                              'Unknown', // Fixed display issue
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline,
                              size: 20, color: Colors.grey[600]),
                          onPressed: () {
                            _showDeleteDialog(
                                context,
                                'Delete Category',
                                'Are you sure you want to delete "${category['EXPENSE_CAT']}"?',
                                () => _deleteCategory(
                                    category['ID'], category['EXPENSE_CAT']));
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  FocusNode nameFocus = FocusNode();
  Widget _buildExpenseNamesTab() {
    return Column(
      children: [
        // Add Expense Name Card
        Padding(
          padding: EdgeInsets.all(16),
          child: Material(
            elevation: 2,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              padding: EdgeInsets.all(16),
              child: Form(
                key: _nameFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.add_circle_outline,
                            size: 18, color: Color(0xFF344955)),
                        SizedBox(width: 8),
                        Text(
                          'Add New Expense Name',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF344955),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),

                    // Input fields row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Category Dropdown
                        CategoryDropdown(),
                        SizedBox(width: 12),

                        // Expense Name TextField
                        Container(
                          width: 180, // Fixed width
                          height: 35, // Taller height
                          child: TextFormField(
                            controller: _nameController,
                            focusNode: nameFocus,
                            style: TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Enter expense name',
                              hintStyle: TextStyle(fontSize: 13),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              border: OutlineInputBorder(
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                                borderRadius: BorderRadius.circular(0),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide:
                                    BorderSide(color: Color(0xFF344955)),
                                borderRadius: BorderRadius.circular(0),
                              ),
                              isDense: true,
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Required';
                              }
                              return null;
                            },
                          ),
                        ),
                        SizedBox(width: 12),

                        // Add Button
                        Container(
                          height: 30, // Match textbox height
                          child: ElevatedButton(
                            onPressed: _addExpenseName,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: buttonColor,
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(0),
                              ),
                            ),
                            child: Text('Add',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Expense Names List Header
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(
                'Existing Expense Names',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Color(0xFF344955).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_expenseNames.length}',
                  style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF344955),
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 8),

        // Expense Names List
        Expanded(
          child: _expenseNames.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_isLoading)
                        CircularProgressIndicator(
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Color(0xFF344955)),
                        )
                      else
                        Column(
                          children: [
                            Icon(Icons.list_alt_outlined,
                                size: 48, color: Colors.grey[400]),
                            SizedBox(height: 12),
                            Text(
                              'No expense names found',
                              style: TextStyle(
                                  color: Colors.grey[600], fontSize: 14),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Check your API connection or add new expense names',
                              style: TextStyle(
                                  color: Colors.grey[500], fontSize: 12),
                            ),
                          ],
                        ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _expenseNames.length,
                  itemBuilder: (context, index) {
                    final expenseName = _expenseNames[index];
                    return Container(
                      margin: EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 2,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: ListTile(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(0xFF5C9DDE).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF5C9DDE),
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          expenseName['NAME'] ?? 'Unknown',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          // Use CATEGORY_NAME if available, otherwise fall back to the function
                          'Category: ${expenseName['CATEGORY_NAME'] ?? _getCategoryName(expenseName['EXPENSE_CAT'])}',
                          style:
                              TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline,
                              size: 20, color: Colors.grey[600]),
                          onPressed: () {
                            _showDeleteDialog(
                                context,
                                'Delete Expense Name',
                                'Are you sure you want to delete "${expenseName['NAME']}"?',
                                () => _deleteExpenseName(
                                    expenseName['ID'], expenseName['NAME']));
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  int? _selectedIndexCategory;
  bool _filterEnabledCategory = true;
  int? _hoveredIndexCategory;
  TextEditingController _categoryDropdownController = TextEditingController();

  Widget CategoryDropdown() {
    return Container(
      width: 180,
      height: 35,
      child: TypeAheadFormField<Map<String, dynamic>>(
        textFieldConfiguration: TextFieldConfiguration(
          controller: _categoryDropdownController, // Use the new controller
          style: TextStyle(fontSize: 11),
          onSubmitted: (value) {
            setState(() {
              final match = _categories.firstWhere(
                (item) => item['EXPENSE_CAT'] == value,
                orElse: () => {},
              );
              if (match.isNotEmpty) {
                _selectedCategoryId = match['ID'];
                _categoryDropdownController.text = match['EXPENSE_CAT'];
                FocusScope.of(context).requestFocus(nameFocus);
              }
            });
          },
          decoration: InputDecoration(
            hintText: 'Select category',
            hintStyle: TextStyle(fontSize: 13),
            suffixIcon: Icon(Icons.keyboard_arrow_down, size: 18),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(0),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF344955)),
              borderRadius: BorderRadius.circular(0),
            ),
            isDense: true,
          ),
          onChanged: (text) {
            setState(() {
              _filterEnabledCategory = true;
            });
          },
        ),
        suggestionsCallback: (pattern) {
          if (_filterEnabledCategory && pattern.isNotEmpty) {
            return _categories.where((item) => item['EXPENSE_CAT']
                .toLowerCase()
                .contains(pattern.toLowerCase()));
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
                          _categories.indexWhere((item) =>
                                  item['EXPENSE_CAT'] ==
                                  _categoryDropdownController.text) ==
                              index
                      ? Colors.grey.withOpacity(0.1)
                      : Colors.transparent,
              height: 28,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 10),
                title: Text(
                  suggestion['EXPENSE_CAT'] ?? 'Unknown',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ),
          );
        },
        onSuggestionSelected: (suggestion) {
          setState(() {
            _selectedCategoryId = suggestion['ID'];
            _categoryDropdownController.text = suggestion['EXPENSE_CAT'];
            _filterEnabledCategory = false;
            FocusScope.of(context).requestFocus(nameFocus);
          });
        },
        noItemsFoundBuilder: (context) => Padding(
          padding: EdgeInsets.all(8.0),
          child: Text('No Categories Found!!!', style: TextStyle(fontSize: 11)),
        ),
        suggestionsBoxDecoration: SuggestionsBoxDecoration(
          constraints: BoxConstraints(maxHeight: 150),
          elevation: 4,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, String title, String content,
      VoidCallback onConfirm) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF344955),
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  content,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14),
                ),
                SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('Cancel',
                          style: TextStyle(color: Colors.grey[700])),
                    ),
                    SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        onConfirm();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFFD32F2F),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      child:
                          Text('Delete', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _getCategoryName(int categoryId) {
    try {
      final category = _categories.firstWhere(
        (cat) => cat['ID'] == categoryId,
        orElse: () => {'EXPENSE_CAT': 'Unknown'},
      );
      return category['EXPENSE_CAT'] ?? 'Unknown'; // Fixed display issue
    } catch (e) {
      return 'Unknown';
    }
  }

  @override
  void dispose() {
    _categoryController.dispose();
    _categoryDropdownController.dispose(); // Dispose the new controller
    _nameController.dispose();
    super.dispose();
  }
}

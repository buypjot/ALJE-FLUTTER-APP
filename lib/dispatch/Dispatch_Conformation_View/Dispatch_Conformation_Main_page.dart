import 'dart:convert';

import 'package:aljeflutterapp/Database/IpAddress.dart';

import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../Pending_Scan_upload.dart';

class DispatchConfirmation_mainpage extends StatefulWidget {
  const DispatchConfirmation_mainpage({super.key});

  @override
  State<DispatchConfirmation_mainpage> createState() =>
      _DispatchConfirmation_mainpageState();
}

class _DispatchConfirmation_mainpageState
    extends State<DispatchConfirmation_mainpage> {
  TextEditingController _searchController = TextEditingController();
  bool _isLoadingData = false;
  bool _isSearching = false;

  Map<String, dynamic>? headerData;
  List<dynamic> itemsData = [];

  // State for table interactions
  Map<int, TextEditingController> _qtyControllers = {};
  bool _isAllConfirmed = false;

  List<bool> accessControl = [];
  String? saveloginname = '';
  String? saveloginrole = '';
  String? salesloginno = '';

  // List View State
  bool _showListView = true;
  List<dynamic> _masterList = []; // Stores all fetched data for local filtering
  List<dynamic> _unconfirmedList = [];
  int _totalRecords = 0;
  int _currentPage = 1;
  int _rowsPerPage = 10;
  bool _isLoadingList = false;

  // Filters
  TextEditingController _listSearchController = TextEditingController();
  DateTime? _fromDate;
  DateTime? _toDate;

  // Scroll Controllers
  final ScrollController _listHorizontalController = ScrollController();
  final ScrollController _detailHorizontalController = ScrollController();

  @override
  void initState() {
    super.initState();
    fetchAccessControl();
    _loadSalesmanName();
    _fetchUnconfirmedList();
    postLogData("Dispatch Confirm", "Opened");
  }

  @override
  void dispose() {
    postLogData("Dispatch Confirm", "Closed");
    _searchController.dispose();
    for (var controller in _qtyControllers.values) {
      controller.dispose();
    }
    _listHorizontalController.dispose();
    _detailHorizontalController.dispose();
    super.dispose();
  }

  Future<void> fetchAccessControl() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? salesloginnoStr = prefs.getString('salesloginno');
    final String uniqueId = salesloginnoStr.toString();
    final IpAddress = await getActiveIpAddress();

    String apiUrl = '$IpAddress/User_member_details/';
    bool userFound = false;

    try {
      while (apiUrl.isNotEmpty) {
        final response = await http.get(Uri.parse(apiUrl));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          var user = (data['results'] as List<dynamic>).firstWhere(
            (u) => u['EMPLOYEE_ID'] == uniqueId,
            orElse: () => null,
          );

          if (user != null) {
            userFound = true;
            var accessControlMap = user['acess_control'];
            if (accessControlMap != null && accessControlMap is Map) {
              List<bool> accessControlList = [];
              for (var value in accessControlMap.values) {
                accessControlList
                    .add(value is bool ? value : value.toString() == 'true');
              }
              setState(() {
                accessControl = accessControlList;
              });
            }
            return;
          }
          apiUrl = data['next'] ?? '';
        } else {
          return;
        }
      }
    } catch (error) {
      print('Error: $error');
    }
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
      saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Salesman';
      salesloginno = prefs.getString('salesloginno') ?? '';
      _isLoadingData = false;
    });
  }

  // --- List View Methods ---

  Future<void> _fetchUnconfirmedList({int page = 1}) async {
    setState(() {
      _isLoadingList = true;
      _currentPage = page;
    });

    try {
      final IpAddress = await getActiveIpAddress();
      // Fetch ALL data by setting a high rows_per_page
      // Client-side pagination request
      String url = '$IpAddress/Get_Dispatch_unconfirmed/';
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _masterList = data['results'] ?? [];
          _filterDispatches(); // Apply local filter immediately
        });
      } else {
        print("List Fetch Error: ${response.statusCode}");
      }
    } catch (e) {
      print("List Fetch Exception: $e");
    } finally {
      setState(() {
        _isLoadingList = false;
      });
    }
  }

  void _openDetailView(String dispatchId) {
    setState(() {
      _showListView = false;
      _searchController.text = dispatchId;
    });
    // Trigger fetch immediately
    _fetchDispatchDetails();
  }

  void _backToListView() {
    setState(() {
      _showListView = true;
      _clearSearch(); // Reset detail view state
    });
    _fetchUnconfirmedList(page: _currentPage); // Refresh list
  }

  Future<void> _selectDate(BuildContext context, bool isFrom) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
      // _fetchUnconfirmedList(page: 1); // Removed to wait for search button
    }
  }

  Future<void> _fetchDispatchDetails() async {
    if (_searchController.text.isEmpty) return;

    setState(() {
      _isSearching = true;
      headerData = null;
      itemsData = [];
      _isAllConfirmed = false;
      _qtyControllers.clear();
    });

    try {
      final IpAddress = await getActiveIpAddress();
      final dispatchId = _searchController.text.trim();
      final url = '$IpAddress/dispatch-item-details/?dispatch_id=$dispatchId';

      print("Fetching: $url");
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data is Map &&
            data.containsKey('message') &&
            data['message'] == "This dispatch is already confirmed") {
          _showProfessionalWarningDialog(
              "Access Denied", "This dispatch is already confirmed.");
          return;
        }

        setState(() {
          headerData = data['header'];
          itemsData = data['items'] ?? [];

          // Auto-confirm logic
          _isAllConfirmed = true;
          _qtyControllers.clear();
          for (int i = 0; i < itemsData.length; i++) {
            _qtyControllers[i] = TextEditingController(
                text: itemsData[i]['TOTAL_ITEM_QTY']?.toString() ?? '');
          }
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Error: ${response.statusCode} - ${response.reasonPhrase}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exception: $e')),
      );
    } finally {
      setState(() {
        _isSearching = false;
      });
    }
  }

  void _filterDispatches() {
    final query = _listSearchController.text.trim().toLowerCase();

    setState(() {
      _unconfirmedList = _masterList.where((item) {
        // 1. Text Filter
        final dispatchId = item['DISPATCH_ID']?.toString().toLowerCase() ?? '';
        bool matchesText = query.isEmpty || dispatchId.contains(query);

        // 2. Date Filter
        bool matchesDate = true;
        if (_fromDate != null || _toDate != null) {
          try {
            if (item['DATE'] != null) {
              final itemDate = DateTime.parse(item['DATE']);
              // Normalize to clear time part for comparison
              final itemDateOnly =
                  DateTime(itemDate.year, itemDate.month, itemDate.day);

              if (_fromDate != null) {
                final fromDateOnly =
                    DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day);
                if (itemDateOnly.isBefore(fromDateOnly)) {
                  matchesDate = false;
                }
              }

              if (matchesDate && _toDate != null) {
                final toDateOnly =
                    DateTime(_toDate!.year, _toDate!.month, _toDate!.day);
                if (itemDateOnly.isAfter(toDateOnly)) {
                  matchesDate = false;
                }
              }
            } else {
              matchesDate = false; // No date in item, but filter is active
            }
          } catch (e) {
            print("Date Parse Error: $e");
            matchesDate = false;
          }
        }

        return matchesText && matchesDate;
      }).toList();

      _totalRecords = _unconfirmedList.length;
      _currentPage = 1;
    });
  }

  void _clearSearch() {
    setState(() {
      _searchController.clear();
      headerData = null;
      itemsData = [];
      _isAllConfirmed = false;
      for (var controller in _qtyControllers.values) {
        controller.dispose();
      }
      _qtyControllers.clear();
    });
  }

  void _toggleAllSelection(bool? value) {
    setState(() {
      _isAllConfirmed = value ?? false;
      for (int i = 0; i < itemsData.length; i++) {
        if (!_qtyControllers.containsKey(i)) {
          _qtyControllers[i] = TextEditingController();
        }

        if (_isAllConfirmed) {
          _qtyControllers[i]!.text =
              itemsData[i]['TOTAL_ITEM_QTY']?.toString() ?? '';
        } else {
          _qtyControllers[i]!.clear();
        }
      }
    });
  }

  void _validateQuantity(int index, String value) {
    final item = itemsData[index];
    final totalQty = num.tryParse(item['TOTAL_ITEM_QTY'].toString()) ?? 0;
    final enteredQty = num.tryParse(value);

    if (enteredQty != null && enteredQty > totalQty) {
      // Show warning dialog
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 8),
              Text("Invalid Quantity"),
            ],
          ),
          content: Text(
              "Entered quantity ($enteredQty) cannot exceed Total Qty ($totalQty)."),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Reset to total qty on OK
                setState(() {
                  _qtyControllers[index]!.text = totalQty.toString();
                  // Move cursor to end
                  _qtyControllers[index]!.selection =
                      TextSelection.fromPosition(TextPosition(
                          offset: _qtyControllers[index]!.text.length));
                });
              },
              child: Text("OK"),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildHeaderDetail(String label, String? value) {
    return Container(
      width: 140, // Reduced from 200
      padding: const EdgeInsets.symmetric(
          vertical: 4.0, horizontal: 4.0), // Reduced padding
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10, // Reduced font size
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
              letterSpacing: 0.5,
            ),
          ),
          SizedBox(height: 2),
          Text(
            value!.isEmpty ? "-" : value,
            style: TextStyle(
              fontSize: 13, // Reduced font size
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: SizedBox(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height,
        child: Column(
          children: [
            // Top Bar
            if (Responsive.isDesktop(context))
              Padding(
                padding: const EdgeInsets.only(left: 5.0, right: 5.0, top: 5),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(
                      color: Colors.grey[400]!,
                      width: 1.0,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            SizedBox(width: 15),
                            if (!_showListView)
                              Padding(
                                padding: const EdgeInsets.only(right: 12.0),
                                child: IconButton(
                                  icon: Icon(Icons.arrow_back,
                                      color: Colors.blue[900]),
                                  onPressed: _backToListView,
                                  tooltip: "Back to List",
                                ),
                              ),
                            Icon(Icons.assignment_turned_in, size: 28),
                            SizedBox(width: 10),
                            Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Text(
                                'Dispatch Confirmation',
                                style: TextStyle(fontSize: 16),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Image.asset(
                              "assets/images/user.png",
                              height: 50,
                              width: 50,
                              fit: BoxFit.cover,
                            ),
                            SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.all(0),
                                  child: Text(
                                    saveloginname ?? 'Loading...',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.all(0),
                                  child: Text(
                                    "$saveloginrole ( $salesloginno )" ??
                                        'Loading....',
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(width: 30),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Main Map Switching
            Expanded(
              child: _showListView ? _buildListView() : _buildDetailView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListView() {
    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        color: Colors.white,
        child: Column(
          children: [
            // List Filters
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  // Search Dispatch ID (First)
                  Container(
                    width: 200,
                    height: 35,
                    child: TextField(
                      controller: _listSearchController,
                      decoration: InputDecoration(
                        hintText: "Enter Dispatch ID", // Updated Hint
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        border: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.grey)),
                        enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.grey)),
                        focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.blue)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      onChanged: (value) => _filterDispatches(),
                      onSubmitted: (_) => _filterDispatches,
                    ),
                  ),
                  SizedBox(width: 16),

                  // From Date (Light Blue)
                  InkWell(
                    onTap: () => _selectDate(context, true),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.blue[100], // Light Blue
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 16, color: Colors.blue[900]),
                          SizedBox(width: 8),
                          Text(
                            _fromDate != null
                                ? DateFormat('dd-MMM-yyyy')
                                    .format(_fromDate!)
                                    .toUpperCase()
                                : "From Date",
                            style: TextStyle(
                                color: Colors.blue[900],
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: 16),

                  // To Date (Light Blue)
                  InkWell(
                    onTap: () => _selectDate(context, false),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.blue[100], // Light Blue
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today,
                              size: 16, color: Colors.blue[900]),
                          SizedBox(width: 8),
                          Text(
                            _toDate != null
                                ? DateFormat('dd-MMM-yyyy')
                                    .format(_toDate!)
                                    .toUpperCase()
                                : "To Date",
                            style: TextStyle(
                                color: Colors.blue[900],
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(width: 16),

                  // Search Button (Dark Blue)
                  ElevatedButton(
                    onPressed: () => _filterDispatches(),
                    child: Text("Search",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: buttonColor, // Dark Blue
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4)),
                      padding:
                          EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),

                  Spacer(),
                  // Clear Filters
                  TextButton(
                    onPressed: () {
                      _listSearchController.clear();
                      setState(() {
                        _fromDate = null;
                        _toDate = null;
                      });
                      _fetchUnconfirmedList(page: 1);
                    },
                    child: Text("Clear", style: TextStyle(color: Colors.red)),
                  ),
                  SizedBox(width: 8),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.grey[300]),

            // List Table
            Expanded(
              child: _isLoadingList
                  ? Center(child: CircularProgressIndicator())
                  : _unconfirmedList.isEmpty
                      ? Center(child: Text("No Unconfirmed Dispatches Found"))
                      : Scrollbar(
                          controller: _listHorizontalController,
                          thumbVisibility: true,
                          trackVisibility: true,
                          child: SingleChildScrollView(
                            controller: _listHorizontalController,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: 1350,
                              child: Column(
                                children: [
                                  // Header Row
                                  Container(
                                    height: 40,
                                    color: buttonColor, // Deep Blue
                                    child: Row(
                                      children: [
                                        _buildCustomHeaderCell("S.No", 100),
                                        _buildCustomHeaderCell("Date", 150),
                                        _buildCustomHeaderCell(
                                            "Dispatch ID", 160),
                                        _buildCustomHeaderCell(
                                            "Customer No", 160),
                                        _buildCustomHeaderCell(
                                            "Customer Name", 400),
                                        _buildCustomHeaderCell(
                                            "Customer Siteid", 160),
                                        _buildCustomHeaderCell(
                                            "Total Qty", 100),
                                      ],
                                    ),
                                  ),
                                  // Data Rows
                                  Expanded(
                                    child: ListView.builder(
                                      itemCount: (_unconfirmedList.length >
                                              (_currentPage * _rowsPerPage))
                                          ? _rowsPerPage
                                          : (_unconfirmedList.length -
                                              ((_currentPage - 1) *
                                                  _rowsPerPage)),
                                      // Or safer calculation:
                                      // itemCount: _getPaginatedList().length,
                                      // Let's rely on calculation below for index mapping or slice the list first.
                                      // Better approach: calculate start/end and iterate.
                                      // But ListView.builder expects count.
                                      itemBuilder: (context, index) {
                                        int dataIndex = ((_currentPage - 1) *
                                                _rowsPerPage) +
                                            index;

                                        // Safety check
                                        if (dataIndex >=
                                            _unconfirmedList.length) {
                                          return SizedBox.shrink();
                                        }

                                        var item = _unconfirmedList[dataIndex];
                                        int sNo = dataIndex + 1;
                                        bool isEven = index % 2 == 0;

                                        return InkWell(
                                          onTap: () => _openDetailView(
                                              item['DISPATCH_ID'].toString()),
                                          child: Container(
                                            height: 45,
                                            decoration: BoxDecoration(
                                              color: isEven
                                                  ? Colors.white
                                                  : Colors.grey[50],
                                              border: Border(
                                                  bottom: BorderSide(
                                                      color: Colors.grey[300]!,
                                                      width: 0.5)),
                                            ),
                                            child: Row(
                                              children: [
                                                _buildCustomDataCell(
                                                    sNo.toString(), 100,
                                                    isBold: true),
                                                _buildCustomDataCell(
                                                    item['DATE'] != null
                                                        ? DateFormat(
                                                                'dd-MMM-yyyy')
                                                            .format(DateTime
                                                                .parse(item[
                                                                    'DATE']))
                                                            .toUpperCase()
                                                        : '',
                                                    150),
                                                _buildCustomDataCell(
                                                    item['DISPATCH_ID']
                                                            ?.toString() ??
                                                        '',
                                                    160,
                                                    isBold: true),
                                                _buildCustomDataCell(
                                                    item['CUSTOMER_NUMBER']
                                                            ?.toString() ??
                                                        '-',
                                                    160),
                                                _buildCustomDataCell(
                                                    item['CUSTOMER_NAME'] ?? '',
                                                    400),
                                                _buildCustomDataCell(
                                                    item['CUSTOMER_SITE_ID']
                                                            ?.toString() ??
                                                        '-',
                                                    160),
                                                _buildCustomDataCell(
                                                    item['TRUCK_SEND_QTY']
                                                            ?.toString() ??
                                                        '-',
                                                    100),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
            ),

            // Pagination Controls
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey[300]!)),
                color: Colors.white,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // Rows per page
                  Text("Rows per page: ",
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  SizedBox(width: 8),
                  DropdownButton<int>(
                    value: _rowsPerPage,
                    isDense: true,
                    underline: SizedBox(),
                    items: [10, 20, 50, 100].map((int value) {
                      return DropdownMenuItem<int>(
                        value: value,
                        child: Text(value.toString(),
                            style: TextStyle(fontSize: 12)),
                      );
                    }).toList(),
                    onChanged: (newValue) {
                      setState(() {
                        _rowsPerPage = newValue!;
                        _currentPage = 1; // Reset to first page
                      });
                    },
                  ),
                  SizedBox(width: 24),

                  // Page Info
                  Text(
                    "Page $_currentPage of ${(_totalRecords / _rowsPerPage).ceil()}",
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(width: 24),

                  // First Page
                  IconButton(
                    icon: Icon(Icons.first_page),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                    splashRadius: 20,
                    onPressed: _currentPage > 1
                        ? () {
                            setState(() {
                              _currentPage = 1;
                            });
                          }
                        : null,
                  ),
                  SizedBox(width: 12),
                  // Previous Page
                  IconButton(
                    icon: Icon(Icons.chevron_left),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                    splashRadius: 20,
                    onPressed: _currentPage > 1
                        ? () {
                            setState(() {
                              _currentPage--;
                            });
                          }
                        : null,
                  ),
                  SizedBox(width: 12),
                  // Next Page
                  IconButton(
                    icon: Icon(Icons.chevron_right),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                    splashRadius: 20,
                    onPressed:
                        (_currentPage * _rowsPerPage) < _unconfirmedList.length
                            ? () {
                                setState(() {
                                  _currentPage++;
                                });
                              }
                            : null,
                  ),
                  SizedBox(width: 12),
                  // Last Page
                  IconButton(
                    icon: Icon(Icons.last_page),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                    splashRadius: 20,
                    onPressed:
                        (_currentPage * _rowsPerPage) < _unconfirmedList.length
                            ? () {
                                setState(() {
                                  _currentPage =
                                      (_unconfirmedList.length / _rowsPerPage)
                                          .ceil();
                                });
                              }
                            : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailView() {
    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        color: Colors.white,
        child: Column(
          children: [
            // Search Bar
            SizedBox.shrink(), // Search bar removed as per master-detail design

            if (headerData != null) ...[
              Divider(height: 1),
              // Header Details
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                color: Colors.blue[50]!.withOpacity(0.3),
                child: Wrap(
                  runSpacing: 8, // Reduced from 16
                  spacing: 12, // Reduced from 16
                  children: [
                    _buildHeaderDetail(
                        "Dispatch ID", headerData!['DISPATCH_ID']?.toString()),
                    _buildHeaderDetail(
                        "Req ID", headerData!['REQ_ID']?.toString()),
                    _buildHeaderDetail(
                        "Pick ID", headerData!['PICK_ID']?.toString()),
                    _buildHeaderDetail("Date", headerData!['DATE']?.toString()),
                    _buildHeaderDetail(
                        "Warehouse", headerData!['ORG_NAME']?.toString()),
                    _buildHeaderDetail("Org Name",
                        "${headerData!['PHYSICAL_WAREHOUSE']} - ${headerData!['ORG_ID']}"),
                    _buildHeaderDetail("WHR Superuser",
                        "${headerData!['SALESMAN_NO']} - ${headerData!['SALESMAN_NAME']}"),
                    _buildHeaderDetail("Customer",
                        "${headerData!['CUSTOMER_NUMBER']} - ${headerData!['CUSTOMER_NAME']}"),
                    _buildHeaderDetail("Transporter",
                        headerData!['TRANSPORTER_NAME']?.toString()),
                    _buildHeaderDetail(
                        "Driver Name", headerData!['DRIVER_NAME']?.toString()),
                    _buildHeaderDetail("Driver No",
                        headerData!['DRIVER_MOBILENO']?.toString()),
                    _buildHeaderDetail(
                        "Vehicle No", headerData!['VEHICLE_NO']?.toString()),
                    _buildHeaderDetail(
                        "Delivery Remarks", headerData!['REMARKS']?.toString()),
                    // Customer Confirmed Scan Button
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 4.0, horizontal: 4.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("CUSTOMER CONFIRMED SCAN",
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.bold)),
                          SizedBox(height: 4),
                          FutureBuilder<String?>(
                            future: getActiveIpAddress(),
                            builder: (context, snapshot) {
                              // Handle loading state slightly gracefully, or just default to empty
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2));
                              }

                              String ipAddress = snapshot.data ?? '';
                              String baseIp = '';
                              try {
                                if (ipAddress.isNotEmpty) {
                                  Uri uri = Uri.parse(ipAddress);
                                  // Construct base IP with port 9000 as per user requirement
                                  baseIp = '${uri.scheme}://${uri.host}:9000';
                                }
                              } catch (e) {
                                print("Error parsing IP: $e");
                              }

                              String scanPath =
                                  headerData!['SCAN_PATH']?.toString() ?? '';
                              bool isScanned = scanPath.isNotEmpty;

                              String displayPath = isScanned
                                  ? '$baseIp$scanPath'
                                  : 'No Scan Print Uploaded';

                              return InkWell(
                                onTap: isScanned
                                    ? () async {
                                        final uri = Uri.parse(displayPath);
                                        if (await canLaunchUrl(uri)) {
                                          await launchUrl(uri,
                                              mode: LaunchMode
                                                  .externalApplication);
                                        }
                                      }
                                    : () {
                                        _showDispatchDataDialog();
                                      },
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isScanned
                                        ? const Color.fromARGB(0, 56, 142,
                                            60) // Green (Opacity 255)
                                        : Colors.blue[800],
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (!isScanned) ...[
                                        Icon(Icons.visibility,
                                            color: Colors.white, size: 16),
                                        SizedBox(width: 8),
                                      ],
                                      Text(
                                          isScanned
                                              ? displayPath
                                              : "Upload Customer Confirm Scan",
                                          style: TextStyle(
                                              color: isScanned
                                                  ? Colors.blue
                                                  : Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1),

              // Items Table
              Expanded(
                child: Scrollbar(
                  controller: _detailHorizontalController,
                  thumbVisibility: true,
                  trackVisibility: true,
                  child: SingleChildScrollView(
                    controller: _detailHorizontalController,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: 1100, // Total width of detail columns
                      child: Column(
                        children: [
                          // Header
                          Container(
                            height: 40,
                            color: Colors.grey[100],
                            child: Row(
                              children: [
                                _buildCustomHeaderCell("Invoice", 120,
                                    textColor: Colors.black87),
                                _buildCustomHeaderCell("Item Code", 200,
                                    textColor: Colors.black87),
                                _buildCustomHeaderCell("Description", 450,
                                    textColor: Colors.black87),
                                _buildCustomHeaderCell("Total Qty", 120,
                                    textColor: Colors.black87),
                                // Confirm Checkbox Header
                                Container(
                                  width: 120, // Confirm Column Width
                                  alignment: Alignment.centerLeft,
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: _isAllConfirmed,
                                        activeColor: Colors.blue[800],
                                        onChanged: _toggleAllSelection,
                                      ),
                                      Text(
                                        "Confirm",
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: Colors.grey[300]),
                          // Items List
                          Expanded(
                            child: ListView.builder(
                              itemCount: itemsData.length,
                              itemBuilder: (context, index) {
                                final item = itemsData[index];
                                final totalQty =
                                    item['TRUCK_SEND_QTY']?.toString() ??
                                        item['TOTAL_ITEM_QTY']?.toString() ??
                                        '0';

                                if (!_qtyControllers.containsKey(index)) {
                                  _qtyControllers[index] =
                                      TextEditingController();
                                }

                                return Container(
                                  height: 50, // Fixed Row Height
                                  decoration: BoxDecoration(
                                    border: Border(
                                        bottom: BorderSide(
                                            color: Colors.grey[200]!,
                                            width: 1)),
                                  ),
                                  child: Row(
                                    children: [
                                      _buildCustomDataCell(
                                          item['INVOICE_NO']?.toString() ?? '',
                                          120,
                                          isBold: true),
                                      _buildCustomDataCell(
                                          item['ITEM_CODE']?.toString() ?? '',
                                          200),
                                      _buildCustomDataCell(
                                          item['ITEM_DETAILS']?.toString() ??
                                              '',
                                          450),
                                      _buildCustomDataCell(totalQty, 120,
                                          isBold: true),
                                      // Confirm Input
                                      Container(
                                        width: 120,
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 8),
                                        child: TextFormField(
                                          controller: _qtyControllers[index],
                                          keyboardType: TextInputType.number,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold),
                                          decoration: InputDecoration(
                                              hintText: "0",
                                              isDense: true,
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 8),
                                              border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(4)),
                                              focusedBorder: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  borderSide: BorderSide(
                                                      color: Colors.blue[800]!,
                                                      width: 2))),
                                          onChanged: (val) =>
                                              _validateQuantity(index, val),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            ] else if (_isSearching) ...[
              Expanded(child: Center(child: CircularProgressIndicator()))
            ] else ...[
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.search_off, size: 64, color: Colors.grey[300]),
                      SizedBox(height: 16),
                      Text("No Dispatch Details Loaded",
                          style:
                              TextStyle(fontSize: 18, color: Colors.grey[500])),
                      Text("Enter a Dispatch ID above to view details.",
                          style: TextStyle(color: Colors.grey[400])),
                    ],
                  ),
                ),
              )
            ],
            if (headerData != null)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed:
                        _isLoadingData ? null : () => _showConfirmationDialog(),
                    icon: _isLoadingData
                        ? Container(
                            width: 24,
                            height: 24,
                            padding: EdgeInsets.all(2.0),
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 3))
                        : Icon(Icons.check_circle_outline),
                    label:
                        Text(_isLoadingData ? "SAVING..." : "CONFIRM DISPATCH"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      padding:
                          EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showProfessionalWarningDialog(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.0)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.orange.shade400, Colors.orange.shade600],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.warning_amber_rounded,
                    color: Colors.white, size: 48),
              ),
              const SizedBox(height: 24),
              Text(
                title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    // _clearSearch();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child:
                      const Text("Understand", style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showConfirmationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.help_outline, color: Colors.blue[800]),
            SizedBox(width: 8),
            Text("Confirm Dispatch"),
          ],
        ),
        content: Text("Are you sure you want to confirm this dispatch?"),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
            },
            child: Text("No", style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              _submitDispatchConfirmation(); // Call the original function
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue[800],
              foregroundColor: Colors.white,
            ),
            child: Text("Yes"),
          ),
        ],
      ),
    );
  }

  Future<void> _submitOracleDispatchConfirmation() async {
    // 1. Initial Check: Any qty is 0?
    bool hasZeroQty = false;
    for (int i = 0; i < itemsData.length; i++) {
      String qtyText = _qtyControllers[i]?.text ?? "0";
      double qty = double.tryParse(qtyText) ?? 0;
      if (qty <= 0) {
        hasZeroQty = true;
        break;
      }
    }

    if (hasZeroQty) {
      _showProfessionalWarningDialog(
        "Incomplete Confirmation",
        "Cannot confirm the dispatch partially.\nPlease fill all item confirmed quantities.",
      );
      return;
    }

    setState(() {
      _isLoadingData = true;
    });

    try {
      final ipAddress = await getActiveOracleIpAddress();
      final url = '$ipAddress/delivery-confirmation_insert/';

      // ----------------------------
      // CLEAN ITEMS DATA
      // ----------------------------
      List<Map<String, dynamic>> finalItems =
          itemsData.asMap().entries.map((entry) {
        int index = entry.key;
        var item = Map<String, dynamic>.from(entry.value);

        // CONFIRMED_QTY as NUMBER
        item['CONFIRMED_QTY'] =
            double.tryParse(_qtyControllers[index]?.text ?? "0") ?? 0;

        // Remove unwanted newlines from all string fields
        item.forEach((key, value) {
          if (value is String) {
            item[key] = value.replaceAll(RegExp(r'\s+'), ' ').trim();
          }
        });

        return item;
      }).toList();

      // ----------------------------
      // CLEAN HEADER DATA
      // ----------------------------
      final int deliveryConfirmedBy =
          int.tryParse(salesloginno?.toString() ?? '') ?? 0;

      Map<String, dynamic> finalHeader =
          Map<String, dynamic>.from(headerData ?? {});

      finalHeader['DELIVERY_CONFIRMED_BY'] = deliveryConfirmedBy;

      // Remove unwanted newlines from header strings
      finalHeader.forEach((key, value) {
        if (value is String) {
          finalHeader[key] = value.replaceAll(RegExp(r'\s+'), ' ').trim();
        }
      });

      // ----------------------------
      // FINAL PAYLOAD
      // ----------------------------
      Map<String, dynamic> outputData = {
        "dispatch_id": finalHeader['DISPATCH_ID'] ?? "",
        "header": finalHeader,
        "items": finalItems,
      };

      // print("Payload: ${jsonEncode(outputData)}");

      final response = await http.post(
        Uri.parse(url),
        headers: const {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
        body: jsonEncode(outputData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final resBody = jsonDecode(response.body);
        print("Response: $resBody");

        if (resBody['status'] == 'success') {
          _showSuccessDialog(resBody);
        } else {
          _showErrorDialog(
            "Failed: ${resBody['message'] ?? 'Unknown error'}",
          );
        }
      } else {
        print("Server Error: ${response.body}");
        _showErrorDialog("Server Error: ${response.statusCode}");
      }
    } catch (e) {
      _showErrorDialog("Exception: $e");
    } finally {
      setState(() {
        _isLoadingData = false;
      });
    }
  }

  Future<void> _submitDispatchConfirmation() async {
    // 1. Initial Check: Any qty is 0?
    // Using a simple loop to checking if any item has 0 qty
    bool hasZeroQty = false;
    for (int i = 0; i < itemsData.length; i++) {
      String qtyText = _qtyControllers[i]?.text ?? "0";
      double qty = double.tryParse(qtyText) ?? 0;
      if (qty <= 0) {
        hasZeroQty = true;
        break;
      }
    }

    if (hasZeroQty) {
      _showProfessionalWarningDialog("Incomplete Confirmation",
          "Cannot confirm the dispatch partially.\nPlease fill all item confirmed quantities.");
      return;
    }

    setState(() {
      _isLoadingData = true;
    });

    try {
      final IpAddress = await getActiveIpAddress();
      // Using 'Outbound' app as per standard project structure (NewOutbound/root failed)
      final url = '$IpAddress/delivery-confirmation_insert/';

      // Construct JSON details
      List<Map<String, dynamic>> finalItems =
          itemsData.asMap().entries.map((entry) {
        int index = entry.key;
        var item = entry.value;
        Map<String, dynamic> itemMap = Map<String, dynamic>.from(item);
        itemMap['CONFIRMED_QTY'] = _qtyControllers[index]?.text ?? "0";
        return itemMap;
      }).toList();

      final Object Delivery_Confirmation_by = salesloginno ?? 0;

      Map<String, dynamic> finalHeader =
          Map<String, dynamic>.from(headerData ?? {});
      finalHeader['DELIVERY_CONFIRMED_BY'] = Delivery_Confirmation_by;

      Map<String, dynamic> outputData = {
        "dispatch_id": headerData?['DISPATCH_ID'] ?? "",
        "header": finalHeader,
        "items": finalItems
      };

      print("Payload: ${json.encode(outputData)}");

      final response = await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: json.encode(outputData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final resBody = json.decode(response.body);
        print("Response: $resBody");
        if (resBody['status'] == 'success') {
          await _submitOracleDispatchConfirmation();
          // _showSuccessDialog(resBody);
        } else {
          print("Failed: ${resBody['message'] ?? 'Unknown error'}");

          _showErrorDialog("Failed: ${resBody['message'] ?? 'Unknown error'}");
        }
      } else {
        print("Server Error: ${response.body}");
        _showErrorDialog("Server Error: ${response.statusCode}");
      }
    } catch (e) {
      _showErrorDialog("Exception: $e");
    } finally {
      setState(() {
        _isLoadingData = false;
      });
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Error", style: TextStyle(color: Colors.red)),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("OK"))
        ],
      ),
    );
  }

  List<Map<String, dynamic>> viewtableData = [];
  bool _isLoading = false;

  Future<void> fetchPickmanData(String dispatchno) async {
    final IpAddress = await getActiveIpAddress();
    final url = '$IpAddress/filtedshippingproductdetails/$dispatchno/';
    print("Fetching data from URL: $url");

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        print('Response body: ${response.body}');
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> data = json.decode(decodedBody);

        if (data.isNotEmpty) {
          setState(() {
            viewtableData = List<Map<String, dynamic>>.from(data);
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
          });
          throw Exception('No results found in the response');
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (e is FormatException) {
        print('Invalid JSON format: $e');
      } else if (e is http.ClientException) {
        print('HTTP client error: $e');
      } else {
        print('Unknown error: $e');
      }
    }
  }

  Future<void> _showDispatchDataDialog() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await fetchPickmanData(headerData?['DISPATCH_ID']?.toString() ?? '');
    } catch (e) {
      print("Error fetching pickman data: $e");
    }

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: DispatchCompletedDialog(
          reqno: headerData?['REQ_ID']?.toString() ?? '',
          pickid: headerData?['PICK_ID']?.toString() ?? '',
          dispatchNo: headerData?['DISPATCH_ID']?.toString() ?? '',
          salesmano: headerData?['SALESMAN_NO']?.toString() ?? '',
          salesmanname: headerData?['SALESMAN_NAME']?.toString() ?? '',
          cusno: headerData?['CUSTOMER_NUMBER']?.toString() ?? '',
          cusname: headerData?['CUSTOMER_NAME']?.toString() ?? '',
          cussite: headerData?['CUSTOMER_SITE_ID']?.toString() ?? '',
          loadingcharge: headerData?['LOADING_CHARGES']?.toString() ?? '0',
          transportcharge: headerData?['TRANSPORT_CHARGES']?.toString() ?? '0',
          misecharge: headerData?['MISC_CHARGES']?.toString() ?? '0',
          viewtableData: viewtableData,
          isLoading: false,
        ),
      ),
    );
  }

  void _showSuccessDialog(Map<String, dynamic> responseData) {
    // Print details to console as before (optional, kept for debugging)
    print("Dispatch Confirmed Successfully. Response: $responseData");

    showDialog(
      barrierDismissible: false,
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Success Icon with gradient background
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.green.shade400,
                      Colors.green.shade600,
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 48,
                ),
              ),

              const SizedBox(height: 24),

              // Title
              Text(
                "Dispatch Confirmed",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 8),

              // Subtitle
              Text(
                "Successfully Processed",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 24),

              // Content Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Status:",
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.green.shade100),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: Colors.green.shade600,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                "Completed",
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Dynamic content based on response
                    if (responseData['rows_inserted'] != null)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Rows Inserted:",
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          Text(
                            responseData['rows_inserted'].toString(),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // Action Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _backToListView();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                    shadowColor: Colors.transparent,
                  ),
                  child: const Text(
                    "Continue",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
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

  Widget _buildDialogDetail(String label, String? value) {
    return Container(
      width: 200,
      padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(),
              style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold)),
          Text(value ?? "-",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // --- Custom Table Helpers ---

  Widget _buildCustomHeaderCell(String label, double width,
      {Color textColor = Colors.white}) {
    return Container(
      width: width,
      padding: EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.bold, color: textColor),
      ),
    );
  }

  Widget _buildCustomDataCell(String text, double width,
      {bool isBold = false}) {
    return Container(
      width: width,
      padding: EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          color: Colors.black87,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget DispatchConpletedDataFetch(
      BuildContext context,
      String Reqno,
      String Pickid,
      String dispatchNo,
      String salesmano,
      String salesmanname,
      String cusno,
      String cusname,
      String cussite,
      String loadingcharge,
      String transportcharge,
      String misecharge) {
    double screenWidth = MediaQuery.of(context).size.width;

    final customerNameController = TextEditingController(text: cusname);
    final customerNoController = TextEditingController(text: cusno);
    final reqnoController = TextEditingController(text: Reqno);
    final PicknoController = TextEditingController(text: Pickid);
    final customersiteController = TextEditingController(text: cussite);
    final deliveryidController = TextEditingController(text: dispatchNo);
    final SalesmannoController = TextEditingController(text: salesmano);
    final SalesmannameController = TextEditingController(text: salesmanname);
    final loadingchargecontroller = TextEditingController(text: loadingcharge);
    final transportorchargecontroller =
        TextEditingController(text: transportcharge);
    final miscchargecontroller = TextEditingController(text: misecharge);

    final textboxheading = TextStyle(
        fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black);

    return Dialog(
      child: Container(
        color: Colors.grey[100],
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Container(
            width: Responsive.isDesktop(context) ? screenWidth * 0.85 : 600,
            height: Responsive.isDesktop(context) ? 800 : 500,
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Dispatch Completed Pop-Up",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          icon: Icon(Icons.cancel))
                    ],
                  ),
                  const SizedBox(height: 7),
                  Padding(
                    padding: const EdgeInsets.all(15),
                    child: Wrap(
                      alignment: WrapAlignment.start,
                      runSpacing: 5,
                      spacing: 15, // Added spacing between items
                      children: [
                        // Req No
                        _buildDialogField(
                            context, "Req No", reqnoController, textboxheading,
                            widthFactor: 0.15),
                        // Pick Id
                        _buildDialogField(context, "Pick Id", PicknoController,
                            textboxheading,
                            widthFactor: 0.15),
                        // Customer No
                        _buildDialogField(context, "Customer No",
                            customerNoController, textboxheading,
                            widthFactor: 0.15),
                        // Customer Name
                        _buildDialogField(context, "Customer Name",
                            customerNameController, textboxheading,
                            widthFactor: 0.25),
                        // Customer Site
                        _buildDialogField(context, "Customer Site",
                            customersiteController, textboxheading,
                            widthFactor: 0.15),
                        // Delivery Id
                        _buildDialogField(context, "Delivery Id",
                            deliveryidController, textboxheading,
                            widthFactor: 0.15),
                        // Salesman No
                        _buildDialogField(context, "Salesman No",
                            SalesmannoController, textboxheading,
                            widthFactor: 0.15),
                        // Salesman Name
                        _buildDialogField(context, "Salesman Name",
                            SalesmannameController, textboxheading,
                            widthFactor: 0.25),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDialogField(BuildContext context, String label,
      TextEditingController controller, TextStyle? headingStyle,
      {double widthFactor = 0.1}) {
    double screenWidth = MediaQuery.of(context).size.width;
    return Container(
      width: Responsive.isDesktop(context)
          ? screenWidth * widthFactor
          : screenWidth * 0.4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: headingStyle),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            readOnly: true,
            style:
                TextStyle(color: Color.fromARGB(255, 73, 72, 72), fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Color.fromARGB(255, 234, 234, 234),
              contentPadding:
                  EdgeInsets.symmetric(vertical: 5.0, horizontal: 10.0),
              enabledBorder: OutlineInputBorder(
                borderSide:
                    BorderSide(color: Color.fromARGB(201, 132, 132, 132)),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Colors.black),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

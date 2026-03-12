import 'dart:convert';

import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/constaints.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Generate_Request_Main_Page extends StatefulWidget {
  const Generate_Request_Main_Page({super.key});

  @override
  State<Generate_Request_Main_Page> createState() =>
      _Generate_Request_Main_PageState();
}

class _Generate_Request_Main_PageState
    extends State<Generate_Request_Main_Page> {
  final ScrollController _horizontalScrollController = ScrollController();

  final TextEditingController ProductCodeController = TextEditingController();

  TextEditingController scannedqtyController = TextEditingController(text: '0');
  final TextEditingController salesserialnoController = TextEditingController();
  final ScrollController _horizontalScrollController1 = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  List<Map<String, dynamic>> filteredData = [];

  @override
  void initState() {
    super.initState();
    fetchAccessControl();
    _loadSalesmanName();
    fetchlivestagingreports();

    postLogData("Generate Request View", "Opened");
  }

  List<bool> accessControl = [];
  bool _isLoadingData = true;

  Future<void> fetchAccessControl() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? salesloginnoStr = prefs.getString('salesloginno');
    final String uniqueId = salesloginnoStr.toString();
    final IpAddress = await getActiveIpAddress();

    String apiUrl = '$IpAddress/User_member_details/';
    bool userFound = false;

    try {
      // Loop through each page until the user with uniqueId is found or no more pages are left
      while (apiUrl.isNotEmpty) {
        final response = await http.get(Uri.parse(apiUrl));

        if (response.statusCode == 200) {
          // Decode the JSON response
          final data = json.decode(response.body);

          // Find the user with the matching unique_id on the current page
          var user = (data['results'] as List<dynamic>).firstWhere(
            (u) => u['EMPLOYEE_ID'] == uniqueId,
            orElse: () => null,
          );

          if (user != null) {
            userFound = true;

            // Check if access_control is not null and is a Map
            var accessControlMap = user['acess_control'];
            if (accessControlMap != null && accessControlMap is Map) {
              // Convert access_control Map to a list of bools
              List<bool> accessControlList = [];

              // Iterate through the values of the access control map
              for (var value in accessControlMap.values) {
                // Ensure that we only process boolean values
                accessControlList
                    .add(value is bool ? value : value.toString() == 'true');
              }

              // Set the access control list to a state variable if needed
              setState(() {
                accessControl =
                    accessControlList; // Assuming accessControl is defined as List<bool>
              });

              print('Access Control List: $accessControl');
            } else {
              print('Access control data is not available for user $uniqueId.');
            }
            return; // Exit once the user is found and processed
          }

          // Update apiUrl to the next page, or set to empty if no more pages
          apiUrl = data['next'] ?? '';
        } else {
          print('Failed to load user details: ${response.statusCode}');
          return;
        }
      }

      if (!userFound) {
        print('User with unique_id $uniqueId not found in any page.');
      }
    } catch (error) {
      print('Error: $error');
    }
  }

  @override
  void dispose() {
    ProductCodeController.dispose();
    salesserialnoController.dispose();
    _verticalScrollController.dispose();

    postLogData("Generate Request View", "Closed");
    super.dispose();
  }

  String? saveloginname = '';

  String? saveloginrole = '';
  String? salesloginno = '';

  String? saleslogiOrgwarehousename = '';

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
      saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Salesman';

      saleslogiOrgwarehousename =
          prefs.getString('saleslogiOrgwarehousename') ?? 'Unknown Salesman';
      salesloginno = prefs.getString('salesloginno') ?? '';
    });
  }

  String formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final DateTime parsedDate = DateTime.parse(dateStr);
      return DateFormat('dd-MMM-yyyy').format(parsedDate); // e.g., 11-Nov-2024
    } catch (e) {
      print("Error parsing date: $e");
      return '';
    }
  }

  Future<void> fetchlivestagingreports() async {
    final IpAddress = await getActiveIpAddress();
    final String url =
        '$IpAddress/undelivered_Request_invoice_details/?TO_WAREHOUSE=$saleslogiOrgwarehousename';

    print("urlll $url");

    setState(() {
      _isLoadingData = true;
    });

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> responseData = json.decode(decodedBody);

        List<Map<String, dynamic>> fetchedData =
            List<Map<String, dynamic>>.from(responseData);

        setState(() {
          filteredData = fetchedData.map((item) {
            return {
              'orgid': item['ORG_ID']?.toString() ?? '',
              'cusno': item['CUSTOMER_NUMBER']?.toString() ?? '',
              'cusname': item['CUSTOMER_NAME']?.toString() ?? '',
              'salesmanno': item['SALESMAN_NO']?.toString() ?? '',
              'salesmanname': item['SALESMAN_NAME']?.toString() ?? '',
              'delivery_confirmed_by':
                  item['DELIVERY_CONFIRMED_BY']?.toString() ?? '',
              'invoice_no': item['INVOICE_NUMBER']?.toString() ?? '',
              'to_warehouse': item['TO_WAREHOUSE']?.toString() ?? '',
              'customer_site_id': item['CUSTOMER_SITE_ID']?.toString() ?? '',
              'date': item['INVOICE_DATE']?.toString() ?? '',
              'quantity': item['QUANTITY']?.toString() ?? '0',
            };
          }).toList();

          tableData = List.from(filteredData);
          _isLoadingData = false;
          _currentPage = 1;
        });
      } else {
        throw Exception(
          'Failed to load data with status code ${response.statusCode}',
        );
      }
    } catch (e) {
      setState(() {
        _isLoadingData = false;
        filteredData = [];
        tableData = [];
      });
      print('Error fetching data: $e');
    }
  }

  TextEditingController deliverynocontroller = TextEditingController();

  void _fieldFocusChange(
      BuildContext context, FocusNode currentFocus, FocusNode nextFocus) {
    currentFocus.unfocus();
    FocusScope.of(context).requestFocus(nextFocus);
  }

  FocusNode entereddeliveryidfocusnode = FocusNode();
  FocusNode Searchfocusnode = FocusNode();

  @override
  Widget build(BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    return Scaffold(
      floatingActionButton: Container(
        height: 40,
        child: FloatingActionButton.extended(
          onPressed: () {
            if (tableData.isEmpty) {
              WarningMessage();
              return;
            } else {
              _showConfirmationDialog();
            }
          },
          label: const Text('Generate Request',
              style:
                  TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          icon: const Icon(Icons.add_circle_outline, color: Colors.white),
          backgroundColor: Colors.blue[800],
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      backgroundColor: Colors.grey[200],
      body: Container(
        width: MediaQuery.of(context).size.width,
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: Padding(
            padding: const EdgeInsets.only(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (Responsive.isDesktop(context))
                  Padding(
                    padding: const EdgeInsets.all(5.0),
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
                                Icon(Icons.post_add, size: 28),
                                SizedBox(width: 10),
                                Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: Text(
                                    'Generate Dispatch View',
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
                Padding(
                  padding: const EdgeInsets.only(left: 5, right: 5),
                  child: Container(
                    height: MediaQuery.of(context).size.height * 0.82,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: Colors.grey[400]!,
                        width: 1.0,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: MediaQuery.of(context).size.height * 0.75,
                          child: Padding(
                            padding: const EdgeInsets.only(
                                top: 10, right: 10, left: 10),
                            child: _buildResponsiveView(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _currentPage = 1;
  int _rowsPerPage = 10;
  int _totalPages = 1;

  List<Map<String, dynamic>> tableData = [];

  void showValidationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          content: const Text('Kindly fill all the fields.'),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  void WarningMessage() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          content: Row(
            children: [
              IconButton(
                icon: Icon(Icons.warning, color: Colors.yellow),
                onPressed: () => Navigator.of(context).pop(false),
              ),
              Text(
                'There Is No Data To Generate Dispatch...',
                style: TextStyle(fontSize: 15, color: Colors.black),
              ),
            ],
          ),
        );
      },
    );

    Future.delayed(Duration(seconds: 1), () {
      Navigator.of(context).pop();
    });
  }

  bool isDialogOpen = false;

  Widget _buildResponsiveView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (Responsive.isDesktop(context)) {
          return _buildTableDesktop();
        } else {
          return _buildCardViewMobile();
        }
      },
    );
  }

  double _rowHeight = 40.0;
  int _defaultVisibleRows = 10;

  Widget _buildTableDesktop() {
    final screenWidth = MediaQuery.of(context).size.width;

    final columnWidths = {
      'sno': screenWidth * 0.04,
      'physical_warehouse': screenWidth * 0.12,
      'salesmanNo': screenWidth * 0.09,
      'salesmanname': screenWidth * 0.12,
      'customerNo': screenWidth * 0.09,
      'customername': screenWidth * 0.12,
      'site_id': screenWidth * 0.09,
      'RequestInvno': screenWidth * 0.12,
    };

    final totalItems = filteredData.length;
    final totalPages = (totalItems / _rowsPerPage).ceil();
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = startIndex + _rowsPerPage > totalItems
        ? totalItems
        : startIndex + _rowsPerPage;
    final paginatedData = filteredData.sublist(startIndex, endIndex);

    final tableBodyHeight = _rowsPerPage <= _defaultVisibleRows
        ? _rowHeight * _rowsPerPage
        : _rowHeight * _defaultVisibleRows;

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  margin: EdgeInsets.only(right: screenWidth * 0.01),
                  child: ElevatedButton.icon(
                    onPressed: () {
                      fetchlivestagingreports();
                    },
                    icon: Icon(Icons.refresh, size: 18, color: Colors.white),
                    label: Text(
                      "Refresh",
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      padding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                      elevation: 2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: screenWidth * 0.9,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey[400]!, width: 1.0),
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Scrollbar(
              thumbVisibility: true,
              controller: _horizontalScrollController,
              child: SingleChildScrollView(
                controller: _horizontalScrollController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: screenWidth * 0.81,
                  child: Column(
                    children: [
                      _buildTableHeaderDesktop(columnWidths),
                      if (_isLoadingData)
                        Container(
                          height: tableBodyHeight,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (filteredData.isNotEmpty)
                        Container(
                          height: tableBodyHeight,
                          child: _buildTableBodyDesktop(
                              columnWidths, paginatedData),
                        )
                      else
                        Container(
                          height: tableBodyHeight,
                          child: Center(
                            child: Text(
                              "No Data Found for to generate Request",
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (filteredData.isNotEmpty && !_isLoadingData)
            Container(
              margin: EdgeInsets.only(top: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(Icons.first_page),
                    onPressed: _currentPage == 1
                        ? null
                        : () {
                            setState(() {
                              _currentPage = 1;
                            });
                          },
                  ),
                  IconButton(
                    icon: Icon(Icons.chevron_left),
                    onPressed: _currentPage == 1
                        ? null
                        : () {
                            setState(() {
                              _currentPage--;
                            });
                          },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text(
                      'Page $_currentPage of $totalPages',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.chevron_right),
                    onPressed: _currentPage == totalPages
                        ? null
                        : () {
                            setState(() {
                              _currentPage++;
                            });
                          },
                  ),
                  IconButton(
                    icon: Icon(Icons.last_page),
                    onPressed: _currentPage == totalPages
                        ? null
                        : () {
                            setState(() {
                              _currentPage = totalPages;
                            });
                          },
                  ),
                  SizedBox(width: 20),
                  DropdownButton<int>(
                    value: _rowsPerPage,
                    items: [10, 25, 50, 100].map((int value) {
                      return DropdownMenuItem<int>(
                        value: value,
                        child: Text('$value rows'),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _rowsPerPage = value!;
                        _currentPage = 1;
                      });
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTableHeaderDesktop(Map<String, double> columnWidths) {
    final headers = [
      {'icon': Icons.format_list_numbered, 'label': 'Sno', 'key': 'sno'},
      {
        'icon': Icons.store,
        'label': 'Physical Warehouse',
        'key': 'physical_warehouse'
      },
      {'icon': Icons.person, 'label': 'Salesman No', 'key': 'salesmanNo'},
      {
        'icon': Icons.check_circle,
        'label': 'Salesman Name',
        'key': 'salesmanname'
      },
      {
        'icon': Icons.account_circle,
        'label': 'Customer No',
        'key': 'customerNo'
      },
      {
        'icon': Icons.check_circle,
        'label': 'Customer Name',
        'key': 'customername'
      },
      {'icon': Icons.location_on, 'label': 'Site ID', 'key': 'site_id'},
      {'icon': Icons.list, 'label': 'Requested No', 'key': 'RequestInvno'},
    ];

    return Container(
      padding: EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
      ),
      child: Row(
        children: headers.map((header) {
          return SizedBox(
            width: columnWidths[header['key']],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Icon(header['icon'] as IconData,
                      size: 16, color: Colors.blue[700]),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      header['label'] as String,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: Colors.blue[900],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTableBodyDesktop(Map<String, double> columnWidths,
      List<Map<String, dynamic>> paginatedData) {
    return Scrollbar(
      thumbVisibility: true,
      controller: _verticalScrollController,
      child: ListView.builder(
        controller: _verticalScrollController,
        shrinkWrap: true,
        itemCount: paginatedData.length,
        itemBuilder: (context, index) {
          final data = paginatedData[index];
          return _buildTableRowDesktop(data, columnWidths, index);
        },
      ),
    );
  }

  Widget _buildTableRowDesktop(
      Map<String, dynamic> data, Map<String, double> columnWidths, int index) {
    final isEvenRow = index % 2 == 0;
    final rowColor = isEvenRow ? Colors.white : Colors.grey[50];
    final sNo = ((_currentPage - 1) * _rowsPerPage) + index + 1;

    return GestureDetector(
      onDoubleTap: () => _showDetailsDialog(data),
      child: Container(
        height: _rowHeight,
        decoration: BoxDecoration(
          color: rowColor,
          border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
        ),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Row(
            children: [
              _buildTableCell(columnWidths['sno']!, sNo.toString()),
              _buildTableCell(
                  columnWidths['physical_warehouse']!, data['to_warehouse']),
              _buildTableCell(
                  columnWidths['salesmanNo']!, data['salesmanno'] ?? ''),
              _buildTableCell(
                  columnWidths['salesmanname']!, data['salesmanname'] ?? ''),
              _buildTableCell(columnWidths['customerNo']!, data['cusno']),
              _buildTableCell(columnWidths['customername']!, data['cusname']),
              _buildTableCell(
                  columnWidths['site_id']!, data['customer_site_id']),
              _buildTableCell(
                  columnWidths['RequestInvno']!, data['invoice_no'] ?? ''),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTableCell(double width, String text, {bool isTooltip = false}) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: isTooltip
              ? Tooltip(
                  message: text,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(
                      text,
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    text,
                    style: TextStyle(fontSize: 13),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildQuantityCell(double width, int quantity, Color? rowColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        SizedBox(
          width: width,
          child: Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                quantity.toString(),
                style: TextStyle(
                  color: Colors.green[800],
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCardViewMobile() {
    return SingleChildScrollView(
      child: Column(
        children: [
          if (_isLoadingData)
            const Center(child: CircularProgressIndicator())
          else if (filteredData.isNotEmpty)
            ...filteredData.map((data) => _buildDataCard(data)).toList()
          else
            const Padding(
              padding: EdgeInsets.only(top: 100.0),
              child: Text("No Data Found"),
            ),
        ],
      ),
    );
  }

  Widget _buildDataCard(Map<String, dynamic> data) {
    final requestNo = data['invoice_no']?.toString() ?? 'N/A';
    final date =
        data['date'] != null ? formatDate(data['date'].toString()) : 'N/A';
    final customerName = data['cusname']?.toString() ?? 'N/A';
    final customerNo = data['cusno']?.toString() ?? 'N/A';
    final toWarehouse = data['to_warehouse']?.toString() ?? 'N/A';
    final quantity = data['quantity']?.toString() ?? '0';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: InkWell(
        onTap: () => _showDetailsDialog(data),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      requestNo,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                  Text(
                    date,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildCardRow(
                  Icons.person, 'Customer:', '$customerNo - $customerName'),
              _buildCardRow(Icons.store, 'Warehouse:', toWarehouse),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shopping_cart,
                        size: 14, color: Colors.green),
                    const SizedBox(width: 4),
                    Text(
                      'Qty: $quantity',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green[800],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardRow(IconData icon, String label, String value,
      {TextStyle? valueStyle}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: Colors.grey[600]),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13,
                color: Colors.grey[700]),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              style: valueStyle ??
                  const TextStyle(fontSize: 13, color: Colors.black87),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
        ],
      ),
    );
  }

  void _showDetailsDialog(Map<String, dynamic> data) async {
    if (isDialogOpen) return;
    setState(() => isDialogOpen = true);

    // Fetch data before showing dialog
    await fetchPickmanData(data['invoice_no']);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        // Extract Header Data (from first item if available)
        final headerData = viewtableData.isNotEmpty ? viewtableData.first : {};
        final salesmanNo = headerData['SALESMAN_NO']?.toString() ?? '';
        final salesmanName = headerData['SALESMAN_NAME']?.toString() ?? '';
        final customerNo = headerData['CUSTOMER_NUMBER']?.toString() ?? '';
        final customerName = headerData['CUSTOMER_NAME']?.toString() ?? '';
        final invoiceNo = headerData['INVOICE_NUMBER']?.toString() ?? '';
        final toWarehouse = headerData['TO_WAREHOUSE']?.toString() ?? '';
        // final originName = headerData['ORG_NAME']?.toString() ?? '';
        final siteId = headerData['CUSTOMER_SITE_ID']?.toString() ?? '';
        final invoiceDate = formatDate(headerData['INVOICE_DATE']);

        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.0),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            width: Responsive.isDesktop(context)
                ? MediaQuery.of(context).size.width * 0.85
                : MediaQuery.of(context).size.width * 0.95,
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10.0,
                  offset: Offset(0.0, 10.0),
                ),
              ],
            ),
            child: Column(
              children: [
                // 1. Professional Header Bar
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.blue[800],
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(8),
                      topRight: Radius.circular(8),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.assignment_ind,
                                color: Colors.white, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Request No Details : $invoiceNo',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),

                // 2. Info Section (Header Data)
                if (!_isLoading && viewtableData.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    color: Colors.grey[50],
                    child: Responsive.isDesktop(context)
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Column 1
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildInfoRow('Salesman No - Name:',
                                        '$salesmanNo - $salesmanName'),
                                    const SizedBox(height: 8),
                                    _buildInfoRow('Customer No - Name:',
                                        '$customerNo - $customerName'),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              // Column 2
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildInfoRow(
                                        'Phy Warehouse:', '$toWarehouse'),
                                    const SizedBox(height: 8),
                                    _buildInfoRow(
                                        'Customer Site ID:', '$siteId'),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 24),
                              // Column 3
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildInfoRow(
                                        'Requested Date:', '$invoiceDate'),
                                    // const SizedBox(height: 8),
                                    // _buildInfoRow('Region:', '$originName'),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInfoRow('Salesman No - Name:',
                                  '$salesmanNo - $salesmanName'),
                              const SizedBox(height: 8),
                              _buildInfoRow('Customer No - Name:',
                                  '$customerNo - $customerName'),
                              const SizedBox(height: 8),
                              _buildInfoRow('Phy Warehouse:', '$toWarehouse'),
                              const SizedBox(height: 8),
                              _buildInfoRow('Customer Site ID:', '$siteId'),
                              const SizedBox(height: 8),
                              _buildInfoRow('Requested Date:', '$invoiceDate'),
                            ],
                          ),
                  ),
                const Divider(height: 1, thickness: 1),

                // 3. Item Details Table or List
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : Padding(
                          padding: const EdgeInsets.all(0),
                          child: viewtableData.isNotEmpty
                              ? Responsive.isDesktop(context)
                                  ? SingleChildScrollView(
                                      padding: const EdgeInsets.all(16),
                                      child: Container(
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                              color: Colors.grey[300]!),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Theme(
                                          data: Theme.of(context).copyWith(
                                            dividerColor: Colors.grey[200],
                                          ),
                                          child: DataTable(
                                            headingRowColor:
                                                MaterialStateProperty.all(
                                                    Colors.grey[100]),
                                            dataRowColor: MaterialStateProperty
                                                .resolveWith(
                                                    (states) => Colors.white),
                                            columnSpacing: 20,
                                            headingTextStyle: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.blue[900],
                                              fontSize: 13,
                                            ),
                                            dataTextStyle: const TextStyle(
                                              color: Colors.black87,
                                              fontSize: 13,
                                            ),
                                            columns: const [
                                              DataColumn(
                                                  label: Text('Warehouse')),
                                              DataColumn(
                                                  label: Text('Line No')),
                                              DataColumn(
                                                  label: Text('Item Code')),
                                              DataColumn(
                                                  label: Text('Description')),
                                              DataColumn(
                                                  label: Text('Quantity')),
                                              DataColumn(
                                                  label: Text('Dispatch Qty')),
                                            ],
                                            rows: viewtableData
                                                .asMap()
                                                .entries
                                                .map((entry) {
                                              final index = entry.key;
                                              final item = entry.value;
                                              final isEven = index % 2 == 0;
                                              return DataRow(
                                                color:
                                                    MaterialStateProperty.all(
                                                        isEven
                                                            ? Colors.white
                                                            : Colors.grey[50]),
                                                cells: [
                                                  DataCell(Text(
                                                      item['WAREHOUSE_NAME']
                                                              ?.toString() ??
                                                          '')),
                                                  DataCell(Text(
                                                      item['LINE_NUMBER']
                                                              ?.toString() ??
                                                          '')),
                                                  DataCell(Text(
                                                      item['ITEM_CODE']
                                                              ?.toString() ??
                                                          '',
                                                      style: const TextStyle(
                                                          fontWeight: FontWeight
                                                              .w500))),
                                                  DataCell(Text(
                                                      item['DESCRIPTION']
                                                              ?.toString() ??
                                                          '')),
                                                  DataCell(Text(
                                                    item['QUANTITY']
                                                            ?.toString() ??
                                                        '',
                                                    style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            Colors.green[700]),
                                                  )),
                                                  DataCell(Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 8,
                                                        vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.blue[50],
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              4),
                                                      border: Border.all(
                                                          color: Colors
                                                              .blue[100]!),
                                                    ),
                                                    child: Text(
                                                        item['DISPATCH_QTY']
                                                                ?.toString() ??
                                                            '0',
                                                        style: TextStyle(
                                                            color: Colors
                                                                .blue[800],
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                  )),
                                                ],
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      ),
                                    )
                                  : ListView.builder(
                                      padding: const EdgeInsets.all(12),
                                      itemCount: viewtableData.length,
                                      itemBuilder: (context, index) {
                                        final item = viewtableData[index];
                                        return Card(
                                          elevation: 2,
                                          margin:
                                              const EdgeInsets.only(bottom: 12),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8)),
                                          child: Padding(
                                            padding: const EdgeInsets.all(12.0),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      'Line #${item['LINE_NUMBER'] ?? ''}',
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color:
                                                              Colors.grey[600],
                                                          fontWeight:
                                                              FontWeight.bold),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: Colors.blue[50],
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(4),
                                                        border: Border.all(
                                                            color: Colors
                                                                .blue[100]!),
                                                      ),
                                                      child: Text(
                                                          'Dispatch: ${item['DISPATCH_QTY'] ?? '0'}',
                                                          style: TextStyle(
                                                              color: Colors
                                                                  .blue[800],
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold)),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  item['ITEM_CODE']
                                                          ?.toString() ??
                                                      '',
                                                  style: const TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Colors.black87),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  item['DESCRIPTION']
                                                          ?.toString() ??
                                                      '',
                                                  style: TextStyle(
                                                      fontSize: 13,
                                                      color: Colors.grey[700]),
                                                ),
                                                const SizedBox(height: 8),
                                                const Divider(height: 1),
                                                const SizedBox(height: 8),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Expanded(
                                                        child: Text(
                                                            'Warehouse: ${item['WAREHOUSE_NAME'] ?? ''}',
                                                            style: TextStyle(
                                                                fontSize: 12,
                                                                color:
                                                                    Colors.grey[
                                                                        800]))),
                                                    Row(
                                                      children: [
                                                        Text('Qty: ',
                                                            style: TextStyle(
                                                                fontSize: 13,
                                                                color:
                                                                    Colors.grey[
                                                                        600])),
                                                        Text(
                                                          item['QUANTITY']
                                                                  ?.toString() ??
                                                              '',
                                                          style: TextStyle(
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: Colors
                                                                  .green[700]),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                )
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    )
                              : Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.search_off,
                                          size: 64, color: Colors.grey[300]),
                                      const SizedBox(height: 16),
                                      Text(
                                        "No Items Found",
                                        style: TextStyle(
                                            fontSize: 18,
                                            color: Colors.grey[500],
                                            fontWeight: FontWeight.w500),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    ).then((_) {
      setState(() {
        isDialogOpen = false;
        viewtableData = []; // clear previous data on close
      });
    });
  }

  Future<void> _createRequest() async {
    final IpAddress = await getActiveIpAddress();
    // Use the hardcoded IP from the prompt if needed, but using dynamic IP is safer if available.
    // However, the prompt specifically gave: http://192.168.10.110:8008/NewOutbound/create_dispatch_for_Auto_Generate/
    // I will use IpAddress variable as per existing code convention which likely fetches the base URL.
    final String url = '$IpAddress/create_dispatch_for_Auto_Generate/';

    // Construct the body as requested
    // {
    //     "CREATION_DATE": "2026-01-03",
    //     "CREATED_BY": "Admin",
    //     "FLAG": "A"
    // }
    final Map<String, dynamic> body = {
      "CREATION_DATE": DateFormat('yyyy-MM-dd').format(DateTime.now()),
      "CREATED_BY":
          '$salesloginno - $saveloginname', // Hardcoded as per request
      "FLAG": "A",
      "TO_WAREHOUSE": "$saleslogiOrgwarehousename"
    };

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: json.encode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final Map<String, dynamic> responseData = json.decode(response.body);
        if (responseData['status'] == 'success') {
          _showSuccessDialog(
              responseData['message'] ?? 'Successfully Created Request.');
        } else {
          // Handle API reported error if needed, or just show the message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: ${responseData['message']}')),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Failed to create request. Status: ${response.statusCode}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error connecting to server: $e')),
      );
    }
  }

  void _showConfirmationDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.rectangle,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10.0,
                  offset: Offset(0.0, 10.0),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50], // Light blue for question
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.help_outline,
                    size: 40,
                    color: Colors.blue[800],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Confirm Request Creation',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Are you sure you want to create this Request?',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.black54,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.grey[300]!),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _createRequest(); // Call the API method
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[800],
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Yes, Create',
                          style: TextStyle(
                              color: Colors.white, fontWeight: FontWeight.bold),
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
    );
  }

  void _showSuccessDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent closing by clicking outside
      builder: (BuildContext context) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            width: 400,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.rectangle,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 10.0,
                  offset: Offset(0.0, 10.0),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green[50], // Light green for success
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle,
                    size: 50,
                    color: Colors.green[600],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Success',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.black54,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      fetchlivestagingreports(); // Refresh the page data
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[600],
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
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

  Widget _buildInfoRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Tooltip(
            message: value,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  void Checkstatus() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          content: Row(
            children: [
              Icon(Icons.warning, color: Color.fromARGB(255, 198, 179, 10)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Kindly select the From and To Date',
                  style: TextStyle(fontSize: 15, color: Colors.black),
                ),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(2.0),
                ),
                backgroundColor: subcolor,
                minimumSize: Size(30.0, 28.0),
              ),
              child: Text('Ok',
                  style: TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ],
        );
      },
    );
  }

  List<Map<String, dynamic>> viewtableData = [];
  bool _isLoading = false;

  Future<void> fetchPickmanData(String invoiceNo) async {
    final IpAddress = await getActiveIpAddress();
    final url =
        '$IpAddress/undelivered_Request_invoice_details/?INVOICE_NUMBER=$invoiceNo';
    print("Fetching data from URL: $url");

    setState(() {
      _isLoading = true;
    });

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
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
            // viewtableData is already empty or will be cleared on close
          });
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

  // Add this method for logging (assuming it exists)
  void postLogData(String screenName, String action) {
    // Implement your logging logic here
    print('Log: $screenName - $action');
  }
}

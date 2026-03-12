import 'dart:convert';

import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/constaints.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Dispatch_Confirmation_Report_Main_Page extends StatefulWidget {
  const Dispatch_Confirmation_Report_Main_Page({super.key});

  @override
  State<Dispatch_Confirmation_Report_Main_Page> createState() =>
      _Dispatch_Confirmation_Report_Main_PageState();
}

class _Dispatch_Confirmation_Report_Main_PageState
    extends State<Dispatch_Confirmation_Report_Main_Page> {
  final ScrollController _horizontalScrollController = ScrollController();

  final TextEditingController ProductCodeController = TextEditingController();

  TextEditingController scannedqtyController = TextEditingController(text: '0');
  final TextEditingController salesserialnoController = TextEditingController();
  final ScrollController _horizontalScrollController1 = ScrollController();

  List<Map<String, dynamic>> filteredData = [];

  @override
  void initState() {
    super.initState();
    fetchAccessControl();
    _loadSalesmanName();
    fetchlivestagingreports();

    postLogData("Dispatch Confirmation Report", "Opened");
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

              print('Access Control List: $accessControl');
            } else {
              print('Access control data is not available for user $uniqueId.');
            }
            return;
          }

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

    postLogData("Dispatch Confirmation Report", "Closed");
    super.dispose();
  }

  String? saveloginname = '';

  String? saveloginrole = '';
  String? salesloginno = '';

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
      saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Salesman';
      salesloginno = prefs.getString('salesloginno') ?? '';
    });
  }

  String formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      final DateTime parsedDate = DateTime.parse(dateStr);
      return DateFormat('dd-MMM-yyyy').format(parsedDate);
    } catch (e) {
      print("Error parsing date: $e");
      return '';
    }
  }

  Future<void> fetchlivestagingreports() async {
    final IpAddress = await getActiveIpAddress();
    // Updated URL
    final String url = '$IpAddress/Get_dispatch_confirmation_details/';

    print("Fetching Main List from URL: $url");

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
              'dispatchno': item['DISPATCH_NUMBER']?.toString() ?? '',
              'dispatchDate': item['DISPATCH_DATE']?.toString() ?? '',
              'cusno': item['CUSTOMER_NUMBER']?.toString() ?? '',
              'salesmanno': item['SALESMAN_NUMBER']?.toString() ?? '',
              'salesmanname': item['SALESMAN_NAME']?.toString() ?? '',
              'orgId': item['ORG_ID']?.toString() ?? '',
              'cusAcceptDate': item['CUS_ACCEPT_DATE']?.toString() ?? '',
              'totalItems': item['Total_Item_Count']?.toString() ?? '0',
              'totalDispatchQty':
                  item['Total_Dispatch_Qty']?.toString() ?? '0.0',
              'totalAcceptQty':
                  item['Total_Customer_Acpt_Qty']?.toString() ?? '0.0',
            };
          }).toList();

          tableData = List.from(filteredData);
          _isLoadingData = false;
          _currentPage = 1;
          _filterDataByDate();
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
    // double screenWidth = MediaQuery.of(context).size.width;
    // Unused variable
    return Scaffold(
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
                                Icon(Icons.fact_check, size: 28),
                                SizedBox(width: 10),
                                Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: Text(
                                    'Dispatch Confirmation Report View',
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
                    height: MediaQuery.of(context).size.height * 0.85,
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
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(top: 15),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: Responsive.isDesktop(context)
                                                ? 200
                                                : 150,
                                            height: 33,
                                            color: Colors.grey[200],
                                            child: TextFormField(
                                              controller: deliverynocontroller,
                                              focusNode:
                                                  entereddeliveryidfocusnode,
                                              onFieldSubmitted: (_) =>
                                                  _fieldFocusChange(
                                                      context,
                                                      entereddeliveryidfocusnode,
                                                      Searchfocusnode),
                                              onChanged: (value) {
                                                setState(() {
                                                  _filterDataByDate();
                                                });
                                              },
                                              decoration: InputDecoration(
                                                hintText: 'Enter Dispatch No',
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.zero,
                                                ),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 10.0,
                                                        horizontal: 10.0),
                                                filled: true,
                                                fillColor: Color.fromARGB(
                                                    255, 255, 255, 255),
                                              ),
                                              style: textBoxstyle,
                                            ),
                                          ),
                                          SizedBox(width: 16),
                                          Container(
                                            height: 32,
                                            decoration: BoxDecoration(
                                                color: buttonColor),
                                            child: ElevatedButton(
                                                focusNode: Searchfocusnode,
                                                onPressed: () async {
                                                  if (deliverynocontroller
                                                      .text.isEmpty) {
                                                    Checkstatus();
                                                  } else {
                                                    await fetchlivestagingreports();
                                                    await _filterDataByDate();
                                                  }
                                                  postLogData(
                                                      "Dispatch Confirmation Report",
                                                      "Search");
                                                },
                                                style: ElevatedButton.styleFrom(
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  minimumSize:
                                                      const Size(45.0, 20.0),
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                ),
                                                child: Text(
                                                  'Search',
                                                  style: TextStyle(
                                                      color: Colors.white),
                                                )),
                                          ),
                                          SizedBox(width: 16),
                                          Container(
                                            height: 32,
                                            decoration: BoxDecoration(
                                                color: buttonColor),
                                            child: ElevatedButton(
                                                onPressed: () async {
                                                  await fetchlivestagingreports();
                                                  deliverynocontroller.clear();
                                                  postLogData(
                                                      "Dispatch Confirmation Report",
                                                      "Clear");
                                                },
                                                style: ElevatedButton.styleFrom(
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  minimumSize:
                                                      const Size(45.0, 20.0),
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                ),
                                                child: Text(
                                                  'Clear',
                                                  style: TextStyle(
                                                      color: Colors.white),
                                                )),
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

  _filterDataByDate() {
    final deliverid = deliverynocontroller.text.trim();
    print("Filtering by delivery ID: $deliverid");

    try {
      setState(() {
        _currentPage = 1;

        if (deliverid.isEmpty) {
          filteredData = List.from(tableData);
        } else {
          filteredData = tableData.where((entry) {
            try {
              return entry['dispatchno']
                  .toString()
                  .toLowerCase()
                  .contains(deliverid.toLowerCase());
            } catch (e) {
              print("Error filtering entry: ${entry['dispatchno']} - $e");
              return false;
            }
          }).toList();
        }

        _totalPages = (filteredData.length / _rowsPerPage).ceil();
        if (_totalPages == 0) _totalPages = 1;
        print("Found ${filteredData.length} matching records");
      });
    } catch (e) {
      print("Error in _filterDataByDate: $e");
      setState(() {
        filteredData = [];
        _currentPage = 1;
        _totalPages = 1;
      });
    }
  }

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
                'Kindly Enter All feilds?...',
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

    // Updated column widths for new data structure
    final columnWidths = {
      'sno': screenWidth * 0.04,
      'dispatchNo': screenWidth * 0.12,
      'date': screenWidth * 0.10,
      'customerNo': screenWidth * 0.1,
      'salesmanName': screenWidth * 0.20,
      'items': screenWidth * 0.06,
      'dispatchQty': screenWidth * 0.08,
      'acceptQty': screenWidth * 0.08,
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

    return Column(
      children: [
        Container(
          width: screenWidth * 0.86,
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
                width: screenWidth * 0.83,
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
                        child:
                            _buildTableBodyDesktop(columnWidths, paginatedData),
                      )
                    else
                      Container(
                        height: tableBodyHeight,
                        child: Center(
                          child: Text(
                            "No Data Found",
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
    );
  }

  Widget _buildTableHeaderDesktop(Map<String, double> columnWidths) {
    // Updated Headers
    final headers = [
      {'icon': Icons.format_list_numbered, 'label': 'Sno', 'key': 'sno'},
      {'icon': Icons.numbers, 'label': 'Dispatch No', 'key': 'dispatchNo'},
      {'icon': Icons.calendar_today, 'label': 'Date', 'key': 'date'},
      {'icon': Icons.account_circle, 'label': 'Cust No', 'key': 'customerNo'},
      {
        'icon': Icons.person_outline,
        'label': 'Salesman',
        'key': 'salesmanName'
      },
      {'icon': Icons.list_alt, 'label': 'Items Count', 'key': 'items'},
      {'icon': Icons.outbox, 'label': 'Dispatch Qty', 'key': 'dispatchQty'},
      {
        'icon': Icons.check_circle_outline,
        'label': 'Customer Acpt Qty',
        'key': 'acceptQty'
      },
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
                        overflow: TextOverflow.ellipsis,
                      ),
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
      child: ListView.builder(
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
      onTap: () => _showDetailsDialog(data),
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
              _buildTableCell(columnWidths['dispatchNo']!, data['dispatchno']),
              _buildTableCell(
                  columnWidths['date']!, formatDate(data['dispatchDate'])),
              _buildTableCell(columnWidths['customerNo']!, data['cusno']),
              _buildTableCell(
                  columnWidths['salesmanName']!, data['salesmanname']),
              _buildTableCell(columnWidths['items']!, data['totalItems']),
              _buildTableCell(
                  columnWidths['dispatchQty']!, data['totalDispatchQty']),
              _buildTableCell(
                  columnWidths['acceptQty']!, data['totalAcceptQty']),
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
    return Card(
      margin: const EdgeInsets.all(8.0),
      elevation: 2,
      child: InkWell(
        onTap: () => _showDetailsDialog(data),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCardRow(Icons.numbers, 'Dispatch No:', data['dispatchno']),
              _buildCardRow(Icons.calendar_today, 'Date:',
                  formatDate(data['dispatchDate'])),
              _buildCardRow(
                  Icons.account_circle, 'Customer No:', data['cusno']),
              _buildCardRow(Icons.person, 'Salesman:', data['salesmanname']),
              const SizedBox(height: 8),
              const Divider(),
              const Center(
                child: Text(
                  'Double tap for details',
                  style: TextStyle(color: Colors.blue, fontSize: 12),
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
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.blue),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: valueStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showDetailsDialog(Map<String, dynamic> data) {
    if (isDialogOpen) return;
    setState(() => isDialogOpen = true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
          elevation: 8,
          backgroundColor: Colors.white,
          child: Container(
            width: Responsive.isDesktop(context)
                ? MediaQuery.of(context).size.width * 0.7
                : MediaQuery.of(context).size.width * 0.95,
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              children: [
                // Professional Header Section
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.blue[900],
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.description,
                              color: Colors.white, size: 24),
                          const SizedBox(width: 12),
                          Text(
                            'Dispatch Details: ${data['dispatchno']}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),

                // Enhanced Header Info Grid
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.blue[50], // Light background for header info
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _buildInfoColumn("Creation Date",
                              formatDate(data['dispatchDate'])),
                          _buildInfoColumn("Customer No", "${data['cusno']}"),
                          _buildInfoColumn("Salesman No - Name",
                              "${data['salesmanno']} - ${data['salesmanname']}"),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _buildInfoColumn("Customer Accept Date",
                              formatDate(data['cusAcceptDate'])),
                          _buildInfoColumn(
                              "Total Items Count", data['totalItems']),
                          _buildInfoColumn("", ""),
                        ],
                      ),
                    ],
                  ),
                ),

                // Content Section (Table) using FutureBuilder
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: fetchPickmanData(data['dispatchno']),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      } else if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Error loading details: ${snapshot.error}',
                            style: TextStyle(color: Colors.red),
                          ),
                        );
                      } else {
                        final viewtableData = snapshot.data ?? [];
                        return Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: viewtableData.isNotEmpty
                              ? Column(
                                  children: [
                                    Expanded(
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.vertical,
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Theme(
                                            data: Theme.of(context).copyWith(
                                              dividerColor: Colors.grey[300],
                                            ),
                                            child: DataTable(
                                              headingRowColor:
                                                  MaterialStateProperty.all(
                                                      Colors.grey[200]),
                                              dataRowColor:
                                                  MaterialStateProperty
                                                      .resolveWith((states) =>
                                                          Colors.white),
                                              border: TableBorder.all(
                                                  color: Colors.grey[300]!,
                                                  width: 1.0,
                                                  borderRadius:
                                                      BorderRadius.circular(4)),
                                              columnSpacing: 20,
                                              horizontalMargin: 15,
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
                                                    label: Text('Line No')),
                                                DataColumn(
                                                    label: Text('Item Code')),
                                                DataColumn(
                                                    label: Text('Dis Qty')),
                                                DataColumn(
                                                    label: Text('Acc Qty')),
                                                DataColumn(
                                                    label: Text('Acc Date')),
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
                                                              : Colors
                                                                  .grey[50]),
                                                  cells: [
                                                    DataCell(Text(
                                                        item['LINE_NUMBER']
                                                                ?.toString() ??
                                                            '')),
                                                    DataCell(Text(
                                                        item['ITEM_CODE']
                                                                ?.toString() ??
                                                            '',
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight
                                                                    .w500))),
                                                    DataCell(Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 12,
                                                          vertical: 4),
                                                      child: Text(
                                                        item['DISPATCH_QTY']
                                                                ?.toString() ??
                                                            '',
                                                      ),
                                                    )),
                                                    DataCell(Text(
                                                        item['CUS_ACCEPT_QTY']
                                                                ?.toString() ??
                                                            '0.0')),
                                                    DataCell(Text(formatDate(
                                                        item['CUS_ACCEPT_DATE']
                                                                ?.toString() ??
                                                            ''))),
                                                  ],
                                                );
                                              }).toList(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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
                        );
                      }
                    },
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
      });
    });
  }

  // Helper widget for header info
  Widget _buildInfoColumn(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
          SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: Colors.black87,
                  fontSize: 14,
                  fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis),
        ],
      ),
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
                  'Kindly Enter Dispatch No',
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

  Future<List<Map<String, dynamic>>> fetchPickmanData(
      String dispatchNumber) async {
    final IpAddress = await getActiveIpAddress();
    final url =
        '$IpAddress/Get_dispatch_confirmation_details/?DISPATCH_NUMBER=$dispatchNumber';
    print("Fetching Details from URL: $url");

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> data = json.decode(decodedBody);

        return List<Map<String, dynamic>>.from(data);
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      if (e is FormatException) {
        print('Invalid JSON format: $e');
        throw Exception('Invalid Data Format');
      } else if (e is http.ClientException) {
        print('HTTP client error: $e');
        throw Exception('Network Error');
      } else {
        print('Unknown error: $e');
        throw e;
      }
    }
  }

  void postLogData(String screenName, String action) {
    print('Log: $screenName - $action');
  }
}

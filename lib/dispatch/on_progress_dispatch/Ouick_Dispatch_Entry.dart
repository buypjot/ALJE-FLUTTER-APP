import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:http/http.dart' as http;
import '../../Database/IpAddress.dart';
import '../../components/Responsive.dart';
import '../../components/Style.dart';

class Quick_Dispatch_Entry_Form extends StatefulWidget {
  final Function quickBilltogglePage;

  Quick_Dispatch_Entry_Form({
    super.key,
    required this.quickBilltogglePage,
  });

  @override
  State<Quick_Dispatch_Entry_Form> createState() =>
      _Quick_Dispatch_Entry_FormState();
}

class _Quick_Dispatch_Entry_FormState extends State<Quick_Dispatch_Entry_Form> {
  bool _isLoading = true;
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  TextEditingController _ReqnoController = TextEditingController();
  TextEditingController _InvoiceNumberController = TextEditingController();
  TextEditingController _CustomerNameController = TextEditingController();
  TextEditingController _CustomerSiteController = TextEditingController();
  TextEditingController _CustomerNumberController = TextEditingController();
  TextEditingController _SalesmanNameController = TextEditingController();
  TextEditingController _SalesmanNoController = TextEditingController();

  List<Map<String, dynamic>> tableData = [];
  List<TextEditingController> _controllers = [];
  List<FocusNode> _focusNodes = [];

  @override
  void initState() {
    super.initState();
    _initializeEmptyControllers();
    fetchDataReqnO();
  }

  void _initializeEmptyControllers() {
    _controllers = [];
    _focusNodes = [];
  }

  Future<void> fetchDataReqnO() async {
    if (!mounted) return;

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? saleslogiOrgwarehousename =
          prefs.getString('saleslogiOrgwarehousename') ?? '';
      String? reqedid = prefs.getString('reqno');
      String? reqno = reqedid;

      if (reqno == null || reqno.isEmpty) {
        print("No reqno found in shared preferences");
        return;
      }

      final IpAddress = await getActiveIpAddress();
      String urlpathname = 'filtered_dispatchrequest';

      final response = await http.get(Uri.parse(
          '$IpAddress/$urlpathname/$reqno/$saleslogiOrgwarehousename/'));

      print("URL: $IpAddress/$urlpathname/$reqno/$saleslogiOrgwarehousename/");

      if (response.statusCode == 200) {
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> responseData = json.decode(decodedBody);

        if (responseData.isEmpty || responseData[0] == null) {
          print("Empty or invalid response data");
          if (mounted) {
            setState(() {
              _isLoading = false;
              tableData = [];
            });
          }
          return;
        }

        final data = responseData[0];

        if (mounted) {
          setState(() {
            _ReqnoController.text = _safeToString(data['REQ_ID']);

            _SalesmanNoController.text = _safeToString(data['SALESMAN_NO']);
            _SalesmanNameController.text = _safeToString(data['SALESMAN_NAME']);
            _CustomerNumberController.text =
                _safeToString(data['CUSTOMER_NUMBER']);
            _CustomerNameController.text = _safeToString(data['CUSTOMER_NAME']);
            _CustomerSiteController.text =
                _safeToString(data['CUSTOMER_SITE_ID']);

            tableData = [];

            if (data['TABLE_DETAILS'] != null &&
                data['TABLE_DETAILS'] is List) {
              for (var item in data['TABLE_DETAILS']) {
                tableData.add({
                  'Row_id': _safeToString(item['ID']),
                  'id': _safeToString(item['LINE_NUMBER']),
                  'undel_id': (item['UNDEL_ID'] == null ||
                          item['UNDEL_ID'].toString().isEmpty)
                      ? '0'
                      : _safeToString(item['UNDEL_ID']),
                  'invoiceno': _safeToString(item['INVOICE_NUMBER']),
                  'itemcode': _safeToString(item['INVENTORY_ITEM_ID']),
                  'itemdetails': _safeToString(item['ITEM_DESCRIPTION']),
                  'customer_trx_id': _safeToString(item['CUSTOMER_TRX_ID']),
                  'customer_trx_line_id':
                      _safeToString(item['CUSTOMER_TRX_LINE_ID']),
                  'invoiceQty':
                      _safeParseDouble(item['TOT_QUANTITY']).toString(),
                  'totaldisreqqty':
                      _safeParseDouble(item['DISPATCHED_QTY']).toString(),
                  'disreqqty': _safeParseDouble(item['DISPATCHED_BY_MANAGER'])
                      .toString(),
                  'balanceqty':
                      _safeParseDouble(item['BALANCE_QTY']).toString(),
                  'sendqty': '0',
                  'dispatchqty': '0',
                  'status': 'Pending',
                  'amount': _safeParseDouble(item['AMOUNT']).toString(),
                  'item_cost': _safeParseDouble(item['ITEM_COST']).toString(),
                });
              }
              print("Table data loaded: ${tableData.length} items");
              _initializeControllers();
            }
            _isLoading = false;
          });
        }
      } else {
        print(
            'Failed to load dispatch request details: ${response.statusCode}');
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error in fetchDataReqnO: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _safeToString(dynamic value) {
    if (value == null) return '';
    return value.toString();
  }

  double _safeParseDouble(dynamic value) {
    if (value == null) return 0.0;
    try {
      if (value is int) return value.toDouble();
      if (value is double) return value;
      if (value is String) return double.tryParse(value) ?? 0.0;
      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }

  void _initializeControllers() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var focusNode in _focusNodes) {
      focusNode.dispose();
    }

    _controllers = List.generate(
        tableData.length, (index) => TextEditingController(text: "0"));
    _focusNodes = List.generate(tableData.length, (index) => FocusNode());
  }

  Future<bool> saveDispatchRequest(
      [Map<int, List<Map<String, dynamic>>>? pickedDetails]) async {
    final IpAddress = await getActiveIpAddress();
    final String apiUrl = "$IpAddress/save_dispatch_request/";

    SharedPreferences prefs = await SharedPreferences.getInstance();
    String warehouseName = prefs.getString('saleslogiOrgwarehousename') ?? '';
    String managerNo = prefs.getString('salesloginno') ?? '';
    String managerName = prefs.getString('saveloginname') ?? '';

    String reqno = _ReqnoController.text.trim();

    try {
      List<Map<String, dynamic>> tabledatas = [];

      // ---------------------------------------------------------
      // BUILD tabledatas ARRAY
      // ---------------------------------------------------------
      for (int i = 0; i < tableData.length; i++) {
        String qtyText = _controllers[i].text.trim();
        double qtyValue = double.tryParse(qtyText) ?? 0;

        if (qtyValue <= 0) continue; // skip rows with 0 qty

        final row = tableData[i];

        // If we have specific picked details for this row, use them
        if (pickedDetails != null && pickedDetails.containsKey(i)) {
          List<Map<String, dynamic>> details = pickedDetails[i]!;

          for (var detail in details) {
            tabledatas.add({
              "REQ_ID": reqno,
              "SALESMAN_NO": _SalesmanNoController.text,
              "SALESMAN_NAME": _SalesmanNameController.text.trim(),
              "CUSTOMER_NUMBER": _CustomerNumberController.text.trim(),
              "CUSTOMER_NAME": _CustomerNameController.text.trim(),
              "CUSTOMER_SITE_ID": _CustomerSiteController.text.trim(),
              "UNDEL_ID": row['undel_id'] ?? "0",
              "INVOICE_NUMBER": row['invoiceno'] ?? "",
              "INVENTORY_ITEM_ID": row['itemcode'] ?? "",
              "LINE_NUMBER": row['id']?.toString() ?? "",
              "CUSTOMER_TRX_ID": row['customer_trx_id'] ?? "",
              "CUSTOMER_TRX_LINE_ID": row['customer_trx_line_id'] ?? "",
              "ITEM_DESCRIPTION": row['itemdetails'] ?? "",
              "DISPATCHED_QTY":
                  double.tryParse(row['totaldisreqqty'].toString()) ?? 0,
              "SCAN_QTY": detail['qty'],
              "ITEM_LOCATION_CODE": detail['locCode'] ?? "",
              "ITEM_LOCATION_BARCODE": detail['locBarcode'] ?? "",
            });
          }
        } else {
          // Fallback to original logic (should not really be reached if called from _onRequestForDelivery with validation)
          tabledatas.add({
            "REQ_ID": reqno,
            "SALESMAN_NO": _SalesmanNoController.text,
            "SALESMAN_NAME": _SalesmanNameController.text.trim(),
            "CUSTOMER_NUMBER": _CustomerNumberController.text.trim(),
            "CUSTOMER_NAME": _CustomerNameController.text.trim(),
            "CUSTOMER_SITE_ID": _CustomerSiteController.text.trim(),
            "UNDEL_ID": row['undel_id'] ?? "0",
            "INVOICE_NUMBER": row['invoiceno'] ?? "",
            "INVENTORY_ITEM_ID": row['itemcode'] ?? "",
            "LINE_NUMBER": row['id']?.toString() ?? "",
            "CUSTOMER_TRX_ID": row['customer_trx_id'] ?? "",
            "CUSTOMER_TRX_LINE_ID": row['customer_trx_line_id'] ?? "",
            "ITEM_DESCRIPTION": row['itemdetails'] ?? "",
            "DISPATCHED_QTY":
                double.tryParse(row['totaldisreqqty'].toString()) ?? 0,
            "SCAN_QTY": qtyValue.toInt(),
          });
        }
      }

      if (tabledatas.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Kindly enter a scan quantity greater than 0")),
        );
        return false;
      }

      // ---------------------------------------------------------
      // FINAL BODY TO SEND
      // ---------------------------------------------------------
      Map<String, dynamic> requestBody = {
        "REQ_ID": reqno,
        "TO_WAREHOUSE": warehouseName,
        "MANAGER_NO": managerNo,
        "MANAGER_NAME": managerName,
        "tabledatas": tabledatas,
      };

      // print("📤 Sending Body:$requestBody");
      // print(const JsonEncoder.withIndent('  ').convert(requestBody));

      // ---------------------------------------------------------
      // API CALL
      // ---------------------------------------------------------
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(requestBody),
      );

      print("📥 API Response (${response.statusCode}): ");

      // ---------------------------------------------------------
      // SUCCESS RESPONSE HANDLING
      // ---------------------------------------------------------
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data["status"] == "success" && data["req_no"] != null) {
          String req = data["req_no"].toString();
          String pick = data["pick_id"].toString();
          String pickQty = data["pick_qty"].toString();

          widget.quickBilltogglePage(
            req,
            pick,
            _CustomerNumberController.text.trim(),
            _CustomerNameController.text.trim(),
            _CustomerSiteController.text.trim(),
            pickQty,
          );

          return true;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data["message"] ?? "Unknown response")),
          );
          return false;
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Error ${response.statusCode}: ${response.body}")),
        );
        return false;
      }
    } catch (e) {
      print("❌ Exception: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Exception: $e")),
      );
      return false;
    }
  }

  Future<List<dynamic>> _fetchItemLocations(String itemCode) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();
    final url =
        Uri.parse('$IpAddress/item-available-locations/?item_code=$itemCode');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map<String, dynamic> && data['locations'] != null) {
          return data['locations'];
        }
      }
    } catch (e) {
      print('Error fetching locations: $e');
    }
    return [];
  }

  // Function to handle Request for Delivery button press
  Future<void> _onRequestForDelivery() async {
    // Print all table data with qty picking values
    print("=== REQUEST FOR DELIVERY DATA ===");
    print("Req ID: ${_ReqnoController.text}");
    print("Invoice Number: ${_InvoiceNumberController.text}");
    print("Customer Number: ${_CustomerNumberController.text}");
    print("Customer Name: ${_CustomerNameController.text}");
    print("=== ITEMS WITH QTY PICKING ===");

    // First validate if any quantity is entered
    bool hasValidQuantity = false;
    List<int> validIndices = [];

    for (int i = 0; i < tableData.length; i++) {
      String qtyText = _controllers[i].text.trim();
      double qtyValue = double.tryParse(qtyText) ?? 0;

      if (qtyValue > 0) {
        hasValidQuantity = true;
        validIndices.add(i);
      }
    }

    if (!hasValidQuantity) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                "Error: Kindly enter quantity greater than 0 for at least one item")),
      );
      return;
    }

    // Show loading while fetching locations for all items
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Center(child: CircularProgressIndicator());
      },
    );

    List<Map<String, dynamic>> multiItemData = [];

    // Fetch locations for all valid items
    for (int index in validIndices) {
      String itemCode = tableData[index]['itemcode'];
      String itemDesc = tableData[index]['itemdetails'];
      double requiredQty = double.tryParse(_controllers[index].text) ?? 0;

      List<dynamic> locations = await _fetchItemLocations(itemCode);

      multiItemData.add({
        'index': index,
        'itemCode': itemCode,
        'itemDescription': itemDesc,
        'requiredQty': requiredQty,
        'availableLocations': locations,
      });
    }

    Navigator.of(context).pop(); // Close loading

    // Show Multi-Item Selection Dialog
    final pickedDetails =
        await showDialog<Map<int, List<Map<String, dynamic>>>>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return MultiItemLocationSelectionDialog(
          items: multiItemData,
        );
      },
    );

    if (pickedDetails == null) {
      // User cancelled
      return;
    }

    // Show loading dialog for saving
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 20),
                Text("Submitting request..."),
              ],
            ),
          ),
        );
      },
    );

    // Call the save function with picked details
    bool success = await saveDispatchRequest(pickedDetails);

    // Close loading dialog
    Navigator.of(context).pop();
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 4,
          icon: Icon(
            success ? Icons.check_circle : Icons.error,
            color: success ? Colors.green : Colors.red,
            size: 48,
          ),
          title: Text(
            success ? "Request Submitted" : "Request Failed",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: success ? Colors.green : Colors.red,
            ),
          ),
          content: Text(
            success
                ? "Quick Dispatch has been submitted successfully!"
                : "Failed to submit Quick Dispatch. Kindly try again.",
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                if (success) {
                  Navigator.pop(
                      context); // Close the current screen if successful
                }

                Navigator.of(context).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: success ? Colors.green : Colors.red,
              ),
              child: Text("OK"),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();

    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var focusNode in _focusNodes) {
      focusNode.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.75,
      child: Column(
        children: [
          // HEADER
          Container(
            padding: EdgeInsets.all(10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Quick Dispatch Entry",
                  style: HeadingStyle,
                ),
                InkWell(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Icon(Icons.close, color: Colors.black, size: 22),
                ),
              ],
            ),
          ),

          // INFORMATION FIELDS
          Container(
            padding: EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _buildInfoField("Req ID", _ReqnoController, 120),
                    SizedBox(width: 15),
                    _buildInfoField(
                        "Customer No", _CustomerNumberController, 120),
                    SizedBox(width: 15),
                    _buildInfoField(
                        "Customer Name", _CustomerNameController, 250),
                  ],
                ),
              ],
            ),
          ),

          // BODY - TABLE
          Expanded(
            child: _buildTable(),
          ),

          // REQUEST FOR DELIVERY BUTTON
          Container(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  offset: Offset(0, -2),
                  blurRadius: 10,
                ),
              ],
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.green.shade600, Colors.green.shade800],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.green.shade200,
                        offset: Offset(0, 4),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _onRequestForDelivery,
                    icon: Icon(Icons.local_shipping_rounded, size: 22),
                    label: Text(
                      "Request for Delivery",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shadowColor: Colors.transparent,
                      padding:
                          EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoField(
      String label, TextEditingController controller, double width) {
    return Container(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 4),
          Container(
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey[400]!),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Center(
              child: TextField(
                controller: controller,
                readOnly: true,
                textAlign: TextAlign.center, // Center align text
                decoration: InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10),
                  isDense: true,
                ),
                style: TextStyle(fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool isChecked = false;

  String _removeDecimalIf(dynamic value) {
    if (value is double) {
      return value.truncate().toString();
    } else if (value is String) {
      double? parsedValue = double.tryParse(value);
      if (parsedValue != null) {
        return parsedValue.truncate().toString();
      }
      return value;
    }
    return value.toString();
  }

  List<double> columnWidths = [100, 80, 120, 450, 130, 120, 140, 100];

  Widget _buildTable() {
    isChecked = false;

    double screenHeight = MediaQuery.of(context).size.height;
    double widthFactor = Responsive.isDesktop(context) ? 0.79 : 1.7;
    double heightFactor =
        Responsive.isDesktop(context) ? screenHeight * 0.3 : 250;
    double rowHeight = Responsive.isDesktop(context) ? 25 : 30;

    List<Map<String, dynamic>> headers = [
      {"icon": Icons.receipt_long, "text": "Invoice.No"},
      {"icon": Icons.format_list_numbered, "text": "I.lineNo"},
      {"icon": Icons.qr_code, "text": "Item Code"},
      {"icon": Icons.info_outline, "text": "Item Description"},
      {"icon": Icons.inventory, "text": "Qty.Invoiced"},
      {"icon": Icons.add_shopping_cart, "text": "Qty.Req"},
      {"icon": Icons.local_shipping, "text": "Qty.Picking"},
      {"icon": Icons.verified, "text": "Status"},
    ];

    return Container(
      child: Stack(children: [
        ScrollbarTheme(
          data: ScrollbarThemeData(
            thumbColor: MaterialStateProperty.all(Colors.grey[600]),
            thumbVisibility: MaterialStateProperty.all(true),
            thickness: MaterialStateProperty.all(8),
            radius: const Radius.circular(10),
          ),
          child: Scrollbar(
            thumbVisibility: true,
            controller: _horizontalScrollController,
            child: SingleChildScrollView(
              controller: _horizontalScrollController,
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: heightFactor,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.grey[400]!, width: 1.0),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: headers.map((header) {
                                return Container(
                                  height: 40,
                                  width: columnWidths[headers
                                      .indexOf(header)], // Use fixed widths
                                  decoration: BoxDecoration(
                                    color: Color.fromARGB(255, 241, 238, 238),
                                    border: Border(
                                      top: BorderSide(
                                          color: Colors.grey.shade300),
                                      bottom: BorderSide(
                                          color: Colors.grey.shade300,
                                          width: 1.5),
                                      right: BorderSide(
                                          color: Colors.grey.shade300),
                                      left: headers.indexOf(header) == 0
                                          ? BorderSide(
                                              color: Colors.grey.shade300)
                                          : BorderSide.none,
                                    ),
                                  ),
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(header['icon'],
                                            size: 16,
                                            color: Colors.blueGrey.shade600),
                                        SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            header['text'],
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.blueGrey.shade800,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                        if (header['text'] == "Qty.Picking")
                                          StatefulBuilder(builder:
                                              (BuildContext context,
                                                  StateSetter setState) {
                                            return Tooltip(
                                              message: "Select All",
                                              child: Transform.scale(
                                                scale:
                                                    0.8, // Adjust the scale factor to make the checkbox smaller
                                                child: Checkbox(
                                                  value: isChecked,
                                                  activeColor:
                                                      Colors.blue.shade600,
                                                  onChanged: (value) {
                                                    setState(() {
                                                      isChecked =
                                                          value!; // Update the state
                                                      for (int i = 0;
                                                          i < tableData.length;
                                                          i++) {
                                                        double disreqQty = double.tryParse(
                                                                _removeDecimalIf(
                                                                    tableData[i]
                                                                        [
                                                                        'disreqqty'])) ??
                                                            0.0;
                                                        if (isChecked) {
                                                          _controllers[i].text =
                                                              disreqQty
                                                                  .toString();
                                                          tableData[i]
                                                                  ['sendqty'] =
                                                              disreqQty
                                                                  .toString(); // Update sendqty
                                                        } else {
                                                          _controllers[i].text =
                                                              ""; // Clear text
                                                          tableData[i]
                                                                  ['sendqty'] =
                                                              ""; // Clear sendqty if unchecked
                                                        }
                                                      }
                                                    });
                                                  },
                                                ),
                                              ),
                                            );
                                          })
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          if (_isLoading)
                            Padding(
                              padding: const EdgeInsets.only(top: 60.0),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (tableData.isNotEmpty)
                            ...tableData.asMap().entries.map((entry) {
                              int index = entry.key;
                              var data = entry.value;
                              return _buildRow(index, data);
                            }).toList()
                          else
                            Padding(
                              padding: const EdgeInsets.only(top: 60.0),
                              child: Text("No data available."),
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
      ]),
    );
  }

  Widget _buildRow(int index, Map<String, dynamic> data) {
    bool isEvenRow = index % 2 == 0;
    Color? rowColor = Color.fromARGB(224, 255, 255, 255);

    if (double.parse(data['disreqqty'] ?? '0') == 0) {
      return SizedBox.shrink(); // Return an empty widget if quantity is 0
    }

    return GestureDetector(
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.only(left: 0, right: 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildDataCell(data['invoiceno'] ?? '', rowColor,
                width: columnWidths[0]),
            _buildDataCell(data['id'] ?? '', rowColor, width: columnWidths[1]),
            _buildDataCell(data['itemcode'] ?? '', rowColor,
                width: columnWidths[2]),
            _buildDataCell(data['itemdetails'] ?? '', rowColor,
                width: columnWidths[3]),
            _buildDataCell(data['invoiceQty'] ?? '', rowColor,
                width: columnWidths[4]),
            _buildReqQtyCell(data, rowColor, width: columnWidths[5]),
            _buildTextFieldCell(index, data['disreqqty'] ?? '', rowColor,
                width: columnWidths[6]),
            _buildDataCell(data['status'], rowColor, width: columnWidths[7]),
          ],
        ),
      ),
    );
  }

  Widget _buildDataCell(String text, Color rowColor, {double width = 100}) {
    return Container(
      height: 35, // Increased height slightly
      width: width,
      decoration: BoxDecoration(
        color: rowColor,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300),
          right: BorderSide(color: Colors.grey.shade300),
          left: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: Center(
        // Center the content
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: SelectableText(
            text,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade800,
              fontFamily: 'Roboto',
            ),
            showCursor: false,
            cursorColor: Colors.blue,
            cursorWidth: 2.0,
            toolbarOptions: ToolbarOptions(copy: true, selectAll: true),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  Widget _buildReqQtyCell(Map<String, dynamic> data, Color rowColor,
      {double width = 100}) {
    return Container(
      width: width,
      height: 30,
      decoration: BoxDecoration(
        color: rowColor,
        border: Border.all(color: Color.fromARGB(255, 226, 225, 225)),
      ),
      child: Center(
        // Center the content
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Tooltip(
                message: "Total Dispatch Request Qty",
                child: Text(
                  data['totaldisreqqty'].toString(),
                  textAlign: TextAlign.center, // Center align text
                  style: TextStyle(
                    color: Color.fromARGB(255, 0, 128, 34),
                    fontSize: 11,
                  ),
                ),
              ),
              SizedBox(width: 5),
              Text(
                "-",
                textAlign: TextAlign.center, // Center align text
                style: TableRowTextStyle.copyWith(fontSize: 11),
              ),
              SizedBox(width: 5),
              Tooltip(
                message: "Pending Dispatch",
                child: Text(
                  data['disreqqty'].toString(),
                  textAlign: TextAlign.center, // Center align text
                  style: TextStyle(
                    color: Color.fromARGB(255, 147, 0, 0),
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextFieldCell(int index, String disreqqty, Color rowColor,
      {double width = 100}) {
    return Container(
      width: width,
      height: 30,
      decoration: BoxDecoration(
        color: rowColor,
        border: Border.all(color: Color.fromARGB(255, 226, 225, 225)),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.0),
          child: TextField(
            controller: index < _controllers.length
                ? _controllers[index]
                : TextEditingController(),
            focusNode:
                index < _focusNodes.length ? _focusNodes[index] : FocusNode(),
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (value) {
              if (!mounted) return;

              double enteredQty = double.tryParse(value) ?? 0.0;
              double balanceQtyDouble = double.tryParse(disreqqty) ?? 0.0;

              if (enteredQty > balanceQtyDouble) {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext context) {
                    return Dialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20.0),
                      ),
                      elevation: 10,
                      backgroundColor: Colors.white,
                      child: Container(
                        padding: EdgeInsets.all(30),
                        width: 450,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20.0),
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 15,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Warning Icon with Glow
                            Container(
                              padding: EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.orange.withOpacity(0.2),
                                    blurRadius: 10,
                                    spreadRadius: 2,
                                  )
                                ],
                              ),
                              child: Icon(
                                Icons.warning_rounded,
                                color: Colors.orange.shade700,
                                size: 40,
                              ),
                            ),
                            SizedBox(height: 25),

                            // Title
                            Text(
                              "Exceeded Quantity",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.blueGrey.shade800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            SizedBox(height: 15),

                            // Item Code Highlight
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade100),
                              ),
                              child: Text(
                                tableData[index]['itemcode'] ?? '',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade900,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ),
                            SizedBox(height: 20),

                            // Message
                            Text(
                              "You have entered more than the assigned quantity.\Kindly adjust your input.",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey.shade600,
                                height: 1.5,
                              ),
                            ),
                            SizedBox(height: 30),

                            // Action Button
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: () {
                                  if (mounted) {
                                    setState(() {
                                      _controllers[index].text = "0";
                                      tableData[index]['sendqty'] = "0";
                                    });
                                  }
                                  Navigator.of(context).pop();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue.shade600,
                                  foregroundColor: Colors.white,
                                  elevation: 2,
                                  shadowColor: Colors.blue.withOpacity(0.3),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Text(
                                  "ACKNOWLEDGE",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              } else {
                if (mounted) {
                  setState(() {
                    tableData[index]['sendqty'] = value;
                  });
                }
              }
            },
            textAlign: TextAlign.center, // Center align text
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              isDense: true,
            ),
            style: TextStyle(fontSize: 11),
          ),
        ),
      ),
    );
  }
}

class MultiItemLocationSelectionDialog extends StatefulWidget {
  final List<Map<String, dynamic>> items;

  const MultiItemLocationSelectionDialog({
    Key? key,
    required this.items,
  }) : super(key: key);

  @override
  _MultiItemLocationSelectionDialogState createState() =>
      _MultiItemLocationSelectionDialogState();
}

class _MultiItemLocationSelectionDialogState
    extends State<MultiItemLocationSelectionDialog> {
  // Store qty for each item -> location
  // Key: row index, Value: Map<LocationCode, Qty>
  Map<int, Map<String, int>> allPickedData = {};

  // Store manual qty for items without locations
  // Key: row index, Value: Qty
  Map<int, int> manualPickedData = {};

  @override
  void initState() {
    super.initState();
    // Initialize manual picked data for items with no locations to their required qty
    for (var item in widget.items) {
      if ((item['availableLocations'] as List).isEmpty) {
        manualPickedData[item['index']] =
            (item['requiredQty'] as double).toInt();
      }
    }
  }

  // Calculate total selected for a specific item index
  double getTotalSelected(int index) {
    double fromLocations = 0;
    if (allPickedData.containsKey(index)) {
      fromLocations =
          allPickedData[index]!.values.fold(0, (sum, qty) => sum + qty);
    }
    double manual = (manualPickedData[index] ?? 0).toDouble();
    return fromLocations + manual;
  }

  // Check if all items have their required quantities fulfilled
  bool get isAllValid {
    for (var item in widget.items) {
      if (getTotalSelected(item['index']) != (item['requiredQty'] as double)) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.all(20),
      child: Container(
        width: 700,
        height: 600,
        child: Column(
          children: [
            // Header
            Container(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(bottom: BorderSide(color: Colors.blue.shade100)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.checklist_rtl_rounded,
                          color: Colors.blue.shade800, size: 28),
                      SizedBox(width: 12),
                      Text(
                        "Dispatch Allocation",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue.shade900,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.grey.shade600),
                    onPressed: () => Navigator.of(context).pop(null),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.all(20),
                itemCount: widget.items.length,
                separatorBuilder: (context, index) => SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final itemData = widget.items[index];
                  final itemIndex = itemData['index'];
                  final itemCode = itemData['itemCode'];
                  final itemDesc = itemData['itemDescription'];
                  final requiredQty =
                      (itemData['requiredQty'] as double).toInt();
                  final availableLocations =
                      itemData['availableLocations'] as List<dynamic>;

                  final currentTotal = getTotalSelected(itemIndex);
                  final isFulfilled = currentTotal == requiredQty;

                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isFulfilled
                            ? Colors.green.shade200
                            : Colors.grey.shade300,
                        width: isFulfilled ? 1.5 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Item Summary Header
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isFulfilled
                                ? Colors.green.shade50
                                : Colors.grey.shade50,
                            borderRadius:
                                BorderRadius.vertical(top: Radius.circular(11)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isFulfilled
                                        ? Colors.green.shade200
                                        : Colors.grey.shade300,
                                  ),
                                ),
                                child: Icon(
                                  Icons.inventory_2_outlined,
                                  size: 20,
                                  color: isFulfilled
                                      ? Colors.green
                                      : Colors.grey.shade700,
                                ),
                              ),
                              SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "$itemCode",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.grey.shade900,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      itemDesc,
                                      style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 13),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: isFulfilled
                                          ? Colors.green.shade200
                                          : Colors.orange.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      "Picked: ",
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600),
                                    ),
                                    Text(
                                      "${currentTotal.toInt()} / $requiredQty",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: isFulfilled
                                            ? Colors.green.shade700
                                            : Colors.orange.shade800,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(
                                      isFulfilled
                                          ? Icons.check_circle
                                          : Icons.circle_outlined,
                                      size: 18,
                                      color: isFulfilled
                                          ? Colors.green
                                          : Colors.orange,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        Divider(height: 1, color: Colors.grey.shade200),

                        // Allocation Body
                        Padding(
                          padding: EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Locations Header
                              if (availableLocations.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: Row(
                                    children: [
                                      Icon(Icons.location_on_outlined,
                                          size: 16,
                                          color: Colors.blue.shade700),
                                      SizedBox(width: 8),
                                      Text(
                                        "Available Locations",
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.blue.shade700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              // Location List
                              if (availableLocations.isNotEmpty)
                                ...availableLocations.map((loc) {
                                  String locCode = loc['Location_Code'];
                                  String locbarcode =
                                      loc['Location_Barcode'].toString();
                                  int currentLocQty =
                                      allPickedData[itemIndex]?[locCode] ?? 0;
                                  return Padding(
                                    padding: EdgeInsets.only(
                                        bottom: availableLocations.last == loc
                                            ? 0
                                            : 10),
                                    child: _buildAllocationRow(
                                      label:
                                          "$locCode (${loc['available_qty']} avl)",
                                      barcode: locbarcode,
                                      value: currentLocQty,
                                      onChanged: (val) {
                                        // 1. Check if individual location quantity exceeds available
                                        double availableQty = double.tryParse(
                                                loc['available_qty']
                                                    .toString()) ??
                                            0;
                                        if (val > availableQty) {
                                          showDialog(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (BuildContext context) {
                                              return _buildWarningDialog(
                                                "Available Quantity Exceeded",
                                                "This location has only ${availableQty.toInt()} qty available but you entered $val.\nThis is not allowed.",
                                                locCode,
                                              );
                                            },
                                          );
                                          setState(() {
                                            if (!allPickedData
                                                .containsKey(itemIndex)) {
                                              allPickedData[itemIndex] = {};
                                            }
                                            allPickedData[itemIndex]![locCode] =
                                                0;
                                          });
                                          return; // Stop further processing
                                        }

                                        // Calculate potential new total
                                        Map<String, int> otherLocs = Map.from(
                                            allPickedData[itemIndex] ?? {});
                                        otherLocs.remove(locCode);
                                        double currentOthers = otherLocs.values
                                            .fold(0, (sum, qty) => sum + qty);
                                        double currentManual =
                                            (manualPickedData[itemIndex] ?? 0)
                                                .toDouble();
                                        double newTotal =
                                            currentOthers + currentManual + val;

                                        if (newTotal > requiredQty) {
                                          showDialog(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (BuildContext context) {
                                              return _buildWarningDialog(
                                                "Exceeded Quantity",
                                                "You have entered more than the assigned quantity.\nKindly adjust your input.",
                                                itemCode,
                                              );
                                            },
                                          );
                                          // Reset to 0 or previous value? User said "clear that item textboxs"
                                          // So we will set it to 0.
                                          setState(() {
                                            if (!allPickedData
                                                .containsKey(itemIndex)) {
                                              allPickedData[itemIndex] = {};
                                            }
                                            allPickedData[itemIndex]![locCode] =
                                                0;
                                          });
                                        } else {
                                          setState(() {
                                            if (!allPickedData
                                                .containsKey(itemIndex)) {
                                              allPickedData[itemIndex] = {};
                                            }
                                            allPickedData[itemIndex]![locCode] =
                                                val;
                                          });
                                        }
                                      },
                                    ),
                                  );
                                }).toList(),

                              if (availableLocations.isNotEmpty)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  child: Divider(
                                      height: 1, color: Colors.grey.shade200),
                                ),

                              // Manual Pick
                              Row(
                                children: [
                                  Icon(Icons.edit_note_rounded,
                                      size: 18,
                                      color: availableLocations.isEmpty
                                          ? Colors.orange.shade700
                                          : Colors.grey.shade700),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      availableLocations.isEmpty
                                          ? "No locations found. Enter Manual Pick:"
                                          : "Manual Pick / Other source:",
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: availableLocations.isEmpty
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: availableLocations.isEmpty
                                            ? Colors.orange.shade700
                                            : Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                  _buildQuantityInput(
                                    value: manualPickedData[itemIndex] ?? 0,
                                    onChanged: (val) {
                                      // Calculate potential new total
                                      double currentFromLocs = 0;
                                      if (allPickedData
                                          .containsKey(itemIndex)) {
                                        currentFromLocs =
                                            allPickedData[itemIndex]!
                                                .values
                                                .fold(
                                                    0, (sum, qty) => sum + qty);
                                      }
                                      double newTotal = currentFromLocs + val;

                                      if (newTotal > requiredQty) {
                                        showDialog(
                                          context: context,
                                          barrierDismissible: false,
                                          builder: (BuildContext context) {
                                            return _buildWarningDialog(
                                              "Exceeded Quantity",
                                              "You have entered more than the assigned quantity.\nKindly adjust your input.",
                                              itemCode,
                                            );
                                          },
                                        );
                                        setState(() {
                                          manualPickedData[itemIndex] = 0;
                                        });
                                      } else {
                                        setState(() {
                                          manualPickedData[itemIndex] = val;
                                        });
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Footer / Actions
            Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    style: TextButton.styleFrom(
                      padding:
                          EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      foregroundColor: Colors.grey.shade700,
                    ),
                    child: Text("Cancel"),
                  ),
                  SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: isAllValid
                        ? () {
                            Map<int, List<Map<String, dynamic>>> finalResult =
                                {};

                            for (var item in widget.items) {
                              int itemIndex = item['index'];
                              List<Map<String, dynamic>> details = [];

                              // Add location picks
                              if (allPickedData.containsKey(itemIndex)) {
                                allPickedData[itemIndex]!
                                    .forEach((locCode, qty) {
                                  if (qty > 0) {
                                    var locData = (item['availableLocations']
                                            as List)
                                        .firstWhere(
                                            (l) =>
                                                l['Location_Code'] == locCode,
                                            orElse: () => {});
                                    details.add({
                                      "locCode": locCode,
                                      "locBarcode": locData['Location_Barcode'],
                                      "qty": qty
                                    });
                                  }
                                });
                              }

                              // Add manual pick
                              if (manualPickedData.containsKey(itemIndex)) {
                                int qty = manualPickedData[itemIndex]!;
                                if (qty > 0) {
                                  details.add({
                                    "locCode": "",
                                    "locBarcode": "",
                                    "qty": qty
                                  });
                                }
                              }

                              finalResult[itemIndex] = details;
                            }

                            Navigator.of(context).pop(finalResult);
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding:
                          EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      disabledBackgroundColor: Colors.grey.shade200,
                      disabledForegroundColor: Colors.grey.shade400,
                    ),
                    icon: Icon(Icons.check, size: 20),
                    label: Text("Confirm Allocation"),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningDialog(
      String title, String message, String? highlightedText) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.0),
      ),
      elevation: 10,
      backgroundColor: Colors.white,
      child: Container(
        padding: EdgeInsets.all(30),
        width: 450,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.0),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 15,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Warning Icon with Glow
            Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.orange.withOpacity(0.2),
                    blurRadius: 10,
                    spreadRadius: 2,
                  )
                ],
              ),
              child: Icon(
                Icons.warning_rounded,
                color: Colors.orange.shade700,
                size: 40,
              ),
            ),
            SizedBox(height: 25),

            // Title
            Text(
              title,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Colors.blueGrey.shade800,
                letterSpacing: 0.5,
              ),
            ),
            SizedBox(height: 15),

            // Item Code Highlight (Optional)
            if (highlightedText != null && highlightedText.isNotEmpty) ...[
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Text(
                  highlightedText,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade900,
                    fontFamily: 'Roboto',
                  ),
                ),
              ),
              SizedBox(height: 20),
            ],

            // Message
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
            ),
            SizedBox(height: 30),

            // Action Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade600,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shadowColor: Colors.blue.withOpacity(0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  "ACKNOWLEDGE",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAllocationRow({
    required String label,
    String? barcode,
    required int value,
    required Function(int) onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(fontSize: 14, color: Colors.black87)),
              if (barcode != null && barcode.isNotEmpty)
                Text(
                  barcode,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
            ],
          ),
        ),
        _buildQuantityInput(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _buildQuantityInput({
    required int value,
    required Function(int) onChanged,
  }) {
    return Container(
      width: 100,
      height: 40,
      child: TextField(
        controller:
            TextEditingController(text: value > 0 ? value.toString() : "")
              ..selection = TextSelection.collapsed(
                  offset: (value > 0 ? value.toString() : "").length),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (val) {
          onChanged(int.tryParse(val) ?? 0);
        },
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.grey.shade50,
          contentPadding: EdgeInsets.zero,
          hintText: "0",
          hintStyle: TextStyle(color: Colors.grey.shade400),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.blue.shade400, width: 1.5),
          ),
        ),
      ),
    );
  }
}

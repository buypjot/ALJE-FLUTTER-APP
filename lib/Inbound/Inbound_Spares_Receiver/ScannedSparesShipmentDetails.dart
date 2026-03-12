import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class ScannedSparesShipmentDetails extends StatefulWidget {
  const ScannedSparesShipmentDetails({super.key});

  @override
  State<ScannedSparesShipmentDetails> createState() =>
      _ScannedSparesShipmentDetailsState();
}

class _ScannedSparesShipmentDetailsState
    extends State<ScannedSparesShipmentDetails> {
  List<Map<String, dynamic>> bayanList = [];
  bool isLoading = true;
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchBayanData();
    _fetchProductParts();
  }

  Future<Map<String, dynamic>> _fetchDocumentDetails(String decNo) async {
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      final response = await http.get(
        Uri.parse('$IpAddress/get_inboundshipments_docNo/$decNo/'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else if (response.statusCode == 404) {
        throw Exception('Document not found');
      } else {
        throw Exception('Failed to load document details');
      }
    } catch (e) {
      throw Exception('Error fetching details: $e');
    }
  }

  Future<bool> _updateSparesReceiverStatus(String pickId) async {
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      final response = await http.post(
        Uri.parse('$IpAddress/update_sparesreceiver_status/'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'pick_id': pickId,
          'status': 'Verified',
        }),
      );

      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return responseData['success'] ?? false;
      } else if (response.statusCode == 400) {
        throw Exception(responseData['error'] ?? 'Bad request');
      } else if (response.statusCode == 404) {
        throw Exception(responseData['message'] ?? 'Record not found');
      } else {
        throw Exception(responseData['error'] ?? 'Failed to update status');
      }
    } catch (e) {
      throw Exception('Error updating status: $e');
    }
  }

  Future<void> _fetchBayanData() async {
    final IpAddress = await getActiveInbound_IpAddress();

    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      // First fetch product parts
      final productParts = await _fetchProductParts();

      // Then fetch bayan data
      final response = await http.get(
        Uri.parse('$IpAddress/get_bayan_report_data/'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            bayanList = _transformApiData(data['data'], productParts);
            isLoading = false;
          });
        } else {
          throw Exception(data['message'] ?? 'Failed to load data');
        }
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = e.toString();
      });
    }
  }

  Future<Map<String, String>> _fetchProductParts() async {
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      final response = await http.get(
        Uri.parse(
            '$IpAddress/product_part_by_Po/'), // Update with your endpoint
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          // Create a map of PO_NUMBER to PROD_PART
          final Map<String, String> productParts = {};
          for (var item in data['data']) {
            productParts[item['po_number']] = item['prod_part'];
          }
          return productParts;
        }
      }
      throw Exception('Failed to load product parts');
    } catch (e) {
      throw Exception('Error fetching product parts: $e');
    }
  }

  List<Map<String, dynamic>> _transformApiData(
    List<dynamic> apiData,
    Map<String, String> productParts,
  ) {
    final Map<String, Map<String, dynamic>> groupedData = {};

    for (var item in apiData) {
      final sparesreceiver = item['WHR_SPARES_RECEIVER_STATUS']?.toString();
      final managerStatus = item['WHR_MANAGER_STATUS']?.toString();
      final superuserStatus = item['WHR_SUPERUSER_STATUS']?.toString();
      final poNumber = item['PO_NUMBER']?.toString();

      // Skip if not both verified OR if PROD_PART is not "PRODUCT"
      final isBothVerified =
          managerStatus == 'Verified' && superuserStatus == 'Verified';
      final isProductPart = productParts[poNumber] == 'PART';

      if (!isBothVerified || sparesreceiver == 'Verified' || !isProductPart) {
        continue;
      }
      // Rest of your existing grouping logic...
      final key = '${item['BAYAN_NO']}-${item['DOC_NO']}';
      if (!groupedData.containsKey(key)) {
        groupedData[key] = {
          'bayanNo': item['BAYAN_NO']?.toString() ?? '',
          'decNo': item['DOC_NO']?.toString() ?? '',
          'pickId': item['PICK_ID']?.toString() ?? '',
          'scanStatus': item['STATUS']?.toString() ?? 'Complete',
          'details': 'View',
          'poList': [],
        };
      }

      if (poNumber != null) {
        groupedData[key]!['poList'].add({
          'sNo': groupedData[key]!['poList'].length + 1,
          'poNo': poNumber,
          'containerNo': item['CONTAINER_NO']?.toString() ?? '',
          'franchise': item['FRANCHISE']?.toString() ?? '',
          'family': item['FAMILY']?.toString() ?? '',
          'class': item['CLASS']?.toString() ?? '',
          'subclass': item['SUBCLASS']?.toString() ?? '',
          'itemcode': item['ITEM_CODE']?.toString() ?? '',
          'shippedQty': item['SHIPPED_QTY'] ?? 0,
          'scannedQty': item['SCANNED_QTY'] ?? 0,
          'damage': item['DAMAGE'] ?? 0,
          'productPart': productParts[poNumber] ?? '', // Add product part info
        });
      }
    }
    print('groupedData:$groupedData');
    return groupedData.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: SingleChildScrollView(
          // Make title scrollable
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.qr_code, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context)
                    ? ''
                    : 'Scanned Spares Shipment Details',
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
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage.isNotEmpty
              ? Center(child: Text('Error: $errorMessage'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBayanTable(),
                    ],
                  ),
                ),
    );
  }

  Widget _buildBayanTable() {
    print('bayanList:$bayanList');
    return Column(
      children: [
        // Table Header (always visible)
        Container(
          decoration: BoxDecoration(
            color: buttonColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(4),
            ),
            border: Border.all(
                color: Colors.grey.shade300), // Add border to header container
          ),
          child: Table(
            border: TableBorder(
              horizontalInside:
                  const BorderSide(color: Colors.grey, width: 0.5),
              verticalInside: const BorderSide(color: Colors.grey, width: 0.5),
              top: BorderSide.none,
              bottom: BorderSide.none,
              left: BorderSide.none,
              right: BorderSide.none,
            ),
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(1),
              2: FlexColumnWidth(2),
              3: FlexColumnWidth(1),
            },
            children: [
              TableRow(
                children: [
                  _buildHeaderCell('Bayan No.'),
                  _buildHeaderCell('Doc No.'),
                  _buildHeaderCell('Scan Status'),
                  _buildHeaderCell('Details'),
                ],
              ),
            ],
          ),
        ),

        // Table Body (either data or empty message)
        if (bayanList.isEmpty)
          Container(
            height: 100,
            alignment: Alignment.center,
            child: Text(
              'No bayan data available',
              style: TextStyle(
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
                fontSize: 14,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Table(
              border: TableBorder(
                horizontalInside:
                    const BorderSide(color: Colors.grey, width: 0.5),
                verticalInside:
                    const BorderSide(color: Colors.grey, width: 0.5),
                top: BorderSide.none,
                bottom: BorderSide.none,
                left: BorderSide.none,
                right: BorderSide.none,
              ),
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(2),
                3: FlexColumnWidth(1),
              },
              children: [
                for (var bayan in bayanList)
                  TableRow(
                    children: [
                      _buildDataCell(bayan['bayanNo']),
                      _buildDataCell(bayan['decNo']),
                      _buildDataCell(
                        bayan['scanStatus'],
                        color: bayan['scanStatus'] == 'Completed' ||
                                bayan['scanStatus'] == 'Complete'
                            ? Colors.green
                            : Colors.orange,
                      ),
                      _buildDataCell(
                        'View',
                        isButton: true,
                        onPressed: () {
                          _showDecDetailsDialog(
                            bayan['decNo'],
                            bayan['poList'],
                            context,
                            bayan['pickId'],
                            bayan['scanStatus'],
                          );
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

// Helper widget for header cells
  Widget _buildHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

// Helper widget for data cells
  Widget _buildDataCell(
    dynamic content, {
    Color? color,
    bool isButton = false,
    VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: isButton
            ? TextButton(
                onPressed: onPressed,
                child: Text(
                  content.toString(),
                  style: const TextStyle(color: Colors.blue),
                ),
              )
            : Text(
                content.toString(),
                style: TextStyle(
                  fontSize: 13,
                  color: color,
                ),
              ),
      ),
    );
  }

  void _showDecDetailsDialog(
    String decNo,
    List<dynamic> poList,
    BuildContext context,
    String pickId,
    String scanStatus, // Add scanStatus parameter
  ) {
    // Fetch document details when dialog opens
    Future<Map<String, dynamic>> documentDetails = _fetchDocumentDetails(decNo);
    bool isUpdating = false;

    print('pickId:$pickId');

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return FutureBuilder<Map<String, dynamic>>(
          future: documentDetails,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Dialog(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Loading document details...'),
                    ],
                  ),
                ),
              );
            }

            final docData = snapshot.data ?? {};
            print('docData: $docData');

            return Dialog(
              insetPadding: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 4,
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isDesktop(context)
                      ? MediaQuery.of(context).size.width * 0.7
                      : MediaQuery.of(context).size.width * 0.9,
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: buttonColor,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(5),
                          topRight: Radius.circular(5),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Doc No: $decNo',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.cancel,
                              color: Colors.white,
                              size: 18,
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),

                    // Content
                    Expanded(
                      child: ScrollbarTheme(
                        data: ScrollbarThemeData(
                          thumbColor: MaterialStateProperty.all(
                              const Color.fromARGB(255, 110, 109, 109)),
                          trackColor:
                              MaterialStateProperty.all(Colors.grey.shade100),
                          thickness: MaterialStateProperty.all(6),
                          radius: const Radius.circular(6),
                        ),
                        child: Scrollbar(
                          thumbVisibility: true, // 👈 Always visible
                          trackVisibility: true,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Document Information with actual data
                                _buildCompactDocumentInfoInOrder(docData),
                                const SizedBox(height: 16),

                                // Divider
                                const Divider(thickness: 1),
                                const SizedBox(height: 16),

                                // PO Table
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: _buildPoTableForDialog(poList),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Footer with Confirm button
                    if (scanStatus == 'Complete')
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton(
                            onPressed: () async {
                              setState(() => isUpdating = true);
                              try {
                                final success =
                                    await _updateSparesReceiverStatus(
                                        pickId); // Use the pickId parameter
                                if (success) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Request Send Successfully..!!'),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  Navigator.pop(context);
                                  _fetchBayanData(); // Refresh the list
                                }
                              } catch (e) {
                                print({e.toString()});
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Error: ${e.toString()}'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              } finally {
                                setState(() => isUpdating = false);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: buttonColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(0),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 32, vertical: 12),
                            ),
                            child: const Text(
                              'Confirm',
                              style: commonWhiteStyle,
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
      },
    );
  }

  Widget _buildCompactDocumentInfoInOrder(Map<String, dynamic> docData) {
    // Extract the actual data from the nested 'data' field
    final Map<String, dynamic> data =
        docData['data'] is Map ? docData['data'] : {};

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          // First row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'House BL', data['HOUSE_PL']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField('Container Count',
                      data['CONTAINER_COUNT']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Clearance Date', (data['CLEARANCE_DATE']) ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Second row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField('Supplier Name',
                      data['SUPPLIER_NAME']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Supplier No', data['SUPPLIER_NO']?.toString() ?? '-')),
              Expanded(
                  child:
                      _buildCompactField('BL Date', (data['BL_DATE']) ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Third row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'POL', data['POL']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'LC No', data['LC_NO1']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Invoice No 1', data['INVOICE_NO1']?.toString() ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Fourth row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'Invoice 1 Value', data['VALUE1']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField('Term Payment',
                      data['PAYMENT_TERM1']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'INCOTERMS', data['INCOTERMS1']?.toString() ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Fifth row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'ETD Date', (data['ETD_DATE']) ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'POD', data['POD']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Bill No', data['BILL_NO']?.toString() ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Sixth row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'Invoice No 2', data['INVOICE_NO2']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Invoice 2 Value', data['VALUE2']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField('Term Payment',
                      data['PAYMENT_TERMS2']?.toString() ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Seventh row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'INCOTERMS', data['INCOTERMS2']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'ETA Date', (data['ETA_DATE']) ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Line Name', data['LINE_NAME']?.toString() ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Eighth row with 3 fields
          Row(
            children: [
              Expanded(
                  child: _buildCompactField(
                      'Bill Due Date', (data['BILL_DUE_DATE']) ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Invoice No 3', data['INVOICE_NO3']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'Invoice 3 Value', data['VALUE3']?.toString() ?? '-')),
            ],
          ),
          const Divider(height: 1, thickness: 1),

          // Ninth row with 2 fields (last row)
          Row(
            children: [
              Expanded(
                  child: _buildCompactField('Term Payment',
                      data['PAYMENT_TERM3']?.toString() ?? '-')),
              Expanded(
                  child: _buildCompactField(
                      'INCOTERMS', data['INCOTERMS3']?.toString() ?? '-')),
              Expanded(child: Container()), // Empty cell to maintain layout
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompactField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.grey.shade500),
            ),
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPoTableForDialog(List<dynamic> poList) {
    if (poList.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No PO data available for this document'),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Table(
        border: TableBorder.symmetric(
          inside: const BorderSide(color: Colors.grey, width: 0.5),
        ),
        columnWidths: const {
          0: FixedColumnWidth(40), // S.No
          1: FixedColumnWidth(80), // PO No
          2: FixedColumnWidth(100), // Container No
          3: FixedColumnWidth(150), // franchise
          4: FixedColumnWidth(100), // family
          5: FixedColumnWidth(100), // class
          6: FixedColumnWidth(100), // subclass
          7: FixedColumnWidth(150), // Item Code
          8: FixedColumnWidth(80), // Shipped Qty
          // 9: FixedColumnWidth(80), // Scanned Qty
          9: FixedColumnWidth(80), // Damage
          10: FixedColumnWidth(80), // Spares
        },
        children: [
          // Header
          TableRow(
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
            ),
            children: const [
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'S.No',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'PO No',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Center(
                      child: Text(
                    'Container No',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  ))),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Franchise',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Family',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Class',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Subclass',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'ItemCode',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Shipped Qty',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              // Padding(
              //     padding: EdgeInsets.symmetric(vertical: 8),
              //     child: Center(
              //         child: Text('Scanned Qty',
              //             style: TextStyle(
              //                 fontWeight: FontWeight.bold, fontSize: 12)))),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Damage',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
              Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    'Product Part',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    textAlign: TextAlign.left,
                  )),
            ],
          ),
          // Data
          for (var po in poList)
            TableRow(
              decoration: BoxDecoration(
                color: po['sNo'] % 2 == 0 ? Colors.white : Colors.grey.shade50,
              ),
              children: [
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['sNo'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['poNo'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['containerNo'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['franchise'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['family'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['class'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['subclass'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Text(
                      po['itemcode'].toString(),
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left,
                    )),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                    child: Center(
                        child: Text(po['shippedQty'].toString(),
                            style: const TextStyle(fontSize: 12)))),
                // Padding(
                //     padding: const EdgeInsets.symmetric(vertical: 8),
                //     child: Center(
                //         child: Text(po['scannedQty'].toString(),
                //             style: const TextStyle(fontSize: 12)))),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    po['damage'].toString(),
                    style: TextStyle(
                      color: po['damage'] > 0 ? Colors.red : Colors.green,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.left,
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
                  child: Text(
                    po['productPart'] ?? '',
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.left,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

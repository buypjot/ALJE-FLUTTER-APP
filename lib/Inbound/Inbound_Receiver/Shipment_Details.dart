import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/Gatepass_Print_View/Print_Html_Style.dart';
import 'package:aljeflutterapp/Inbound/Models/Message_Box.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:aljeflutterapp/components/constaints.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ShipmentDetailsPage extends StatefulWidget {
  final String bayanNo;
  final String docNo;
  final VoidCallback? onGatePassCreated; // Add this callback

  const ShipmentDetailsPage({
    super.key,
    required this.bayanNo,
    required this.docNo,
    this.onGatePassCreated, // Add this to constructor
  });

  @override
  State<ShipmentDetailsPage> createState() => _ShipmentDetailsPageState();
}

class _ShipmentDetailsPageState extends State<ShipmentDetailsPage> {
  final List<bool> _isExpandedList = List.generate(4, (_) => false);
  bool isLoading = true;
  Map<String, dynamic>? shipmentDetails;
  List<dynamic> itemsList = [];
  List<String> containerList = [];
  bool _isGatePassAllowed = false;
  bool _isCheckingGatePassStatus = true; // Loading state

  @override
  void initState() {
    super.initState();
    _initializeData();
    _loadSalesmanName();
  }

  Future<void> _initializeData() async {
    try {
      setState(() => isLoading = true);

      // Step 1: ALWAYS fetch gate passes first to know which containers are taken
      await _fetchContainersWithGatePass();

      // Step 2: Fetch shipment data (will use the exclusion list populated in Step 1)
      await fetchShipmentDataList(skipLoadingState: true);

      // Step 3: Check transportation status
      await _checkGatePassStatus();

      if (mounted) {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error in initialization: $e");
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

// Add this variable at the top of your class
  Set<String> _containersWithGatePass = Set<String>();

// Add this method to fetch containers with existing gatepasses
  Future<void> _fetchContainersWithGatePass() async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final url = '$IpAddress/get_all_inbound_gatepass/';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);

        // Extract all container numbers that have gatepasses
        final Set<String> gatePassContainers = {};

        for (var gatepass in data) {
          // Check if this gatepass is for the current doc_no
          final docNo = gatepass['Doc_No']?.toString() ?? '';
          final containerNo = gatepass['Container_No']?.toString() ?? '';

          // Filter by current document only (no bayan filter)
          if (docNo == widget.docNo && containerNo.isNotEmpty) {
            // Split by comma in case of multiple containers in one gatepass
            if (containerNo.contains(',')) {
              final List<String> parts = containerNo
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              gatePassContainers.addAll(parts);
            } else {
              gatePassContainers.add(containerNo);
            }
          }
        }

        setState(() {
          _containersWithGatePass = gatePassContainers;
        });

        print(
            '🚫 Containers with existing gatepasses for doc ${widget.docNo}: $gatePassContainers');
      }
    } catch (e) {
      print('Error fetching containers with gatepass: $e');
    }
  }

  Future<void> _checkGatePassStatus() async {
    try {
      setState(() {
        _isCheckingGatePassStatus = true;
      });

      // Encode the doc_no for URL safety
      final encodedDocNo = Uri.encodeComponent(widget.docNo);
      final IpAddress = await getActiveInbound_IpAddress();

      // Send GET request with query parameter
      final response = await http.get(
        Uri.parse(
            '$IpAddress/check_wh_transportation_status/?doc_no=$encodedDocNo'),
        headers: {
          'Content-Type': 'application/json',
        },
      );

      print('API Response Status: ${response.statusCode}');
      print('API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _isGatePassAllowed = data['display'] == true;
          _isCheckingGatePassStatus = false;
        });
      } else {
        setState(() {
          _isGatePassAllowed = false;
          _isCheckingGatePassStatus = false;
        });
        print('API Error: ${response.statusCode} - ${response.body}');
      }
    } catch (error) {
      setState(() {
        _isGatePassAllowed = false;
        _isCheckingGatePassStatus = false;
      });
      print('Network Error: $error');
    }
  }

  String? saveloginno = "";
  String? saveloginname;
  String? saveloginrole;
  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
    saveloginno = prefs.getString('salesloginno') ?? 'Unknown Salesman';
    saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Role';
  }

  // Fetch shipment header details
  Future<Map<String, dynamic>?> fetchShipmentHeaderDetails() async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      String apiUrl = "$IpAddress/get_inbound-shipments/";

      final response = await http.get(Uri.parse(apiUrl));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> shipments = data['data'] ?? [];

        // Find matching shipment by DOC_NO and BAYAN_NO
        return shipments.firstWhere(
          (item) =>
              (item['DOC_NO']?.toString().trim() ?? '') ==
                  widget.docNo.trim() &&
              (item['BAYAN_NO']?.toString().trim() ?? '') ==
                  widget.bayanNo.trim(),
          orElse: () => null,
        );
      }
      return null;
    } catch (e) {
      print("Error fetching header details: $e");
      return null;
    }
  }

  // Fetch items with container and serial details
  Future<void> fetchItemsDetails() async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();

      // Call the optimized API for items, containers, and serials
      String apiUrl =
          "$IpAddress/get_shipment-details-by-docno/?doc_no=${widget.docNo}";

      final response = await http.get(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          // Get ALL containers from the API response
          List<String> allContainers = [];

          // Get bayan numbers
          final List<String> bayanNumbers =
              List<String>.from(data['bayan_numbers'] ?? []);

          // Find items for our specific bayan_no
          if (widget.bayanNo.isNotEmpty &&
              bayanNumbers.contains(widget.bayanNo)) {
            // Find the specific bayan group
            final bayanGroup = (data['bayans'] as List).firstWhere(
              (bayan) => bayan['bayan_no'] == widget.bayanNo,
              orElse: () => null,
            );

            if (bayanGroup != null) {
              itemsList = bayanGroup['items'] ?? [];

              // Get ALL containers for this bayan
              allContainers = (bayanGroup['containers'] as List)
                  .map<String>((c) => c['container_no']?.toString() ?? '')
                  .where((c) => c.isNotEmpty)
                  .toList();
            }
          } else if ((data['bayans'] as List).isNotEmpty) {
            // If no specific bayan or not found, use all containers from all bayans
            itemsList = [];

            // Collect items from all bayans
            for (var bayan in (data['bayans'] as List)) {
              itemsList.addAll(bayan['items'] ?? []);

              // Collect containers from all bayans
              final bayanContainers = (bayan['containers'] as List)
                  .map<String>((c) => c['container_no']?.toString() ?? '')
                  .where((c) => c.isNotEmpty)
                  .toList();
              allContainers.addAll(bayanContainers);
            }

            // Remove duplicate containers
            allContainers = allContainers.toSet().toList();
          }

          // Filter containers to EXCLUDE those with existing gatepasses
          containerList = allContainers
              .where(
                  (container) => !_containersWithGatePass.contains(container))
              .toList();

          print('📊 Containers Summary for Doc ${widget.docNo}:');
          print('   Total Containers in Document: ${allContainers.length}');
          print(
              '   Containers with GatePass: ${_containersWithGatePass.length}');
          print('   Available Containers: ${containerList.length}');

          if (containerList.isEmpty && allContainers.isNotEmpty) {
            print('⚠️  All containers already have gatepasses!');
          }
        }
      }
    } catch (e) {
      print("Error fetching items details: $e");
    }
  }

  Future<void> fetchShipmentDataList({bool skipLoadingState = false}) async {
    try {
      if (!skipLoadingState && mounted) {
        setState(() => isLoading = true);
      }

      // Fetch header details and items in parallel
      final headerFuture = fetchShipmentHeaderDetails();
      final itemsFuture = fetchItemsDetails();

      // Wait for both to complete
      shipmentDetails = await headerFuture;
      await itemsFuture;

      if (!skipLoadingState && mounted) {
        setState(() => isLoading = false);
      }
    } catch (e) {
      print("Error fetching data: $e");
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load data: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWideScreen = MediaQuery.of(context).size.width > 600;

    return Scaffold(
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.list_alt, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Shipment Details',
                style: TextStyle(
                  fontSize: Responsive.isMobile(context) ? 13 : 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: Colors.white,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Shipment No:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.bayanNo,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Document No:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.docNo,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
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
        actions: [
          Flexible(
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
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              saveloginrole ?? 'Loading...',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.grey),
                              overflow: TextOverflow.ellipsis,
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
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2A4B8D)),
              ),
            )
          : Column(
              children: [
                // Top content with supplier table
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
                      thumbVisibility: true,
                      trackVisibility: true,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: isWideScreen
                                  ? _buildWideSupplierTable()
                                  : _buildNarrowSupplierTable(),
                            ),
                            const SizedBox(height: 24),
                            // Items table container with fixed height
                          // Items List (Expandable Containers)
                          itemsList.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Text(
                                      'No items found',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ),
                                )
                              : _buildContainerList(),
                            const SizedBox(height: 80), // Space for button
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Fixed bottom button section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade300, width: 1),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 4,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Button
                          ElevatedButton.icon(
                            onPressed:
                                _isGatePassAllowed && itemsList.isNotEmpty
                                    ? () {
                                        _showCreateGatePassDialog();
                                      }
                                    : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  (_isGatePassAllowed && itemsList.isNotEmpty)
                                      ? buttonColor
                                      : Colors.grey,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(0),
                              ),
                              elevation: 2,
                            ),
                            icon: Icon(Icons.receipt_long,
                                size: 20,
                                color:
                                    (_isGatePassAllowed && itemsList.isNotEmpty)
                                        ? Colors.white
                                        : Colors.grey),
                            label: Text(
                              'Create Gate Pass',
                              style: TextStyle(
                                color:
                                    (_isGatePassAllowed && itemsList.isNotEmpty)
                                        ? Colors.white
                                        : Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ),

                          // Info message below button
                          if (!_isGatePassAllowed || itemsList.isEmpty) ...[
                            SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(4),
                                border:
                                    Border.all(color: Colors.orange.shade200),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.info_outline,
                                      size: 14, color: Colors.orange.shade700),
                                  SizedBox(width: 6),
                                  Text(
                                    _getButtonStatusMessage(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  String _getButtonStatusMessage() {
    if (!_isGatePassAllowed) {
      return 'Update clearance date to enable gate pass';
    } else {
      return 'Ready to create gate pass';
    }
  }

  Widget _buildWideSupplierTable() {
    return Table(
      border: TableBorder(
        horizontalInside: BorderSide(color: Colors.grey.shade300, width: 0.5),
        verticalInside: BorderSide(color: Colors.grey.shade300, width: 0.5),
      ),
      columnWidths: const {
        0: FlexColumnWidth(1.2),
        1: FlexColumnWidth(1.8),
        2: FlexColumnWidth(1.2),
        3: FlexColumnWidth(1.8),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        _buildSupplierTableRow('Supplier', 'House PL'),
        _buildSupplierTableRow('Bayan', 'BL Date'),
        _buildSupplierTableRow('Bayan Date', 'ETD Date'),
        _buildSupplierTableRow('Master PL', 'ETA Date'),
        _buildSupplierTableRow('POL', 'POD'),
        _buildSupplierTableRow('Line Name', 'Bill Due Date'),
        _buildSupplierTableRow('Invoice No 1', 'Invoice 1 Value'),
        _buildSupplierTableRow('Invoice No 2', 'Invoice 2 Value'),
      ],
    );
  }

  Widget _buildNarrowSupplierTable() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 8,
      separatorBuilder: (context, index) =>
          Divider(height: 1, color: Colors.grey.shade300),
      itemBuilder: (context, index) {
        final pairs = [
          ['Supplier', 'House PL'],
          ['Bayan', 'BL Date'],
          ['Bayan Date', 'ETD Date'],
          ['Master PL', 'ETA Date'],
          ['POL', 'POD'],
          ['Line Name', 'Bill Due Date'],
          ['Invoice No 1', 'Invoice 1 Value'],
          ['Invoice No 2', 'Invoice 2 Value'],
        ];
        return _buildSupplierTableRowMobile(pairs[index][0], pairs[index][1]);
      },
    );
  }

  TableRow _buildSupplierTableRow(String label1, String label2) {
    return TableRow(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Text(
            label1,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Text(
            _getValueForLabel(label1) ?? '-',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Text(
            label2,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Text(
            _getValueForLabel(label2) ?? '-',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildSupplierTableRowMobile(String label1, String label2) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    label1,
                    style: const TextStyle(
                        fontWeight: FontWeight.w500, fontSize: 12),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    _getValueForLabel(label1) ?? '-',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    label2,
                    style: const TextStyle(
                        fontWeight: FontWeight.w500, fontSize: 12),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    _getValueForLabel(label2) ?? '-',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _getValueForLabel(String label) {
    if (shipmentDetails == null) return null;

    switch (label) {
      case 'Supplier':
        return shipmentDetails!['SUPPLIER_NAME']?.toString();
      case 'House PL':
        return shipmentDetails!['HOUSE_PL']?.toString();
      case 'Bayan':
        return widget.bayanNo;
      case 'BL Date':
        return _formatDate(shipmentDetails!['BL_DATE']);
      case 'Bayan Date':
        return _formatDate(shipmentDetails!['BAYAN_DATE']);
      case 'ETD Date':
        return _formatDate(shipmentDetails!['ETD_DATE']);
      case 'Master PL':
        return shipmentDetails!['MASTER_PL']?.toString();
      case 'ETA Date':
        return _formatDate(shipmentDetails!['ETA_DATE']);
      case 'POL':
        return shipmentDetails!['POL']?.toString();
      case 'POD':
        return shipmentDetails!['POD']?.toString();
      case 'Line Name':
        return shipmentDetails!['LINE_NAME']?.toString();
      case 'Bill Due Date':
        return _formatDate(shipmentDetails!['BILL_DUE_DATE']);
      case 'Invoice No 1':
        return shipmentDetails!['INVOICE_NO1']?.toString();
      case 'Invoice 1 Value':
        return shipmentDetails!['VALUE1']?.toString();
      case 'Invoice No 2':
        return shipmentDetails!['INVOICE_NO2']?.toString();
      case 'Invoice 2 Value':
        return shipmentDetails!['VALUE2']?.toString();
      default:
        return null;
    }
  }

  String? _formatDate(dynamic dateValue) {
    if (dateValue == null) return null;
    try {
      if (dateValue is String) {
        // Try to parse the date string if it's not already in the desired format
        final parsedDate = DateTime.tryParse(dateValue);
        if (parsedDate != null) {
          return DateFormat('dd-MMM-yyyy').format(parsedDate);
        }
      }
      return dateValue.toString();
    } catch (e) {
      return dateValue.toString();
    }
  }

  Widget _buildContainerList() {
    // Group items by container
    Map<String, List<dynamic>> groupedItems = {};
    for (var item in itemsList) {
      String c = item['container_no']?.toString() ??
          item['CONTAINER_NO']?.toString() ??
          'Unknown';
      if (!groupedItems.containsKey(c)) groupedItems[c] = [];
      groupedItems[c]!.add(item);
    }

    var containerKeys = groupedItems.keys.toList();
    containerKeys.sort(); // Sort alphabetically

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Total Containers Count
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0, left: 4.0),
          child: Text(
            'Total Containers: ${containerKeys.length}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
        ),
        // Container List
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: containerKeys.length,
          itemBuilder: (context, index) {
            String contNo = containerKeys[index];
            List<dynamic> items = groupedItems[contNo]!;

            // Check if container has a gate pass
            bool isFinished = _containersWithGatePass.contains(contNo);

            return Card(
              elevation: 2,
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Colors.grey.shade200)),
              child: ExpansionTile(
                shape: const Border(), // Remove borders when expanded
                collapsedShape: const Border(),
                backgroundColor: Colors.white,
                collapsedBackgroundColor: Colors.white,
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        contNo,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: buttonColor,
                            fontSize: 15),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isFinished
                            ? Colors.green.withOpacity(0.1)
                            : Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isFinished ? Colors.green : Colors.orange,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        isFinished ? 'Completed' : 'Pending',
                        style: TextStyle(
                          color: isFinished
                              ? Colors.green[700]
                              : Colors.orange[800],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  "${items.length} Items",
                  style: TextStyle(color: Colors.grey[600], fontSize: 13),
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: buttonColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.inventory_2_outlined, color: buttonColor),
                ),
                children: [
                  _buildNestedTable(items),
                  const SizedBox(height: 12),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildNestedTable(List<dynamic> items) {
    return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(6),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder(
                    horizontalInside: BorderSide(color: Colors.grey.shade200),
                    verticalInside: BorderSide(color: Colors.grey.shade200),
                  ),
                  columnWidths: const {
                    0: FixedColumnWidth(40), // #
                    1: FixedColumnWidth(100), // PO
                    2: FixedColumnWidth(120), // Item Code
                    3: FixedColumnWidth(250), // Desc
                    4: FixedColumnWidth(80), // Qty
                  },
                  children: [
                    // Header
                    TableRow(
                        decoration: BoxDecoration(color: buttonColor),
                        children: [
                          _buildHeaderCell('#', center: true),
                          _buildHeaderCell('PO NO'),
                          _buildHeaderCell('ITEM CODE'),
                          _buildHeaderCell('DESCRIPTION'),
                          _buildHeaderCell('QTY', center: true),
                        ]),
                    // Body
                    for (int i = 0; i < items.length; i++)
                      _buildNestedTableRow(items[i], i),
                  ]),
            )));
  }

  TableRow _buildNestedTableRow(dynamic item, int index) {
    String shippedQtyStr = item['shipped_qty']?.toString() ??
        item['SHIPPED_QTY']?.toString() ??
        '0';
    String poNumber =
        item['po_number']?.toString() ?? item['PO_NUMBER']?.toString() ?? '-';
    String itemCode =
        item['item_code']?.toString() ?? item['ITEM_CODE']?.toString() ?? '-';
    String itemDesc =
        item['item_desc']?.toString() ?? item['ITEM_DESC']?.toString() ?? '-';

    return TableRow(
        decoration: BoxDecoration(
          color: index.isEven ? Colors.white : const Color(0xFFF8FAFF),
        ),
        children: [
          _buildCell('${index + 1}', center: true),
          _buildCell(poNumber),
          _buildCell(itemCode),
          _buildCell(itemDesc),
          _buildQtyCell(shippedQtyStr),
        ]);
  }

  Widget _buildCell(String text, {bool center = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: center
          ? Center(
              child: Text(
                text,
                style: const TextStyle(
                  color: Color(0xFF555555),
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            )
          : Text(
              text,
              style: const TextStyle(
                color: Color(0xFF555555),
                fontSize: 12,
              ),
              overflow: TextOverflow.ellipsis,
            ),
    );
  }

  Widget _buildQtyCell(String qty) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F4FF),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            qty,
            style: TextStyle(
              color: buttonColor,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCell(String text, {bool center = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: center
          ? Center(
              child: Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            )
          : Text(
              text,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.white,
                fontSize: 11,
                letterSpacing: 0.5,
              ),
            ),
    );
  }

  // Add these variables
  final TextEditingController _gatePassNoController = TextEditingController();
  List<String> _selectedContainers = []; // Changed from single String? to List
  final TextEditingController _truckNoController = TextEditingController();
  final TextEditingController _driverNameController = TextEditingController();
  final TextEditingController _driverMobileController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();
  DateTime? _arrivalDate;
  TimeOfDay? _arrivalTime;
  DateTime? _exitDate;
  TimeOfDay? _exitTime;
  bool _isDropdownOpen = false; // For custom dropdown
  Map<String, Map<String, dynamic>> _selectedContainersData = {};
  bool _isLoadingContainerData = false;

  // Professional pass number generator
  String _generateProfessionalPassNo() {
    final now = DateTime.now();
    final dateStr = DateFormat('yyyyMMdd').format(now);
    final timeStr = DateFormat('HHmmss').format(now);
    final random = Random().nextInt(9999).toString().padLeft(4, '0');
    return 'GATE-$dateStr-$timeStr-$random';
  }

  void _clearFormFields() {
    _selectedContainers = [];
    _selectedContainersData = {};
    _truckNoController.clear();
    _driverNameController.clear();
    _driverMobileController.clear();
    _remarksController.clear();
    _arrivalDate = null;
    _arrivalTime = null;
    _exitDate = null;
    _exitTime = null;
    if (mounted) setState(() {});
  }

  void _showCreateGatePassDialog() {
    // Auto-generate professional pass number
    _gatePassNoController.text = _generateProfessionalPassNo();

    // Clear previous selections
    _clearFormFields();
    _isDropdownOpen = false;

    // Use containerList from API response
    final Set<String> containerNos = Set.from(containerList);

    // Check if device is mobile
    final bool isMobile = MediaQuery.of(context).size.width < 600;

    // Loading state variable
    bool _isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          // Create FocusNodes inside the builder to ensure they're scoped to this dialog
          final FocusNode containerFocusNode = FocusNode();
          final FocusNode truckNoFocusNode = FocusNode();
          final FocusNode driverNameFocusNode = FocusNode();
          final FocusNode driverMobileFocusNode = FocusNode();
          final FocusNode remarksFocusNode = FocusNode();

          // Function to dispose focus nodes safely
          void _disposeFocusNodes() {
            if (!containerFocusNode.hasListeners) return;
            containerFocusNode.dispose();
            truckNoFocusNode.dispose();
            driverNameFocusNode.dispose();
            driverMobileFocusNode.dispose();
            remarksFocusNode.dispose();
          }

          // Function to handle dialog close
          void _closeDialog() {
            if (_isLoading) return;

            // Unfocus before closing
            FocusScope.of(context).unfocus();

            // Close dialog
            Navigator.pop(context);

            // Dispose focus nodes after a small delay
            Future.delayed(const Duration(milliseconds: 100), () {
              _disposeFocusNodes();
            });
          }

          // Function to handle create button
          void _handleCreate() async {
            final validationError = _validateGatePassForm();
            if (validationError != null) {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red),
                      SizedBox(width: 8),
                      Text('Validation Error', style: TextStyle(fontSize: 16)),
                    ],
                  ),
                  content: Text(validationError),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text('OK', style: TextStyle(color: buttonColor)),
                    ),
                  ],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              );
              return;
            }

            FocusScope.of(context).unfocus();
            setStateDialog(() {
              _isLoading = true;
            });

            try {
              // Store values locally
              final arrivalDate = _arrivalDate;
              final arrivalTime = _arrivalTime;
              final exitDate = _exitDate;
              final exitTime = _exitTime;
              final selectedContainers = List<String>.from(_selectedContainers);
              final truckNo = _truckNoController.text;
              final driverName = _driverNameController.text;
              final driverMobile = _driverMobileController.text;
              final remarks = _remarksController.text;
              final gatePassNo = _gatePassNoController.text;

              // Close dialog
              Navigator.pop(context);

              // Dispose focus nodes after a small delay
              Future.delayed(const Duration(milliseconds: 100), () {
                _disposeFocusNodes();
              });

              // Reassign values
              WidgetsBinding.instance.addPostFrameCallback((_) {
                setState(() {
                  _arrivalDate = arrivalDate;
                  _arrivalTime = arrivalTime;
                  _exitDate = exitDate;
                  _exitTime = exitTime;
                  _selectedContainers = selectedContainers;
                  _truckNoController.text = truckNo;
                  _driverNameController.text = driverName;
                  _driverMobileController.text = driverMobile;
                  _remarksController.text = remarks;
                  _gatePassNoController.text = gatePassNo;
                });

                // Call API
                _createGatePassAPI().then((_) {
                  // Success - loading will stop when dialog is closed
                }).catchError((error) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error creating gate pass: $error'),
                      backgroundColor: Colors.red,
                    ),
                  );
                });
              });
            } catch (error) {
              // Stop loading on error
              setStateDialog(() {
                _isLoading = false;
              });

              // Show error message
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Error: $error'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }

          return Dialog(
            insetPadding: isMobile
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24)
                : const EdgeInsets.all(40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(isMobile ? 16 : 20),
            ),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Stack(
              children: [
                Container(
                  width: isMobile
                      ? double.infinity
                      : MediaQuery.of(context).size.width * 0.45,
                  constraints: BoxConstraints(
                    maxWidth: isMobile ? 500 : 700,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(isMobile ? 16 : 20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: isMobile ? 20 : 40,
                        spreadRadius: 0,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: WillPopScope(
                    onWillPop: () async {
                      if (_isLoading) return false;
                      _closeDialog();
                      return false;
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Premium Header
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 16 : 20,
                              vertical: isMobile ? 12 : 15),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                buttonColor,
                                buttonColor.withOpacity(0.9),
                              ],
                            ),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(isMobile ? 16 : 20),
                              topRight: Radius.circular(isMobile ? 16 : 20),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: isMobile ? 40 : 50,
                                height: isMobile ? 40 : 50,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius:
                                      BorderRadius.circular(isMobile ? 10 : 12),
                                ),
                                child: Icon(
                                  Icons.verified_outlined,
                                  size: isMobile ? 22 : 26,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: isMobile ? 12 : 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'CREATE GATE PASS',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: isMobile ? 14 : 15,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: isMobile ? 0.5 : 0.8,
                                      ),
                                    ),
                                    SizedBox(height: isMobile ? 2 : 4),
                                    Text(
                                      'Document: ${widget.docNo} • Bayan: ${widget.bayanNo}',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.85),
                                        fontSize: isMobile ? 11 : 12,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.3,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: _isLoading ? null : _closeDialog,
                                icon: Container(
                                  width: isMobile ? 32 : 36,
                                  height: isMobile ? 32 : 36,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.close,
                                    size: isMobile ? 18 : 20,
                                    color: _isLoading
                                        ? Colors.white.withOpacity(0.5)
                                        : Colors.white.withOpacity(0.9),
                                  ),
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                            ],
                          ),
                        ),

                        // Form Content
                        Flexible(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.symmetric(
                                horizontal: isMobile ? 16 : 30,
                                vertical: isMobile ? 20 : 30),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Form Grid
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Row 1: Container No (Custom Professional Dropdown)
                                    _buildFormRow(
                                      label: 'CONTAINER NUMBER',
                                      icon: Icons.inventory,
                                      isRequired: true,
                                      child: Column(
                                        children: [
                                          _buildProfessionalDropdown(
                                            context: context,
                                            selectedValues: _selectedContainers,
                                            items: containerNos.toList(),
                                            hint: 'Select Container',
                                            onChanged: (values) {
                                              setStateDialog(() {
                                                _selectedContainers = values;
                                                // We don't close dropdown automatically in multi-select
                                              });
                                            },
                                            isOpen: _isDropdownOpen,
                                            toggleDropdown: () {
                                              setStateDialog(() {
                                                _isDropdownOpen =
                                                    !_isDropdownOpen;
                                              });
                                            },
                                          ),

                                          // Selection Info
                                          if (_selectedContainers.isNotEmpty &&
                                              !_isDropdownOpen)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  top: 12),
                                              child: Column(
                                                children: _selectedContainers
                                                    .map((containerNo) {
                                                  final data =
                                                      _selectedContainersData[
                                                          containerNo];
                                                  if (data == null)
                                                    return const SizedBox();

                                                  return Container(
                                                    margin:
                                                        const EdgeInsets.only(
                                                            bottom: 8),
                                                    padding:
                                                        const EdgeInsets.all(
                                                            12),
                                                    decoration: BoxDecoration(
                                                      color: buttonColor
                                                          .withOpacity(0.05),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      border: Border.all(
                                                          color: buttonColor
                                                              .withOpacity(
                                                                  0.2)),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Icon(
                                                                Icons.inventory,
                                                                size: 14,
                                                                color:
                                                                    buttonColor),
                                                            const SizedBox(
                                                                width: 8),
                                                            Text(
                                                              containerNo,
                                                              style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                color:
                                                                    buttonColor,
                                                                fontSize: 13,
                                                              ),
                                                            ),
                                                            const Spacer(),
                                                            IconButton(
                                                              icon: const Icon(
                                                                  Icons.close,
                                                                  size: 14),
                                                              padding:
                                                                  EdgeInsets
                                                                      .zero,
                                                              constraints:
                                                                  const BoxConstraints(),
                                                              onPressed: () {
                                                                setStateDialog(
                                                                    () {
                                                                  _selectedContainers
                                                                      .remove(
                                                                          containerNo);
                                                                  _selectedContainersData
                                                                      .remove(
                                                                          containerNo);
                                                                });
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                            height: 8),
                                                        // Item List Table Design
                                                        Container(
                                                          decoration:
                                                              BoxDecoration(
                                                            color: Colors.white,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        4),
                                                            border: Border.all(
                                                                color: Colors
                                                                    .grey
                                                                    .shade200),
                                                          ),
                                                          child: Table(
                                                            columnWidths: const {
                                                              0: FlexColumnWidth(
                                                                  0.8),
                                                              1: FlexColumnWidth(
                                                                  1.2),
                                                              2: FlexColumnWidth(
                                                                  2),
                                                              3: IntrinsicColumnWidth(),
                                                            },
                                                            children: [
                                                              // Table Header
                                                              TableRow(
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: Colors
                                                                      .grey
                                                                      .shade100,
                                                                  borderRadius:
                                                                      const BorderRadius
                                                                          .only(
                                                                    topLeft: Radius
                                                                        .circular(
                                                                            4),
                                                                    topRight: Radius
                                                                        .circular(
                                                                            4),
                                                                  ),
                                                                ),
                                                                children: [
                                                                  _buildItemTableHeader(
                                                                      'PO'),
                                                                  _buildItemTableHeader(
                                                                      'Item Code'),
                                                                  _buildItemTableHeader(
                                                                      'Description'),
                                                                  _buildItemTableHeader(
                                                                      'Qty'),
                                                                ],
                                                              ),
                                                              // Table Rows
                                                              ...((data['item_details']
                                                                          as List? ??
                                                                      [])
                                                                  .map((item) {
                                                                return TableRow(
                                                                  decoration:
                                                                      BoxDecoration(
                                                                    border: Border(
                                                                        bottom: BorderSide(
                                                                            color:
                                                                                Colors.grey.shade50)),
                                                                  ),
                                                                  children: [
                                                                    _buildItemTableCell(
                                                                      item['PO_NUMBER']?.toString() ??
                                                                          item['PO_Number']?.toString() ??
                                                                          item['po_number']?.toString() ??
                                                                          item['INVOICE_NO1']?.toString() ??
                                                                          '--',
                                                                    ),
                                                                    _buildItemTableCell(
                                                                      item['ITEM_CODE']?.toString() ??
                                                                          item['Item_Code']?.toString() ??
                                                                          item['item_code']?.toString() ??
                                                                          item['MODEL_NO']?.toString() ??
                                                                          '--',
                                                                      isCode: true,
                                                                    ),
                                                                    _buildItemTableCell(
                                                                      item['ITEM_DESC']?.toString() ??
                                                                          item['Item_Description']?.toString() ??
                                                                          item['ITEM_DESCRIPTION']?.toString() ??
                                                                          item['Item_Decription']?.toString() ??
                                                                          '--',
                                                                    ),
                                                                    _buildItemTableCell(
                                                                      item['QTY_1']?.toString() ??
                                                                          item['PO_Qty']?.toString() ??
                                                                          item['PO_QTY']?.toString() ??
                                                                          item['po_qty']?.toString() ??
                                                                          item['QTY']?.toString() ??
                                                                          item['qty']?.toString() ??
                                                                          item['Quantity']?.toString() ??
                                                                          item['QUANTITY']?.toString() ??
                                                                          item['VALUE1']?.toString() ??
                                                                          item['TOTAL_QTY']?.toString() ??
                                                                          item['TOTAL_QUANTITY']?.toString() ??
                                                                          '0',
                                                                      isQty: true,
                                                                    ),
                                                                  ],
                                                                );
                                                              })).toList(),
                                                              // Fallback if no item details
                                                              if ((data['item_details']
                                                                          as List? ??
                                                                      [])
                                                                  .isEmpty)
                                                                TableRow(
                                                                  children: [
                                                                    _buildItemTableCell(
                                                                      data['container_info']?['PO_NUMBER']?.toString() ??
                                                                          data['container_info']?['PO_Number']?.toString() ??
                                                                          data['container_info']?['po_number']?.toString() ??
                                                                          data['container_info']?['INVOICE_NO1']?.toString() ??
                                                                          '--',
                                                                    ),
                                                                    _buildItemTableCell(
                                                                      data['container_info']?['ITEM_CODE']?.toString() ??
                                                                          data['container_info']?['Item_Code']?.toString() ??
                                                                          data['container_info']?['item_code']?.toString() ??
                                                                          data['container_info']?['MODEL_NO']?.toString() ??
                                                                          '--',
                                                                      isCode: true,
                                                                    ),
                                                                    _buildItemTableCell('--'),
                                                                    _buildItemTableCell(
                                                                      data['container_info']?['QTY_1']?.toString() ??
                                                                          data['container_info']?['PO_Qty']?.toString() ??
                                                                          data['container_info']?['PO_QTY']?.toString() ??
                                                                          data['container_info']?['po_qty']?.toString() ??
                                                                          data['container_info']?['QTY']?.toString() ??
                                                                          data['container_info']?['qty']?.toString() ??
                                                                          data['container_info']?['Quantity']?.toString() ??
                                                                          data['container_info']?['QUANTITY']?.toString() ??
                                                                          data['container_info']?['VALUE1']?.toString() ??
                                                                          data['container_info']?['TOTAL_QTY']?.toString() ??
                                                                          data['container_info']?['TOTAL_QUANTITY']?.toString() ??
                                                                          '0',
                                                                      isQty: true,
                                                                    ),
                                                                  ],
                                                                ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),

                                    SizedBox(height: isMobile ? 16 : 20),

                                    // Row 2: Truck No & Driver
                                    isMobile
                                        ? Column(
                                            children: [
                                              _buildFormField(
                                                label: 'TRUCK NUMBER',
                                                icon: Icons.local_shipping,
                                                isRequired: true,
                                                child: TextField(
                                                  focusNode: truckNoFocusNode,
                                                  controller:
                                                      _truckNoController,
                                                  enabled: !_isLoading,
                                                  textInputAction:
                                                      TextInputAction.next,
                                                  onSubmitted: (_) {
                                                    driverNameFocusNode
                                                        .requestFocus();
                                                  },
                                                  decoration:
                                                      const InputDecoration(
                                                    border: InputBorder.none,
                                                    prefixIcon: Icon(
                                                      Icons.fire_truck,
                                                      size: 18,
                                                      color: Colors.grey,
                                                    ),
                                                    hintText:
                                                        'Enter truck number',
                                                    hintStyle: TextStyle(
                                                      fontSize: 14,
                                                      color: Colors.grey,
                                                    ),
                                                    contentPadding:
                                                        EdgeInsets.symmetric(
                                                            vertical: 15,
                                                            horizontal: 8),
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                  height: isMobile ? 16 : 20),
                                              _buildFormField(
                                                label: 'DRIVER NAME',
                                                icon: Icons.person_outline,
                                                isRequired: true,
                                                child: TextField(
                                                  focusNode:
                                                      driverNameFocusNode,
                                                  controller:
                                                      _driverNameController,
                                                  enabled: !_isLoading,
                                                  textInputAction:
                                                      TextInputAction.next,
                                                  onSubmitted: (_) {
                                                    driverMobileFocusNode
                                                        .requestFocus();
                                                  },
                                                  decoration:
                                                      const InputDecoration(
                                                    contentPadding:
                                                        EdgeInsets.symmetric(
                                                            vertical: 15,
                                                            horizontal: 8),
                                                    prefixIcon: Icon(
                                                      Icons.person,
                                                      size: 18,
                                                      color: Colors.grey,
                                                    ),
                                                    border: InputBorder.none,
                                                    hintText:
                                                        'Enter driver name',
                                                    hintStyle: TextStyle(
                                                      fontSize: 14,
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                        : Row(
                                            children: [
                                              Expanded(
                                                child: _buildFormField(
                                                  label: 'TRUCK NUMBER',
                                                  icon: Icons.local_shipping,
                                                  isRequired: true,
                                                  child: TextField(
                                                    focusNode: truckNoFocusNode,
                                                    controller:
                                                        _truckNoController,
                                                    enabled: !_isLoading,
                                                    textInputAction:
                                                        TextInputAction.next,
                                                    onSubmitted: (_) {
                                                      driverNameFocusNode
                                                          .requestFocus();
                                                    },
                                                    decoration:
                                                        const InputDecoration(
                                                      border: InputBorder.none,
                                                      prefixIcon: Icon(
                                                        Icons.fire_truck,
                                                        size: 18,
                                                        color: Colors.grey,
                                                      ),
                                                      hintText:
                                                          'Enter truck number',
                                                      hintStyle: TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.grey,
                                                      ),
                                                      contentPadding:
                                                          EdgeInsets.symmetric(
                                                              vertical: 15,
                                                              horizontal: 8),
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              SizedBox(width: 20),
                                              Expanded(
                                                child: _buildFormField(
                                                  label: 'DRIVER NAME',
                                                  icon: Icons.person_outline,
                                                  isRequired: true,
                                                  child: TextField(
                                                    focusNode:
                                                        driverNameFocusNode,
                                                    controller:
                                                        _driverNameController,
                                                    enabled: !_isLoading,
                                                    textInputAction:
                                                        TextInputAction.next,
                                                    onSubmitted: (_) {
                                                      driverMobileFocusNode
                                                          .requestFocus();
                                                    },
                                                    decoration:
                                                        const InputDecoration(
                                                      contentPadding:
                                                          EdgeInsets.symmetric(
                                                              vertical: 15,
                                                              horizontal: 8),
                                                      prefixIcon: Icon(
                                                        Icons.person,
                                                        size: 18,
                                                        color: Colors.grey,
                                                      ),
                                                      border: InputBorder.none,
                                                      hintText:
                                                          'Enter driver name',
                                                      hintStyle: TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),

                                    SizedBox(height: isMobile ? 16 : 20),

                                    // Row 3: Driver Mobile
                                    _buildFormField(
                                      label: 'DRIVER MOBILE NUMBER',
                                      icon: Icons.phone_iphone,
                                      isRequired: true,
                                      child: TextField(
                                        focusNode: driverMobileFocusNode,
                                        controller: _driverMobileController,
                                        enabled: !_isLoading,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(15),
                                        ],
                                        textInputAction: TextInputAction.next,
                                        onSubmitted: (_) {
                                          FocusScope.of(context).unfocus();
                                        },
                                        decoration: const InputDecoration(
                                          contentPadding: EdgeInsets.symmetric(
                                              vertical: 15, horizontal: 8),
                                          border: InputBorder.none,
                                          hintText: 'Enter mobile number',
                                          hintStyle: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey,
                                          ),
                                          prefixIcon: Icon(
                                            Icons.call,
                                            size: 18,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),

                                    SizedBox(height: isMobile ? 16 : 20),

                                    // Row 4: Arrival Date & Time - WEB LAYOUT (One Row)
                                    if (!isMobile) ...[
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _buildFormField(
                                              label: 'ARRIVAL DATE',
                                              icon: Icons.calendar_today,
                                              isRequired: true,
                                              child: InkWell(
                                                onTap: _isLoading
                                                    ? null
                                                    : () async {
                                                        final date =
                                                            await showDatePicker(
                                                          context: context,
                                                          initialDate:
                                                              DateTime.now(),
                                                          firstDate:
                                                              DateTime.now(),
                                                          lastDate: DateTime
                                                                  .now()
                                                              .add(
                                                                  const Duration(
                                                                      days:
                                                                          30)),
                                                          builder:
                                                              (context, child) {
                                                            return Theme(
                                                              data: ThemeData
                                                                      .light()
                                                                  .copyWith(
                                                                colorScheme:
                                                                    ColorScheme
                                                                        .light(
                                                                  primary:
                                                                      buttonColor,
                                                                  onPrimary:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                                dialogBackgroundColor:
                                                                    Colors
                                                                        .white,
                                                              ),
                                                              child: child!,
                                                            );
                                                          },
                                                        );
                                                        if (date != null) {
                                                          setStateDialog(() {
                                                            _arrivalDate = date;
                                                            _arrivalTime =
                                                                null; // Clear time when date changes
                                                          });
                                                        }
                                                      },
                                                child: Container(
                                                  height: 50,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 16,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        Icons.calendar_today,
                                                        size: 18,
                                                        color:
                                                            _arrivalDate != null
                                                                ? buttonColor
                                                                : Colors.grey
                                                                    .shade400,
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Text(
                                                          _arrivalDate != null
                                                              ? DateFormat(
                                                                      'EEE, dd MMM yyyy')
                                                                  .format(
                                                                      _arrivalDate!)
                                                              : 'Select arrival date',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: _arrivalDate !=
                                                                    null
                                                                ? Colors.black87
                                                                : Colors.grey
                                                                    .shade500,
                                                          ),
                                                        ),
                                                      ),
                                                      if (_arrivalDate !=
                                                              null &&
                                                          !_isLoading)
                                                        IconButton(
                                                          onPressed: () {
                                                            setStateDialog(() {
                                                              _arrivalDate =
                                                                  null;
                                                            });
                                                          },
                                                          icon: Icon(
                                                            Icons.clear,
                                                            size: 18,
                                                            color: Colors
                                                                .grey.shade400,
                                                          ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 20),
                                          Expanded(
                                            child: _buildFormField(
                                              label: 'ARRIVAL TIME',
                                              icon: Icons.access_time,
                                              isRequired: true,
                                              child: InkWell(
                                                onTap: _isLoading
                                                    ? null
                                                    : () async {
                                                        final time =
                                                            await showTimePicker(
                                                          context: context,
                                                          initialTime:
                                                              TimeOfDay.now(),
                                                          builder:
                                                              (context, child) {
                                                            return Theme(
                                                              data: ThemeData
                                                                      .light()
                                                                  .copyWith(
                                                                colorScheme:
                                                                    ColorScheme
                                                                        .light(
                                                                  primary:
                                                                      buttonColor,
                                                                  onPrimary:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                                dialogBackgroundColor:
                                                                    Colors
                                                                        .white,
                                                              ),
                                                              child: child!,
                                                            );
                                                          },
                                                        );
                                                        if (time != null) {
                                                          setStateDialog(() {
                                                            _arrivalTime = time;
                                                          });
                                                        }
                                                      },
                                                child: Container(
                                                  height: 50,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 16,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        Icons.access_time,
                                                        size: 18,
                                                        color:
                                                            _arrivalTime != null
                                                                ? buttonColor
                                                                : Colors.grey
                                                                    .shade400,
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Text(
                                                          _arrivalTime != null
                                                              ? _arrivalTime!
                                                                  .format(
                                                                      context)
                                                              : 'Select arrival time',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: _arrivalTime !=
                                                                    null
                                                                ? Colors.black87
                                                                : Colors.grey
                                                                    .shade500,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 20),
                                    ],

                                    // Row 5: Exit Date & Time - WEB LAYOUT (Second Row)
                                    if (!isMobile) ...[
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _buildFormField(
                                              label: 'EXPECTED EXIT DATE',
                                              icon: Icons.calendar_today,
                                              isRequired: true,
                                              child: InkWell(
                                                onTap: _isLoading
                                                    ? null
                                                    : () async {
                                                        final DateTime
                                                            firstDate =
                                                            _arrivalDate ??
                                                                DateTime.now();
                                                        final date =
                                                            await showDatePicker(
                                                          context: context,
                                                          initialDate: firstDate
                                                              .add(const Duration(
                                                                  days:
                                                                      0)), // Default to same day or next could be better, but same day is valid
                                                          firstDate: firstDate,
                                                          lastDate: DateTime
                                                                  .now()
                                                              .add(
                                                                  const Duration(
                                                                      days:
                                                                          60)),
                                                          builder:
                                                              (context, child) {
                                                            return Theme(
                                                              data: ThemeData
                                                                      .light()
                                                                  .copyWith(
                                                                colorScheme:
                                                                    ColorScheme
                                                                        .light(
                                                                  primary:
                                                                      buttonColor,
                                                                  onPrimary:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                                dialogBackgroundColor:
                                                                    Colors
                                                                        .white,
                                                              ),
                                                              child: child!,
                                                            );
                                                          },
                                                        );
                                                        if (date != null) {
                                                          setStateDialog(() {
                                                            _exitDate = date;
                                                            _exitTime =
                                                                null; // Clear time when date changes
                                                          });
                                                        }
                                                      },
                                                child: Container(
                                                  height: 50,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 16,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        Icons.calendar_today,
                                                        size: 18,
                                                        color: _exitDate != null
                                                            ? buttonColor
                                                            : Colors
                                                                .grey.shade400,
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Text(
                                                          _exitDate != null
                                                              ? DateFormat(
                                                                      'EEE, dd MMM yyyy')
                                                                  .format(
                                                                      _exitDate!)
                                                              : 'Select exit date',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: _exitDate !=
                                                                    null
                                                                ? Colors.black87
                                                                : Colors.grey
                                                                    .shade500,
                                                          ),
                                                        ),
                                                      ),
                                                      if (_exitDate != null &&
                                                          !_isLoading)
                                                        IconButton(
                                                          onPressed: () {
                                                            setStateDialog(() {
                                                              _exitDate = null;
                                                            });
                                                          },
                                                          icon: Icon(
                                                            Icons.clear,
                                                            size: 18,
                                                            color: Colors
                                                                .grey.shade400,
                                                          ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 20),
                                          Expanded(
                                            child: _buildFormField(
                                              label: 'EXPECTED EXIT TIME',
                                              icon: Icons.access_time,
                                              isRequired: true,
                                              child: InkWell(
                                                onTap: _isLoading
                                                    ? null
                                                    : () async {
                                                        final time =
                                                            await showTimePicker(
                                                          context: context,
                                                          initialTime:
                                                              TimeOfDay.now(),
                                                          builder:
                                                              (context, child) {
                                                            return Theme(
                                                              data: ThemeData
                                                                      .light()
                                                                  .copyWith(
                                                                colorScheme:
                                                                    ColorScheme
                                                                        .light(
                                                                  primary:
                                                                      buttonColor,
                                                                  onPrimary:
                                                                      Colors
                                                                          .white,
                                                                ),
                                                                dialogBackgroundColor:
                                                                    Colors
                                                                        .white,
                                                              ),
                                                              child: child!,
                                                            );
                                                          },
                                                        );

                                                        if (time != null) {
                                                          // VALIDATION LOGIC
                                                          if (_arrivalDate != null &&
                                                              _exitDate !=
                                                                  null &&
                                                              _arrivalTime !=
                                                                  null &&
                                                              _arrivalDate!
                                                                      .year ==
                                                                  _exitDate!
                                                                      .year &&
                                                              _arrivalDate!
                                                                      .month ==
                                                                  _exitDate!
                                                                      .month &&
                                                              _arrivalDate!
                                                                      .day ==
                                                                  _exitDate!
                                                                      .day) {
                                                            final arrivalMinutes =
                                                                _arrivalTime!
                                                                            .hour *
                                                                        60 +
                                                                    _arrivalTime!
                                                                        .minute;
                                                            final exitMinutes =
                                                                time.hour * 60 +
                                                                    time.minute;

                                                            if (exitMinutes <
                                                                arrivalMinutes) {
                                                              ScaffoldMessenger
                                                                      .of(context)
                                                                  .showSnackBar(
                                                                const SnackBar(
                                                                  content: Text(
                                                                      'Error: Expected Exit Time cannot be earlier than Arrival Time.'),
                                                                  backgroundColor:
                                                                      Colors
                                                                          .red,
                                                                ),
                                                              );
                                                              return;
                                                            }
                                                          }

                                                          setStateDialog(() {
                                                            _exitTime = time;
                                                          });
                                                        }
                                                      },
                                                child: Container(
                                                  height: 50,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 16,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        Icons.access_time,
                                                        size: 18,
                                                        color: _exitTime != null
                                                            ? buttonColor
                                                            : Colors
                                                                .grey.shade400,
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Text(
                                                          _exitTime != null
                                                              ? _exitTime!
                                                                  .format(
                                                                      context)
                                                              : 'Select exit time',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: _exitTime !=
                                                                    null
                                                                ? Colors.black87
                                                                : Colors.grey
                                                                    .shade500,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: 20),
                                    ],

                                    // MOBILE LAYOUT: Arrival Date & Time (Stacked)
                                    if (isMobile) ...[
                                      _buildFormField(
                                        label: 'ARRIVAL DATE',
                                        icon: Icons.calendar_today,
                                        isRequired: true,
                                        child: InkWell(
                                          onTap: _isLoading
                                              ? null
                                              : () async {
                                                  final date =
                                                      await showDatePicker(
                                                    context: context,
                                                    initialDate: DateTime.now(),
                                                    firstDate: DateTime.now(),
                                                    lastDate: DateTime.now()
                                                        .add(const Duration(
                                                            days: 30)),
                                                    builder: (context, child) {
                                                      return Theme(
                                                        data: ThemeData.light()
                                                            .copyWith(
                                                          colorScheme:
                                                              ColorScheme.light(
                                                            primary:
                                                                buttonColor,
                                                            onPrimary:
                                                                Colors.white,
                                                          ),
                                                          dialogBackgroundColor:
                                                              Colors.white,
                                                        ),
                                                        child: child!,
                                                      );
                                                    },
                                                  );
                                                  if (date != null) {
                                                    setStateDialog(() {
                                                      _arrivalDate = date;
                                                      _arrivalTime =
                                                          null; // Clear time when date changes
                                                    });
                                                  }
                                                },
                                          child: Container(
                                            height: 50,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.calendar_today,
                                                  size: 18,
                                                  color: _arrivalDate != null
                                                      ? buttonColor
                                                      : Colors.grey.shade400,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    _arrivalDate != null
                                                        ? DateFormat(
                                                                'EEE, dd MMM yyyy')
                                                            .format(
                                                                _arrivalDate!)
                                                        : 'Select arrival date',
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color:
                                                          _arrivalDate != null
                                                              ? Colors.black87
                                                              : Colors.grey
                                                                  .shade500,
                                                    ),
                                                  ),
                                                ),
                                                if (_arrivalDate != null &&
                                                    !_isLoading)
                                                  IconButton(
                                                    onPressed: () {
                                                      setStateDialog(() {
                                                        _arrivalDate = null;
                                                      });
                                                    },
                                                    icon: Icon(
                                                      Icons.clear,
                                                      size: 18,
                                                      color:
                                                          Colors.grey.shade400,
                                                    ),
                                                    padding: EdgeInsets.zero,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: isMobile ? 16 : 20),
                                      _buildFormField(
                                        label: 'ARRIVAL TIME',
                                        icon: Icons.access_time,
                                        isRequired: true,
                                        child: InkWell(
                                          onTap: _isLoading
                                              ? null
                                              : () async {
                                                  final time =
                                                      await showTimePicker(
                                                    context: context,
                                                    initialTime:
                                                        TimeOfDay.now(),
                                                    builder: (context, child) {
                                                      return Theme(
                                                        data: ThemeData.light()
                                                            .copyWith(
                                                          colorScheme:
                                                              ColorScheme.light(
                                                            primary:
                                                                buttonColor,
                                                            onPrimary:
                                                                Colors.white,
                                                          ),
                                                          dialogBackgroundColor:
                                                              Colors.white,
                                                        ),
                                                        child: child!,
                                                      );
                                                    },
                                                  );
                                                  if (time != null) {
                                                    setStateDialog(() {
                                                      _arrivalTime = time;
                                                    });
                                                  }
                                                },
                                          child: Container(
                                            height: 50,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.access_time,
                                                  size: 18,
                                                  color: _arrivalTime != null
                                                      ? buttonColor
                                                      : Colors.grey.shade400,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    _arrivalTime != null
                                                        ? _arrivalTime!
                                                            .format(context)
                                                        : 'Select arrival time',
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color:
                                                          _arrivalTime != null
                                                              ? Colors.black87
                                                              : Colors.grey
                                                                  .shade500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: isMobile ? 16 : 20),
                                    ],

                                    // MOBILE LAYOUT: Exit Date & Time (Stacked)
                                    if (isMobile) ...[
                                      _buildFormField(
                                        label: 'EXPECTED EXIT DATE',
                                        icon: Icons.calendar_today,
                                        isRequired: true,
                                        child: InkWell(
                                          onTap: _isLoading
                                              ? null
                                              : () async {
                                                  final DateTime firstDate =
                                                      _arrivalDate ??
                                                          DateTime.now();
                                                  final date =
                                                      await showDatePicker(
                                                    context: context,
                                                    initialDate: firstDate.add(
                                                        const Duration(
                                                            days: 0)),
                                                    firstDate: firstDate,
                                                    lastDate: DateTime.now()
                                                        .add(const Duration(
                                                            days: 60)),
                                                    builder: (context, child) {
                                                      return Theme(
                                                        data: ThemeData.light()
                                                            .copyWith(
                                                          colorScheme:
                                                              ColorScheme.light(
                                                            primary:
                                                                buttonColor,
                                                            onPrimary:
                                                                Colors.white,
                                                          ),
                                                          dialogBackgroundColor:
                                                              Colors.white,
                                                        ),
                                                        child: child!,
                                                      );
                                                    },
                                                  );
                                                  if (date != null) {
                                                    setStateDialog(() {
                                                      _exitDate = date;
                                                      _exitTime =
                                                          null; // Clear time when date changes
                                                    });
                                                  }
                                                },
                                          child: Container(
                                            height: 50,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.calendar_today,
                                                  size: 18,
                                                  color: _exitDate != null
                                                      ? buttonColor
                                                      : Colors.grey.shade400,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    _exitDate != null
                                                        ? DateFormat(
                                                                'EEE, dd MMM yyyy')
                                                            .format(_exitDate!)
                                                        : 'Select exit date',
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: _exitDate != null
                                                          ? Colors.black87
                                                          : Colors
                                                              .grey.shade500,
                                                    ),
                                                  ),
                                                ),
                                                if (_exitDate != null &&
                                                    !_isLoading)
                                                  IconButton(
                                                    onPressed: () {
                                                      setStateDialog(() {
                                                        _exitDate = null;
                                                      });
                                                    },
                                                    icon: Icon(
                                                      Icons.clear,
                                                      size: 18,
                                                      color:
                                                          Colors.grey.shade400,
                                                    ),
                                                    padding: EdgeInsets.zero,
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: isMobile ? 16 : 20),
                                      _buildFormField(
                                        label: 'EXPECTED EXIT TIME',
                                        icon: Icons.access_time,
                                        isRequired: true,
                                        child: InkWell(
                                          onTap: _isLoading
                                              ? null
                                              : () async {
                                                  final time =
                                                      await showTimePicker(
                                                    context: context,
                                                    initialTime:
                                                        TimeOfDay.now(),
                                                    builder: (context, child) {
                                                      return Theme(
                                                        data: ThemeData.light()
                                                            .copyWith(
                                                          colorScheme:
                                                              ColorScheme.light(
                                                            primary:
                                                                buttonColor,
                                                            onPrimary:
                                                                Colors.white,
                                                          ),
                                                          dialogBackgroundColor:
                                                              Colors.white,
                                                        ),
                                                        child: child!,
                                                      );
                                                    },
                                                  );

                                                  if (time != null) {
                                                    // VALIDATION LOGIC
                                                    if (_arrivalDate != null &&
                                                        _exitDate != null &&
                                                        _arrivalTime != null &&
                                                        _arrivalDate!.year ==
                                                            _exitDate!.year &&
                                                        _arrivalDate!.month ==
                                                            _exitDate!.month &&
                                                        _arrivalDate!.day ==
                                                            _exitDate!.day) {
                                                      final arrivalMinutes =
                                                          _arrivalTime!.hour *
                                                                  60 +
                                                              _arrivalTime!
                                                                  .minute;
                                                      final exitMinutes =
                                                          time.hour * 60 +
                                                              time.minute;

                                                      if (exitMinutes <
                                                          arrivalMinutes) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(
                                                          const SnackBar(
                                                            content: Text(
                                                                'Error: Expected Exit Time cannot be earlier than Arrival Time.'),
                                                            backgroundColor:
                                                                Colors.red,
                                                          ),
                                                        );
                                                        return;
                                                      }
                                                    }

                                                    setStateDialog(() {
                                                      _exitTime = time;
                                                    });
                                                  }
                                                },
                                          child: Container(
                                            height: 50,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.access_time,
                                                  size: 18,
                                                  color: _exitTime != null
                                                      ? buttonColor
                                                      : Colors.grey.shade400,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Text(
                                                    _exitTime != null
                                                        ? _exitTime!
                                                            .format(context)
                                                        : 'Select exit time',
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: _exitTime != null
                                                          ? Colors.black87
                                                          : Colors
                                                              .grey.shade500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: isMobile ? 16 : 20),
                                    ],

                                    // Row 6: Remarks
                                    _buildFormField(
                                      label: 'REMARKS (Optional)',
                                      icon: Icons.note_outlined,
                                      isRequired: false,
                                      child: TextField(
                                        focusNode: remarksFocusNode,
                                        controller: _remarksController,
                                        enabled: !_isLoading,
                                        maxLines: 3,
                                        textInputAction: TextInputAction.done,
                                        onSubmitted: (_) {
                                          FocusScope.of(context).unfocus();
                                        },
                                        decoration: const InputDecoration(
                                          border: InputBorder.none,
                                          hintText:
                                              'Any special instructions or remarks...',
                                          hintStyle: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Premium Footer
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 16 : 30,
                              vertical: isMobile ? 20 : 25),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            border: Border(
                              top: BorderSide(
                                color: Colors.grey.shade200,
                                width: 1.5,
                              ),
                            ),
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(isMobile ? 16 : 20),
                              bottomRight: Radius.circular(isMobile ? 16 : 20),
                            ),
                          ),
                          child: isMobile
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'REQUIRED FIELDS',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.grey,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: Colors.red,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'Mandatory fields',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: isMobile ? 20 : 0),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: _isLoading
                                                ? null
                                                : _closeDialog,
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 14,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              side: BorderSide(
                                                color: _isLoading
                                                    ? Colors.grey.shade300
                                                    : Colors.grey.shade400,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: Text(
                                              'CANCEL',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: _isLoading
                                                    ? Colors.grey.shade400
                                                    : Colors.grey,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: isMobile ? 12 : 16),
                                        Expanded(
                                          child: ElevatedButton(
                                            onPressed: _isLoading
                                                ? null
                                                : _handleCreate,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: _isLoading
                                                  ? buttonColor.withOpacity(0.7)
                                                  : buttonColor,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 15,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              elevation: 0,
                                              shadowColor:
                                                  buttonColor.withOpacity(0.4),
                                            ),
                                            child: _isLoading
                                                ? Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      SizedBox(
                                                        width: 20,
                                                        height: 20,
                                                        child:
                                                            CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          valueColor:
                                                              AlwaysStoppedAnimation<
                                                                      Color>(
                                                                  Colors.white),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                          width: isMobile
                                                              ? 6
                                                              : 10),
                                                      Text(
                                                        'SAVING...',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          letterSpacing: 0.5,
                                                        ),
                                                      ),
                                                    ],
                                                  )
                                                : Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons
                                                          .check_circle_outline),
                                                      SizedBox(
                                                          width: isMobile
                                                              ? 6
                                                              : 10),
                                                      Text(
                                                        'CREATE',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          letterSpacing: 0.5,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'REQUIRED FIELDS',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.grey,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: const BoxDecoration(
                                                  color: Colors.red,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              const Text(
                                                'Mandatory fields',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(width: 20),
                                    OutlinedButton(
                                      onPressed:
                                          _isLoading ? null : _closeDialog,
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 30,
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        side: BorderSide(
                                          color: _isLoading
                                              ? Colors.grey.shade300
                                              : Colors.grey.shade400,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        'CANCEL',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: _isLoading
                                              ? Colors.grey.shade400
                                              : Colors.grey,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 16),
                                    ElevatedButton(
                                      onPressed:
                                          _isLoading ? null : _handleCreate,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _isLoading
                                            ? buttonColor.withOpacity(0.7)
                                            : buttonColor,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 36,
                                          vertical: 15,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        elevation: 0,
                                        shadowColor:
                                            buttonColor.withOpacity(0.4),
                                      ),
                                      child: _isLoading
                                          ? Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                                Color>(
                                                            Colors.white),
                                                  ),
                                                ),
                                                SizedBox(width: 10),
                                                Text(
                                                  'CREATING...',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            )
                                          : Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.check_circle_outline,
                                                    size: 18),
                                                SizedBox(width: 10),
                                                Text(
                                                  'CREATE GATE PASS',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                  ),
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
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfessionalDropdown({
    required BuildContext context,
    required List<String> selectedValues,
    required List<String> items,
    required String hint,
    required Function(List<String>) onChanged,
    required bool isOpen,
    required Function() toggleDropdown,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dropdown Trigger
        GestureDetector(
          onTap: toggleDropdown,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: isOpen ? buttonColor : Colors.grey.shade300,
                width: isOpen ? 2 : 1.5,
              ),
              boxShadow: isOpen
                  ? [
                      BoxShadow(
                        color: buttonColor.withOpacity(0.1),
                        blurRadius: 15,
                        spreadRadius: 2,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.05),
                        blurRadius: 10,
                        spreadRadius: 0,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: buttonColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Icon(
                      Icons.inventory,
                      size: 18,
                      color: selectedValues.isNotEmpty
                          ? buttonColor
                          : Colors.grey.shade400,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          selectedValues.isEmpty
                              ? hint
                              : '${selectedValues.length} Containers Selected',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: selectedValues.isNotEmpty
                                ? Colors.black87
                                : Colors.grey.shade500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (selectedValues.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              selectedValues.join(', '),
                              style: TextStyle(
                                fontSize: 10,
                                color: buttonColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_isLoadingContainerData)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(buttonColor),
                        ),
                      ),
                    )
                  else
                    AnimatedRotation(
                      turns: isOpen ? 0.5 : 0,
                      duration: const Duration(milliseconds: 300),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 24,
                        color: isOpen ? buttonColor : Colors.grey.shade400,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Dropdown Menu - POSITIONED DIRECTLY BELOW THE TEXT FIELD
        if (isOpen && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8), // Only 8px below text field
            child: Material(
              elevation: 10,
              borderRadius: BorderRadius.circular(5),
              child: Container(
                constraints: const BoxConstraints(
                  maxHeight: 250, // Increased max height
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      spreadRadius: 0,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Search Header
                    Container(
                      padding: const EdgeInsets.all(12),
                      color: Colors.grey.shade50,
                      child: Row(
                        children: [
                          Icon(
                            Icons.search,
                            size: 16,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${items.length} Containers Available',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: buttonColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${selectedValues.length}/${items.length}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: buttonColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Container List - WITH SCROLL
                    Expanded(
                      child: ListView.builder(
                        shrinkWrap: true,
                        physics: const BouncingScrollPhysics(),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final isSelected = selectedValues.contains(item);

                          return InkWell(
                            onTap: () async {
                              List<String> newSelection =
                                  List.from(selectedValues);

                              if (isSelected) {
                                newSelection.remove(item);
                                setState(() {
                                  _selectedContainersData.remove(item);
                                });
                              } else {
                                newSelection.add(item);

                                // Fetch container data when selected
                                setState(() {
                                  _isLoadingContainerData = true;
                                });

                                try {
                                  final containerData =
                                      await _fetchContainerData(item);
                                  setState(() {
                                    if (containerData != null) {
                                      _selectedContainersData[item] =
                                          containerData;
                                    }
                                    _isLoadingContainerData = false;
                                  });
                                } catch (e) {
                                  setState(() {
                                    _isLoadingContainerData = false;
                                  });
                                  print(
                                      'Error fetching container data for $item: $e');
                                }
                              }

                              onChanged(newSelection);
                            },
                            hoverColor: buttonColor.withOpacity(0.05),
                            splashColor: buttonColor.withOpacity(0.1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? buttonColor.withOpacity(0.08)
                                    : Colors.transparent,
                                border: Border(
                                  bottom: BorderSide(
                                    color: Colors.grey.shade100,
                                    width: 1,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? buttonColor
                                          : Colors.grey.shade200,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      isSelected ? Icons.check : Icons.add,
                                      size: 14,
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.grey.shade500,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: isSelected
                                                ? Colors.black87
                                                : Colors.grey.shade700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Container Number',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: buttonColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'SELECTED',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          color: buttonColor,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton(
                          onPressed: toggleDropdown,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: buttonColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'DONE / CLOSE',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

// Add this method to fetch container data
  Future<Map<String, dynamic>?> _fetchContainerData(String containerNo) async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final url = '$IpAddress/get_container_details/';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'DOC_NO': widget.docNo,
          'CONTAINER_NO': containerNo,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> responseData = json.decode(response.body);

        if (responseData['status'] == 'success') {
          final Map<String, dynamic> data = responseData['data'];
          return data; // Return the complete data structure
        }
      }
      return null;
    } catch (e) {
      print('Error fetching container data: $e');
      return null;
    }
  }

  // Form Field Builder
  Widget _buildFormField({
    required String label,
    required IconData icon,
    required bool isRequired,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade600,
                letterSpacing: 0.8,
              ),
            ),
            if (isRequired)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '*',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.red,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: Colors.grey.shade300,
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: child,
          ),
        ),
      ],
    );
  }

  // Form Row Builder
  Widget _buildFormRow({
    required String label,
    required IconData icon,
    required bool isRequired,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade600,
                letterSpacing: 0.8,
              ),
            ),
            if (isRequired)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '*',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.red,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  // Validation method
  // Validation method
  String? _validateGatePassForm() {
    if (_selectedContainers.isEmpty) {
      return 'Kindly select Container No';
    }

    if (_truckNoController.text.isEmpty) {
      return 'Kindly enter Truck No';
    }

    if (_driverNameController.text.isEmpty) {
      return 'Kindly enter Driver Name';
    }

    if (_driverMobileController.text.isEmpty) {
      return 'Kindly enter Driver Mobile No';
    }

    if (_arrivalDate == null) {
      return 'Kindly select Arrival Date';
    }

    if (_arrivalTime == null) {
      return 'Kindly select Arrival Time';
    }

    if (_exitDate == null) {
      return 'Kindly select Expected Exit Date';
    }

    if (_exitTime == null) {
      return 'Kindly select Expected Exit Time';
    }

    return null;
  }

  // Professional error message
  void _showValidationError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                size: 16,
                color: Colors.red,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.black, // ADD THIS LINE - Change text color
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white, // White background
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.red.withOpacity(0.2), width: 1),
        ),
        elevation: 8,
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  Future<void> _createGatePassAPI() async {
    try {
      // Get IP address first
      final IpAddress = await getActiveInbound_IpAddress();
      final apiUrl =
          "$IpAddress/insert_GatePass_data/"; // Make sure this matches your Django URL pattern

      print('🔗 API URL: $apiUrl');

      // (Redundant validation check removed)

      // Safety check for date/time
      if (_arrivalDate == null ||
          _arrivalTime == null ||
          _exitDate == null ||
          _exitTime == null) {
        _showErrorSnackbar('Date/time fields are required');
        return;
      }

      // Combine date and time
      final DateTime arrivalDateTime = DateTime(
        _arrivalDate!.year,
        _arrivalDate!.month,
        _arrivalDate!.day,
        _arrivalTime!.hour,
        _arrivalTime!.minute,
      );

      final DateTime exitDateTime = DateTime(
        _exitDate!.year,
        _exitDate!.month,
        _exitDate!.day,
        _exitTime!.hour,
        _exitTime!.minute,
      );

      // Format dates for API
      final String formattedArrival =
          DateFormat("yyyy-MM-dd HH:mm:ss").format(arrivalDateTime);
      final String formattedExit =
          DateFormat("yyyy-MM-dd HH:mm:ss").format(exitDateTime);

      print('📅 Arrival Date: $formattedArrival');
      print('📅 Exit Date: $formattedExit');

      // Get ALL items from ALL selected containers for bulk insert
      List<Map<String, dynamic>> itemsData = [];
      double totalQty = 0;
      String firstPONumber = ''; // To store the first PO_Number for header

      for (var containerNo in _selectedContainers) {
        final containerData = _selectedContainersData[containerNo];
        if (containerData == null) continue;

        if (containerData['item_details'] != null &&
            (containerData['item_details'] as List).isNotEmpty) {
          // Process ALL items
          for (var item in (containerData['item_details'] as List)) {
            final poNumber = item['PO_NUMBER']?.toString() ?? '';
            final poQty = item['PO_QTY']?.toString() ?? '0';
            final itemCode = item['ITEM_CODE']?.toString() ?? '';
            final itemDescription = item['ITEM_DESC']?.toString() ?? '';

            // Store first PO_Number for header
            if (firstPONumber.isEmpty && poNumber.isNotEmpty) {
              firstPONumber = poNumber;
            }

            // Add to items list with correct keys
            itemsData.add({
              "PO_Qty": int.tryParse(poQty) ?? 0,
              "Item_Code": itemCode,
              "Item_Decription": itemDescription,
              "PO_Number": poNumber,
              "Container_No": containerNo,
            });

            // Calculate total quantity
            totalQty += double.tryParse(poQty) ?? 0;
          }
        } else if (containerData['container_info'] != null) {
          // Fallback to container_info if item_details not available
          final containerInfo = containerData['container_info'];
          final poNumber = containerInfo['PO_NUMBER']?.toString() ?? '';
          final poQty = containerInfo['QTY_1']?.toString() ?? '0';
          final itemCode = containerInfo['MODEL_NO']?.toString() ?? '';
          final itemDescription = '';

          if (firstPONumber.isEmpty && poNumber.isNotEmpty) {
            firstPONumber = poNumber;
          }

          itemsData.add({
            "PO_Qty": int.tryParse(poQty) ?? 0,
            "Item_Code": itemCode,
            "Item_Decription": itemDescription,
            "PO_Number": poNumber,
            "Container_No": containerNo,
          });

          totalQty += double.tryParse(poQty) ?? 0;
        }
      }

      print('📊 Total Items: ${itemsData.length}');
      print('📊 Total Quantity: $totalQty');
      print('📊 First PO Number: $firstPONumber');

      // Prepare request body - send as ARRAY of items
      final Map<String, dynamic> requestBody = {
        "Doc_No": widget.docNo,
        "Truck_No": _truckNoController.text.trim(),
        "Driver_Name": _driverNameController.text.trim(),
        "Driver_MobileNo": _driverMobileController.text.trim(),
        "Arivale_DriverTime": formattedArrival,
        "ExceptedExit_dateTime": formattedExit,
        "Remarks": _remarksController.text.trim(),
        "Inound_Iniater_No": shipmentDetails?['INITIATOR_NO']?.toString() ?? '',
        "Inound_Reciverd_No": saveloginno ?? '',
        "Inound_Reciverd_Name": saveloginname ?? '',
        "Inbound_Iniater_Name":
            shipmentDetails?['INITIATOR_NAME']?.toString() ?? '',
        "Creation_By": saveloginname ?? '',
        "Container_No": _selectedContainers.join(', '),
        "Bayan_No": widget.bayanNo,
        "Supplier_No": shipmentDetails?['SUPPLIER_NO']?.toString() ?? '',
        "Supplier_Name": shipmentDetails?['SUPPLIER_NAME']?.toString() ?? '',
        "PO_Number": firstPONumber, // ADD THIS - required by your API
        "Total_Qty": totalQty.toStringAsFixed(0),
        // Send ALL items as array with CORRECT KEY - use "items_details" as per your Django API
        "items_details": itemsData, // CHANGED FROM "Items" to "items_details"
      };

      print('📦 Request Body: ${json.encode(requestBody)}');

      // Make API call
      final response = await http
          .post(
            Uri.parse(apiUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: json.encode(requestBody),
          )
          .timeout(const Duration(seconds: 30));

      print('📡 Response Status: ${response.statusCode}');
      print('📡 Response Body: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final responseData = json.decode(response.body);
          print('📊 Parsed Response: ${json.encode(responseData)}');

          if (responseData['status'] == 'success') {
            final gatePassNo = responseData['GatePass_No'] ?? 'Generated';
            final itemsCount = responseData['items_count'] ?? itemsData.length;

            print(
                '✅ SUCCESS: Gate Pass $gatePassNo created with $itemsCount items!');

            // Trigger navigation callback if available - MOVED TO DONE BUTTON
            // widget.onGatePassCreated?.call();

            // Capture data before clearing
            final List<String> savedContainers =
                List<String>.from(_selectedContainers);

            // Update local state immediately after success
            if (savedContainers.isNotEmpty) {
              setState(() {
                for (var containerNo in savedContainers) {
                  // Add the created container to the exclusion list
                  _containersWithGatePass.add(containerNo);

                  // Remove the container from available list
                  containerList
                      .removeWhere((container) => container == containerNo);
                }

                // Clear the selected containers and data
                _selectedContainers = [];
                _selectedContainersData = {};
              });

              print(
                  '🗑️ Containers ${savedContainers.join(", ")} removed from available list. Balance: ${containerList.length}');
            }

            // Show success dialog
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _showGatePassSuccessDialog(
                gatePassNo.toString(),
                itemsData, // Pass all items data
                totalQty,
                null, // No single container data
                savedContainers.join(', '),
              );
            });

            // Show notification
            CompactTopRightNotifications.showSuccess(
              context: context,
              message: "Gate Pass $gatePassNo created with $itemsCount items!",
              onDismiss: () {},
            );
          } else {
            final errorMsg = responseData['message'] ??
                responseData['error'] ??
                responseData['error_details'] ??
                'Unknown error';

            print('❌ API Error: $errorMsg');

            CompactTopRightNotifications.showError(
              context: context,
              message: "Failed: $errorMsg",
              onDismiss: () {},
            );
          }
        } catch (e) {
          print('❌ JSON Parse Error: $e');
          CompactTopRightNotifications.showError(
            context: context,
            message: "Invalid server response format",
            onDismiss: () {},
          );
        }
      } else {
        print('❌ HTTP Error ${response.statusCode}');

        try {
          final errorData = json.decode(response.body);
          final errorMsg =
              errorData['message'] ?? errorData['error'] ?? 'Server error';
          CompactTopRightNotifications.showError(
            context: context,
            message: "Server Error: $errorMsg",
            onDismiss: () {},
          );
        } catch (e) {
          CompactTopRightNotifications.showError(
            context: context,
            message: "HTTP Error ${response.statusCode}: ${response.body}",
            onDismiss: () {},
          );
        }
      }
    } on TimeoutException catch (e) {
      print('⏱️ Timeout: $e');
      CompactTopRightNotifications.showError(
        context: context,
        message: "Request timeout. Please try again.",
        onDismiss: () {},
      );
    } on SocketException catch (e) {
      print('🌐 Network Error: $e');
      CompactTopRightNotifications.showError(
        context: context,
        message: "Network error. Check your connection.",
        onDismiss: () {},
      );
    } catch (e) {
      print('💥 Unexpected Error: $e');
      CompactTopRightNotifications.showError(
        context: context,
        message: "Unexpected error occurred",
        onDismiss: () {},
      );
    }
  }

  // Error snackbar method
  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                size: 16,
                color: Colors.red,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.red.withOpacity(0.2), width: 1),
        ),
        elevation: 8,
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showGatePassSuccessDialog(
    String passNo,
    List<Map<String, dynamic>> itemsData,
    double totalQty,
    Map<String, dynamic>? containerData,
    String? containerNoArg,
  ) {
    // Use local variables
    final arrivalDate = _arrivalDate;
    final arrivalTime = _arrivalTime;
    final exitDate = _exitDate;
    final exitTime = _exitTime;
    final containerNo = containerNoArg ?? _selectedContainers.join(', ');
    final truckNo = _truckNoController.text;
    final driverName = _driverNameController.text;
    final driverMobile = _driverMobileController.text;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: Container(
          width: 450, // Increased width for better display
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Success icon and title
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.check_circle,
                      size: 24,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gate Pass Created Successfully',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Total Items: ${itemsData.length} | Total Qty: ${totalQty.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Gate Pass Number
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: buttonColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: buttonColor.withOpacity(0.3), width: 1),
                ),
                child: Column(
                  children: [
                    Text(
                      'GATE PASS NO',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      passNo,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: buttonColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Items Summary Table
              if (itemsData.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                        ),
                        child: Text(
                          'ITEMS SUMMARY (${itemsData.length})',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(0),
                          child: Table(
                            columnWidths: const {
                              0: FlexColumnWidth(1.2),
                              1: FlexColumnWidth(2),
                              2: IntrinsicColumnWidth(),
                            },
                            children: [
                              // Header
                              TableRow(
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  border: Border(
                                    bottom:
                                        BorderSide(color: Colors.grey.shade200),
                                  ),
                                ),
                                children: [
                                  _buildItemTableHeader('Item Code'),
                                  _buildItemTableHeader('Description'),
                                  _buildItemTableHeader('Qty'),
                                ],
                              ),
                              // Rows
                              ...itemsData.map((item) => TableRow(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                            color: Colors.grey.shade100),
                                      ),
                                    ),
                                    children: [
                                      _buildItemTableCell(
                                          item['Item_Code']?.toString() ?? '--',
                                          isCode: true),
                                      _buildItemTableCell(
                                          item['Item_Decription']?.toString() ??
                                              '--'),
                                      _buildItemTableCell(
                                          item['PO_Qty']?.toString() ?? '0',
                                          isQty: true),
                                    ],
                                  )),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Details in compact format
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    _buildCompactDetailRow(
                      icon: Icons.inventory,
                      label: 'Container',
                      value: containerNo ?? '-',
                    ),
                    const SizedBox(height: 8),
                    _buildCompactDetailRow(
                      icon: Icons.local_shipping,
                      label: 'Truck No',
                      value: truckNo.isNotEmpty ? truckNo : '-',
                    ),
                    const SizedBox(height: 8),
                    _buildCompactDetailRow(
                      icon: Icons.person,
                      label: 'Driver',
                      value: driverName.isNotEmpty ? driverName : '-',
                    ),
                    const SizedBox(height: 8),
                    _buildCompactDetailRow(
                      icon: Icons.phone,
                      label: 'Driver Mobile',
                      value: driverMobile.isNotEmpty
                          ? driverMobile
                          : 'Not provided',
                    ),
                    const SizedBox(height: 8),
                    _buildCompactDetailRow(
                      icon: Icons.calendar_today,
                      label: 'Arrival',
                      value: arrivalDate != null && arrivalTime != null
                          ? '${DateFormat('dd/MM/yy').format(arrivalDate)} ${arrivalTime.format(context)}'
                          : '-',
                    ),
                    const SizedBox(height: 8),
                    _buildCompactDetailRow(
                      icon: Icons.exit_to_app,
                      label: 'Expected Exit',
                      value: exitDate != null && exitTime != null
                          ? '${DateFormat('dd/MM/yy').format(exitDate)} ${exitTime.format(context)}'
                          : '-',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        // Convert itemsData to ensure all values are strings
                        List<Map<String, dynamic>> printableItems =
                            itemsData.map((item) {
                          return {
                            "item_code": item['Item_Code']?.toString() ?? "",
                            "item_details":
                                item['Item_Decription']?.toString() ?? "",
                            "qty": (item['PO_Qty'] ?? 0)
                                .toString(), // Convert to string
                            "po_number": item['PO_Number']?.toString() ?? "",
                            "container_no": item['Container_No']?.toString() ?? "",
                            "no_of_products": (item['PO_Qty'] ?? 0).toString(),
                          };
                        }).toList();

                        Map<String, dynamic> dummyData = {
                          "gatepass_id": passNo.toString(),
                          "date":
                              DateFormat('yyyy-MM-dd').format(DateTime.now()),
                          "inbound_recevior_name":
                              shipmentDetails?['INITIATOR_NAME']?.toString() ??
                                  "",
                          "remarks": _remarksController.text.trim(),
                          "container_no": containerNo?.toString() ?? "-",
                          "supplier_No":
                              shipmentDetails?['SUPPLIER_NO']?.toString() ??
                                  "-",
                          "supplier_name":
                              shipmentDetails?['SUPPLIER_NAME']?.toString() ??
                                  "-",
                          "truck_no": truckNo,
                          "driver_name": driverName,
                          "driver_no": driverMobile,
                          "arrival_datetime": arrivalDate != null &&
                                  arrivalTime != null
                              ? '${DateFormat('yyyy-MM-dd').format(arrivalDate)} ${arrivalTime.format(context)}'
                              : '-',
                          "expected_exit_datetiem": exitDate != null &&
                                  exitTime != null
                              ? '${DateFormat('yyyy-MM-dd').format(exitDate)} ${exitTime.format(context)}'
                              : '-',
                          "itemtotalqty": totalQty.toStringAsFixed(0),
                          "items": printableItems, // Use the converted list
                        };

                        print('📊 Printing data: ${json.encode(dummyData)}');
                        printReport(dummyData);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        side: BorderSide(color: Colors.grey.shade400),
                      ),
                      icon: const Icon(Icons.print, size: 16),
                      label: const Text(
                        'PRINT',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _clearFormFields();
                        // Trigger navigation only when DONE is clicked
                        widget.onGatePassCreated?.call();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: buttonColor,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      icon:
                          const Icon(Icons.done, size: 16, color: Colors.white),
                      label: const Text(
                        'DONE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }

// Helper widget for compact detail row
  Widget _buildCompactDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 14,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

// Helper method for simple info rows (already exists in your code)
  Widget _buildSimpleInfoRow(String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 80,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildItemTableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }

  Widget _buildItemTableCell(String text,
      {bool isQty = false, bool isCode = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: (isQty || isCode) ? FontWeight.bold : FontWeight.normal,
          color: isQty
              ? Colors.orange.shade800
              : (isCode ? Colors.blue.shade800 : Colors.black87),
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

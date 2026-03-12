import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/GatePassView/LocationMappingDialog.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';

// ============================
// ITEM SELECTION SCREEN CLASS
// ============================
class ItemSelectionScreen extends StatefulWidget {
  final dynamic gatepassItem;
  final String containerNo;
  final Function(String containerNo, String step) updateContainerStatus;
  final bool isWeb;
  final List<dynamic> allItems;

  const ItemSelectionScreen({
    Key? key,
    required this.gatepassItem,
    required this.containerNo,
    required this.updateContainerStatus,
    required this.isWeb,
    required this.allItems,
  }) : super(key: key);

  @override
  State<ItemSelectionScreen> createState() => _ItemSelectionScreenState();
}

class _ItemSelectionScreenState extends State<ItemSelectionScreen> {
  // Track which items have been scanned
  Map<String, bool> scannedItems = {};
  Map<String, int> itemSavedCounts = {};
  Map<String, int> itemDamageCounts = {};

  @override
  void initState() {
    super.initState();
    // Initialize all items as not scanned
    for (var item in widget.allItems) {
      final itemCode = item['Item_Code']?.toString() ?? '';
      scannedItems[itemCode] = false;
      itemSavedCounts[itemCode] = 0;
      itemDamageCounts[itemCode] = 0;
    }

    // Fetch initial counts for all items
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchAllItemCounts();
    });
  }

  Future<void> _fetchAllItemCounts() async {
    final ipAddress = await getActiveInbound_IpAddress();
    final receivedUrl = '$ipAddress/get_received_qty/';
    final damageUrl = '$ipAddress/get_damage_qty/';

    for (var item in widget.allItems) {
      final itemCode = item['Item_Code']?.toString() ?? '';
      final poNumber = item['PO_Number']?.toString() ?? '';

      // 1. Fetch Received Qty
      try {
        final response = await http.post(
          Uri.parse(receivedUrl),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
            'Container_No': widget.containerNo,
            'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
            'Po_Number': poNumber,
            'Item_Code': itemCode,
          }),
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success') {
            final qty =
                int.tryParse(data['received_qty']?.toString() ?? '0') ?? 0;
            if (mounted) {
              setState(() {
                itemSavedCounts[itemCode] = qty;
              });
            }
          }
        }
      } catch (e) {
        print('Error fetching received count for $itemCode: $e');
      }

      // 2. Fetch Damaged Qty
      try {
        final response = await http.post(
          Uri.parse(damageUrl),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
            'Container_No': widget.containerNo,
            'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
            'Po_Number': poNumber,
            'Item_Code': itemCode,
          }),
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success') {
            final qty =
                int.tryParse(data['damage_qty']?.toString() ?? '0') ?? 0;
            if (mounted) {
              setState(() {
                itemDamageCounts[itemCode] = qty;
              });
            }
          }
        }
      } catch (e) {
        print('Error fetching damage count for $itemCode: $e');
      }
    }
  }

  void _markItemAsScanned(String itemCode) {
    setState(() {
      scannedItems[itemCode] = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Select Item to Scan',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Container Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Container Information',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Container No:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.containerNo,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GatePass No:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.gatepassItem['GatePass_No']?.toString() ??
                                  '',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Items:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.allItems.length} items',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Scanned:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${scannedItems.values.where((v) => v).length}/${widget.allItems.length}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.green,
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
            const SizedBox(height: 20),
            Row(
              children: [
                const Text(
                  'Select Item to Scan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle,
                          size: 12, color: Colors.green[700]),
                      const SizedBox(width: 4),
                      Text(
                        'Scanned: ${scannedItems.values.where((v) => v).length}',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.blue[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Tap on an item to start scanning',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: widget.allItems.length,
                itemBuilder: (context, index) {
                  final item = widget.allItems[index];
                  final itemCode = item['Item_Code']?.toString() ?? 'Unknown';
                  final itemDesc = item['Item_Description']?.toString() ??
                      item['Item_Decription']?.toString() ??
                      '';
                  final poQty = item['PO_Qty']?.toString() ?? '0';
                  final poNumber = item['PO_Number']?.toString() ?? '--';
                  final total = int.tryParse(poQty.replaceAll(',', '')) ?? 0;
                  final done = itemSavedCounts[itemCode] ?? 0;
                  final damaged = itemDamageCounts[itemCode] ?? 0;
                  final remaining = total - done - damaged;
                  final isCompleted = remaining <= 0;
                  final isScanned = scannedItems[itemCode] ?? false;

                  return GestureDetector(
                    onTap: isCompleted
                        ? () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Item fully scanned!'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          }
                        : () {
                            _navigateToScanPage(item, itemCode);
                          },
                    child: Opacity(
                      opacity: isCompleted ? 0.6 : 1.0,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? Colors.grey[100]
                              : (isScanned ? Colors.green[50] : Colors.white),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.1),
                              blurRadius: 3,
                              offset: const Offset(0, 1),
                            ),
                          ],
                          border: Border.all(
                            color: isCompleted
                                ? Colors.grey[300]!
                                : (isScanned
                                    ? Colors.green[300]!
                                    : Colors.blue[100]!),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            // Item Number with Status
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isCompleted
                                    ? Colors.grey[300]
                                    : (isScanned
                                        ? Colors.green[100]
                                        : Colors.blue[50]),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isCompleted
                                      ? Colors.grey[400]!
                                      : (isScanned
                                          ? Colors.green[300]!
                                          : Colors.blue[200]!),
                                  width: 1,
                                ),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isCompleted
                                            ? Colors.grey[600]
                                            : (isScanned
                                                ? Colors.green[800]
                                                : Colors.blue[700]),
                                      ),
                                    ),
                                    if (isCompleted || isScanned)
                                      Icon(
                                        Icons.check_circle,
                                        size: 10,
                                        color: isCompleted
                                            ? Colors.grey[600]
                                            : Colors.green[700],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Item Details
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        itemCode,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: isCompleted
                                              ? Colors.grey[700]
                                              : (isScanned
                                                  ? Colors.green[800]
                                                  : Colors.black),
                                        ),
                                      ),
                                      if (isCompleted) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.grey[300],
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Completed',
                                            style: TextStyle(
                                              fontSize: 8,
                                              color: Colors.grey[800],
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ] else if (isScanned) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.green[100],
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Scanned',
                                            style: TextStyle(
                                              fontSize: 8,
                                              color: Colors.green[800],
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    itemDesc,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isCompleted
                                          ? Colors.grey[500]
                                          : (isScanned
                                              ? Colors.green[700]
                                              : Colors.grey[600]),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.blue[50],
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'PO: $poNumber',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.blue[700],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: isScanned
                                              ? Colors.green[100]
                                              : Colors.green[50],
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Qty: $poQty${done > 0 || damaged > 0 ? ' | Rec: $done | Dmg: $damaged | Bal: $remaining' : ''}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: isScanned
                                                ? Colors.green[800]
                                                : Colors.green[700],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            // Arrow Icon
                            Icon(
                              Icons.arrow_forward_ios,
                              size: 16,
                              color: isCompleted
                                  ? Colors.transparent
                                  : (isScanned
                                      ? Colors.green[400]
                                      : Colors.grey[400]),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            // Completion Status
            if (scannedItems.values.where((v) => v).length ==
                widget.allItems.length)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green[300]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle,
                        size: 20, color: Colors.green[700]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'All items scanned! You can go back.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.green[800],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _navigateToScanPage(dynamic item, String itemCode) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ScanPage(
          gatepassItem: widget.gatepassItem,
          containerNo: widget.containerNo,
          updateContainerStatus: widget.updateContainerStatus,
          isWeb: widget.isWeb,
          itemDetails: item,
          allItems: widget.allItems,
          onItemScanned: (int savedCount) {
            // Callback when item is successfully scanned or updated
            setState(() {
              if (savedCount > 0) {
                _markItemAsScanned(itemCode);
                itemSavedCounts[itemCode] = savedCount;
              }
            });
          },
        ),
      ),
    );
  }
}

// ============================
// SCAN PAGE CLASS
// ============================
class ScanPage extends StatefulWidget {
  final dynamic gatepassItem;
  final String containerNo;
  final Function(String containerNo, String step) updateContainerStatus;
  final Map<String, dynamic> itemDetails;
  final bool isWeb;
  final List<dynamic> allItems;
  final Function(int savedCount)?
      onItemScanned; // Changed to accept saved count

  const ScanPage({
    Key? key,
    required this.gatepassItem,
    required this.containerNo,
    required this.updateContainerStatus,
    required this.isWeb,
    required this.itemDetails,
    required this.allItems,
    this.onItemScanned,
  }) : super(key: key);

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  MobileScannerController cameraController = MobileScannerController();
  bool isScanning = false;
  bool isProcessing = false;
  bool isValidating = false;
  String scannedResult = '';
  List<String> scannedItems = [];
  List<Map<String, String>> scannedProducts = [];
  int totalSavedCount = 0; // Track items already saved to DB
  int totalDamagedCount = 0; // Track items marked as damaged

  // Form controllers
  final TextEditingController productNoController = TextEditingController();
  final TextEditingController serialNoController = TextEditingController();

  // Focus nodes
  final FocusNode productNoFocus = FocusNode();
  final FocusNode serialNoFocus = FocusNode();

  // Current field being scanned
  String currentScanningField = 'product';

  // Track current scanned barcode for validation
  String? _scannedProductBarcode;
  bool _isProductCodeValidated = false;
  Timer? _validationTimer;

  // Additional variables for default item handling
  String? _serialStatus = 'N';
  bool _isDefaultBarcode = false;
  bool _isProcessingScan = false;
  DateTime? _lastScanTime;

  // Variables to prevent duplicate error messages
  String? _lastErrorMessage;
  String? _lastScannedBarcode;
  DateTime? _lastErrorTime;
  String? _lastProcessedBarcode;
  DateTime? _lastProcessedTime;

  // User details
  String? saveloginno;
  String? saveloginname;
  String? loginuserwarehouseid;
  String? loginuserwarehousename;

  // Item details from parent
  String poNumber = '';
  String itemCode = '';
  String itemDesc = '';
  String poQty = '';
  String prodPart = '';
  String bayanNo = '';
  String supplierNo = '';
  String supplierName = '';
  String inboundInitiatorNo = '';
  String inboundInitiatorName = '';
  String receiverNo = '';
  String receiverName = '';

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _extractItemDetails();
    _checkPermissions();

    // Set focus to product number field initially
    WidgetsBinding.instance.addPostFrameCallback((_) {
      productNoFocus.requestFocus();

      // Check if this is a default item
      _checkIfDefaultItem();
    });

    // Listen to text changes for validation
    productNoController.addListener(() {
      if (productNoController.text.isNotEmpty) {
        _onProductNoChanged(productNoController.text);
      }
    });

    // Fetch received quantity from server
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchReceivedQty();
    });
  }

  Future<void> _fetchReceivedQty() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final receivedUrl = '$ipAddress/get_received_qty/';
      final damageUrl = '$ipAddress/get_damage_qty/';

      // 1. Fetch Received Qty
      final receivedResponse = await http.post(
        Uri.parse(receivedUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
          'Container_No': widget.containerNo,
          'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
          'Po_Number': poNumber,
          'Item_Code': itemCode,
        }),
      );

      if (receivedResponse.statusCode == 200) {
        final data = json.decode(receivedResponse.body);
        if (data['status'] == 'success') {
          setState(() {
            totalSavedCount =
                int.tryParse(data['received_qty']?.toString() ?? '0') ?? 0;
          });
          print('✅ Fetched received qty: $totalSavedCount');
        }
      }

      // 2. Fetch Damaged Qty
      final damageResponse = await http.post(
        Uri.parse(damageUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
          'Container_No': widget.containerNo,
          'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
          'Po_Number': poNumber,
          'Item_Code': itemCode,
        }),
      );

      if (damageResponse.statusCode == 200) {
        final data = json.decode(damageResponse.body);
        if (data['status'] == 'success') {
          setState(() {
            totalDamagedCount =
                int.tryParse(data['damage_qty']?.toString() ?? '0') ?? 0;
          });
          print('✅ Fetched damaged qty: $totalDamagedCount');
        }
      }

      // Notify parent of the initial count (Received + Damaged effectively processed)
      // Note: The parent ItemSelectionScreen fetches these independently, but if we wanted to
      // sync back, we could. For now, we only pass savedCount as per interface.
      if (widget.onItemScanned != null) {
        widget.onItemScanned!(totalSavedCount);
      }
    } catch (e) {
      print('❌ Error fetching received/damaged qty: $e');
    }
  }

  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginno = prefs.getString('salesloginno') ?? '';
      saveloginname = prefs.getString('saveloginname') ??
          ''; // Fixed key to match reference
      loginuserwarehouseid = prefs.getString('saleslogiOrgid');
      loginuserwarehousename = prefs.getString('saleslogiOrgwarehousename');
    });
  }

  @override
  void dispose() {
    _validationTimer?.cancel();
    cameraController.dispose();
    productNoController.removeListener(
        () {}); // Remove listener but dummy callback is fine as it clears all
    productNoController.dispose();
    serialNoController.dispose();
    productNoFocus.dispose();
    serialNoFocus.dispose();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    if (!kIsWeb) {
      var cameraStatus = await Permission.camera.status;
      if (cameraStatus.isDenied) {
        cameraStatus = await Permission.camera.request();
        if (!cameraStatus.isGranted) {
          _showError('Camera permission is required for scanning');
          return;
        }
      }
    }
  }

  // Extract details for current item
  void _extractItemDetails() {
    setState(() {
      poNumber = widget.itemDetails['PO_Number']?.toString() ??
          widget.itemDetails['PO_NUMBER']?.toString() ??
          '--';

      itemCode = widget.itemDetails['Item_Code']?.toString() ??
          widget.itemDetails['ITEM_CODE']?.toString() ??
          '--';

      itemDesc = widget.itemDetails['Item_Description']?.toString() ??
          widget.itemDetails['ITEM_DESCRIPTION']?.toString() ??
          widget.itemDetails['Item_Decription']?.toString() ??
          '--';

      poQty = widget.itemDetails['PO_Qty']?.toString() ??
          widget.itemDetails['PO_QTY']?.toString() ??
          '0';

      prodPart = widget.itemDetails['Prod_Part']?.toString() ?? 'PRODUCT';
      bayanNo = widget.gatepassItem['Bayan_No']?.toString() ?? '';
      supplierNo = widget.gatepassItem['Supplier_No']?.toString() ?? '';
      supplierName = widget.gatepassItem['Supplier_Name']?.toString() ?? '';
      inboundInitiatorNo =
          widget.gatepassItem['Inound_Iniater_No']?.toString() ?? '';
      inboundInitiatorName =
          widget.gatepassItem['Inbound_Iniater_Name']?.toString() ?? '';
      receiverNo = widget.gatepassItem['Inound_Reciverd_No']?.toString() ?? '';
      receiverName =
          widget.gatepassItem['Inbound_Reciverd_Name']?.toString() ?? '';
    });
  }

  // Check if this item has default barcode
  Future<void> _checkIfDefaultItem() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/get-product-barcode/';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'ITEM_CODE': itemCode,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final storedBarcode = data['PRODUCT_BARCODE']?.toString();
          final serialStatus = data['SERIAL_STATUS']?.toString() ?? 'N';

          // Check if this is a default barcode
          bool isDefault = false;
          if (storedBarcode == null ||
              storedBarcode.trim().isEmpty ||
              storedBarcode == '00' ||
              storedBarcode == '0' ||
              storedBarcode == '000' ||
              storedBarcode == '0000' ||
              storedBarcode == '00000' ||
              storedBarcode.replaceAll('0', '').isEmpty) {
            // IF Serial Status is 'Y', then it is NOT default (must scan serials)
            if (serialStatus == 'Y') {
              isDefault = false;
              print(
                  'ℹ️ Default item check: Barcode is 00 but Serial Status is Y. Treating as regular item.');
            } else {
              isDefault = true;
            }
          }

          if (isDefault && mounted) {
            setState(() {
              _isDefaultBarcode = true;
              _isProductCodeValidated = true;
              _scannedProductBarcode = '00';
              productNoController.text = '00';
              serialNoController.text = 'null'; // explicit 'null' value
            });

            _showInfo(
                'This is a default item (barcode: 00). You can add multiple lines at once.');
          }
        }
      }
    } catch (e) {
      print('Error checking default item: $e');
    }
  }

  // ============= BARCODE VALIDATION FUNCTION =============
  Future<bool> _validateProductBarcode(
    String scannedBarcode, {
    bool isFromScanning = false,
  }) async {
    try {
      if (isFromScanning) {
        setState(() => isValidating = true);
      }

      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/get-product-barcode/';

      print('🔍 Validating barcode for item: $itemCode');
      print('📦 Barcode to validate: $scannedBarcode');

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'ITEM_CODE': itemCode,
        }),
      );

      print('📡 Response status: ${response.statusCode}');
      print('📄 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success') {
          final storedBarcode = data['PRODUCT_BARCODE']?.toString();
          final serialStatus = data['SERIAL_STATUS']?.toString() ?? 'N';

          // Check if this is a default barcode (00, 0, 0000, etc.)
          bool isDefaultBarcode = false;
          if (storedBarcode == null ||
              storedBarcode.trim().isEmpty ||
              storedBarcode == '00' ||
              storedBarcode == '0' ||
              storedBarcode == '000' ||
              storedBarcode == '0000' ||
              storedBarcode == '00000' ||
              storedBarcode.replaceAll('0', '').isEmpty) {
            // If serial status is Y, it's NOT a default item (requires serial)
            if (serialStatus == 'Y') {
              isDefaultBarcode = false;
              print(
                  'ℹ️  Product barcode is 00 but Serial Status is Y. Treating as regular item.');
            } else {
              isDefaultBarcode = true;
              print('ℹ️  Product barcode is default value ($storedBarcode).');
            }
          }

          // Store the barcode type info
          setState(() {
            _scannedProductBarcode = storedBarcode;
            _serialStatus = serialStatus;
            _isDefaultBarcode = isDefaultBarcode;
          });

          // For default barcodes, accept any scanned value
          if (isDefaultBarcode) {
            print('✅ Default barcode item - accepting any barcode');
            setState(() {
              _isProductCodeValidated = true;
            });

            // Auto-fill product number with "00" for default items
            if (isFromScanning && productNoController.text.isEmpty) {
              productNoController.text = '00';
            }

            // Auto-fill serial with "null" for Bulk Default Items (No Serial)
            if (serialStatus == 'N') {
              serialNoController.text = 'null';
            }

            // If Serial is REQUIRED ('Y'), we must trigger serial scanner
            if (serialStatus == 'Y') {
              if (isFromScanning) {
                _showSuccess('✅ Product validated: 00');
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _autoOpenSerialScanner();
                });
              }
            }

            // Clear error tracking since validation succeeded
            _lastErrorMessage = null;
            _lastScannedBarcode = null;

            return true;
          }

          // Normal validation for specific barcodes
          bool isValid = storedBarcode == scannedBarcode;

          if (isValid) {
            print('✅ Barcode is VALID');
            setState(() {
              _isProductCodeValidated = true;
            });

            if (isFromScanning) {
              _showSuccess('✅ Product validated: $scannedBarcode');

              // Auto-open serial scanner for non-default items
              if (!_isDefaultBarcode) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _autoOpenSerialScanner();
                });
              }
            }

            // Clear error tracking since validation succeeded
            _lastErrorMessage = null;
            _lastScannedBarcode = null;

            return true;
          } else {
            print('❌ Barcode is INVALID');
            print('Expected: $storedBarcode');
            print('Received: $scannedBarcode');

            if (isFromScanning) {
              // Always show error for explicit scans/submissions
              // We rely on _debouncedScan for camera throttling.
              // For manual entry (Enter key or Add button), user expects immediate feedback even if repeated.

              _showError('Invalid product code! Expected: $storedBarcode');
              _lastErrorMessage =
                  'Invalid product code! Expected: $storedBarcode';
              _lastScannedBarcode = scannedBarcode;
              _lastErrorTime = DateTime.now();
            }

            setState(() {
              _isProductCodeValidated = false;
            });
            return false;
          }
        } else {
          final errorMsg = data['message'] ?? 'Validation failed';
          print('❌ API Error: $errorMsg');

          if (isFromScanning) {
            // Prevent duplicate error messages
            if (_lastErrorMessage != errorMsg) {
              _showError('Validation failed: $errorMsg');
              _lastErrorMessage = errorMsg;
              _lastErrorTime = DateTime.now();
            }
          }

          setState(() {
            _isProductCodeValidated = false;
          });
          return false;
        }
      } else {
        print('❌ Server error: ${response.statusCode}');

        if (isFromScanning) {
          final errorMsg = 'Server error: ${response.statusCode}';
          if (_lastErrorMessage != errorMsg) {
            _showError(errorMsg);
            _lastErrorMessage = errorMsg;
            _lastErrorTime = DateTime.now();
          }
        }

        setState(() {
          _isProductCodeValidated = false;
        });
        return false;
      }
    } catch (e) {
      print('❌ Error validating product barcode: $e');

      if (isFromScanning) {
        final errorMsg = 'Connection error: ${e.toString()}';
        if (_lastErrorMessage != errorMsg) {
          _showError(errorMsg);
          _lastErrorMessage = errorMsg;
          _lastErrorTime = DateTime.now();
        }
      }

      setState(() {
        _isProductCodeValidated = false;
      });
      return false;
    } finally {
      if (isFromScanning) {
        setState(() => isValidating = false);
      }
    }
  }

  // Method to automatically open serial scanner
  void _autoOpenSerialScanner() {
    // On web, do not auto-open scanner dialog
    if (widget.isWeb) return;

    if (_isProductCodeValidated &&
        !_isDefaultBarcode &&
        serialNoController.text.isEmpty &&
        currentScanningField != 'serial') {
      print('🔄 Auto-opening serial scanner...');

      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          _showScannerDialog('serial');
        }
      });
    }
  }

  // Debounced scan function to prevent multiple rapid scans
  Future<void> _debouncedScan(String barcode) async {
    const debounceTime = Duration(milliseconds: 1000);

    final now = DateTime.now();

    if (_lastProcessedBarcode == barcode &&
        _lastProcessedTime != null &&
        now.difference(_lastProcessedTime!) < debounceTime) {
      print('🔁 Duplicate barcode detected within debounce time, ignoring');
      return;
    }

    _lastProcessedBarcode = barcode;
    _lastProcessedTime = now;

    await _handleScannedBarcode(barcode);
  }

  // Handle typing in product number field
  void _onProductNoChanged(String value) async {
    _validationTimer?.cancel();

    setState(() {
      _isProductCodeValidated = false;
    });

    if (value.length < 3 && value != '00') {
      return;
    }

    _validationTimer = Timer(const Duration(milliseconds: 800), () async {
      if (value.trim().isNotEmpty && mounted) {
        try {
          final isValid = await _validateProductBarcode(
            value.trim(),
            isFromScanning: true, // Show error on typing validation too
          );
          if (isValid && mounted) {
            setState(() {
              _isProductCodeValidated = true;
            });
            serialNoFocus.requestFocus();

            if (!_isDefaultBarcode) {
              _autoOpenSerialScanner();
            }
          }
        } catch (e) {
          print('Validation error: $e');
        }
      }
    });
  }

  void _showScannerDialog(String field) {
    // If on web, do not show scanner dialog, just ensure focus
    if (widget.isWeb) {
      if (field == 'product') {
        productNoFocus.requestFocus();
      } else {
        serialNoFocus.requestFocus();
      }
      return;
    }

    currentScanningField = field;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _buildScannerDialog(),
    ).then((_) {
      cameraController.stop();
      _isProcessingScan = false;

      if (productNoController.text.isEmpty &&
          currentScanningField == 'serial' &&
          mounted) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            _showScannerDialog('product');
          }
        });
      }
    });
  }

  Widget _buildScannerDialog() {
    final poQtyInt = int.tryParse(poQty.replaceAll(',', '')) ?? 0;
    final remaining = poQtyInt - (scannedProducts.length + totalSavedCount);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        height: 430,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Scan ${currentScanningField == 'product' ? 'Product Number' : 'Serial Number'}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Item: $itemCode',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    Text(
                      'Scanned: ${scannedProducts.length + totalSavedCount}/$poQty',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Position the barcode within the frame',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            if (remaining <= 0) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 14, color: Colors.orange[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'PO quantity reached. Continuing scan...',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.orange[800],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.green[400]!,
                    width: 2,
                  ),
                ),
                child: Stack(
                  children: [
                    MobileScanner(
                      controller: cameraController,
                      onDetect: (capture) {
                        final barcodes = capture.barcodes;
                        if (barcodes.isNotEmpty) {
                          final barcode = barcodes.first;
                          if (barcode.rawValue != null &&
                              barcode.rawValue!.trim().isNotEmpty) {
                            final barcodeValue = barcode.rawValue!.trim();
                            print('📱 Raw scan detected: $barcodeValue');
                            _debouncedScan(barcodeValue);
                          }
                        }
                      },
                      fit: BoxFit.cover,
                    ),

                    Center(
                      child: Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.green[400]!,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),

                    // Corner indicators
                    Positioned(
                      top: 40,
                      left: 40,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          border: Border(
                            top:
                                BorderSide(color: Colors.green[400]!, width: 3),
                            left:
                                BorderSide(color: Colors.green[400]!, width: 3),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 40,
                      right: 40,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          border: Border(
                            top:
                                BorderSide(color: Colors.green[400]!, width: 3),
                            right:
                                BorderSide(color: Colors.green[400]!, width: 3),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 40,
                      left: 40,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom:
                                BorderSide(color: Colors.green[400]!, width: 3),
                            left:
                                BorderSide(color: Colors.green[400]!, width: 3),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 40,
                      right: 40,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom:
                                BorderSide(color: Colors.green[400]!, width: 3),
                            right:
                                BorderSide(color: Colors.green[400]!, width: 3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      isScanning = !isScanning;
                      if (isScanning) {
                        cameraController.start();
                      } else {
                        cameraController.stop();
                      }
                    });
                  },
                  icon: Icon(
                    isScanning ? Icons.stop : Icons.play_arrow,
                    size: 20,
                  ),
                  label: Text(isScanning ? 'Stop' : 'Start'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isScanning ? Colors.red : Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey[300],
                    foregroundColor: Colors.grey[800],
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                  ),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleScannedBarcode(String barcode) async {
    final cleanBarcode = barcode.trim();

    if (cleanBarcode.isEmpty) {
      print('⚠️  Empty barcode scanned, ignoring');
      return;
    }

    print(
        '🎯 Handling scanned barcode: $cleanBarcode for field: $currentScanningField');

    if (currentScanningField == 'product') {
      _validationTimer?.cancel();

      if (_isProcessingScan) {
        print('⏳ Already processing a scan, skipping...');
        return;
      }

      _isProcessingScan = true;

      try {
        final isValid = await _validateProductBarcode(
          cleanBarcode,
          isFromScanning: true,
        );

        if (isValid) {
          print('✅ Product validation successful');

          if (_isDefaultBarcode && productNoController.text.isEmpty) {
            productNoController.text = '00';
          } else {
            productNoController.text = cleanBarcode;
          }

          if (mounted && ModalRoute.of(context)?.isCurrent != true) {
            Navigator.pop(context);
          }

          serialNoFocus.requestFocus();

          if (_isDefaultBarcode && _serialStatus == 'N') {
            // Ask for confirmation before bulk add
            _showBulkAddConfirmationDialog();
          } else {
            Future.delayed(const Duration(milliseconds: 800), () {
              if (mounted && (!_isDefaultBarcode || _serialStatus == 'Y')) {
                _showScannerDialog('serial');
              }
            });
          }
        } else {
          print('❌ Product validation failed');
        }
      } catch (e) {
        print('❌ Error during scan processing: $e');
      } finally {
        Future.delayed(const Duration(milliseconds: 1000), () {
          _isProcessingScan = false;
        });
      }
    } else if (currentScanningField == 'serial') {
      if (_isProcessingScan) {
        print('⏳ Already processing a scan, skipping...');
        return;
      }

      _isProcessingScan = true;

      try {
        serialNoController.text = cleanBarcode;

        if (mounted && ModalRoute.of(context)?.isCurrent != true) {
          Navigator.pop(context);
        }

        print('✅ Serial number scanned: $cleanBarcode');

        if (productNoController.text.isNotEmpty && _isProductCodeValidated) {
          Future.delayed(const Duration(milliseconds: 300), () {
            _addScannedProduct();
          });
        } else {
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted && productNoController.text.isEmpty) {
              _showScannerDialog('product');
            }
          });
        }
      } finally {
        Future.delayed(const Duration(milliseconds: 500), () {
          _isProcessingScan = false;
        });
      }
    }
  }

  void _showBulkAddConfirmationDialog() {
    final poQtyInt = int.tryParse(poQty.replaceAll(',', '')) ?? 0;
    final remaining = poQtyInt -
        (scannedProducts.length + totalSavedCount + totalDamagedCount);

    if (remaining <= 0) {
      _showError('PO Limit reached. Cannot add more items.');
      return;
    }

    final TextEditingController _qtyController =
        TextEditingController(text: remaining.toString());

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Default Items'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                'You can add multiple items at once.\nRemaining Qty: $remaining'),
            const SizedBox(height: 16),
            TextField(
              controller: _qtyController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Quantity to Add',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () {
                // Default behavior: Add just 1 (or cancel?)
                // User asked for "Add Complete Qty" message functionality.
                // Let's interpret "Cancel" as "Don't add anything" or "Add manually".
                // Let's sticking to "Cancel" closes dialog.
                Navigator.pop(context);
              },
              child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                // Add 1 item manually
                _continueAddingProduct(_scannedProductBarcode ?? '00', 'null');
              },
              child: const Text('Add 1')),
          ElevatedButton(
            onPressed: () {
              final qtyToAdd = int.tryParse(_qtyController.text) ?? 0;
              if (qtyToAdd > 0 && qtyToAdd <= remaining) {
                Navigator.pop(context);
                _addMultipleDefaultItems(qtyToAdd);
              } else if (qtyToAdd > remaining) {
                _showError(
                    'Cannot add more than remaining quantity ($remaining)');
              } else {
                _showError('Invalid quantity');
              }
            },
            child: const Text('Add Qty'),
          ),
        ],
      ),
    );
  }

  void _addDefaultItemsWithPoQty() {
    // Legacy/Unused method - keeping for reference or redirecting
    _showBulkAddConfirmationDialog();
  }

  void _addMultipleDefaultItems(int quantity) {
    if (quantity <= 0) {
      _showError('No items to add');
      return;
    }

    setState(() {
      for (int i = 0; i < quantity; i++) {
        final index = scannedProducts.length + 1;
        scannedProducts.add({
          'S.No': '$index',
          'Product No': '00',
          'Serial No': 'null',
        });

        scannedItems.add('00');
      }

      // Clear fields after bulk add
      productNoController.clear();
      serialNoController.clear();
      _isProductCodeValidated = false;
      _scannedProductBarcode = null;
    });

    _showSuccess('✅ Added $quantity default items (00)');
  }

  // Check if product exists in backend
  Future<bool> _checkBackendExistence(String productNo, String serialNo) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final uri = Uri.parse('$ipAddress/product_scan_check/');

      final request = http.Request('POST', uri);
      request.headers['Content-Type'] = 'application/json';
      request.body = json.encode({
        'DocNo': widget.gatepassItem['Doc_No']?.toString() ?? '',
        'ItemCode': itemCode,
        'ProductCode': productNo,
        'SerialNo': serialNo,
      });

      print('🔍 Checking existence via POST (with body): $uri');

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      print(
          '📡 Existence Check Response: ${response.statusCode} - ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['Result'] == 'EXISTS';
      }
      return false;
    } catch (e) {
      print('❌ Error checking existence: $e');
      return false;
    }
  }

  void _addScannedProduct() async {
    final productNo = productNoController.text.trim();
    final serialNo = serialNoController.text.trim();

    if (productNo.isEmpty) {
      _showError('Please scan product number first');
      return;
    }

    // Intercept Manual Add for Default Items
    if (_isDefaultBarcode && _serialStatus == 'N') {
      _showBulkAddConfirmationDialog();
      return;
    }

    if (!_isProductCodeValidated) {
      // Try to validate now
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (c) => const Center(child: CircularProgressIndicator()));

      _validateProductBarcode(productNo, isFromScanning: true)
          .then((isValid) async {
        Navigator.pop(context); // Close loading
        if (isValid) {
          setState(() {
            _isProductCodeValidated = true;
          });

          await _processAddProduct(productNo, serialNo);
        }
      });
      return;
    }

    await _processAddProduct(productNo, serialNo);
  }

  Future<void> _processAddProduct(String productNo, String serialNo) async {
    // Determine final serial for check
    String finalSerialNo = serialNo;
    if (_isDefaultBarcode && _serialStatus == 'N' && serialNo.isEmpty) {
      finalSerialNo = 'null';
    } else if (serialNo.isEmpty) {
      _showError('Please scan serial number');
      return;
    }

    // Check backend existence if it's a specific serial (not null)
    if (finalSerialNo != 'null') {
      // 1. Check LOCAL list for duplicates first
      bool isLocallyDuplicate = scannedProducts
          .any((item) => (item['Serial No']?.trim() ?? '') == finalSerialNo);

      if (isLocallyDuplicate) {
        _showError(
            'Duplicate: Serial $finalSerialNo already scanned in this session!');
        serialNoController.clear();
        serialNoFocus.requestFocus();
        return;
      }

      // 2. Check BACKEND existence
      setState(() => isProcessing = true);

      bool exists = await _checkBackendExistence(productNo, finalSerialNo);

      setState(() => isProcessing = false);

      if (exists) {
        _showError(
            'Duplicate: Serial $finalSerialNo already exists in system!');
        // Clear serial field to allow correction
        serialNoController.clear();
        serialNoFocus.requestFocus();
        return;
      }
    }

    _continueAddingProduct(productNo, serialNo);
  }

  void _continueAddingProduct(String productNo, String serialNo) {
    String finalSerialNo = serialNo;
    if (_isDefaultBarcode && _serialStatus == 'N' && serialNo.isEmpty) {
      finalSerialNo = 'null';
    } else if (serialNo.isEmpty) {
      // Logic: If it's NOT a "No-Serial Default Item", we MUST have a serial.
      // This covers:
      // 1. Normal Items
      // 2. Default Items where Serial Status is 'Y'
      _showError('Please scan serial number');
      return;
    }

    bool serialAlreadyScanned = scannedProducts.any((product) =>
        product['Serial No'] == finalSerialNo && finalSerialNo != 'null');

    if (serialAlreadyScanned) {
      _showError('Serial number "$finalSerialNo" already scanned!');
      return;
    }

    final poQtyInt = int.tryParse(poQty.replaceAll(',', '')) ?? 0;
    if (scannedProducts.length + totalSavedCount + totalDamagedCount >=
        poQtyInt) {
      _showError('PO limit ($poQtyInt) reached! Cannot add more items.');
      return;
    }

    setState(() {
      scannedProducts.add({
        'S.No': '${scannedProducts.length + 1}',
        'Product No': productNo,
        'Serial No': finalSerialNo,
      });

      scannedItems.add(productNo);

      // Clear fields
      productNoController.clear();
      serialNoController.clear();

      if (!_isDefaultBarcode) {
        _isProductCodeValidated = false;
        _scannedProductBarcode = null;
      }

      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _showScannerDialog('product');
        }
      });
    });

    _showSuccess('Product added to list. Scanning next item...');

    if (scannedProducts.length + totalSavedCount + totalDamagedCount >=
        poQtyInt) {
      _showInfo(
          '✅ PO quantity reached. You can continue scanning additional items.');
    }
  }

  void _saveScanningData() {
    if (scannedProducts.isEmpty) {
      _showError('No products scanned yet');
      return;
    }

    _showLocationMappingDialog();
  }

  void _showLocationMappingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LocationMappingDialog(
        // Show 3 + 1 format (Previous + New)
        previouslySavedQty: totalSavedCount,
        totalScannedQty: scannedProducts.length,
        itemCode: itemCode,
        allowedWarehouseName:
            loginuserwarehousename, // Enable only current warehouse
        onConfirm: (allocations) async {
          // CALL BOTH FUNCTIONS
          // 1. Stock Insert
          bool stockSaved =
              await insertWhrStock(locationAllocations: allocations);
          // 2. Product Scanning Insert (Only if stock saved or always? Assuming sequence.)
          if (stockSaved) {
            await saveProductScanningDetails(locationAllocations: allocations);
          }
        },
      ),
    );
  }

  // RESTORED ORIGINAL FUNCTION
  Future<void> saveProductScanningDetails(
      {List<Map<String, dynamic>>? locationAllocations}) async {
    setState(() {
      isProcessing = true;
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/inbound_product_scanning_insert/';

      // Prepare Item Details
      List<Map<String, dynamic>> itemDetails = [];

      for (var product in scannedProducts) {
        String pNo = product['Product No'] ?? "";
        String sNo = product['Serial No'] ?? "";

        if (sNo.toLowerCase() == 'null') sNo = '';

        itemDetails.add({
          "ProductNo": pNo,
          "SerailNo": sNo,
        });
      }

      final now = DateTime.now();
      final formattedDate = DateFormat('yyyy-MM-dd').format(now);

      final body = {
        "Doc_No": widget.gatepassItem['Doc_No']?.toString() ?? '',
        "Container_No": widget.containerNo,
        "GatePass_No": widget.gatepassItem['GatePass_No']?.toString() ?? '',
        "Date": formattedDate,
        "Po_Number": poNumber,
        "Bayan_No": bayanNo,
        "Item_Code": itemCode,
        "ItemDesc": itemDesc,
        "PO_QTY": int.tryParse(poQty.replaceAll(',', '')) ?? 0,
        "Prod_Part": prodPart,
        "Supplier_No": supplierNo,
        "Supplier_Name": supplierName,
        "Inbound_Initiator_No": inboundInitiatorNo,
        "Inbound_Initiator_Name": inboundInitiatorName,
        "Receiver_No": receiverNo,
        "Recevicer_Name": receiverName,
        "Gate_Pass_Generated_ByNo": saveloginno ?? '',
        "Gate_Pass_Generated_ByName": saveloginname ?? '',
        "Po_Scanned_Qty": scannedProducts.length,
        "Status": "Scanned",
        "Created_By": saveloginname ?? '',
        "Item_Details": itemDetails,
        if (locationAllocations != null)
          "Location_Details": locationAllocations,
      };

      print('📦 Save Payload: ${jsonEncode(body)}');

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(body),
      );

      print('📡 Save Response: ${response.statusCode} - ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        final result = jsonDecode(response.body);

        if (result['status'] == 'success') {
          _showSuccess('Saved successfully! ${result['message']}');

          setState(() {
            totalSavedCount += scannedProducts.length;
            scannedProducts.clear();
            scannedItems.clear();
          });

          if (widget.onItemScanned != null)
            widget.onItemScanned!(totalSavedCount);

          await Future.delayed(const Duration(seconds: 1));

          final poQtyInt = int.tryParse(poQty.replaceAll(',', '')) ?? 0;
          final remaining = poQtyInt - (totalSavedCount + totalDamagedCount);

          if (mounted) Navigator.pop(context);
        } else {
          _showError("Save failed: ${result['message']}");
        }
      } else {
        _showError("Server error: ${response.statusCode}");
      }
    } catch (e) {
      if (mounted) _showError("Error: $e");
    } finally {
      setState(() {
        isProcessing = false;
      });
    }
  }

  // NEW FUNCTION REQUESTED
  Future<bool> insertWhrStock(
      {List<Map<String, dynamic>>? locationAllocations}) async {
    setState(() {
      isProcessing = true;
    });

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      // Ensure the path matches the user's working endpoint (including /Location_Mapping/ if that was correct)
      final url = Uri.parse("$ipAddress/Inbound_wise_insert_whr_stock_serial/");

      List<Map<String, dynamic>> tableDetails = [];
      int currentSerialIndex = 0;

      if (locationAllocations != null) {
        for (var allocation in locationAllocations) {
          int qty = allocation['quantity'];
          List<String> serials = [];
          String productNoForThisBatch = "";

          for (int i = 0; i < qty; i++) {
            if (currentSerialIndex < scannedProducts.length) {
              final product = scannedProducts[currentSerialIndex];
              String sNo = product['Serial No'] ?? "";

              // Capture product number from the actual scanned item
              if (productNoForThisBatch.isEmpty) {
                productNoForThisBatch = product['Product No'] ?? "";
              }

              if (sNo.toLowerCase() == 'null') sNo = '';
              if (sNo.isNotEmpty) serials.add(sNo);
              currentSerialIndex++;
            }
          }

          // Fallback if loop didn't run or found nothing (shouldn't happen if logic holds)
          if (productNoForThisBatch.isEmpty) {
            productNoForThisBatch = _scannedProductBarcode ?? "";
          }

          tableDetails.add({
            "Location_Code": allocation['locationCode'] ?? "",
            "productCode": productNoForThisBatch,
            "itemCode": itemCode,
            "itemDetails": itemDesc,
            "Item_meas": allocation['itemMeasurement'] ?? 0,
            "product_Type": "PRODUCT",
            "Franchise": allocation['franchise'] ?? "",
            "Item_class": allocation['itemClass'] ?? "",
            "Sub_Class": allocation['subClass'] ?? "",
            "quantity": qty,
            "tot_item_meas": 0,
            "Serial_no_list": serials
          });
        }
      } else {
        // Fallback or generic handling
        List<String> allSerials = [];
        String productNo = "";

        for (var p in scannedProducts) {
          String sNo = p['Serial No'] ?? "";
          if (productNo.isEmpty) productNo = p['Product No'] ?? "";

          if (sNo.toLowerCase() == 'null') sNo = '';
          if (sNo.isNotEmpty) allSerials.add(sNo);
        }

        if (productNo.isEmpty) productNo = _scannedProductBarcode ?? "";

        tableDetails.add({
          "Location_Code": "",
          "productCode": productNo,
          "itemCode": itemCode,
          "itemDetails": itemDesc,
          "Item_meas": 0,
          "product_Type": "PRODUCT",
          "Franchise": "",
          "Item_class": "",
          "Sub_Class": "",
          "quantity": scannedProducts.length,
          "tot_item_meas": 0,
          "Serial_no_list": allSerials
        });
      }

      final body = {
        "Warehouse_Name": loginuserwarehousename ?? "",
        "Org_ID": int.tryParse(loginuserwarehouseid ?? "0") ?? 0,
        "WHR_SuperUserNo": saveloginno ?? "",
        "WHR_Super_User_Name": saveloginname ?? "",
        "Location_Barcode": locationAllocations?.isNotEmpty == true
            ? locationAllocations![0]['locationBarcode']
            : "",
        "Location_Measurement": locationAllocations?.isNotEmpty == true
            ? locationAllocations![0]['locationMeasurement']
            : 0,
        "Creation_Date":
            DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
        "Created_By": saveloginname ?? "",
        "Table_Details": tableDetails
      };

      print("📦 WHR Stock Insert Payload: ${jsonEncode(body)}");

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      print('📡 Save Response: ${response.statusCode} - ${response.body}');

      if (response.statusCode == 200) {
        final result = jsonDecode(response.body);

        if (result["Uniq_Id"] != null) {
          stockManagementId = result["Uniq_Id"].toString();
          // Dont show success or clear state here, let the next function do it
          return true;
        } else {
          final msg =
              result['message']?.toString() ?? 'Missing Uniq_Id in response';
          _showError("Save failed: $msg");
          return false;
        }
      } else {
        _showError("Server error: ${response.statusCode}");
        return false;
      }
    } catch (e) {
      print('❌ Exception saving data: $e');
      if (mounted) _showError("Error: $e");
      return false;
    } finally {
      // Do not set isProcessing false here if we want to chain next op seamlessly,
      // but safe to set false as next op sets it true again immediately.
      // Actually best to leave it true? No, finally block runs.
      // Let's set it false to be safe, next op will set true.
      setState(() {
        isProcessing = false;
      });
    }
  }

  /* REMOVED STRAY BRACE */

  String stockManagementId = "";

  num _safeNum(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value;
    return num.tryParse(
            value.toString().replaceAll(RegExp(r"[^0-9.\-]"), "")) ??
        0;
  }

  int _safeInt(dynamic value) {
    return _safeNum(value).toInt();
  }

  double _safeDouble(dynamic value) {
    return _safeNum(value).toDouble();
  }

  void _clearScannedItems() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Scanned Items?'),
        content:
            const Text('This will remove all scanned items from the list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                scannedItems.clear();
                scannedProducts.clear();
                totalSavedCount = 0;
                productNoController.clear();
                serialNoController.clear();
                _scannedProductBarcode = null;
                _isProductCodeValidated = false;
                _isDefaultBarcode = false;
                _lastErrorMessage = null;
                _lastScannedBarcode = null;
                _lastErrorTime = null;
              });
              _showSuccess('Scanned items cleared');

              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted) {
                  _showScannerDialog('product');
                }
              });
            },
            child: const Text(
              'Clear',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _removeScannedItem(int index) {
    if (index < 0 || index >= scannedProducts.length) return;

    setState(() {
      scannedProducts.removeAt(index);
      if (index < scannedItems.length) {
        scannedItems.removeAt(index);
      }

      // Update S.No for all items to keep them sequential
      for (int i = 0; i < scannedProducts.length; i++) {
        scannedProducts[i]['S.No'] = '${i + 1}';
      }
    });
    _showSuccess('Item removed from list');
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showWarning(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFFF59E0B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showInfo(String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF3B82F6),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildInputFieldWithScan({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hintText,
    required String scanFieldType,
    bool showValidationIcon = false,
  }) {
    return Container(
      height: 45,
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: focusNode.hasFocus ? Colors.blue : Colors.grey[300]!,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[500],
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  suffixIcon: showValidationIcon && controller.text.isNotEmpty
                      ? isValidating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : _isProductCodeValidated &&
                                  controller.text.isNotEmpty
                              ? Icon(
                                  Icons.check_circle,
                                  size: 16,
                                  color: Colors.green,
                                )
                              : controller.text.isNotEmpty
                                  ? Icon(
                                      Icons.error_outline,
                                      size: 16,
                                      color: Colors.orange,
                                    )
                                  : null
                      : null,
                ),
                onChanged:
                    scanFieldType == 'product' ? _onProductNoChanged : null,
                onSubmitted: (value) async {
                  if (scanFieldType == 'product' && value.trim().isNotEmpty) {
                    // Force validation with error display enabled
                    final isValid = await _validateProductBarcode(value.trim(),
                        isFromScanning: true // Treat as scan to show errors
                        );

                    if (isValid) {
                      _isProductCodeValidated = true;
                      serialNoFocus.requestFocus();
                      if (!_isDefaultBarcode && !widget.isWeb) {
                        // Respect web setting
                        _autoOpenSerialScanner();
                      }
                    } else {
                      // Validation failed, error is shown by _validateProductBarcode
                      productNoFocus.requestFocus();
                    }
                  } else if (scanFieldType == 'serial' &&
                      value.trim().isNotEmpty) {
                    // Handle serial submit if needed, or just let them press 'Add'
                    _addScannedProduct();
                  }
                },
              ),
            ),
          ),
          Container(
            width: 40,
            height: 45,
            decoration: BoxDecoration(
              color: Colors.blue[50],
              border: Border(
                left: BorderSide(color: Colors.grey[300]!),
              ),
            ),
            child: IconButton(
              onPressed: () => _showScannerDialog(scanFieldType),
              icon: Icon(
                Icons.qr_code_scanner,
                size: 18,
                color: Colors.blue[700],
              ),
              padding: EdgeInsets.zero,
              tooltip: 'Scan $label',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return SizedBox(
      height: 45,
      child: ElevatedButton.icon(
        onPressed: _isProductCodeValidated
            ? () {
                if (_isDefaultBarcode && _serialStatus == 'N') {
                  _addDefaultItemsWithPoQty();
                } else {
                  _addScannedProduct();
                }
              }
            : null,
        icon: (_isDefaultBarcode && _serialStatus == 'N')
            ? const Icon(Icons.add_box, size: 18)
            : const Icon(Icons.add, size: 18),
        label: (_isDefaultBarcode && _serialStatus == 'N')
            ? const Text('Add PO Quantity')
            : const Text('Add to List'),
        style: ElevatedButton.styleFrom(
          backgroundColor: (_isDefaultBarcode && _serialStatus == 'N')
              ? Colors.orange[700]
              : Colors.green[700],
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          elevation: 2,
        ),
      ),
    );
  }

  Widget _buildProductScanTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Table Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
                topRight: Radius.circular(8),
              ),
            ),
            child: Row(
              children: const [
                Expanded(
                  flex: 1,
                  child: Text('S.No',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
                Expanded(
                  flex: 3,
                  child: Text('Product No',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
                Expanded(
                  flex: 3,
                  child: Text('Serial No',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                ),
                Expanded(
                  flex: 1,
                  child: Text('Action',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
          // Scrollable List
          widget.isWeb
              ? Expanded(
                  child: _buildScannedListView(),
                )
              : SizedBox(
                  height: 300, // Fixed height for mobile scrollable view
                  child: _buildScannedListView(),
                ),
        ],
      ),
    );
  }

  Widget _buildScannedListView() {
    // Pre-calculate counts hash map for O(1) lookup
    final productCounts = <String, int>{};
    for (var p in scannedProducts) {
      final pNo = p['Product No'] ?? '';
      productCounts[pNo] = (productCounts[pNo] ?? 0) + 1;
    }

    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: scannedProducts.length,
      itemBuilder: (context, index) {
        final product = scannedProducts[index];
        final productCount = productCounts[product['Product No'] ?? ''] ?? 0;
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Colors.grey[300]!),
            ),
            color: productCount > 1 ? Colors.yellow[50] : Colors.white,
          ),
          child: Row(
            children: [
              Expanded(
                flex: 1,
                child: Text(product['S.No'] ?? ''),
              ),
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    Flexible(
                        child: Text(product['Product No'] ??
                            '')), // Flexible to avoid overflow
                    if (productCount > 1)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.orange[100],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'x$productCount',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.orange[800],
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(product['Serial No'] ?? ''),
              ),
              Expanded(
                flex: 1,
                child: Center(
                  child: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red, size: 18),
                    onPressed: () => _removeScannedItem(index),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Remove item',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScanSummary() {
    final poQtyInt = int.tryParse(poQty.replaceAll(',', '')) ?? 0;
    final totalScanned = scannedProducts.length + totalSavedCount;
    final remaining = poQtyInt - (totalScanned + totalDamagedCount);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSummaryItem('PO Qty', '$poQtyInt', Colors.blue),
            Column(
              children: [
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    children: [
                      TextSpan(
                        text: '$totalSavedCount',
                        style: const TextStyle(color: Colors.red),
                      ),
                      const TextSpan(
                        text: ' + ',
                        style: TextStyle(color: Colors.black87),
                      ),
                      TextSpan(
                        text: '${scannedProducts.length}',
                        style: const TextStyle(color: Colors.green),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Scanned',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            _buildSummaryItem('Damaged', '$totalDamagedCount', Colors.orange),
            _buildSummaryItem(
              'Balance',
              '$remaining',
              remaining > 0 ? Colors.purple : Colors.red,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isWeb) {
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 900) {
            return _buildWebLayout();
          } else {
            return _buildMobileLayout();
          }
        },
      );
    }
    return _buildMobileLayout();
  }

  Widget _buildWebLayout() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildWebHeader(),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Panel: Item Details & Input (40%)
                Container(
                  width: MediaQuery.of(context).size.width * 0.4,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      right: BorderSide(color: Colors.grey[200]!),
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildCurrentItemCard(),
                        const SizedBox(height: 24),
                        _buildPOInfoCard(),
                        const SizedBox(height: 32),
                        const Text(
                          'Scan Product',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildWebInputField(
                          controller: productNoController,
                          label: 'Product Number',
                          hint: 'Scan or type product number',
                          icon: Icons.qr_code,
                          focusNode: productNoFocus,
                          onScan: () => _showScannerDialog('product'),
                          showValidation: true,
                        ),
                        if (_isDefaultBarcode)
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7ED),
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: const Color(0xFFFED7AA)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline,
                                    size: 20, color: Color(0xFFEA580C)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Default item detected. You can add multiple items.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFFC2410C),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 24),
                        _buildWebInputField(
                          controller: serialNoController,
                          label: 'Serial Number',
                          hint: 'Scan serial number',
                          icon: Icons.pin,
                          focusNode: serialNoFocus,
                          onScan: () => _showScannerDialog('serial'),
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _isProductCodeValidated
                                ? () {
                                    if (_isDefaultBarcode &&
                                        _serialStatus == 'N') {
                                      _addDefaultItemsWithPoQty();
                                    } else {
                                      _addScannedProduct();
                                    }
                                  }
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                            label: Text(
                                (_isDefaultBarcode && _serialStatus == 'N')
                                    ? 'Add PO Quantity'
                                    : 'Add to List'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  (_isDefaultBarcode && _serialStatus == 'N')
                                      ? Colors.orange[700]
                                      : const Color(0xFF3B82F6),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Right Panel: Scanned List (60%)
                Expanded(
                  child: Container(
                    color: const Color(0xFFF8FAFC),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Scanned Items',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${scannedProducts.length + totalSavedCount} Items',
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[200]!),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.02),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: _buildProductScanTable(),
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildScanSummary(),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _clearScannedItems,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Clear All'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                side: const BorderSide(color: Colors.red),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24, vertical: 16),
                              ),
                            ),
                            const SizedBox(width: 16),
                            ElevatedButton.icon(
                              onPressed:
                                  isProcessing ? null : _saveScanningData,
                              icon: isProcessing
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save),
                              label: Text(
                                  isProcessing ? 'Saving...' : 'Save & Finish'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 32, vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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

  Widget _buildWebHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios, size: 20),
            onPressed: () => Navigator.pop(context),
            color: Colors.grey[700],
          ),
          const SizedBox(width: 16),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Scan Products',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                'Container: ${widget.containerNo}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWebInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required FocusNode focusNode,
    required VoidCallback onScan,
    bool showValidation = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(icon, color: Colors.grey[400]),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: InputDecoration(
                    hintText: hint,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              if (showValidation && _isProductCodeValidated)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Icon(Icons.check_circle, color: Colors.green[500]),
                ),
              IconButton(
                onPressed: onScan,
                icon: const Icon(Icons.qr_code_scanner),
                color: Colors.blue[600],
                tooltip: 'Scan Code',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentItemCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF), // Blue 50
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)), // Blue 200
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.inventory_2_outlined, color: Colors.blue),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  itemCode,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E3A8A), // Blue 900
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  itemDesc,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF1E40AF), // Blue 800
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPOInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildInfoItem('PO Number', poNumber),
              ),
              Container(width: 1, height: 40, color: Colors.grey[200]),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: _buildInfoItem('PO Quantity', poQty),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Scan Products',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Current Item Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(color: Colors.blue[100]!, width: 1),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.blue[200]!, width: 1),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.inventory_2,
                          size: 20,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Scanning Item: $itemCode',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            itemDesc,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // PO Information
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PO Information',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PO No:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                poNumber,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PO Qty:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                poQty,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Container No:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.containerNo,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Part Type:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                prodPart,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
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
              const SizedBox(height: 16),

              // Input Fields
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Product Number *',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildInputFieldWithScan(
                        label: '',
                        controller: productNoController,
                        focusNode: productNoFocus,
                        hintText: 'Scan or type product number',
                        scanFieldType: 'product',
                        showValidationIcon: true,
                      ),
                      const SizedBox(height: 4),
                      if (_isDefaultBarcode)
                        Container(
                          padding: const EdgeInsets.all(8),
                          margin: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.orange[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline,
                                  size: 14, color: Colors.orange[700]),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Default item detected. Click "Add PO Quantity" to add all items at once.',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.orange[800],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 4),
                      if (productNoController.text.isNotEmpty)
                        Row(
                          children: [
                            if (isValidating)
                              const Row(
                                children: [
                                  SizedBox(width: 8),
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Validating...',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.blue,
                                    ),
                                  ),
                                ],
                              )
                            else if (_isProductCodeValidated &&
                                productNoController.text.isNotEmpty)
                              Row(
                                children: [
                                  const SizedBox(width: 8),
                                  Icon(Icons.check_circle,
                                      size: 12, color: Colors.green),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Validated',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.green,
                                    ),
                                  ),
                                  if (_serialStatus == 'Y')
                                    const Text(
                                      ' • Serial required',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.orange,
                                      ),
                                    ),
                                ],
                              )
                            else if (productNoController.text.length >= 3 &&
                                !_isProductCodeValidated)
                              Row(
                                children: [
                                  const SizedBox(width: 8),
                                  Icon(Icons.info_outline,
                                      size: 12, color: Colors.orange),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Product does not match. scan again or choose different product.',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.orange,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Serial Number *',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildInputFieldWithScan(
                        label: '',
                        controller: serialNoController,
                        focusNode: serialNoFocus,
                        hintText: 'Scan serial number',
                        scanFieldType: 'serial',
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Add Button
              Center(
                child: _buildAddButton(),
              ),
              const SizedBox(height: 20),

              // Product Scan Table
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Product Scan',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              _buildProductScanTable(),
              const SizedBox(height: 16),

              // Scan Summary
              _buildScanSummary(),
              const SizedBox(height: 16),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 45,
                      child: ElevatedButton.icon(
                        onPressed: _clearScannedItems,
                        icon: const Icon(Icons.clear_all, size: 18),
                        label: const Text('Clear All'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[200],
                          foregroundColor: Colors.grey[800],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 45,
                      child: ElevatedButton.icon(
                        onPressed: isProcessing ? null : _saveScanningData,
                        icon: const Icon(Icons.save, size: 18),
                        label: isProcessing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Save',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

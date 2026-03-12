import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class ProductDamagePage extends StatefulWidget {
  final dynamic gatepassItem;
  final String containerNo;
  final Function(String containerNo, String step) updateContainerStatus;
  final bool isWeb;
  final List<dynamic> allItems; // ADD THIS

  const ProductDamagePage({
    Key? key,
    required this.gatepassItem,
    required this.containerNo,
    required this.updateContainerStatus,
    required this.isWeb,
    required this.allItems,
    this.initialItemCode,
  }) : super(key: key);

  final String? initialItemCode;

  @override
  State<ProductDamagePage> createState() => _ProductDamagePageState();
}

class _ProductDamagePageState extends State<ProductDamagePage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Damage types with colors
  final List<DamageType> damageTypes = [
    DamageType('Low', const Color(0xFF10B981), Icons.check_circle),
    DamageType('Medium', const Color(0xFFF59E0B), Icons.warning_amber),
    DamageType('High', const Color(0xFFEF4444), Icons.error),
    DamageType('Full Damage', const Color(0xFFDC2626), Icons.dangerous),
    DamageType('Need Insurance', const Color(0xFF8B5CF6), Icons.security),
    DamageType('Scratched', const Color(0xFFF97316), Icons.scatter_plot),
    DamageType('Broken', const Color(0xFF7C3AED), Icons.broken_image),
    DamageType('Water Damage', const Color(0xFF0EA5E9), Icons.water_drop),
    DamageType('Missing Parts', const Color(0xFF64748B), Icons.inventory_2),
  ];

  // Form controllers
  final TextEditingController serialNoController = TextEditingController();
  final TextEditingController remarksController = TextEditingController();
  final TextEditingController productCodeController = TextEditingController();

  // Focus nodes
  final FocusNode productCodeFocusNode = FocusNode();
  final FocusNode serialNoFocusNode = FocusNode();

  // Scanning related states
  MobileScannerController cameraController = MobileScannerController();
  bool isScanning = false;
  bool isProcessing = false;
  bool isValidating = false;
  String currentScanningField = 'product';
  DamageType? selectedDamageType;

  // Track selected item and its damage entries
  ItemDetail? selectedItem;
  List<ItemDetail> itemDetails = [];
  Map<String, List<DamageItem>> itemDamageMap = {};
  Map<int, List<Uint8List>> damageItemImages = {};
  bool isLoading = false;
  bool isSaving = false;

  // Product validation states (same as ScanPage)
  String? _scannedProductBarcode;
  bool _isProductCodeValidated = false;
  Timer? _validationTimer;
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
  String? saveloginname;
  String? saveloginno;
  late bool _isMobile;

  // Tab controller for mobile
  // Tab controller removed

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadUserData();
    _initializeItemDetails();
    _fetchDamageQuantities(); // Fetch live data
    _fetchReceivedQuantities(); // Fetch received data
    _checkPermissions();

    // Listen to text changes for manual entry
    productCodeController.addListener(() {
      if (productCodeController.text.isNotEmpty) {
        _onProductNoChanged(productCodeController.text);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialItemCode != null) {
        try {
          final initialItem = itemDetails.firstWhere(
            (item) => item.itemCode == widget.initialItemCode,
          );
          _selectItem(initialItem);
          // Only request focus if an item is explicitly selected via deep link/initial param
          productCodeFocusNode.requestFocus();
        } catch (e) {
          // If initial item not found, just show the list
          debugPrint('Initial item ${widget.initialItemCode} not found: $e');
        }
      }
      // Removed auto-selection of first item to default to showing the Items List
    });
  }

  @override
  void dispose() {
    _validationTimer?.cancel();
    _tabController.dispose();
    cameraController.dispose();
    productCodeFocusNode.dispose();
    serialNoFocusNode.dispose();
    productCodeController.removeListener(() {});
    serialNoController.removeListener(() {});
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screenWidth = MediaQuery.of(context).size.width;
    _isMobile = screenWidth < 768;
  }

  // In ProductDamagePage

  void _initializeItemDetails() {
    // Use all items from the container
    for (var item in widget.allItems) {
      itemDetails.add(ItemDetail(
        itemCode: item['Item_Code']?.toString() ??
            item['ITEM_CODE']?.toString() ??
            item['item_code']?.toString() ??
            item['MODEL_NO']?.toString() ??
            '',
        itemDescription: item['Item_Description']?.toString() ??
            item['ITEM_DESCRIPTION']?.toString() ??
            item['Item_Decription']?.toString() ??
            '',
        poNumber: item['PO_Number']?.toString() ??
            item['PO_NUMBER']?.toString() ??
            item['po_number']?.toString() ??
            item['Po_Number']?.toString() ??
            item['INVOICE_NO1']?.toString() ??
            '',
        poQty: item['PO_Qty']?.toString() ??
            item['PO_QTY']?.toString() ??
            item['po_qty']?.toString() ??
            item['qty']?.toString() ??
            item['QTY']?.toString() ??
            item['Quantity']?.toString() ??
            item['QUANTITY']?.toString() ??
            item['VALUE1']?.toString() ??
            item['QTY_1']?.toString() ??
            item['TOTAL_QTY']?.toString() ??
            item['TOTAL_QUANTITY']?.toString() ??
            '',
        previouslyDamagedQty: int.tryParse(item['Po_Damage_QTY']?.toString() ??
                item['Damage_QTY']?.toString() ??
                item['Po_Damaged_Qty']?.toString() ??
                '0') ??
            0,
      ));
    }

    // If no items, add at least one from gatepassItem
    if (itemDetails.isEmpty) {
      itemDetails.add(ItemDetail(
        itemCode: widget.gatepassItem['Item_Code']?.toString() ??
            widget.gatepassItem['ITEM_CODE']?.toString() ??
            '',
        itemDescription: widget.gatepassItem['Item_Decription']?.toString() ??
            widget.gatepassItem['ITEM_DESCRIPTION']?.toString() ??
            '',
        poNumber: widget.gatepassItem['PO_Number']?.toString() ??
            widget.gatepassItem['PO_NUMBER']?.toString() ??
            '',
        poQty: widget.gatepassItem['PO_Qty']?.toString() ??
            widget.gatepassItem['PO_QTY']?.toString() ??
            widget.gatepassItem['po_qty']?.toString() ??
            widget.gatepassItem['qty']?.toString() ??
            widget.gatepassItem['QTY']?.toString() ??
            widget.gatepassItem['Quantity']?.toString() ??
            widget.gatepassItem['QUANTITY']?.toString() ??
            widget.gatepassItem['VALUE1']?.toString() ??
            widget.gatepassItem['QTY_1']?.toString() ??
            widget.gatepassItem['TOTAL_QTY']?.toString() ??
            widget.gatepassItem['TOTAL_QUANTITY']?.toString() ??
            '',
        previouslyDamagedQty: int.tryParse(
                widget.gatepassItem['Po_Damage_QTY']?.toString() ??
                    widget.gatepassItem['Damage_QTY']?.toString() ??
                    widget.gatepassItem['Po_Damaged_Qty']?.toString() ??
                    '0') ??
            0,
      ));
    }

    // Initialize damage map for all items
    for (var item in itemDetails) {
      itemDamageMap[item.itemCode] = [];
    }
  }

  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    saveloginname = prefs.getString('saveloginname') ?? 'Unknown User';
    saveloginno = prefs.getString('salesloginno') ?? 'Unknown';
  }

  // Fetch updated damage quantities from API
  Future<void> _fetchDamageQuantities() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/get_damage_qty/';

      for (var item in itemDetails) {
        try {
          final requestBody = {
            'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
            'Container_No': widget.containerNo,
            'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
            'Item_Code': item.itemCode,
            'Po_Number': item.poNumber,
          };

          final response = await http.post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(requestBody),
          );

          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            if (data['status'] == 'success') {
              final int qty =
                  int.tryParse(data['damage_qty']?.toString() ?? '0') ?? 0;
              print(
                  'DEBUG: Damage Qty for ${item.itemCode}: $qty (Raw: ${data['damage_qty']})');
              setState(() {
                item.previouslyDamagedQty = qty;
              });
            }
          }
        } catch (e) {
          print('Error fetching damage qty for ${item.itemCode}: $e');
        }
      }
    } catch (e) {
      print('Error setting up damage qty fetch: $e');
    }
  }

  // Fetch received quantities from API (scanned in ScanPage)
  Future<void> _fetchReceivedQuantities() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/get_received_qty/';

      for (var item in itemDetails) {
        try {
          final requestBody = {
            'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
            'Container_No': widget.containerNo,
            'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
            'Item_Code': item.itemCode,
            'Po_Number': item.poNumber,
          };

          final response = await http.post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(requestBody),
          );

          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            print(
                'DEBUG: Received Qty Response for ${item.itemCode}: $data'); // Added debug log
            if (data['status'] == 'success') {
              final int qty =
                  int.tryParse(data['received_qty']?.toString() ?? '0') ?? 0;
              print(
                  'DEBUG: Setting receivedQty for ${item.itemCode} to $qty'); // Added debug log
              setState(() {
                item.receivedQty = qty;
              });
            }
          } else {
            print(
                'DEBUG: Failed to fetch received qty: ${response.statusCode} - ${response.body}');
          }
        } catch (e) {
          print('Error fetching received qty for ${item.itemCode}: $e');
        }
      }
    } catch (e) {
      print('Error setting up received qty fetch: $e');
    }
  }

  void _selectItem(ItemDetail item) {
    setState(() {
      selectedItem = item;
      productCodeController.clear();
      serialNoController.clear();
      selectedDamageType = null;
      _isProductCodeValidated = false;
      _scannedProductBarcode = null;
      _isDefaultBarcode = false;
    });

    // Auto-switch to Damage Tab
    if (_tabController != null && _tabController!.length > 1) {
      _tabController!.animateTo(1);
    }

    // Check if this is a default item
    _checkIfDefaultItem();

    // Auto focus on product code field
    Future.delayed(Duration(milliseconds: 300), () {
      if (mounted) {
        productCodeFocusNode.requestFocus();
      }
    });
  }

  // ============= BARCODE VALIDATION FUNCTION (SAME AS SCANPAGE) =============
  Future<bool> _validateProductBarcode(
    String scannedBarcode, {
    bool isFromScanning = false,
  }) async {
    if (selectedItem == null) {
      if (isFromScanning) {
        _showError('Please select an item first');
      }
      return false;
    }

    try {
      if (isFromScanning) {
        setState(() => isValidating = true);
      }

      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/get-product-barcode/';

      print('🔍 Validating barcode for item: ${selectedItem!.itemCode}');
      print('📦 Barcode to validate: $scannedBarcode');

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode({
          'ITEM_CODE': selectedItem!.itemCode,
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
          // BUT only if Serial Status is NOT 'Y'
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
            if (isFromScanning && productCodeController.text.isEmpty) {
              productCodeController.text = '00';
            }
            serialNoController.text = 'null'; // explicit 'null' value

            // Clear error tracking since validation succeeded
            _lastErrorMessage = null;
            _lastScannedBarcode = null;

            if (isFromScanning) {
              _showSuccess('Default item detected. Proceed to add damage.');
            }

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
              // Check if we've already shown this error recently
              final now = DateTime.now();
              final sameBarcode = _lastScannedBarcode == scannedBarcode;
              final recentError = _lastErrorTime != null &&
                  now.difference(_lastErrorTime!) < Duration(seconds: 3);

              if (!sameBarcode || !recentError) {
                _showError('Invalid product code! Expected: $storedBarcode');
                _lastErrorMessage =
                    'Invalid product code! Expected: $storedBarcode';
                _lastScannedBarcode = scannedBarcode;
                _lastErrorTime = now;
              } else {
                print(
                    '⚠️  Already showed error for this barcode recently, skipping...');
              }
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

  // Check if this item has default barcode
  Future<void> _checkIfDefaultItem() async {
    if (selectedItem == null) return;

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
          'ITEM_CODE': selectedItem!.itemCode,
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
              productCodeController.text = '00';
              serialNoController.text = 'null'; // explicit 'null' value
            });

            _showInfo(
                'This is a default item (barcode: 00). Serial number not required.');
          }
        }
      }
    } catch (e) {
      print('Error checking default item: $e');
    }
  }

  // Method to automatically open serial scanner
  void _autoOpenSerialScanner() {
    if (_isProductCodeValidated &&
        !_isDefaultBarcode &&
        serialNoController.text.isEmpty &&
        currentScanningField != 'serial') {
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

    // Check if this is the same barcode scanned recently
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
    // Clear any existing timer
    _validationTimer?.cancel();

    // Reset validation state
    setState(() {
      _isProductCodeValidated = false;
    });

    // Don't validate if value is too short, UNLESS it is "00"
    if (value.length < 3 && value != '00') {
      return;
    }

    // Start a timer to validate after user stops typing (800ms delay)
    _validationTimer = Timer(const Duration(milliseconds: 800), () async {
      if (value.trim().isNotEmpty && mounted) {
        try {
          // For typing, pass isFromScanning: false to suppress error messages
          final isValid = await _validateProductBarcode(
            value.trim(),
            isFromScanning: false,
          );
          if (isValid && mounted) {
            setState(() {
              _isProductCodeValidated = true;
            });
            // Auto-focus on serial number
            serialNoFocusNode.requestFocus();

            // Auto-open serial scanner for non-default items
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

  // ============= SCANNER DIALOG =============
  void _showScannerDialog(String field) {
    currentScanningField = field;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _buildScannerDialog(),
    ).then((_) {
      cameraController.stop();
      // Reset processing flag when dialog closes
      _isProcessingScan = false;

      // If scanner was closed manually, auto-reopen product scanner
      if (productCodeController.text.isEmpty &&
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
                      'Scanning for damage entry',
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
    // Clean the barcode
    final cleanBarcode = barcode.trim();

    if (cleanBarcode.isEmpty) {
      print('⚠️  Empty barcode scanned, ignoring');
      return;
    }

    print(
        '🎯 Handling scanned barcode: $cleanBarcode for field: $currentScanningField');

    if (currentScanningField == 'product') {
      // Cancel any pending typing validation
      _validationTimer?.cancel();

      // Check if we're already processing this barcode
      if (_isProcessingScan) {
        print('⏳ Already processing a scan, skipping...');
        return;
      }

      _isProcessingScan = true;

      try {
        // Validate the product barcode
        final isValid = await _validateProductBarcode(
          cleanBarcode,
          isFromScanning: true,
        );

        if (isValid) {
          print('✅ Product validation successful');

          // For default items, auto-fill with "00"
          if (_isDefaultBarcode && productCodeController.text.isEmpty) {
            productCodeController.text = '00';
          } else {
            productCodeController.text = cleanBarcode;
          }

          // Close scanner dialog
          if (mounted && ModalRoute.of(context)?.isCurrent != true) {
            Navigator.pop(context);
          }

          // Focus on serial number field
          serialNoFocusNode.requestFocus();

          // For default items, show message
          if (_isDefaultBarcode) {
            _showInfo('Default item detected. Please select damage type.');
          } else {
            // For non-default items, automatically open serial scanner after delay
            Future.delayed(const Duration(milliseconds: 800), () {
              if (mounted && !_isDefaultBarcode) {
                _showScannerDialog('serial');
              }
            });
          }
        } else {
          print('❌ Product validation failed');
          // Keep scanner open for retry - don't close dialog
        }
      } catch (e) {
        print('❌ Error during scan processing: $e');
      } finally {
        // Reset processing flag after a delay to prevent rapid scans
        Future.delayed(const Duration(milliseconds: 1000), () {
          _isProcessingScan = false;
        });
      }
    } else if (currentScanningField == 'serial') {
      // Prevent duplicate serial processing
      if (_isProcessingScan) {
        print('⏳ Already processing a scan, skipping...');
        return;
      }

      _isProcessingScan = true;

      try {
        serialNoController.text = cleanBarcode;

        // Close scanner dialog
        if (mounted && ModalRoute.of(context)?.isCurrent != true) {
          Navigator.pop(context);
        }

        print('✅ Serial number scanned: $cleanBarcode');

        // Auto-focus on damage type selection
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            // Show message to select damage type
            _showInfo('Serial number scanned. Please select damage type.');
          }
        });
      } finally {
        Future.delayed(const Duration(milliseconds: 500), () {
          _isProcessingScan = false;
        });
      }
    }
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
        'ItemCode': selectedItem!.itemCode,
        'ProductCode': productNo,
        'SerialNo': serialNo,
      });

      print('🔍 Checking existence via POST (with body): $uri');

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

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

  // ============= ADD DAMAGE ITEM =============
  Future<void> _addDamageItem() async {
    if (selectedItem == null) {
      _showError('Kindly select an item first');
      return;
    }

    if (!_isProductCodeValidated) {
      _showError('Kindly validate product code first');
      productCodeFocusNode.requestFocus();
      return;
    }

    if (serialNoController.text.isEmpty && !_isDefaultBarcode) {
      _showError('Kindly enter or scan serial number');
      serialNoFocusNode.requestFocus();
      return;
    }

    if (selectedDamageType == null) {
      _showError('Kindly select damage type');
      return;
    }

    // Check if serial number already exists for this item (only for non-default)
    if (!_isDefaultBarcode) {
      final existingItems = itemDamageMap[selectedItem!.itemCode] ?? [];
      final isDuplicate = existingItems.any(
        (item) => item.serialNo.trim() == serialNoController.text.trim(),
      );

      if (isDuplicate) {
        _showError('Serial number already exists in current list');
        serialNoController.clear();
        serialNoFocusNode.requestFocus();
        return;
      }

      // Backend Duplicate Check
      bool exists = await _checkBackendExistence(
          _scannedProductBarcode ?? selectedItem!.itemCode,
          serialNoController.text.trim());

      if (exists) {
        _showError(
            'Duplicate: Serial ${serialNoController.text} already exists in system!');
        serialNoController.clear();
        serialNoFocusNode.requestFocus();
        return;
      }
    }

    // Check if adding this item would exceed the PO Quantity
    final currentItems = itemDamageMap[selectedItem!.itemCode] ?? [];
    double poQty = double.tryParse(selectedItem!.poQty.toString()) ?? 0.0;

    if (currentItems.length >= poQty) {
      _showError(
          'Cannot add more items. PO Quantity limit (${selectedItem!.poQty}) reached.');
      return;
    }

    // For default items (status N), allow bulk add
    if (_isDefaultBarcode) {
      _showBulkAddConfirmationDialog(poQty, currentItems.length);
      return; // Exit here, dialog handles the rest
    } else {
      // Non-default item: Add single item as before
      final damageItemId = DateTime.now().millisecondsSinceEpoch;
      final newItem = DamageItem(
        id: damageItemId,
        productNo: _scannedProductBarcode ?? selectedItem!.itemCode,
        serialNo: serialNoController.text.trim(),
        damageType: selectedDamageType!,
        images: [],
        itemCode: selectedItem!.itemCode,
        itemDescription: selectedItem!.itemDescription,
        poNumber: selectedItem!.poNumber,
        poQty: selectedItem!.poQty,
      );

      setState(() {
        itemDamageMap[selectedItem!.itemCode] ??= [];
        itemDamageMap[selectedItem!.itemCode]!.add(newItem);
        damageItemImages[damageItemId] = [];
      });

      _showSuccess('Damage item added! Ready for next entry.');

      // Reset for next entry
      serialNoController.clear();
      productCodeController.clear();
      selectedDamageType = null;
      _isProductCodeValidated = false;
    }
  }

  void _showBulkAddConfirmationDialog(double poQty, int currentCount) {
    int remaining = (poQty -
            currentCount -
            (selectedItem?.previouslyDamagedQty ?? 0) -
            (selectedItem?.receivedQty ?? 0))
        .toInt();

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
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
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

  void _addMultipleDefaultItems(int quantity) {
    int baseId = DateTime.now().millisecondsSinceEpoch;

    setState(() {
      itemDamageMap[selectedItem!.itemCode] ??= [];

      for (int i = 0; i < quantity; i++) {
        itemDamageMap[selectedItem!.itemCode]!.add(
          DamageItem(
            id: baseId + i,
            productNo: _scannedProductBarcode ?? selectedItem!.itemCode,
            serialNo: 'null',
            damageType: selectedDamageType!,
            images: [],
            itemCode: selectedItem!.itemCode,
            itemDescription: selectedItem!.itemDescription,
            poNumber: selectedItem!.poNumber,
            poQty: selectedItem!.poQty,
          ),
        );
        damageItemImages[baseId + i] = [];
      }
    });

    _showSuccess('Added $quantity items successfully!');

    // Reset for next entry
    serialNoController.clear();
    productCodeController.clear();
    selectedDamageType = null;
    _isProductCodeValidated = false;

    // Reset for next entry
    serialNoController.clear();
    productCodeController.clear();
    selectedDamageType = null;
    _isProductCodeValidated = false;
    _scannedProductBarcode = null;
    _isDefaultBarcode = false;

    // Focus back to product code field for next item
    Future.delayed(Duration(milliseconds: 500), () {
      if (mounted) {
        productCodeFocusNode.requestFocus();
        // REMOVED auto-open product scanner as per user request
        // _showScannerDialog('product');
      }
    });
  }

  // ============= IMAGE HANDLING METHODS =============
  void _removeImage(int damageItemId, int imageIndex) {
    setState(() {
      damageItemImages[damageItemId]!.removeAt(imageIndex);
    });
    _showSuccess('Image deleted');
  }

  Future<void> _showImageOptions(int damageItemId) async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          margin: EdgeInsets.only(top: _isMobile ? 100 : 200),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 32,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 4,
                width: 40,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add Damage Evidence',
                      style: TextStyle(
                        fontSize: _isMobile ? 18 : 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Capture or select images as proof of damage',
                      style: TextStyle(
                        fontSize: _isMobile ? 13 : 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: _isMobile ? 16 : 20),
                child: Column(
                  children: [
                    _buildImageOption(
                      icon: Icons.camera_alt_rounded,
                      label: 'Take Photo',
                      subLabel: 'Capture damage evidence',
                      color: const Color(0xFF3B82F6),
                      onTap: () {
                        Navigator.pop(context);
                        _takePhoto(damageItemId);
                      },
                      isMobile: _isMobile,
                    ),
                    const SizedBox(height: 12),
                    _buildImageOption(
                      icon: Icons.photo_library_rounded,
                      label: 'Choose from Gallery',
                      subLabel: 'Select existing photos',
                      color: const Color(0xFF10B981),
                      onTap: () {
                        Navigator.pop(context);
                        _chooseFromGallery(damageItemId);
                      },
                      isMobile: _isMobile,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: _isMobile ? 16 : 20,
                  vertical: 10,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding:
                          EdgeInsets.symmetric(vertical: _isMobile ? 14 : 16),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(_isMobile ? 10 : 12),
                      ),
                      side: BorderSide(color: Colors.grey[300]!),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: _isMobile ? 14 : 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImageOption({
    required IconData icon,
    required String label,
    required String subLabel,
    required Color color,
    required VoidCallback onTap,
    required bool isMobile,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.all(isMobile ? 14 : 16),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: isMobile ? 44 : 48,
                height: isMobile ? 44 : 48,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    Icon(icon, color: Colors.white, size: isMobile ? 22 : 24),
              ),
              SizedBox(width: isMobile ? 12 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: isMobile ? 15 : 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subLabel,
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 13,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.grey[400],
                size: isMobile ? 22 : 24,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chooseFromGallery(int damageItemId) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          damageItemImages[damageItemId] ??= [];
          damageItemImages[damageItemId]!.add(bytes);
        });
        _showSuccess('Image added successfully!');
      }
    } catch (e) {
      _showError('Failed to select image: $e');
    }
  }

  Future<void> _takePhoto(int damageItemId) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (photo != null) {
        final bytes = await photo.readAsBytes();
        setState(() {
          damageItemImages[damageItemId] ??= [];
          damageItemImages[damageItemId]!.add(bytes);
        });
        _showSuccess('Photo captured successfully!');
      }
    } catch (e) {
      _showError('Failed to capture photo: $e');
    }
  }

  void _viewImages(int damageItemId) {
    var images = damageItemImages[
        damageItemId]; // Use local var to ensure up-to-date ref
    if (images == null || images.isEmpty) {
      _showError('No images available for this damage item');
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        // Initialize controller and state outside StatefulBuilder so they persist
        final PageController pageController = PageController();
        int currentPage = 0;

        // Use StatefulBuilder to manage UI updates within the dialog when images are deleted
        return StatefulBuilder(builder: (context, setStateDialog) {
          // Need to re-fetch images list inside dialog in case it changed
          images = damageItemImages[damageItemId];

          if (images == null || images!.isEmpty) {
            // If all images deleted, close dialog automatically
            Future.delayed(Duration.zero, () {
              if (context.mounted) Navigator.pop(context);
            });
            return SizedBox.shrink();
          }

          // Controller and page index are now managed in the parent scope

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.all(_isMobile ? 16 : 40),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(_isMobile ? 20 : 24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 32,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: EdgeInsets.all(_isMobile ? 20 : 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${images!.length} image(s)',
                                style: TextStyle(
                                  fontSize: _isMobile ? 12 : 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              color: Colors.grey[600],
                              size: 20,
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: _isMobile ? 300 : 400,
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    margin:
                        EdgeInsets.symmetric(horizontal: _isMobile ? 16 : 24),
                    child: PageView.builder(
                      controller: pageController,
                      itemCount: images!.length,
                      onPageChanged: (index) {
                        setStateDialog(() {
                          currentPage = index;
                        });
                      },
                      itemBuilder: (context, index) {
                        return InteractiveViewer(
                          panEnabled: true,
                          minScale: 0.5,
                          maxScale: 3,
                          child: Image.memory(
                            images![index],
                            fit: BoxFit.contain,
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(_isMobile ? 20 : 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Delete Button
                        ElevatedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('Delete Image?'),
                                content: const Text(
                                    'Are you sure you want to delete this image?'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(context); // Close confirm

                                      // Remove from state
                                      _removeImage(damageItemId, currentPage);

                                      // Update local dialog state
                                      setStateDialog(() {
                                        if (currentPage >= images!.length) {
                                          currentPage = images!.length - 1;
                                        }
                                      });
                                    },
                                    style: TextButton.styleFrom(
                                        foregroundColor: Colors.red),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                          },
                          icon: Icon(Icons.delete_outline,
                              size: _isMobile ? 16 : 18),
                          label: Text('Delete'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            padding: EdgeInsets.symmetric(
                              horizontal: _isMobile ? 20 : 24,
                              vertical: _isMobile ? 10 : 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(_isMobile ? 8 : 10),
                            ),
                          ),
                        ),

                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _showImageOptions(damageItemId);
                          },
                          icon: Icon(Icons.add_photo_alternate_rounded,
                              size: _isMobile ? 16 : 18),
                          label: Text('Add More'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF3B82F6),
                            padding: EdgeInsets.symmetric(
                              horizontal: _isMobile ? 20 : 24,
                              vertical: _isMobile ? 10 : 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(_isMobile ? 8 : 10),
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
        });
      },
    );
  }

  void _removeDamageItem(String itemCode, int index) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_isMobile ? 16 : 20),
        ),
        child: Container(
          padding: EdgeInsets.all(_isMobile ? 20 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: _isMobile ? 50 : 60,
                height: _isMobile ? 50 : 60,
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.delete_forever_rounded,
                  color: Colors.red[600],
                  size: _isMobile ? 28 : 32,
                ),
              ),
              SizedBox(height: _isMobile ? 16 : 20),
              Text(
                'Remove Damage Item?',
                style: TextStyle(
                  fontSize: _isMobile ? 18 : 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey[900],
                ),
              ),
              SizedBox(height: _isMobile ? 8 : 12),
              Text(
                'Are you sure you want to remove this damage entry? This action cannot be undone.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: _isMobile ? 13 : 14,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: _isMobile ? 24 : 32),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding:
                            EdgeInsets.symmetric(vertical: _isMobile ? 12 : 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(_isMobile ? 8 : 10),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: _isMobile ? 14 : 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: _isMobile ? 10 : 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        setState(() {
                          final damageItemId =
                              itemDamageMap[itemCode]![index].id;
                          itemDamageMap[itemCode]!.removeAt(index);
                          damageItemImages.remove(damageItemId);
                        });
                        _showSuccess('Damage item removed');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[600],
                        padding:
                            EdgeInsets.symmetric(vertical: _isMobile ? 12 : 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(_isMobile ? 8 : 10),
                        ),
                      ),
                      child: Text(
                        'Remove',
                        style: TextStyle(
                          fontSize: _isMobile ? 14 : 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============= NOTIFICATION METHODS =============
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

  void _showErrorDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: const TextStyle(color: Colors.red)),
        content: SingleChildScrollView(
          child: SelectableText(message),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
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

  // ============= UI BUILDING METHODS =============
  Widget _buildProductCodeField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required FocusNode focusNode,
    bool isMobile = false,
    bool isEnabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: isMobile ? 13 : 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            if (_isProductCodeValidated)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check, size: 8, color: Colors.green[700]),
                    const SizedBox(width: 2),
                    Text(
                      'VALID',
                      style: TextStyle(
                        fontSize: 7,
                        fontWeight: FontWeight.w700,
                        color: Colors.green[700],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: focusNode.hasFocus ? Colors.blue[300]! : Colors.grey[300]!,
              width: focusNode.hasFocus ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: isEnabled,
                  onChanged: (value) {
                    _onProductNoChanged(value);
                  },
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(
                      fontSize: isMobile ? 11 : 12,
                      color: Colors.grey[400],
                    ),
                    prefixIcon: Icon(icon,
                        color: Colors.grey[500], size: isMobile ? 18 : 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor:
                        focusNode.hasFocus ? Colors.blue[50] : Colors.grey[50],
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 14 : 16,
                      vertical: isMobile ? 12 : 14,
                    ),
                    suffixIcon: controller.text.isNotEmpty &&
                            !_isProductCodeValidated
                        ? IconButton(
                            icon: isValidating
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.blue[600]!),
                                    ),
                                  )
                                : Icon(
                                    Icons.check_circle_outline,
                                    color: Colors.blue[600],
                                    size: isMobile ? 18 : 20,
                                  ),
                            onPressed: null,
                            tooltip: 'Validate product code',
                          )
                        : _isProductCodeValidated
                            ? Icon(
                                Icons.check_circle,
                                color: Colors.green[600],
                                size: isMobile ? 18 : 20,
                              )
                            : null,
                  ),
                  style: TextStyle(
                    fontSize: isMobile ? 12 : 13,
                    color: const Color(0xFF1F2937),
                  ),
                ),
              ),
              Container(
                width: isMobile ? 44 : 48,
                height: isMobile ? 44 : 48,
                decoration: BoxDecoration(
                  color: Colors.blue[100],
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(isMobile ? 10 : 12),
                    bottomRight: Radius.circular(isMobile ? 10 : 12),
                  ),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.qr_code_scanner,
                    color: Colors.blue[600],
                    size: isMobile ? 20 : 22,
                  ),
                  onPressed:
                      isEnabled ? () => _showScannerDialog('product') : null,
                  tooltip: 'Scan product barcode',
                ),
              ),
            ],
          ),
        ),
        if (!_isProductCodeValidated && controller.text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              'Product does not match. scan again or choose different product.',
              style: TextStyle(
                fontSize: 10,
                color: Colors.orange[600],
              ),
            ),
          ),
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
                Icon(Icons.info_outline, size: 14, color: Colors.orange[700]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Default item detected. Serial number not required.',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.orange[800],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSerialNoField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required FocusNode focusNode,
    bool isMobile = false,
    bool isEnabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isMobile ? 13 : 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: !_isProductCodeValidated
                  ? Colors.grey[300]!
                  : focusNode.hasFocus
                      ? Colors.green[300]!
                      : Colors.grey[300]!,
              width: focusNode.hasFocus ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
          ),
          child: Row(
            children: [
              Expanded(
                child: AbsorbPointer(
                  absorbing: !_isProductCodeValidated || !isEnabled,
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: _isProductCodeValidated && isEnabled,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: TextStyle(
                        fontSize: isMobile ? 11 : 12,
                        color: !_isProductCodeValidated
                            ? Colors.grey[300]
                            : Colors.grey[400],
                      ),
                      prefixIcon: Icon(
                        icon,
                        color: !_isProductCodeValidated
                            ? Colors.grey[300]
                            : Colors.grey[500],
                        size: isMobile ? 18 : 20,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: !_isProductCodeValidated
                          ? Colors.grey[100]
                          : focusNode.hasFocus
                              ? Colors.green[50]
                              : Colors.grey[50],
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 14 : 16,
                        vertical: isMobile ? 12 : 14,
                      ),
                    ),
                    style: TextStyle(
                      fontSize: isMobile ? 12 : 13,
                      color: !_isProductCodeValidated
                          ? Colors.grey[400]
                          : const Color(0xFF1F2937),
                    ),
                  ),
                ),
              ),
              Container(
                width: isMobile ? 44 : 48,
                height: isMobile ? 44 : 48,
                decoration: BoxDecoration(
                  color: !_isProductCodeValidated
                      ? Colors.grey[200]
                      : Colors.green[100],
                  borderRadius: BorderRadius.only(
                    topRight: Radius.circular(isMobile ? 10 : 12),
                    bottomRight: Radius.circular(isMobile ? 10 : 12),
                  ),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.qr_code_scanner,
                    color: !_isProductCodeValidated
                        ? Colors.grey[400]
                        : Colors.green[600],
                    size: isMobile ? 20 : 22,
                  ),
                  onPressed: (!_isProductCodeValidated || !isEnabled)
                      ? null
                      : () => _showScannerDialog('serial'),
                  tooltip: !_isProductCodeValidated
                      ? 'Validate product code first'
                      : isEnabled
                          ? 'Scan serial number'
                          : 'Entry disabled',
                ),
              ),
            ],
          ),
        ),
        if (!_isProductCodeValidated)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(Icons.info, size: 12, color: Colors.orange[600]),
                const SizedBox(width: 4),
                Text(
                  'Validate product code first to enable serial number entry',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.orange[600],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

// ============= WEB LAYOUT ONLY - PROFESSIONAL DESIGN WITH BACK BUTTON =============
  Widget _buildWebLayout() {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isLargeScreen = screenWidth > 1200;
    final isMediumScreen = screenWidth > 800;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Builder(builder: (context) {
        final int webPoQty =
            selectedItem != null ? (int.tryParse(selectedItem!.poQty) ?? 0) : 0;
        final int webRemaining = selectedItem != null
            ? webPoQty -
                selectedItem!.previouslyDamagedQty -
                (itemDamageMap[selectedItem!.itemCode]?.length ?? 0) -
                selectedItem!.receivedQty
            : 0;
        final bool isWebEntryEnabled = webRemaining > 0;

        return Column(
          children: [
            // Header Section Bar
            Container(
              height: 64,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: EdgeInsets.symmetric(
                horizontal: isLargeScreen ? 32 : 24,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Left Section: Back Button, Logo and Title
                  Row(
                    children: [
                      // Back Button
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: IconButton(
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: Colors.grey[700],
                          ),
                          onPressed: () => Navigator.pop(context),
                          tooltip: 'Go back',
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Logo
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Title
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Product Damage Report',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey[900],
                            ),
                          ),
                          Text(
                            widget.containerNo,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Center: Quick Stats
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.dashboard,
                          size: 16,
                          color: const Color(0xFF92400E),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${itemDamageMap.values.fold<int>(0, (sum, items) => sum + items.length)} Damage Entries',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Right: Save Button
                  ElevatedButton.icon(
                    onPressed: isSaving ? null : _saveDamageReport,
                    icon: isSaving
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.save, size: 16),
                    label: Text(isSaving ? 'Saving...' : 'Save Report'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 2,
                    ),
                  ),
                ],
              ),
            ),

            // Main Content
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isLargeScreen ? 32 : 24,
                  vertical: 24,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left Sidebar - Item Selection & Info
                    Container(
                      width: isLargeScreen ? 380 : 320,
                      margin: const EdgeInsets.only(right: 24),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Container Information Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.blue[100]!,
                                              Colors.blue[200]!,
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          Icons.local_shipping,
                                          size: 24,
                                          color: Colors.blue[700],
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              widget.containerNo,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: Colors.grey[900],
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              widget.gatepassItem[
                                                          'Supplier_Name']
                                                      ?.toString() ??
                                                  'N/A',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 20),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildWebInfoItem(
                                          label: 'DOCUMENT NO',
                                          value: widget.gatepassItem['Doc_No']
                                                  ?.toString() ??
                                              '--',
                                          icon: Icons.description,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: _buildWebInfoItem(
                                          label: 'GATE PASS',
                                          value: widget
                                                  .gatepassItem['GatePass_No']
                                                  ?.toString() ??
                                              '--',
                                          icon: Icons.fact_check,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // Item Selection Section
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.inventory_2,
                                          size: 20, color: Colors.blue[700]),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Select Item',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.grey[900],
                                        ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.blue[50],
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          '${itemDetails.length} items',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue[700],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  // Additional Back Button in Sidebar (for easy access)
                                  if (!isLargeScreen)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      child: ElevatedButton.icon(
                                        onPressed: () => Navigator.pop(context),
                                        icon: Icon(Icons.arrow_back, size: 16),
                                        label: Text('Go Back'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.grey[100],
                                          foregroundColor: Colors.grey[800],
                                          minimumSize:
                                              Size(double.infinity, 44),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            side: BorderSide(
                                                color: Colors.grey[300]!),
                                          ),
                                        ),
                                      ),
                                    ),

                                  ...itemDetails.map((item) {
                                    final isSelected =
                                        selectedItem?.itemCode == item.itemCode;
                                    final damageCount =
                                        itemDamageMap[item.itemCode]?.length ??
                                            0;

                                    // Calculate remaining quantity
                                    final int poQty =
                                        int.tryParse(item.poQty) ?? 0;
                                    final int remaining = poQty -
                                        item.previouslyDamagedQty -
                                        damageCount -
                                        item.receivedQty;
                                    final bool isCompleted = remaining <= 0;

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 12),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: isCompleted
                                              ? null
                                              : () => _selectItem(item),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Container(
                                            padding: const EdgeInsets.all(16),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? Colors.blue[50]
                                                  : isCompleted
                                                      ? Colors.grey[50]
                                                      : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: isSelected
                                                    ? Colors.blue[200]!
                                                    : isCompleted
                                                        ? Colors.grey[200]!
                                                        : Colors.grey[100]!,
                                                width: isSelected ? 2 : 1,
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  width: 40,
                                                  height: 40,
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? Colors.blue[100]
                                                        : Colors.grey[100],
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Icon(
                                                    damageCount > 0
                                                        ? Icons.warning_amber
                                                        : Icons.inventory,
                                                    size: 18,
                                                    color: isSelected
                                                        ? Colors.blue[700]
                                                        : isCompleted
                                                            ? Colors.grey[400]
                                                            : Colors.grey[600],
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .spaceBetween,
                                                        children: [
                                                          Text(
                                                            item.itemCode,
                                                            style: TextStyle(
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: isCompleted
                                                                  ? Colors
                                                                      .grey[500]
                                                                  : Colors.grey[
                                                                      900],
                                                            ),
                                                          ),
                                                          if (isCompleted)
                                                            Container(
                                                              margin:
                                                                  const EdgeInsets
                                                                      .only(
                                                                      left: 8),
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          6,
                                                                      vertical:
                                                                          2),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: Colors
                                                                    .green[50],
                                                                border: Border.all(
                                                                    color: Colors
                                                                            .green[
                                                                        200]!),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            4),
                                                              ),
                                                              child: Text(
                                                                'Done',
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Colors
                                                                          .green[
                                                                      700],
                                                                ),
                                                              ),
                                                            ),
                                                          if (damageCount > 0)
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          8,
                                                                      vertical:
                                                                          4),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: Colors
                                                                    .orange[50],
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                            12),
                                                              ),
                                                              child: Text(
                                                                '$damageCount',
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Colors
                                                                          .orange[
                                                                      700],
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 6),
                                                      Text(
                                                        item.itemDescription,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color:
                                                              Colors.grey[600],
                                                        ),
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                      const SizedBox(
                                                          height: 12),
                                                      Row(
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  'PO Number',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10,
                                                                    color: Colors
                                                                            .grey[
                                                                        500],
                                                                  ),
                                                                ),
                                                                Text(
                                                                  item.poNumber,
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  'Remaining / PO Qty',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10,
                                                                    color: Colors
                                                                            .grey[
                                                                        500],
                                                                  ),
                                                                ),
                                                                Text(
                                                                  '${(int.tryParse(item.poQty) ?? 0) - item.previouslyDamagedQty - damageCount - item.receivedQty} / ${item.poQty} (Rec:${item.receivedQty} Dmg:${item.previouslyDamagedQty} PO:${item.poNumber})',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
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
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Main Content Area
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (selectedItem != null) ...[
                              // Selected Item Header with Back Button
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Header Row with Back Button
                                    Row(
                                      children: [
                                        // Back Button for Main Content
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: Colors.grey[100],
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: IconButton(
                                            icon: Icon(
                                              Icons.arrow_back_rounded,
                                              size: 20,
                                              color: Colors.grey[700],
                                            ),
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            tooltip: 'Go back',
                                            padding: EdgeInsets.zero,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Damage Entry for ${selectedItem!.itemCode}',
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.grey[900],
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                selectedItem!.itemDescription,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.grey[600],
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                Colors.orange[100]!,
                                                Colors.orange[200]!,
                                              ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                'Damage Entries',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.orange[800],
                                                ),
                                              ),
                                              Text(
                                                '${itemDamageMap[selectedItem!.itemCode]?.length ?? 0}',
                                                style: TextStyle(
                                                  fontSize: 24,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.orange[900],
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

                              // Product Information Cards
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildWebStatCard(
                                      title: 'PO Number',
                                      value: selectedItem!.poNumber,
                                      icon: Icons.receipt,
                                      color: Colors.blue[700]!,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: _buildWebStatCard(
                                      title: 'Remaining / PO Qty',
                                      value:
                                          '${(int.tryParse(selectedItem!.poQty) ?? 0) - selectedItem!.previouslyDamagedQty - (itemDamageMap[selectedItem!.itemCode]?.length ?? 0) - selectedItem!.receivedQty} / ${selectedItem!.poQty} (Rec:${selectedItem!.receivedQty} Dmg:${selectedItem!.previouslyDamagedQty} PO:${selectedItem!.poNumber})',
                                      icon: Icons.format_list_numbered,
                                      color: Colors.green[700]!,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: _buildWebStatCard(
                                      title: 'Status',
                                      value: _isProductCodeValidated
                                          ? 'Validated'
                                          : 'Pending',
                                      icon: _isProductCodeValidated
                                          ? Icons.check_circle
                                          : Icons.pending,
                                      color: _isProductCodeValidated
                                          ? Colors.green[700]!
                                          : Colors.orange[700]!,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // Damage Entry Form
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.add_circle_outline,
                                            size: 22, color: Colors.blue[700]),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Add Damage Entry',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.grey[900],
                                          ),
                                        ),
                                        const Spacer(),
                                        if (_isProductCodeValidated)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: Colors.green[50],
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                  color: Colors.green[200]!),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(Icons.check_circle,
                                                    size: 14,
                                                    color: Colors.green[600]),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'PRODUCT VALIDATED',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.green[700],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),

                                    const SizedBox(height: 20),

                                    // Product Code Field
                                    _buildWebTextField(
                                      controller: productCodeController,
                                      label: 'Product Code',
                                      hintText: isWebEntryEnabled
                                          ? 'Scan or type product code'
                                          : 'Limit reached',
                                      icon: Icons.qr_code_scanner,
                                      focusNode: productCodeFocusNode,
                                      validationStatus: _isProductCodeValidated,
                                      onScanPressed: () =>
                                          _showScannerDialog('product'),
                                      onSubmitted: (value) {
                                        if (value.trim().isNotEmpty) {
                                          _validateProductBarcode(value.trim());
                                        }
                                      },
                                      isLoading: isValidating,
                                      isDefaultBarcode: _isDefaultBarcode,
                                      isEnabled: isWebEntryEnabled,
                                    ),

                                    const SizedBox(height: 20),

                                    // Serial Number Field
                                    _buildWebTextField(
                                      controller: serialNoController,
                                      label: 'Serial Number',
                                      hintText: !isWebEntryEnabled
                                          ? 'Limit reached'
                                          : _isDefaultBarcode
                                              ? 'Not required for default items'
                                              : 'Scan or type serial number',
                                      icon: Icons.confirmation_number,
                                      focusNode: serialNoFocusNode,
                                      validationStatus: _isProductCodeValidated,
                                      onScanPressed: () =>
                                          _showScannerDialog('serial'),
                                      onSubmitted: (value) async {
                                        if (value.trim().isNotEmpty &&
                                            !_isDefaultBarcode) {
                                          // Check duplicates immediately on scan/enter
                                          // 1. Local Check
                                          final existingItems = itemDamageMap[
                                                  selectedItem!.itemCode] ??
                                              [];
                                          final isDuplicate = existingItems.any(
                                            (item) =>
                                                item.serialNo.trim() ==
                                                value.trim(),
                                          );
                                          if (isDuplicate) {
                                            _showError(
                                                'Duplicate: Serial $value already exists in current list');
                                            serialNoController.clear();
                                            serialNoFocusNode.requestFocus();
                                            return;
                                          }

                                          // 2. Backend Check
                                          if (value.trim().isNotEmpty) {
                                            bool exists =
                                                await _checkBackendExistence(
                                                    _scannedProductBarcode ??
                                                        selectedItem!.itemCode,
                                                    value.trim());
                                            if (exists) {
                                              _showError(
                                                  'Duplicate: Serial $value already exists in system!');
                                              serialNoController.clear();
                                              serialNoFocusNode.requestFocus();
                                            }
                                          }
                                        }
                                      },
                                      isEnabled: _isProductCodeValidated &&
                                          isWebEntryEnabled,
                                      isLoading: false,
                                      isDefaultBarcode: _isDefaultBarcode,
                                    ),

                                    const SizedBox(height: 20),

                                    // Damage Type Selection
                                    Text(
                                      'Select Damage Type',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 12,
                                      runSpacing: 12,
                                      children: damageTypes.map((type) {
                                        final isSelected =
                                            selectedDamageType?.name ==
                                                type.name;
                                        return _buildWebDamageTypeChip(
                                          type: type,
                                          isSelected: isSelected,
                                          onTap: () => setState(
                                              () => selectedDamageType = type),
                                        );
                                      }).toList(),
                                    ),

                                    const SizedBox(height: 24),

                                    // Add Button Row with Back Button
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ElevatedButton.icon(
                                            onPressed: isWebEntryEnabled
                                                ? _addDamageItem
                                                : null,
                                            icon: Icon(Icons.add_circle_outline,
                                                size: 20),
                                            label: const Text(
                                                'Add to Damage List'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  const Color(0xFF3B82F6),
                                              foregroundColor: Colors.white,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 16),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              elevation: 2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          icon:
                                              Icon(Icons.arrow_back, size: 16),
                                          label: const Text('Back'),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 24, vertical: 16),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            side: BorderSide(
                                                color: Colors.grey[300]!),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Damage Entries Table
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.list_alt,
                                            size: 22,
                                            color: Colors.orange[700]),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Damage Entries for ${selectedItem!.itemCode}',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.grey[900],
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.orange[50],
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '${itemDamageMap[selectedItem!.itemCode]?.length ?? 0} items',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.orange[700],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    if ((itemDamageMap[selectedItem!.itemCode]
                                                ?.length ??
                                            0) >
                                        0)
                                      Container(
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                              color: Colors.grey[200]!),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: DataTable(
                                            columnSpacing: 32,
                                            horizontalMargin: 24,
                                            headingRowHeight: 56,
                                            dataRowHeight: 70,
                                            headingRowColor:
                                                MaterialStateProperty.all(
                                                    Colors.grey[50]),
                                            headingTextStyle: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.grey[700],
                                              letterSpacing: 0.5,
                                            ),
                                            dataTextStyle: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey[800],
                                            ),
                                            border: TableBorder(
                                              horizontalInside: BorderSide(
                                                color: Colors.grey[200]!,
                                                width: 1,
                                              ),
                                            ),
                                            columns: const [
                                              DataColumn(
                                                label: Text('S.No'),
                                                numeric: true,
                                              ),
                                              DataColumn(
                                                label: Text('Product Code'),
                                              ),
                                              DataColumn(
                                                label: Text('Serial No'),
                                              ),
                                              DataColumn(
                                                label: Text('Damage Type'),
                                              ),
                                              DataColumn(
                                                label: Text('Images'),
                                                numeric: true,
                                              ),
                                              DataColumn(
                                                label: Text('Actions'),
                                                numeric: true,
                                              ),
                                            ],
                                            rows: (itemDamageMap[selectedItem!
                                                        .itemCode] ??
                                                    [])
                                                .asMap()
                                                .entries
                                                .map((entry) {
                                              final index = entry.key;
                                              final item = entry.value;
                                              final images =
                                                  damageItemImages[item.id] ??
                                                      [];

                                              return DataRow(
                                                cells: [
                                                  DataCell(Center(
                                                    child: Container(
                                                      width: 36,
                                                      height: 36,
                                                      decoration: BoxDecoration(
                                                        color: Colors.blue[50],
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: Center(
                                                        child: Text(
                                                          '${index + 1}',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: Colors
                                                                .blue[700],
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  )),
                                                  DataCell(
                                                    Tooltip(
                                                      message: item.productNo,
                                                      child: Text(
                                                        item.productNo,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Tooltip(
                                                      message: item.serialNo,
                                                      child: Text(
                                                        item.serialNo,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 12,
                                                          vertical: 8),
                                                      decoration: BoxDecoration(
                                                        color: item
                                                            .damageType.color
                                                            .withOpacity(0.1),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(20),
                                                        border: Border.all(
                                                            color: item
                                                                .damageType
                                                                .color
                                                                .withOpacity(
                                                                    0.3)),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            item.damageType
                                                                .icon,
                                                            size: 14,
                                                            color: item
                                                                .damageType
                                                                .color,
                                                          ),
                                                          const SizedBox(
                                                              width: 6),
                                                          Text(
                                                            item.damageType
                                                                .name,
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: item
                                                                  .damageType
                                                                  .color,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(Center(
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        IconButton(
                                                          icon: Icon(
                                                              Icons.photo,
                                                              size: 20,
                                                              color: images
                                                                      .isEmpty
                                                                  ? Colors
                                                                      .grey[400]
                                                                  : Colors.blue[
                                                                      700]),
                                                          onPressed: images
                                                                  .isEmpty
                                                              ? null
                                                              : () =>
                                                                  _viewImages(
                                                                      item.id),
                                                          tooltip: images
                                                                  .isEmpty
                                                              ? 'No images'
                                                              : 'View ${images.length} images',
                                                        ),
                                                        Text(
                                                          '${images.length}',
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: images
                                                                    .isEmpty
                                                                ? Colors
                                                                    .grey[400]
                                                                : Colors
                                                                    .blue[700],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  )),
                                                  DataCell(Center(
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        IconButton(
                                                          icon: Icon(
                                                              Icons.camera_alt,
                                                              size: 20,
                                                              color: Colors
                                                                  .blue[600]),
                                                          onPressed: () =>
                                                              _showImageOptions(
                                                                  item.id),
                                                          tooltip:
                                                              'Add/View Images',
                                                        ),
                                                        const SizedBox(
                                                            width: 8),
                                                        IconButton(
                                                          icon: Icon(
                                                              Icons.delete,
                                                              size: 20,
                                                              color: Colors
                                                                  .red[600]),
                                                          onPressed: () =>
                                                              _removeDamageItem(
                                                                  selectedItem!
                                                                      .itemCode,
                                                                  index),
                                                          tooltip:
                                                              'Remove Entry',
                                                        ),
                                                      ],
                                                    ),
                                                  )),
                                                ],
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 60),
                                        child: Column(
                                          children: [
                                            Icon(
                                              Icons.inbox_outlined,
                                              size: 80,
                                              color: Colors.grey[300],
                                            ),
                                            const SizedBox(height: 20),
                                            Text(
                                              'No Damage Entries Yet',
                                              style: TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.grey[500],
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              'Add your first damage entry using the form above',
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey[400],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Remarks Section
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.note_alt,
                                            size: 22,
                                            color: Colors.purple[700]),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Additional Remarks',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.grey[900],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: remarksController,
                                      maxLines: 3,
                                      decoration: InputDecoration(
                                        hintText:
                                            'Enter any additional notes or comments about the damage...',
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          borderSide: BorderSide(
                                              color: Colors.grey[300]!),
                                        ),
                                        filled: true,
                                        fillColor: Colors.grey[50],
                                        contentPadding:
                                            const EdgeInsets.all(16),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 40),

                              // Bottom Action Buttons
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Left: Back Button
                                  OutlinedButton.icon(
                                    onPressed: () => Navigator.pop(context),
                                    icon: Icon(Icons.arrow_back, size: 16),
                                    label: const Text('Go Back to Dashboard'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 24, vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      side:
                                          BorderSide(color: Colors.grey[300]!),
                                    ),
                                  ),

                                  // Right: Save Button
                                  ElevatedButton(
                                    onPressed: isSaving ? null : _saveAndFinish,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 40, vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      elevation: 2,
                                    ),
                                    child: isSaving
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                      Colors.white),
                                            ),
                                          )
                                        : const Row(
                                            children: [
                                              Icon(Icons.check_circle_outline,
                                                  size: 20),
                                              SizedBox(width: 8),
                                              Text(
                                                'Save',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ],
                              ),
                            ] else ...[
                              // No Item Selected State with Back Button
                              Container(
                                height: screenHeight * 0.7,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 120,
                                        height: 120,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.grey[100]!,
                                              Colors.grey[200]!,
                                            ],
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.select_all,
                                          size: 60,
                                          color: Colors.grey[400],
                                        ),
                                      ),
                                      const SizedBox(height: 24),
                                      Text(
                                        'Select an Item',
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Choose an item from the left panel to add damage entries',
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: Colors.grey[400],
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 32),

                                      // Back Button in Empty State
                                      OutlinedButton.icon(
                                        onPressed: () => Navigator.pop(context),
                                        icon: Icon(Icons.arrow_back, size: 18),
                                        label: const Text(
                                            'Return to Previous Page'),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 24, vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          side: BorderSide(
                                              color: Colors.grey[300]!),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

// ============= WEB HELPER WIDGETS =============
  Widget _buildWebInfoItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[500],
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1F2937),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 24,
              color: color,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.grey[900],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebTextField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required IconData icon,
    required FocusNode focusNode,
    required bool validationStatus,
    required VoidCallback onScanPressed,
    ValueChanged<String>? onSubmitted,
    bool isEnabled = true,
    bool isLoading = false,
    bool isDefaultBarcode = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(width: 8),
            if (validationStatus)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check, size: 12, color: Colors.green[700]),
                    const SizedBox(width: 4),
                    Text(
                      'VALID',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.green[700],
                      ),
                    ),
                  ],
                ),
              ),
            if (isDefaultBarcode)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info, size: 12, color: Colors.orange[700]),
                    const SizedBox(width: 4),
                    Text(
                      'DEFAULT ITEM',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.orange[700],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: validationStatus
                  ? Colors.green[300]!
                  : focusNode.hasFocus
                      ? Colors.blue[300]!
                      : Colors.grey[300]!,
              width: focusNode.hasFocus ? 2 : 1,
            ),
            boxShadow: focusNode.hasFocus
                ? [
                    BoxShadow(
                      color: Colors.blue.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Row(
            children: [
              Expanded(
                child: AbsorbPointer(
                  absorbing: !isEnabled,
                  child: Container(
                    decoration: BoxDecoration(
                      color: !isEnabled
                          ? Colors.grey[50]
                          : focusNode.hasFocus
                              ? Colors.blue[50]
                              : Colors.white,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(11),
                        bottomLeft: Radius.circular(11),
                      ),
                    ),
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      enabled: isEnabled,
                      onSubmitted: onSubmitted,
                      decoration: InputDecoration(
                        hintText: hintText,
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color:
                              !isEnabled ? Colors.grey[400] : Colors.grey[500],
                        ),
                        prefixIcon: Icon(
                          icon,
                          color:
                              !isEnabled ? Colors.grey[400] : Colors.grey[600],
                          size: 20,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        suffixIcon: isLoading
                            ? Padding(
                                padding: const EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.blue[600]!),
                                  ),
                                ),
                              )
                            : validationStatus
                                ? Icon(
                                    Icons.check_circle,
                                    color: Colors.green[600],
                                    size: 20,
                                  )
                                : null,
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        color: !isEnabled
                            ? Colors.grey[400]
                            : const Color(0xFF1F2937),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: !isEnabled
                      ? Colors.grey[200]
                      : validationStatus
                          ? Colors.green[100]
                          : Colors.blue[100],
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(11),
                    bottomRight: Radius.circular(11),
                  ),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.qr_code_scanner,
                    color: !isEnabled
                        ? Colors.grey[400]
                        : validationStatus
                            ? Colors.green[600]
                            : Colors.blue[600],
                    size: 22,
                  ),
                  onPressed: !isEnabled ? null : onScanPressed,
                  tooltip: 'Scan Barcode',
                ),
              ),
            ],
          ),
        ),
        if (isDefaultBarcode)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange[200]!),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.orange[700]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Default item detected. Serial number not required.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange[800],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWebDamageTypeChip({
    required DamageType type,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? type.color : type.color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? type.color : type.color.withOpacity(0.3),
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: type.color.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                type.icon,
                size: 18,
                color: isSelected ? Colors.white : type.color,
              ),
              const SizedBox(width: 8),
              Text(
                type.name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : type.color,
                ),
              ),
              if (isSelected)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check,
                    size: 12,
                    color: type.color,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Product Damage',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.grey[900],
              ),
            ),
            Text(
              widget.containerNo,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 16,
              color: Colors.grey[700],
            ),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${itemDamageMap.values.fold<int>(0, (sum, items) => sum + items.length)}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.orange[700],
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.blue[700],
          unselectedLabelColor: Colors.grey[600],
          indicatorColor: Colors.blue[700],
          tabs: const [
            Tab(text: 'Items List'),
            Tab(text: 'Damage Entry'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Items Tab
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Container Info
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.local_shipping_rounded,
                              size: 24,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.containerNo,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[900],
                                  ),
                                ),
                                Text(
                                  'Gate Pass: ${widget.gatepassItem['GatePass_No'] ?? '--'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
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
                          _buildMobileInfoItem(
                              'Document',
                              widget.gatepassItem['Doc_No']?.toString() ??
                                  '--'),
                          _buildMobileInfoItem(
                              'Supplier',
                              widget.gatepassItem['Supplier_Name']
                                      ?.toString() ??
                                  '--'),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Items List
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.list_alt,
                              size: 18, color: Colors.blue[700]),
                          const SizedBox(width: 8),
                          Text(
                            'Select Item to Add Damage',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.grey[900],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${itemDetails.length} items',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...itemDetails.map((item) {
                        final isSelected =
                            selectedItem?.itemCode == item.itemCode;
                        final damageCount =
                            itemDamageMap[item.itemCode]?.length ?? 0;

                        // Calculate remaining quantity
                        final int poQty = int.tryParse(item.poQty) ?? 0;
                        final int remaining = poQty -
                            item.previouslyDamagedQty -
                            damageCount -
                            item.receivedQty;
                        final bool isCompleted = remaining <= 0;

                        return GestureDetector(
                          onTap: isCompleted ? null : () => _selectItem(item),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.blue[50]
                                  : isCompleted
                                      ? Colors.grey[50]
                                      : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.blue[200]!
                                    : isCompleted
                                        ? Colors.grey[200]!
                                        : Colors.grey[200]!,
                                width: isSelected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Text(
                                            item.itemCode,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: isCompleted
                                                  ? Colors.grey[500]
                                                  : Colors.grey[900],
                                            ),
                                          ),
                                          if (isCompleted)
                                            Container(
                                              margin: const EdgeInsets.only(
                                                  left: 8),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.green[50],
                                                border: Border.all(
                                                    color: Colors.green[200]!),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                'Done',
                                                style: TextStyle(
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.green[700],
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (damageCount > 0 ||
                                        item.previouslyDamagedQty > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.orange[50],
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          '${item.previouslyDamagedQty} + $damageCount',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.orange[700],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.itemDescription,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'PO Number',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                          Text(
                                            item.poNumber,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Remaining',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                          Text(
                                            '${(int.tryParse(item.poQty) ?? 0) - item.previouslyDamagedQty - damageCount - item.receivedQty} / ${item.poQty} (Rec:${item.receivedQty} Dmg:${item.previouslyDamagedQty} PO:${item.poNumber})',
                                            style: TextStyle(
                                              fontSize:
                                                  10, // Reduced font size to fit
                                              fontWeight: FontWeight.w600,
                                              color: ((int.tryParse(
                                                                  item.poQty) ??
                                                              0) -
                                                          item.previouslyDamagedQty -
                                                          damageCount -
                                                          item.receivedQty) <=
                                                      0
                                                  ? Colors.red
                                                  : Colors.grey[900],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (isSelected)
                                  Container(
                                    margin: const EdgeInsets.only(top: 8),
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.blue[100],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.touch_app,
                                            size: 14, color: Colors.blue[700]),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Selected - Tap Damage tab to add',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Damage Tab
          selectedItem != null
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Selected Item Info
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: Colors.blue[100],
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.inventory_2,
                                    size: 20,
                                    color: Colors.blue[700],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        selectedItem!.itemCode,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.grey[900],
                                        ),
                                      ),
                                      Text(
                                        selectedItem!.itemDescription,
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
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'PO Number',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                      Text(
                                        selectedItem!.poNumber,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Remaining',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                      Text(
                                        '${(int.tryParse(selectedItem!.poQty) ?? 0) - selectedItem!.previouslyDamagedQty - (itemDamageMap[selectedItem!.itemCode]?.length ?? 0) - selectedItem!.receivedQty} / ${selectedItem!.poQty} (Rec:${selectedItem!.receivedQty} Dmg:${selectedItem!.previouslyDamagedQty} PO:${selectedItem!.poNumber})',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: ((int.tryParse(selectedItem!
                                                              .poQty) ??
                                                          0) -
                                                      selectedItem!
                                                          .previouslyDamagedQty -
                                                      (itemDamageMap[
                                                                  selectedItem!
                                                                      .itemCode]
                                                              ?.length ??
                                                          0) -
                                                      selectedItem!
                                                          .receivedQty) <=
                                                  0
                                              ? Colors.red
                                              : Colors.grey[900],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Damage',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                      Text(
                                        '${itemDamageMap[selectedItem!.itemCode]?.length ?? 0}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.orange,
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

                      // Validation Status
                      if (_isProductCodeValidated)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.green[200]!,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                color: Colors.green[600],
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PRODUCT CODE VALIDATED',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.green[700],
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'You can now scan/enter serial number',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      if (_isProductCodeValidated) const SizedBox(height: 16),

                      // Add Damage Form
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Calculate remaining
                            if (((int.tryParse(selectedItem!.poQty) ?? 0) -
                                    selectedItem!.previouslyDamagedQty -
                                    (itemDamageMap[selectedItem!.itemCode]
                                            ?.length ??
                                        0) -
                                    selectedItem!.receivedQty) <=
                                0)
                              Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red[50],
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.red[200]!),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline,
                                        color: Colors.red[700], size: 20),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'All items for this PO have been accounted for (Received + Damaged). No further entries allowed.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.red[800],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              children: [
                                Icon(Icons.add_circle_outline,
                                    size: 18, color: Colors.green[700]),
                                const SizedBox(width: 8),
                                Text(
                                  'Enter or Scan Details',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[900],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            _buildProductCodeField(
                              controller: productCodeController,
                              label: 'Product Code',
                              hint: 'Type or scan',
                              icon: Icons.qr_code,
                              focusNode: productCodeFocusNode,
                              isMobile: true,
                              isEnabled:
                                  ((int.tryParse(selectedItem!.poQty) ?? 0) -
                                          selectedItem!.previouslyDamagedQty -
                                          (itemDamageMap[selectedItem!.itemCode]
                                                  ?.length ??
                                              0) -
                                          selectedItem!.receivedQty) >
                                      0,
                            ),
                            const SizedBox(height: 12),
                            _buildSerialNoField(
                              controller: serialNoController,
                              label: 'Serial Number',
                              hint: 'Type or scan',
                              icon: Icons.confirmation_number,
                              focusNode: serialNoFocusNode,
                              isMobile: true,
                              isEnabled:
                                  ((int.tryParse(selectedItem!.poQty) ?? 0) -
                                          selectedItem!.previouslyDamagedQty -
                                          (itemDamageMap[selectedItem!.itemCode]
                                                  ?.length ??
                                              0) -
                                          selectedItem!.receivedQty) >
                                      0,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Damage Type',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: damageTypes.map((type) {
                                final isSelected =
                                    selectedDamageType?.name == type.name;
                                return GestureDetector(
                                  onTap: ((int.tryParse(selectedItem!.poQty) ??
                                                  0) -
                                              selectedItem!
                                                  .previouslyDamagedQty -
                                              (itemDamageMap[selectedItem!
                                                          .itemCode]
                                                      ?.length ??
                                                  0) -
                                              selectedItem!.receivedQty) <=
                                          0
                                      ? null
                                      : () => setState(
                                          () => selectedDamageType = type),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? type.color
                                          : type.color.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected
                                            ? type.color
                                            : type.color.withOpacity(0.3),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          type.icon,
                                          size: 14,
                                          color: isSelected
                                              ? Colors.white
                                              : type.color,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          type.name,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: isSelected
                                                ? Colors.white
                                                : type.color,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed:
                                    ((int.tryParse(selectedItem!.poQty) ?? 0) -
                                                selectedItem!
                                                    .previouslyDamagedQty -
                                                (itemDamageMap[selectedItem!
                                                            .itemCode]
                                                        ?.length ??
                                                    0) -
                                                selectedItem!.receivedQty) >
                                            0
                                        ? _addDamageItem
                                        : null,
                                icon: Icon(Icons.add_circle_outline, size: 18),
                                label: Text('Add Damage Entry'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF3B82F6),
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Damage Items List
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    size: 18, color: Colors.orange[700]),
                                const SizedBox(width: 8),
                                Text(
                                  'Damage Entries',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[900],
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.orange[50],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${itemDamageMap[selectedItem!.itemCode]?.length ?? 0}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange[700],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if ((itemDamageMap[selectedItem!.itemCode]
                                        ?.length ??
                                    0) >
                                0)
                              ...(itemDamageMap[selectedItem!.itemCode] ?? [])
                                  .asMap()
                                  .entries
                                  .map((entry) {
                                final index = entry.key;
                                final item = entry.value;
                                return _buildMobileDamageItem(
                                    selectedItem!.itemCode, item, index);
                              }).toList()
                            else
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 24),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.warning_amber_outlined,
                                      size: 40,
                                      color: Colors.grey[300],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No damage entries yet',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey[500],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Remarks
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.note_alt_outlined,
                                    size: 18, color: Colors.purple[700]),
                                const SizedBox(width: 8),
                                Text(
                                  'Additional Remarks',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey[900],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: remarksController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Enter any additional notes...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide:
                                      BorderSide(color: Colors.grey[300]!),
                                ),
                                filled: true,
                                fillColor: Colors.grey[50],
                                contentPadding: const EdgeInsets.all(12),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isSaving ? null : _saveDamageReport,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                          ),
                          child: isSaving
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : const Text(
                                  'Save',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 40),
                    ],
                  ),
                )
              : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.select_all,
                        size: 60,
                        color: Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Select an Item',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Go to Items tab and select an item',
                        style: TextStyle(
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          _tabController.animateTo(0);
                        },
                        child: Text('Go to Items Tab'),
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );
  }

  // ============= HELPER WIDGETS =============
  Widget _buildMobileDamageItem(String itemCode, DamageItem item, int index) {
    final images = damageItemImages[item.id] ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: item.damageType.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  item.damageType.icon,
                  size: 18,
                  color: item.damageType.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Product: ${item.productNo}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue[700],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Serial: ${item.serialNo}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: item.damageType.color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: item.damageType.color.withOpacity(0.3)),
                      ),
                      child: Text(
                        item.damageType.name,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: item.damageType.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Image section
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.photo,
                  size: 16,
                  color: Colors.blue[700],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        images.isEmpty
                            ? 'No images added'
                            : '${images.length} image(s)',
                        style: TextStyle(
                          fontSize: 11,
                          color: images.isEmpty
                              ? Colors.grey[500]
                              : Colors.blue[600],
                        ),
                      ),
                    ],
                  ),
                ),
                // Image action buttons
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.camera_alt,
                          size: 20, color: Colors.blue[600]),
                      onPressed: () => _showImageOptions(item.id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Take photo',
                    ),
                    IconButton(
                      icon: Icon(Icons.photo_library,
                          size: 20, color: Colors.green[600]),
                      onPressed: () => _chooseFromGallery(item.id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Choose from gallery',
                    ),
                    IconButton(
                      icon: Icon(Icons.visibility,
                          size: 20,
                          color: images.isEmpty
                              ? Colors.grey[400]
                              : Colors.purple[600]),
                      onPressed:
                          images.isEmpty ? null : () => _viewImages(item.id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip:
                          images.isEmpty ? 'No images to view' : 'View images',
                    ),
                    IconButton(
                      icon:
                          Icon(Icons.delete, size: 20, color: Colors.red[600]),
                      onPressed: () => _removeDamageItem(itemCode, index),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Remove this entry',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.blue[700]),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[500],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyFormField({
    required String label,
    required String value,
    required IconData icon,
    required bool isMobile,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isMobile ? 13 : 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(isMobile ? 10 : 12),
            border: Border.all(color: Colors.grey[300]!),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 14 : 16,
            vertical: isMobile ? 12 : 14,
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.grey[500], size: isMobile ? 18 : 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value.isNotEmpty ? value : 'Select an item first',
                  style: TextStyle(
                    fontSize: isMobile ? 12 : 13,
                    color: value.isNotEmpty
                        ? const Color(0xFF1F2937)
                        : Colors.grey[400],
                    fontWeight:
                        value.isNotEmpty ? FontWeight.w500 : FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileInfoItem(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey[500],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }

  // ============= SAVE DAMAGE REPORT =============
  Future<void> _saveDamageReport({bool isFinishing = false}) async {
    bool hasDamageItems = itemDamageMap.values.any((items) => items.isNotEmpty);

    if (!hasDamageItems) {
      if (isFinishing) {
        // If finishing with no items, just finish
        _finishDamageReport();
        return;
      }
      _showError('Please add at least one damage item');
      return;
    }

    setState(() => isSaving = true);

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final damageInsertUrl = '$ipAddress/inbound_product_damage_insert/';

      int totalRowsInserted = 0;
      List<String> headers = []; // To track successful saves for cleaning

      // Iterate through each item code that has damage entries
      for (var entry in itemDamageMap.entries) {
        final itemCode = entry.key;
        final damageItems = entry.value;

        if (damageItems.isEmpty) continue;

        // Get reference item for this group (first one)
        final firstDamageItem = damageItems.first;

        List<Map<String, dynamic>> itemDetailsList = [];
        List<String> uploadErrors = [];

        // Process images and details for THIS item group
        for (var i = 0; i < damageItems.length; i++) {
          final item = damageItems[i];
          final images = damageItemImages[item.id] ?? [];

          String minioLocation = '';

          // Upload images
          if (images.isNotEmpty) {
            final uploadResult = await _uploadDamageImagesToMinio(
              widget.gatepassItem['GatePass_No']?.toString() ?? '',
              widget.containerNo,
              widget.gatepassItem['Doc_No']?.toString() ?? '',
              item.poNumber,
              item.itemCode,
              item.serialNo,
              item.productNo,
              images,
              item.damageType.name,
            );

            if (uploadResult['success'] == true) {
              minioLocation = uploadResult['minio_location']?.toString() ?? '';
            } else {
              uploadErrors.add('Item ${i + 1}: ${uploadResult['error']}');
              minioLocation = 'damage_images/${item.id}_$i';
            }
          }

          itemDetailsList.add({
            'Damage_Type': item.damageType.name,
            'Damage_ProductNo': item.productNo,
            'Damage_serailNo':
                item.serialNo.trim().isEmpty ? null : item.serialNo.trim(),
            'Damage_Image_Count': images.length,
            'Damage_Image_Location': minioLocation,
          });
        }

        // Prepare Payload for this Item Code
        String poNumber = firstDamageItem.poNumber;
        if (poNumber.isEmpty && widget.gatepassItem.containsKey('PO_Number')) {
          poNumber = widget.gatepassItem['PO_Number']?.toString() ?? '';
        }

        // Common Fields
        final currentDate =
            DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
        // ... (Receiver logic same as before, simplified) ...
        String receiverNo = widget.gatepassItem['Receiver_No']?.toString() ??
            widget.gatepassItem['Inbound_Receiver_No']?.toString() ??
            widget.gatepassItem['Inound_Reciverd_No']?.toString() ??
            saveloginno ??
            '800016';

        String receiverName =
            widget.gatepassItem['Recevicer_Name']?.toString() ??
                widget.gatepassItem['Inbound_Receiver_Name']?.toString() ??
                widget.gatepassItem['Inound_Reciverd_Name']?.toString() ??
                saveloginname ??
                '';

        String bayanNo = widget.gatepassItem['Bayan_No']?.toString() ??
            widget.gatepassItem['bayan_no']?.toString() ??
            '5';

        final requestBody = {
          'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
          'Date': currentDate,
          'Container_No': widget.containerNo,
          'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
          'Po_Number': poNumber,
          'Bayan_No': bayanNo,
          'Item_Code': itemCode, // SPECIFIC item code
          'ItemDesc': firstDamageItem.itemDescription,
          'PO_QTY': firstDamageItem.poQty,
          'Prod_Part': (await _checkPOType(poNumber)),
          'Supplier_No': widget.gatepassItem['Supplier_No']?.toString() ?? '',
          'Supplier_Name':
              widget.gatepassItem['Supplier_Name']?.toString() ?? '',
          'Inbound_Initiator_No':
              widget.gatepassItem['Inbound_Initiator_No']?.toString() ?? '',
          'Inbound_Initiator_Name':
              widget.gatepassItem['Inbound_Initiator_Name']?.toString() ?? '',
          'Receiver_No': receiverNo,
          'Recevicer_Name': receiverName,
          'Gate_Pass_Generated_ByNo': saveloginno ?? '',
          'Gate_Pass_Generated_ByName': saveloginname ?? '',
          'Po_Damage_QTY': itemDetailsList.length.toString(),
          'Po_Scanned_Qty': '0',
          'Status': 'Damaged',
          'Created_By': saveloginname ?? '',
          'Item_Details': itemDetailsList,
        };

        // Send Request
        print('📦 Request Body: ${json.encode(requestBody)}');
        print('👤 User: $saveloginname ($saveloginno)');

        final response = await http
            .post(
              Uri.parse(damageInsertUrl),
              headers: {'Content-Type': 'application/json'},
              body: json.encode(requestBody),
            )
            .timeout(const Duration(seconds: 45));

        print('Add Damage Response Status: ${response.statusCode}');
        print('Add Damage Response Body: ${response.body}');

        if (response.statusCode == 200 || response.statusCode == 201) {
          final res = json.decode(response.body);
          if (res['status'] == 'success') {
            totalRowsInserted += (res['rows_inserted'] as int? ?? 0);
            headers.add(itemCode); // Mark this item code as saved
          } else {
            throw Exception('Failed to save $itemCode: ${res['message']}');
          }
        } else {
          throw Exception(
              'Server error saving $itemCode: ${response.statusCode}\nBody: ${response.body}');
        }
      } // End Loop

      // If we got here, at least some items saved
      if (!mounted) return;
      _showSuccess('Saved $totalRowsInserted items successfully');

      // Navigate to Items List tab (Index 0)
      if (_tabController.length > 0) {
        _tabController.animateTo(0);
      }

      // Clear saved items from and update local counts
      setState(() {
        for (var code in headers) {
          // 1. Update the 'Previously Damaged' count for this item
          try {
            final item = itemDetails.firstWhere((i) => i.itemCode == code);
            final newlySavedCount = itemDamageMap[code]?.length ?? 0;
            item.previouslyDamagedQty += newlySavedCount;
            print('✅ Updated local damage count for $code: +$newlySavedCount');
          } catch (e) {
            print('⚠️ Could not find item $code to update local count');
          }

          // 2. Remove from pending map
          itemDamageMap[code]?.clear();
          itemDamageMap.remove(code);
        }
        // Clear images? Too complex. Just keeping map consistent
      });

      widget.updateContainerStatus(widget.containerNo, 'productDamage');

      if (!mounted) return;

      if (isFinishing) {
        await _finishDamageReport();
      }
    } catch (e) {
      print('Error saving: $e');
      if (mounted) _showErrorDialog('Save Failed', 'Error: $e');
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Future<void> _finishDamageReport() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/close_damage_report/';

      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'Doc_No': widget.gatepassItem['Doc_No']?.toString() ?? '',
          'Container_No': widget.containerNo,
          'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
          'Status': 'Closed',
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200 &&
          json.decode(response.body)['status'] == 'success') {
        _showSuccess('Report saved and closed successfully');
        if (mounted) Navigator.pop(context);
      } else if (response.statusCode == 404) {
        // API is missing on server, but items were saved. Proceed conditionally.
        print('Warning: close_damage_report API not found (404)');
        _showSuccess('Saved items. (Note: Server "Close" API missing)');
        if (mounted) Navigator.pop(context);
      } else {
        _showError('Failed to close report (Status: ${response.statusCode})');
      }
    } catch (e) {
      if (mounted) _showError('Error closing report: $e');
    }
  }

  Future<void> _saveAndFinish() async {
    await _saveDamageReport(isFinishing: true);
  }

  Future<Map<String, dynamic>> _uploadDamageImagesToMinio(
    String gatepassNo,
    String containerNo,
    String docNo,
    String poNumber,
    String itemCode,
    String damageSerialNo,
    String productNo,
    List<Uint8List> images,
    String damageType,
  ) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/upload-product-damage-images/';

      // Prepare images for upload
      List<Map<String, dynamic>> imagesData = [];

      for (int i = 0; i < images.length; i++) {
        final imageBytes = images[i];
        final base64Image = base64Encode(imageBytes);

        imagesData.add({
          'image_index': i + 1,
          'image_data': base64Image,
          'image_name': 'damage_${damageType}_${i + 1}.jpg',
          'damage_type': damageType,
        });
      }

      final requestBody = {
        'gatepass_no': gatepassNo,
        'container_no': containerNo,
        'doc_no': docNo,
        'po_number': poNumber,
        'item_code': itemCode,
        'damage_serial_no': damageSerialNo,
        'product_no': productNo,
        'images': imagesData,
      };

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(requestBody),
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);

        if (responseData['status'] == 'success') {
          return {
            'success': true,
            'minio_location': responseData['minio_location'],
            'image_count': responseData['image_count'],
            'urls': responseData['urls'],
          };
        } else {
          return {
            'success': false,
            'error': responseData['message'],
          };
        }
      } else {
        return {
          'success': false,
          'error': 'Server error: ${response.statusCode}',
        };
      }
    } catch (e) {
      print('Error uploading images to MinIO: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  Future<String> _checkPOType(String poNumber) async {
    try {
      final poDetails = await _fetchPODetails(poNumber);
      if (poDetails.isNotEmpty) {
        final item = poDetails[0];
        if (item['PROD_PART'] != null) {
          final prodPart = item['PROD_PART'].toString().toUpperCase();
          if (prodPart.contains('PART') ||
              prodPart.isEmpty ||
              prodPart == 'NULL' ||
              prodPart == 'NA') {
            return 'SPARE';
          } else {
            return 'PRODUCT';
          }
        }
      }
      return 'SPARE';
    } catch (e) {
      return 'SPARE';
    }
  }

  Future<List<dynamic>> _fetchPODetails(String poNumber) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/get_pending_po/?po_number=$poNumber';

      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data;
      } else {
        print('Failed to fetch PO details: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error fetching PO details: $e');
      return [];
    }
  }

  @override
  Widget build(BuildContext context) {
    return _isMobile ? _buildMobileLayout() : _buildWebLayout();
  }
}

class DamageItem {
  final int id;
  final String productNo;
  final String serialNo;
  final DamageType damageType;
  final List<Uint8List> images;
  final String itemCode;
  final String itemDescription;
  final String poNumber;
  final String poQty;

  DamageItem({
    required this.id,
    required this.productNo,
    required this.serialNo,
    required this.damageType,
    required this.images,
    required this.itemCode,
    required this.itemDescription,
    required this.poNumber,
    required this.poQty,
  });
}

class DamageType {
  final String name;
  final Color color;
  final IconData icon;

  DamageType(this.name, this.color, this.icon);
}

class ItemDetail {
  final String itemCode;
  final String itemDescription;
  final String poNumber;
  final String poQty;
  int previouslyDamagedQty;
  int receivedQty; // Added receivedQty

  ItemDetail({
    required this.itemCode,
    required this.itemDescription,
    required this.poNumber,
    required this.poQty,
    this.previouslyDamagedQty = 0,
    this.receivedQty = 0,
  });
}

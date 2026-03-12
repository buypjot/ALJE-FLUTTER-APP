import 'dart:async';

import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/constaints.dart';
import 'package:aljeflutterapp/mainsidebar/mainSidebar.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/components/Style.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MobileScan extends StatefulWidget {
  final Map<String, dynamic> item;

  const MobileScan({super.key, required this.item});

  @override
  State<MobileScan> createState() => _MobileScanState();
}

class _MobileScanState extends State<MobileScan> {
  final TextEditingController _productNoController = TextEditingController();
  final TextEditingController _serialNoController = TextEditingController();
  final ValueNotifier<int> rebuildNotifier = ValueNotifier(0);
  final FocusNode _productNoFocus = FocusNode();
  final FocusNode _serialNoFocus = FocusNode();
  final FocusNode addButtonFocus = FocusNode();

  bool _autoScanEnabled = false;
  bool _isProductScanComplete = false;
  MobileScannerController? _scannerController;

  int get scannedCount => scannedProducts.length;
  int get damageCount => scannedProducts.where((p) => p['damage']).length;

  List<Map<String, dynamic>> scannedProducts = [];

  @override
  void dispose() {
    _productNoController.dispose();
    _serialNoController.dispose();
    _productNoFocus.dispose();
    _serialNoFocus.dispose();
    _scannerController?.dispose();
    _scanTimer?.cancel();

    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    fetchLastPickId();
    fetchAccessControl();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scanMode == 0 && _productNoController != "") {
        FocusScope.of(context).requestFocus(_productNoFocus);
      }
    });
  }

  String PickID = '';
  bool isLoading = true;

  Future<void> fetchLastPickId() async {
    setState(() {
      isLoading = true;
    });

    final IpAddress = await getActiveInbound_IpAddress();
    final url = '$IpAddress/generate_PickId/';

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        String lastPickID = data['PICK_ID']?.toString() ?? '';

        if (lastPickID.isNotEmpty) {
          RegExp regExp = RegExp(r'^([A-Z]{2})(\d{2})(\d{2})(\d+)$');
          Match? match = regExp.firstMatch(lastPickID);

          if (match != null) {
            String prefix = match.group(1)!;
            String year = match.group(2)!;
            String month = match.group(3)!;
            int lastNumber = int.parse(match.group(4)!);
            int newNumber = lastNumber + 1;

            int numberLength = match.group(4)!.length;
            String newNumberStr =
                newNumber.toString().padLeft(numberLength, '0');

            setState(() {
              PickID = '$prefix$year$month$newNumberStr';
            });
          } else {
            setState(() {
              PickID = lastPickID;
            });
          }
        } else {
          final now = DateTime.now();
          setState(() {
            PickID =
                "IC${now.year % 100}${now.month.toString().padLeft(2, '0')}0001";
          });
        }
      } else {
        setState(() {
          PickID = "PICKID_ERR";
        });
      }
    } catch (e) {
      setState(() {
        PickID = "PICK_EXC";
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  String token = '';

  Future<void> fetchTokenwithCusid() async {
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      // Send a GET request to fetch the REQ_ID and token from the server
      final response = await http.get(
        Uri.parse('$IpAddress/Pick_ID_generate-token/'),
      );

      if (response.statusCode == 200) {
        var data = jsonDecode(response.body);

        // Get full REQ_ID string like "REQ_25_04_4"
        String PICK_ID = data['PICK_ID']?.toString() ?? '';
        token = data['TOKEN'] ?? 'No Token found'; // correct key spelling

        setState(() {
          // You can set any state variables if needed
        });

        print('PICK_ID: $PICK_ID  token: $token');

        // Save to shared preferences
        // await saveToSharedPreferences(reqID, token);
      } else {
        print('Failed to fetch data. Status code: ${response.statusCode}');
      }
    } catch (e) {
      print('Error: $e');
    }
  }

  List<String> accessControl = [];
  Future<List<String>> fetchAccessControl() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? lableRoleIDList = prefs.getString('departmentid');
    String? salesloginnoStr = prefs.getString('salesloginno');

    final IpAddress = await getActiveInbound_IpAddress();

    final String url =
        "$IpAddress/get_submenu_list/$lableRoleIDList/$salesloginnoStr/";
    print("Fetching submenu list from: $url");

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        if (data.containsKey('submenu')) {
          // Update accessControl with fetched submenu list
          accessControl = List<String>.from(data['submenu']);
        }

        print("Fetched accessControl: $accessControl"); // Debugging output
      } else {
        print("Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching submenu list: $e");
    }

    return accessControl; // ✅ Added return statement
  }

  bool _isProcessing = false;
  String _scanStatusMessage = '';
  Timer? _scanTimer;
  int _scanMode = 0; // 0 = Barcode, 1 = Cam/Manual

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: SingleChildScrollView(
            // Make title scrollable
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Icon(Icons.document_scanner, color: Colors.blue[800]),
                const SizedBox(width: 8),
                Text(
                  Responsive.isMobile(context) ? '' : 'Mobile Scan',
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
        body: Theme(
          data: Theme.of(context).copyWith(
            scrollbarTheme: ScrollbarThemeData(
              thumbColor: MaterialStateProperty.all(
                  const Color.fromARGB(255, 87, 86, 86)),
              trackColor: MaterialStateProperty.all(Colors.grey.shade300),
              thickness: MaterialStateProperty.all(6),
              radius: const Radius.circular(8),
            ),
          ),
          child: Scrollbar(
            thumbVisibility: true,
            trackVisibility: true,
            interactive: true,
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    _buildInfoCard(),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                    const Text(
                      'Product Scan',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Transform.scale(
                          scale: 0.8,
                          child: Radio(
                            value: 0,
                            groupValue: _scanMode,
                            onChanged: (value) {
                              setState(() {
                                _scanMode = value!;
                                if (_scanMode == 0) {
                                  // Delay required to allow widget to build before focusing
                                  Future.delayed(Duration(milliseconds: 300),
                                      () {
                                    FocusScope.of(context)
                                        .requestFocus(_productNoFocus);
                                  });
                                }
                              });
                            },
                          ),
                        ),
                        Text("Barcode", style: TextStyle(fontSize: 13)),
                        SizedBox(width: 10),
                        Transform.scale(
                          scale: 0.8,
                          child: Radio(
                            value: 1,
                            groupValue: _scanMode,
                            onChanged: (value) {
                              setState(() {
                                _scanMode = value!;
                              });
                            },
                          ),
                        ),
                        Text("Cam/Manual", style: TextStyle(fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 10),

                    _buildInputFields(),
                    // Location display widget
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: InkWell(
                        onTap: () async {
                          final bool saved = await _showDamageLocationDialog();
                          if (saved) {
                            setState(() {});
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on,
                                size: 16,
                                color: Colors.blue.shade700,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _commonDamageLocation != null
                                      ? '${_commonDamageLocation?['rack']}-${_commonDamageLocation?['bin']}-${_commonDamageLocation?['shelf']}'
                                      : 'Tap to set location',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _commonDamageLocation != null
                                        ? Colors.black
                                        : Colors.grey,
                                    fontStyle: _commonDamageLocation == null
                                        ? FontStyle.italic
                                        : null,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.edit,
                                size: 14,
                                color: Colors.grey,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    ValueListenableBuilder(
                      valueListenable: rebuildNotifier,
                      builder: (context, value, child) {
                        return _buildProductTable();
                      },
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                    _buildSummarySection(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          width: 80,
                          child: ElevatedButton(
                            onPressed: () async {
                              await _saveAndUpdateScanData(); // Combined operation
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: buttonColor,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(0),
                              ),
                            ),
                            child: const Text(
                              'Save',
                              style: commonWhiteStyle,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ));
  }

  void _fieldFocusChange(
      BuildContext context, FocusNode currentFocus, FocusNode nextFocus) {
    currentFocus.unfocus();
    FocusScope.of(context).requestFocus(nextFocus);
  }

  bool _hasShownQtyWarning = false;

  Widget _buildInputFields() {
    Timer? _typingTimer;
    Timer? _serialTypingTimer; // Add this as a class member variable
    bool _isAdding = false; // Add this flag to prevent multiple additions

    if (Responsive.isDesktop(context)) {
      // Web layout - horizontal
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 200,
            height: 35,
            child: TextField(
              controller: _productNoController,
              focusNode: _productNoFocus,
              onSubmitted: (val) {
                _fieldFocusChange(context, _productNoFocus, _serialNoFocus);
              },
              onChanged: (value) {
                final input = value.trim().replaceAll(RegExp(r'[\n\r]'), '');
                final remainingQty =
                    int.tryParse(widget.item['remainingQty'].toString()) ?? 0;

                if (scannedProducts.length >= remainingQty) {
                  if (!_hasShownQtyWarning) {
                    _hasShownQtyWarning = true;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'You cannot scan more than the remaining quantity',
                          style: TextStyle(fontSize: 12),
                        ),
                        backgroundColor: Colors.orange,
                        duration: Duration(seconds: 2),
                      ),
                    );

                    // Clear input and unfocus
                    _productNoController.clear();
                    FocusScope.of(context).unfocus();

                    // Reset the flag after delay
                    Future.delayed(const Duration(seconds: 2), () {
                      _hasShownQtyWarning = false;
                    });
                  }
                  return;
                }

                if (_scanMode == 0) {
                  _typingTimer?.cancel();
                  _typingTimer = Timer(const Duration(milliseconds: 500), () {
                    if (input.isNotEmpty) {
                      FocusScope.of(context).requestFocus(_serialNoFocus);
                    }
                  });
                }
              },
              decoration: InputDecoration(
                labelText: 'Product No',
                labelStyle: const TextStyle(fontSize: 12),
                border: const OutlineInputBorder(),
                suffixIcon: (_scanMode == 1)
                    ? IconButton(
                        icon: const Icon(Icons.camera_alt,
                            size: 20, color: Colors.green),
                        onPressed: () {
                          _autoScanEnabled = true;
                          _openScanner(_productNoController, _serialNoFocus,
                              isAutoScan: true);
                        },
                      )
                    : null,
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 200,
            height: 35,
            child: TextField(
              controller: _serialNoController,
              focusNode: _serialNoFocus,
              onSubmitted: (val) {
                _fieldFocusChange(context, _serialNoFocus, addButtonFocus);
              },
              onChanged: (value) async {
                final input = value.trim().replaceAll(RegExp(r'[\n\r]'), '');
                if (input.isEmpty) return;

                _serialTypingTimer?.cancel();

                _serialTypingTimer =
                    Timer(const Duration(milliseconds: 500), () async {
                  final serialNo = _serialNoController.text.trim();

                  // Check for duplicate serial number
                  if (scannedProducts.any((p) => p['serialNo'] == serialNo)) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Serial number "$serialNo" already scanned!',
                            style: TextStyle(fontSize: 12),
                          ),
                          backgroundColor: Colors.orange,
                          duration: Duration(seconds: 2),
                        ),
                      );
                      _serialNoController.clear(); // ✅ Clear the input field
                      FocusScope.of(context)
                          .requestFocus(_serialNoFocus); // optional: refocus
                    }
                    return; // ❌ Exit early if duplicate
                  }

                  // Prevent parallel submissions
                  if (_isAdding) return;

                  _isAdding = true;
                  try {
                    await _addProductWithProcessing(); // Your function to add product

                    _productNoController.clear();
                    _serialNoController.clear();

                    await Future.delayed(const Duration(milliseconds: 50));

                    if (mounted) {
                      FocusScope.of(context).requestFocus(_productNoFocus);
                    }
                  } finally {
                    _isAdding = false;
                  }
                });
              },
              decoration: InputDecoration(
                labelText: 'Serial No',
                labelStyle: const TextStyle(fontSize: 12),
                border: const OutlineInputBorder(),
                suffixIcon: (_scanMode == 1)
                    ? IconButton(
                        icon: const Icon(Icons.camera_alt,
                            size: 20, color: Colors.green),
                        onPressed: () {
                          _autoScanEnabled = true;
                          _openScanner(_serialNoController, _serialNoFocus,
                              isAutoScan: true);
                        },
                      )
                    : null,
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          if (_scanMode == 1)
            SizedBox(
              width: 80,
              height: 33,
              child: ElevatedButton(
                focusNode: addButtonFocus,
                style: ElevatedButton.styleFrom(
                  backgroundColor: buttonColor,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                onPressed:
                    _canAddMoreProducts() ? _addProductWithProcessing : null,
                child: const Text('Add', style: commonWhiteStyle),
              ),
            ),
        ],
      );
    } else {
      // Mobile layout - vertical
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            height: 35,
            child: TextField(
              controller: _productNoController,
              focusNode: _productNoFocus,
              onSubmitted: (val) {
                _fieldFocusChange(context, _productNoFocus, _serialNoFocus);
              },
              onChanged: (value) {
                final input = value.trim().replaceAll(RegExp(r'[\n\r]'), '');
                final remainingQty =
                    int.tryParse(widget.item['remainingQty'].toString()) ?? 0;

                if (scannedProducts.length >= remainingQty) {
                  if (!_hasShownQtyWarning) {
                    _hasShownQtyWarning = true;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'You cannot scan more than the remaining quantity',
                          style: TextStyle(fontSize: 12),
                        ),
                        backgroundColor: Colors.orange,
                        duration: Duration(seconds: 2),
                      ),
                    );

                    // Clear input and unfocus
                    _productNoController.clear();
                    FocusScope.of(context).unfocus();

                    // Reset the flag after delay
                    Future.delayed(const Duration(seconds: 2), () {
                      _hasShownQtyWarning = false;
                    });
                  }
                  return;
                }

                if (_scanMode == 0) {
                  _typingTimer?.cancel();
                  _typingTimer = Timer(const Duration(milliseconds: 500), () {
                    if (input.isNotEmpty) {
                      FocusScope.of(context).requestFocus(_serialNoFocus);
                    }
                  });
                }
              },
              decoration: InputDecoration(
                  labelText: 'Product No',
                  labelStyle: const TextStyle(fontSize: 12),
                  border: const OutlineInputBorder(),
                  suffixIcon: (_scanMode == 1)
                      ? IconButton(
                          icon: const Icon(
                            Icons.camera_alt,
                            size: 20,
                            color: Colors.green,
                          ),
                          onPressed: () {
                            _autoScanEnabled = true;
                            _openScanner(_productNoController, _serialNoFocus,
                                isAutoScan: true);
                          },
                        )
                      : null),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 35,
            child: TextField(
              controller: _serialNoController,
              focusNode: _serialNoFocus,
              onSubmitted: (val) {
                _fieldFocusChange(context, _serialNoFocus, addButtonFocus);
              },
              onChanged: (value) async {
                final input = value.trim().replaceAll(RegExp(r'[\n\r]'), '');
                if (input.isEmpty) return;

                _serialTypingTimer?.cancel();

                _serialTypingTimer =
                    Timer(const Duration(milliseconds: 500), () async {
                  final serialNo = _serialNoController.text.trim();

                  // Check for duplicate serial number
                  if (scannedProducts.any((p) => p['serialNo'] == serialNo)) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Serial number "$serialNo" already scanned!',
                            style: TextStyle(fontSize: 12),
                          ),
                          backgroundColor: Colors.orange,
                          duration: Duration(seconds: 2),
                        ),
                      );
                      _serialNoController.clear(); // ✅ Clear the input field
                      FocusScope.of(context)
                          .requestFocus(_serialNoFocus); // optional: refocus
                    }
                    return; // ❌ Exit early if duplicate
                  }

                  // Prevent parallel submissions
                  if (_isAdding) return;

                  _isAdding = true;
                  try {
                    await _addProductWithProcessing(); // Your function to add product

                    _productNoController.clear();
                    _serialNoController.clear();

                    await Future.delayed(const Duration(milliseconds: 50));

                    if (mounted) {
                      FocusScope.of(context).requestFocus(_productNoFocus);
                    }
                  } finally {
                    _isAdding = false;
                  }
                });
              },
              decoration: InputDecoration(
                  labelText: 'Serial No',
                  labelStyle: const TextStyle(fontSize: 12),
                  border: const OutlineInputBorder(),
                  suffixIcon: (_scanMode == 1)
                      ? IconButton(
                          icon: const Icon(
                            Icons.camera_alt,
                            size: 20,
                            color: Colors.green,
                          ),
                          onPressed: () {
                            _autoScanEnabled = true;
                            _openScanner(_serialNoController, _serialNoFocus,
                                isAutoScan: true);
                          },
                        )
                      : null),
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          if (_scanMode == 1)
            SizedBox(
              width: 80,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: buttonColor,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                onPressed: _addProductWithProcessing,
                child: const Text('Add', style: commonWhiteStyle),
              ),
            ),
        ],
      );
    }
  }

  void _openScanner(TextEditingController controller, FocusNode focusNode,
      {required bool isAutoScan}) {
    bool isScanned = false;
    _scannerController = MobileScannerController();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade700,
                  borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      controller == _productNoController
                          ? 'Scan Product Code'
                          : 'Scan Serial Number',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () {
                        _scanTimer?.cancel();
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Status message
              if (_scanStatusMessage.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _scanStatusMessage,
                      style: TextStyle(
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.bold),
                    )),
              const SizedBox(height: 8),
              // Scanner preview with processing indicator
              Stack(
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300, width: 1),
                    ),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _isProcessing
                          ? Center(
                              child: CircularProgressIndicator(
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.blue.shade700),
                              ),
                            )
                          : MobileScanner(
                              controller: _scannerController!,
                              onDetect: (BarcodeCapture capture) async {
                                if (isScanned || _isProcessing) return;
                                isScanned = true;

                                final String? scannedCode =
                                    capture.barcodes.first.rawValue;

                                if (scannedCode != null &&
                                    scannedCode.isNotEmpty) {
                                  setState(() {
                                    _isProcessing = true;
                                    _scanStatusMessage = controller ==
                                            _productNoController
                                        ? 'Product code scanned successfully!'
                                        : 'Serial number scanned successfully!';
                                  });

                                  // Update the controller text
                                  controller.text = scannedCode;

                                  // Close current scanner
                                  Navigator.of(context).pop();

                                  if (controller == _productNoController) {
                                    // Product code scanned - open serial scanner after 2 seconds
                                    _scanTimer =
                                        Timer(const Duration(seconds: 1), () {
                                      if (mounted) {
                                        setState(() {
                                          _isProcessing = false;
                                          _scanStatusMessage = '';
                                        });
                                        _openScanner(
                                            _serialNoController, _serialNoFocus,
                                            isAutoScan: true);
                                      }
                                    });
                                  } else if (controller ==
                                      _serialNoController) {
                                    // Serial number scanned - add product after processing
                                    await _addProductWithProcessing();

                                    // Check if more items need scanning
                                    if (widget.item['shippedQty'] >
                                        scannedProducts.length) {
                                      _scanTimer =
                                          Timer(const Duration(seconds: 1), () {
                                        if (mounted) {
                                          setState(() {
                                            _isProcessing = false;
                                            _scanStatusMessage = '';
                                          });
                                          _productNoController.clear();
                                          _serialNoController.clear();
                                          _openScanner(_productNoController,
                                              _serialNoFocus,
                                              isAutoScan: true);
                                        }
                                      });
                                    } else {
                                      setState(() {
                                        _isProcessing = false;
                                        _scanStatusMessage = '';
                                      });
                                    }
                                  }
                                }
                              },
                            ),
                    ),
                  ),
                  if (!_isProcessing)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: ScannerOverlayPainter(
                          borderColor: Colors.green,
                          borderRadius: 10,
                          borderWidth: 5,
                          borderLength: 30,
                          cutOutSize: MediaQuery.of(context).size.width * 0.7,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              // Manual entry option
              TextButton(
                onPressed: () {
                  _scanTimer?.cancel();
                  Navigator.of(context).pop();
                  focusNode.requestFocus();
                },
                child: Text(
                  'Enter Code Manually',
                  style: TextStyle(
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    ).then((_) {
      _scannerController?.dispose();
      _scannerController = null;
    });
  }

  bool _canAddMoreProducts() {
    final remainingQty = widget.item['remainingQty'] ?? 0;
    return scannedProducts.length < remainingQty;
  }

  Future<void> _addProductWithProcessing() async {
    final productNo = _productNoController.text.trim();
    final serialNo = _serialNoController.text.trim();

    // Validate inputs before showing dialog
    if (productNo.isEmpty || serialNo.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Please enter both product and serial numbers')),
        );
      }
      return;
    }

    if (!_canAddMoreProducts()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You cannot scan more than ${widget.item['remainingQty']} items',
              style: TextStyle(fontSize: 12),
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (scannedProducts.any((p) => p['serialNo'] == serialNo)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This serial number already exists')),
        );
      }
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Center(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: EdgeInsets.all(20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Colors.green.shade700),
                  ),
                ),
                SizedBox(width: 10),
                Text('Processing...', style: TextStyle(fontSize: 11)),
              ],
            ),
          ),
        );
      },
    );
    try {
      await Future.delayed(
          const Duration(milliseconds: 500)); // Simulate processing

      setState(() {
        scannedProducts.add({
          'sNo': scannedProducts.length + 1,
          'productNo': productNo,
          'serialNo': serialNo,
          'damage': false,
          'damageLocation': null,
        });
        _scanStatusMessage = 'Added successfully';
      });

      _productNoController.clear();
      _serialNoController.clear();

      if (!_autoScanEnabled) {
        _productNoFocus.requestFocus();
      }
    } finally {
      // Dismiss the dialog
      if (mounted) Navigator.of(context, rootNavigator: true).pop();

      // Reset processing state
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Widget _buildInfoCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: Colors.grey.shade100,
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dense information grid
            GridView.count(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              crossAxisCount: Responsive.isDesktop(context) ? 5 : 2,
              childAspectRatio: Responsive.isDesktop(context) ? 3.5 : 3,
              children: [
                _buildDetailItem(Icons.local_shipping, 'Pick ID', PickID),
                _buildDetailItem(Icons.numbers, 'PO No.', widget.item['poNo']),
                _buildDetailItem(
                    Icons.store, 'Franchise', widget.item['franchise']),
                _buildDetailItem(
                    Icons.category, 'Family', widget.item['family']),
                _buildDetailItem(
                    Icons.qr_code, 'Item Code', widget.item['itemCode']),
                _buildDetailItem(Icons.format_list_numbered, 'Shipped',
                    widget.item['shippedQty']),
                _buildDetailItem(Icons.local_shipping, 'Container',
                    widget.item['containerNo']),
                _buildDetailItem(
                    Icons.inventory, 'Assigned', widget.item['assignedqty']),
                _buildDetailItem(
                    Icons.pending, 'Pending', widget.item['remainingQty']),
                if (Responsive.isDesktop(context))
                  _buildDetailItem(Icons.calendar_today, 'Date',
                      '${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem(IconData icon, String label, dynamic value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 14,
              color: Colors.blueGrey.shade600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: Responsive.isDesktop(context) ? 10 : 12,
                    color: Colors.blueGrey.shade500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value?.toString() ?? '--',
                  style: TextStyle(
                    fontSize: Responsive.isDesktop(context) ? 10 : 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.blueGrey.shade800,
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

  Widget _buildProductTable() {
    if (scannedProducts.isEmpty) {
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: Text(
              'No products scanned yet',
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(0),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with Cancel All button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.list_alt, color: Colors.blue.shade700, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Scanned Products (${scannedProducts.length})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Product list
            ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              itemCount: scannedProducts.length,
              separatorBuilder: (context, index) => const Divider(height: 16),
              itemBuilder: (context, index) {
                final product = scannedProducts[index];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Product info
                    Row(
                      children: [
                        Text(
                          '${product['sNo']}.',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Product Code : ${product['productNo'] ?? ''}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                'Serial No : ${product['serialNo'] ?? ''}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Damage indicator
                        Row(
                          children: [
                            InkWell(
                              onTap: () {
                                setState(() {
                                  scannedProducts[index]['damage'] =
                                      !scannedProducts[index]['damage'];
                                  if (!scannedProducts[index]['damage']) {
                                    scannedProducts[index]['damageLocation'] =
                                        null;
                                  }
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: product['damage']
                                      ? Colors.red.shade50
                                      : Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: product['damage']
                                        ? Colors.red.shade200
                                        : Colors.green.shade200,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      product['damage']
                                          ? Icons.warning_amber_rounded
                                          : Icons.check_circle,
                                      size: 14,
                                      color: product['damage']
                                          ? Colors.red
                                          : Colors.green,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      product['damage'] ? 'Damaged' : 'OK',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: product['damage']
                                            ? Colors.red
                                            : Colors.green,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Delete icon for individual item
                            IconButton(
                              icon: const Icon(Icons.cancel, size: 20),
                              color: Colors.red,
                              onPressed: () {
                                setState(() {
                                  scannedProducts.removeAt(index);
                                  // Update serial numbers after deletion
                                  for (var i = index;
                                      i < scannedProducts.length;
                                      i++) {
                                    scannedProducts[i]['sNo'] = i + 1;
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmationDialog(BuildContext context, int index) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Remove Product"),
          content: const Text("Are you sure you want to remove this product?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Product removed')),
                );
              },
              child: const Text("Remove", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummarySection() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Scanned: $scannedCount/${widget.item['remainingQty'] ?? 0}',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        Text(
          'Damage: $damageCount',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Map<String, String>? _commonDamageLocation;
  bool _locationSet = false;

// Dialog function
  Future<bool> _showDamageLocationDialog() async {
    final IpAddress = await getActiveInbound_IpAddress();

    // Initialize with current values or empty
    String selectedRack = _commonDamageLocation?['rack'] ?? '';
    String selectedBin = _commonDamageLocation?['bin'] ?? '';
    String selectedShelf = _commonDamageLocation?['shelf'] ?? '';

    // Fetch location options from API
    List<String> rackOptions = [];
    List<String> binOptions = [];
    List<String> shelfOptions = [];
    bool isLoading = true;

    try {
      final response = await http.get(
        Uri.parse('$IpAddress/get-location-options/'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        rackOptions = List<String>.from(data['racks'] ?? []);
        binOptions = List<String>.from(data['bins'] ?? []);
        shelfOptions = List<String>.from(data['shelves'] ?? []);
      }
    } catch (e) {
      // Handle error if needed
    } finally {
      isLoading = false;
    }

    return await showDialog<bool>(
          context: context,
          builder: (context) {
            return StatefulBuilder(
              builder: (context, setState) {
                return AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.blue),
                      const SizedBox(width: 8),
                      const Text(
                        'Assign Location',
                        style: TextStyle(fontSize: 13),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isLoading)
                          const Center(child: CircularProgressIndicator())
                        else ...[
                          _buildChipSelector(
                            title: "Rack",
                            options: rackOptions,
                            selected: selectedRack,
                            onSelect: (value) =>
                                setState(() => selectedRack = value),
                          ),
                          const SizedBox(height: 12),
                          _buildChipSelector(
                            title: "Bin",
                            options: binOptions,
                            selected: selectedBin,
                            onSelect: (value) =>
                                setState(() => selectedBin = value),
                          ),
                          const SizedBox(height: 12),
                          _buildChipSelector(
                            title: "Shelf",
                            options: shelfOptions,
                            selected: selectedShelf,
                            onSelect: (value) =>
                                setState(() => selectedShelf = value),
                          ),
                        ],
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        if (selectedRack.isEmpty ||
                            selectedBin.isEmpty ||
                            selectedShelf.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text(
                                  'Please select all location fields'),
                              behavior: SnackBarBehavior.floating,
                              backgroundColor: Colors.orange.shade700,
                            ),
                          );
                          return;
                        }

                        // Update the location before closing
                        _commonDamageLocation = {
                          'rack': selectedRack,
                          'bin': selectedBin,
                          'shelf': selectedShelf,
                        };
                        Navigator.pop(context, true);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                );
              },
            );
          },
        ) ??
        false;
  }

  Widget _buildChipSelector({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((option) {
            final bool isSelected = selected == option;
            return ChoiceChip(
              label: Text(
                option,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: isSelected ? Colors.green : Colors.black87,
                ),
              ),
              selected: isSelected,
              onSelected: (_) => onSelect(option),
              selectedColor: Colors.green.withOpacity(0.2),
              backgroundColor: Colors.grey.shade200,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isSelected ? Colors.green : Colors.grey.shade400,
                ),
              ),
              labelPadding: const EdgeInsets.symmetric(horizontal: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _saveAndUpdateScanData() async {
    if (scannedProducts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No products scanned to save!')),
      );
      return;
    }

    try {
      // 1. Save products
      final saveSuccess = await _saveScanData();

      if (saveSuccess && mounted) {
        // 2. Update scan data
        await _updateScanData();

        // ✅ Show success dialog directly (don't pop the screen before)
        final shouldClose = await _showSuccessDialog();

        if (shouldClose == true && mounted) {
          Navigator.of(context).pop(true); // closes current screen
        }
      }
    } catch (e) {
      if (mounted) {
        print('Error: ${e.toString()}');
      }
    }
  }

  Future<bool> _saveScanData() async {
    final IpAddress = await getActiveInbound_IpAddress();
    if (_commonDamageLocation == null) {
      showLocationWarningDialog();
    }
    bool allSaved = true;
    for (var product in scannedProducts) {
      final location =
          '${_commonDamageLocation!['rack']}-${_commonDamageLocation!['bin']}-${_commonDamageLocation!['shelf']}';

      final Map<String, dynamic> scanData = {
        'PICK_ID': PickID,
        'DOC_NO': widget.item['docNo'] ?? '',
        'BAYAN_NO': widget.item['bayanNo'] ?? '',
        'CONTAINER_NO': widget.item['containerNo'] ?? '',
        'DATE': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'PO_NUMBER': widget.item['poNo'] ?? '',
        'FRANCHISE': widget.item['franchise'] ?? '',
        'FAMILY': widget.item['family'] ?? '',
        'CLASS': widget.item['class'] ?? '',
        'SUBCLASS': widget.item['subclass'] ?? '',
        'ITEM_CODE': widget.item['itemCode'] ?? '',
        'PO_QTY': widget.item['poQty'] ?? 0,
        'SHIPPED_QTY': widget.item['shippedQty'] ?? 0,
        'SCANNED_QTY': 1,
        'PRODUCT_CODE': product['productNo'],
        'SERIAL_NO': product['serialNo'],
        'DAMAGE': product['damage'],
        'LOCATION': location,
        'PICK_MAN': saveloginname,
        'WHR_MANAGER_STATUS': '',
        'WHR_SUPERUSER_STATUS': '',
        'WHR_SPARES_RECEIVER_STATUS': '',
        'WHR_PRODUCT_RECEIVER_STATUS': '',
        'ASSIGNED_QTY': widget.item['assignedqty'] ?? 0,
        'PICKMAN_NO': saveloginno,
      };

      try {
        final response = await http.post(
          Uri.parse('$IpAddress/save_pickman_data/'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(scanData),
        );
        print('Sending scan data: ${jsonEncode(scanData)}');

        if (response.statusCode != 200) {
          allSaved = false;
          if (mounted) {
            print('Active IP: $IpAddress');
            print('Server error: ${response.statusCode}');
            print('Response body: ${response.body}');

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content:
                      Text('Failed to save product ${product['productNo']}')),
            );
          }
          break;
        }
      } catch (e) {
        allSaved = false;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    'Network error saving product ${product['productNo']}')),
          );
        }
        break;
      }
    }

    return allSaved;
  }

  Future<bool?> showLocationWarningDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded,
                color: Colors.orange[700], size: 20),
            const SizedBox(width: 8),
            const Text(
              'Location Needed',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        content: const Text(
          'Set location to save products.',
          style: TextStyle(fontSize: 12),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ok', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateScanData() async {
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      final response = await http.post(
        Uri.parse('$IpAddress/update-scanned-qty/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'product_id': widget.item['productId'],
          'scanned_qty': scannedCount,
        }),
      );

      if (!mounted) return;

      final responseData = json.decode(response.body);

      if (response.statusCode == 200) {
        print('Quantity updated: ${responseData['message']}');
      } else {
        Text('Update failed: ${responseData['message']}');
      }
    } catch (e) {
      if (mounted) {
        print('Update error: ${e.toString()}');
      }
    }
  }

  Future<bool> _showSuccessDialog() async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext ctx) {
            return AlertDialog(
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(5)),
              ),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.check_circle_rounded, size: 20),
                      SizedBox(width: 4),
                      Text(
                        'Successfully Saved',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  Text(
                    PickID,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color.fromARGB(255, 68, 67, 67),
                    ),
                  ),
                ],
              ),
              content: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Datas Sent Successfully !!',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    _handleSuccess(); // your function
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: subcolor,
                    minimumSize: const Size(30.0, 28.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                  child: const Text(
                    'Ok',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  void _handleSuccess() async {
    // 1. Close all dialogs first
    if (Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    // 2. Perform async operations
    try {
      await fetchTokenwithCusid();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
      return;
    }

    // 3. Navigate only after everything is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MainSidebar(
              enabledItems: accessControl,
              initialPageIndex: 1006,
            ),
          ),
        );
      }
    });
  }
}

class ScannerOverlayPainter extends CustomPainter {
  final Color borderColor;
  final double borderRadius;
  final double borderWidth;
  final double borderLength;
  final double cutOutSize;

  ScannerOverlayPainter({
    required this.borderColor,
    required this.borderRadius,
    required this.borderWidth,
    required this.borderLength,
    required this.cutOutSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    final path = Path();

    // Top left corner
    path.moveTo(0, borderLength);
    path.lineTo(0, borderRadius);
    path.quadraticBezierTo(0, 0, borderRadius, 0);
    path.lineTo(borderLength, 0);

    // Top right corner
    path.moveTo(size.width - borderLength, 0);
    path.lineTo(size.width - borderRadius, 0);
    path.quadraticBezierTo(size.width, 0, size.width, borderRadius);
    path.lineTo(size.width, borderLength);

    // Bottom right corner
    path.moveTo(size.width, size.height - borderLength);
    path.lineTo(size.width, size.height - borderRadius);
    path.quadraticBezierTo(
        size.width, size.height, size.width - borderRadius, size.height);
    path.lineTo(size.width - borderLength, size.height);

    // Bottom left corner
    path.moveTo(borderLength, size.height);
    path.lineTo(borderRadius, size.height);
    path.quadraticBezierTo(0, size.height, 0, size.height - borderRadius);
    path.lineTo(0, size.height - borderLength);

    canvas.drawPath(path, paint);

    // Draw the cutout rectangle
    final cutOutRect = Rect.fromLTWH(
      (size.width - cutOutSize) / 2,
      (size.height - cutOutSize) / 2,
      cutOutSize,
      cutOutSize,
    );

    // Draw a border around the cutout
    final cutOutPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(cutOutRect, Radius.circular(borderRadius)),
      cutOutPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}

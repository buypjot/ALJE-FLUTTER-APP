import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../components/Responsive.dart';
import '../mainsidebar/mainSidebar.dart';
import 'Api_Config.dart';
import 'Print_Modules/Print_Html_Style.dart';
import 'styles.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class WarehouseLocation {
  final String name;
  final String type;
  WarehouseLocation({required this.name, required this.type});
}

class LocationData {
  String? zone;
  String? bin;
  LocationData({this.zone, this.bin});
}

class Old_Stock_Added_Location_Maping_Main_Page extends StatefulWidget {
  final String topbarname;
  const Old_Stock_Added_Location_Maping_Main_Page({
    Key? key,
    required this.topbarname,
  }) : super(key: key);

  @override
  State<Old_Stock_Added_Location_Maping_Main_Page> createState() =>
      _Old_Stock_Added_Location_Maping_Main_PageState();
}

class _Old_Stock_Added_Location_Maping_Main_PageState
    extends State<Old_Stock_Added_Location_Maping_Main_Page> {
  String? _selectedWarehouse,
      _selectedWarehouseId,
      _selectedWarehouseNo,
      _selectedZone,
      _selectedBin;
  int _currentStage = 0;
  String? loginusername = '',
      loginuserroel = '',
      loginorgid = '',
      Salessupervisorloginrole = '';
  String? SalessupervisorloginNo = '',
      Salesupervisorname = '',
      Loginuserno = '',
      loginuserwarehousename = '';

  List<Map<String, String>> _warehouses = [];
  List<String> _warehouseNumbers = [], _zones = [], _bins = [];
  List<Map<String, dynamic>> _addedItems = [];
  final Map<String, Map<String, LocationData>> _warehouseLocationData = {};

  bool isWarehouseLoading = false, isLoading = false, isZoneLoading = false;
  bool isBinLoading = false, isFetchingMeasurement = false;

  final TextEditingController _productCodeController = TextEditingController();
  final TextEditingController _itemCodeController = TextEditingController();
  final TextEditingController _itemDetailsController = TextEditingController();
  final TextEditingController _productQtyController = TextEditingController();
  final TextEditingController locationCodeController = TextEditingController();
  final TextEditingController locationMeasurementController =
      TextEditingController();
  final TextEditingController BalancelocationMeasurementController =
      TextEditingController();
  final TextEditingController ItemMeasurementController =
      TextEditingController();
  final TextEditingController _FranchiseController = TextEditingController();
  final TextEditingController _ItemClassController = TextEditingController();
  final TextEditingController _SubClassController = TextEditingController();
  final TextEditingController _Product_PartsController =
      TextEditingController();
  final TextEditingController barcodeController = TextEditingController();

  final FocusNode AdditemFocusNode = FocusNode();
  final FocusNode _productCodeFocusNode = FocusNode();
  final FocusNode _itemCodeFocusNode = FocusNode();
  final FocusNode _itemDetailsFocusNode = FocusNode();
  final FocusNode _productQtyFocusNode = FocusNode();
  final FocusNode barcodeFocusNode = FocusNode();

  double _totalMeasurement = 0.0,
      _usedMeasurement = 0.0,
      _locationMeasurement = 0.0;
  Timer? _barcodeDebounce;
  List<String> accessControl = [];

  @override
  void initState() {
    super.initState();
    _loadSalesmanName();
    fetchAccessControl();
    _loadWarehousesList();
  }

  @override
  void dispose() {
    _barcodeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      loginusername = prefs.getString('saveloginname') ?? 'Unknown Salesman';
      loginuserroel = prefs.getString('salesloginrole') ?? 'Unknown Salesman';
      loginorgid = prefs.getString('saleslogiOrgid') ?? 'Unknown Salesman';
      loginuserwarehousename =
          prefs.getString('saleslogiOrgwarehousename') ?? 'Unknown warehouse';
      Salessupervisorloginrole =
          prefs.getString('commersialrole') ?? 'Unknown commersialrole';
      Salesupervisorname =
          prefs.getString('commersialname') ?? 'Unknown commersialname';
      SalessupervisorloginNo =
          prefs.getString('commersialno') ?? 'Unknown commersialno';
      Loginuserno = prefs.getString('salesloginno') ?? '';
    });
  }

  Future<List<String>> fetchAccessControl() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? lableRoleIDList = prefs.getString('departmentid');
    String? salesloginnoStr = prefs.getString('salesloginno');
    final IpAddress = await getActiveIpAddress();
    final String url =
        "$IpAddress/New_Updated_get_submenu_list/$lableRoleIDList/$salesloginnoStr/";

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        if (data.containsKey('submenu')) {
          accessControl = List<String>.from(data['submenu']);
        }
      }
    } catch (e) {
      print("Error fetching submenu list: $e");
    }
    return accessControl;
  }

  Future<void> _loadWarehousesList() async {
    setState(() => isWarehouseLoading = true);
    try {
      _warehouses = await ApiService.fetchWarehouseList();
    } catch (e) {
      _showSnackBar('Error loading warehouses', Colors.red);
    } finally {
      setState(() => isWarehouseLoading = false);
    }
  }

  Future<void> _loadWarehouseNumbers() async {
    if (_selectedWarehouseId == null) return;
    setState(() => isLoading = true);
    try {
      _warehouseNumbers =
          await ApiService.fetchWarehouseNumbers(_selectedWarehouseId!);
      _warehouseNumbers.sort((a, b) {
        int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });
      _warehouseNumbers.isEmpty
          ? _showSnackBar('No warehouse code available', Colors.orange)
          : setState(() => _currentStage = 1);
    } catch (e) {
      _showSnackBar('Error loading warehouse numbers', Colors.red);
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _loadZones() async {
    if (_selectedWarehouseId == null || _selectedWarehouseNo == null) return;
    setState(() => isZoneLoading = true);
    try {
      _zones = await ApiService.fetchZoneList(
          _selectedWarehouseId!, _selectedWarehouseNo!);
      _zones.sort((a, b) {
        int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });
      if (_zones.isEmpty) _showSnackBar('No zones available', Colors.orange);
    } catch (e) {
      _showSnackBar('Error loading zones', Colors.red);
    } finally {
      setState(() => isZoneLoading = false);
    }
  }

  Future<void> _loadBins() async {
    if (_selectedWarehouseId == null ||
        _selectedWarehouseNo == null ||
        _selectedZone == null) return;
    setState(() => isBinLoading = true);
    try {
      _bins = await ApiService.fetchBinList(
          _selectedWarehouseId!, _selectedWarehouseNo!, _selectedZone!);
      _bins.sort((a, b) {
        int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });
      if (_bins.isEmpty) _showSnackBar('No bins available', Colors.orange);
    } catch (e) {
      _showSnackBar('Error loading bins', Colors.red);
    } finally {
      setState(() => isBinLoading = false);
    }
  }

  Future<void> _fetchLocationMeasurement() async {
    if (_selectedWarehouseId == null ||
        _selectedWarehouseNo == null ||
        _selectedZone == null ||
        _selectedBin == null) return;
    setState(() => isFetchingMeasurement = true);
    try {
      final data = await ApiService.fetchLocationMeasurement(
        WhrCode: _selectedWarehouseId!,
        whrId: _selectedWarehouseNo!,
        zoneId: _selectedZone!,
        binId: _selectedBin!,
      );
      if (data["status"] == "success" && data["data"] != null) {
        final measurementData = data["data"] as Map<String, dynamic>;
        barcodeController.text = measurementData["WHR_Barcode"].toString();
        if (measurementData["LOC_Measurement"] != null) {
          final locMeasurement =
              (measurementData["LOC_Measurement"] as num).toDouble();
          final usedlocMeasurement =
              (measurementData["Used_Cubic_Meter"] as num).toDouble();
          setState(() {
            BalancelocationMeasurementController.text =
                (locMeasurement).toStringAsFixed(2);
            locationMeasurementController.text =
                (locMeasurement - usedlocMeasurement).toStringAsFixed(2);
            _locationMeasurement = locMeasurement - usedlocMeasurement;
          });
        }
      }
    } catch (e) {
      setState(() {
        locationMeasurementController.text = "0.0";
        _locationMeasurement = 0.0;
      });
    } finally {
      setState(() => isFetchingMeasurement = false);
    }
  }

  Future<void> _fetchLocationByBarcode(String barcode) async {
    if (barcode.length != 8 || loginuserwarehousename == null) return;
    try {
      final data = await ApiService.fetchLocationByBarcode(
          loginuserwarehousename!, barcode);
      if (data["status"] == "error") {
        _showSnackBar(data["message"] ?? "Barcode error", Colors.red);
        _resetBelowWarehouse();
        return;
      }
      if (data["status"] == "success") {
        final whCode = data["warehouse_code"];
        final whNo = data["warehouse_id"];
        final zone = data["zone_id"];
        final bin = data["bin_id"];
        Map<String, String>? whMatch;
        for (var w in _warehouses) {
          if (w["id"] == whCode) {
            whMatch = w;
            break;
          }
        }
        setState(() {
          _selectedWarehouse = whMatch?["name"] ?? loginuserwarehousename;
          _selectedWarehouseId = whCode;
          _selectedWarehouseNo = whNo;
          _selectedZone = zone;
          _selectedBin = bin;
          _currentStage = 4;
        });
        await _fetchLocationMeasurement();
        _showSnackBar('Location fetched successfully', Colors.green);
      }
    } catch (e) {
      _showSnackBar('Network error', Colors.red);
    }
  }

  Future<void> _fetchItemDetails(
      {required String type, required String value}) async {
    try {
      final data = await ApiService.fetchItemDetails(type: type, value: value);
      if (data["status"] == "success") {
        setState(() {
          _productCodeController.text =
              data["product_barcode"] ?? "No Product code";
          _itemCodeController.text = data["item_code"] ?? "";
          _itemDetailsController.text = data["description"] ?? "";
          _FranchiseController.text = data["franchise"] ?? "";
          _ItemClassController.text = data["item_class"] ?? "";
          _SubClassController.text = data["subclass"] ?? "";
          _Product_PartsController.text = data["product_parts"] ?? "";
          ItemMeasurementController.text =
              data["Cubic_Meter"]?.toString() ?? "0.0";
        });
      } else {
        _clearItemDetailFields();
        _showSnackBar(data["message"] ?? "No item found", Colors.orange);
      }
    } catch (e) {
      _clearItemDetailFields();
      _showSnackBar('Error fetching item details', Colors.red);
    }
  }

  void _clearItemDetailFields() {
    setState(() {
      _productCodeController.clear();
      _itemCodeController.clear();
      _itemDetailsController.clear();
      ItemMeasurementController.clear();
      _FranchiseController.clear();
      _ItemClassController.clear();
      _SubClassController.clear();
      _Product_PartsController.clear();
    });
  }

  void _openQRScanner(BuildContext context, Function(String?) onScan) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 400,
            height: 500,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Scan Serial Number",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: MobileScanner(
                    onDetect: (capture) {
                      final List<Barcode> barcodes = capture.barcodes;
                      if (barcodes.isNotEmpty) {
                        final String? code = barcodes.first.rawValue;
                        if (code != null) {
                          Navigator.pop(context); // Close the scanner
                          onScan(code); // Return the code
                        }
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
                const Text("Align QR/Barcode within the frame"),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: Duration(seconds: 2)));
  }

  void _resetSelection() {
    setState(() {
      _selectedWarehouse = _selectedWarehouseId =
          _selectedWarehouseNo = _selectedZone = _selectedBin = null;
      barcodeController.clear();
      _productCodeController.clear();
      _itemCodeController.clear();
      _itemDetailsController.clear();
      _FranchiseController.clear();
      _ItemClassController.clear();
      _SubClassController.clear();
      _Product_PartsController.clear();
      _productQtyController.clear();
      locationMeasurementController.clear();
      ItemMeasurementController.clear();
      _warehouseNumbers.clear();
      _zones.clear();
      _bins.clear();
      _addedItems.clear();
      _currentStage = 0;
      _warehouseLocationData.clear();
      _totalMeasurement = _usedMeasurement = _locationMeasurement = 0.0;
    });
    _showSnackBar('Location selection cleared', Colors.blue);
  }

  void _resetBelowWarehouse() {
    setState(() {
      _selectedWarehouseNo = _selectedZone = _selectedBin = null;
      _warehouseNumbers.clear();
      _zones.clear();
      _bins.clear();
      _currentStage = 1;
    });
    _loadWarehouseNumbers();
  }

  void _saveLocationData({String? zone, String? bin}) {
    if (_selectedWarehouseId == null || _selectedWarehouseNo == null) return;
    setState(() {
      if (!_warehouseLocationData.containsKey(_selectedWarehouseId!)) {
        _warehouseLocationData[_selectedWarehouseId!] = {};
      }
      final existingData = _warehouseLocationData[_selectedWarehouseId!]![
              _selectedWarehouseNo!] ??
          LocationData();
      _warehouseLocationData[_selectedWarehouseId!]![_selectedWarehouseNo!] =
          LocationData(
        zone: zone ?? existingData.zone ?? _selectedZone,
        bin: bin ?? existingData.bin ?? _selectedBin,
      );
    });
  }

  void _addItem() {
    if (_productCodeController.text.isEmpty ||
        _itemCodeController.text.isEmpty ||
        _itemDetailsController.text.isEmpty ||
        _productQtyController.text.isEmpty) {
      _showSnackBar('Please fill all required fields', Colors.red);
      return;
    }
    String itemCode = _itemCodeController.text.trim();
    String itemDesc = _itemDetailsController.text.trim();
    bool alreadyExists = _addedItems.any((item) =>
        item['itemCode'] == itemCode && item['itemDetails'] == itemDesc);
    if (alreadyExists) {
      _showDuplicateDialog(itemCode, itemDesc);
      return;
    }

    // Convert to numeric values
    double itemMeas = double.tryParse(ItemMeasurementController.text) ?? 0.0;
    double totalMeas = _totalMeasurement;

    final newItem = {
      'location':
          '$_selectedWarehouseId.$_selectedWarehouseNo.$_selectedZone.$_selectedBin',
      'productCode': _productCodeController.text,
      'itemCode': itemCode,
      'itemDetails': itemDesc,
      'Item_meas': itemMeas, // Store as double, not string
      'product_Type': _Product_PartsController.text.trim(),
      'Franchise': _FranchiseController.text.trim(),
      'Item_class': _ItemClassController.text.trim(),
      'Sub_Class': _SubClassController.text.trim(),
      'quantity': int.tryParse(_productQtyController.text) ?? 0, // Store as int
      'tot_item_meas': totalMeas, // Store as double, not string
    };

    if (mounted) {
      setState(() => _addedItems.add(newItem));
    }
    _clearItemFields();
    _updateProgressIndicator();
    FocusScope.of(context).requestFocus(_productCodeFocusNode);
    _showSnackBar('Item added successfully', Colors.green);
  }

  Future<void> _showDuplicateDialog(String itemCode, String itemDesc) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        elevation: 4.0,
        backgroundColor: Colors.white,
        insetPadding: EdgeInsets.symmetric(horizontal: 20.0),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 400),
          child: Container(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with icon
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.orange,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16.0),
                      Expanded(
                        child: Text(
                          "Duplicate Item Detected",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24.0),

                // Item details in a card
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Item Code
                      Row(
                        children: [
                          Icon(
                            Icons.qr_code,
                            size: 20,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Item Code:",
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            itemCode,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Color.fromARGB(255, 33, 126, 219),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 15),

                      // Item Description
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.description,
                            size: 20,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Description:",
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              itemDesc,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              textAlign: TextAlign.right,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Message text
                Text(
                  "This item has already been added to the location.\nDuplicate entries are not allowed.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 28),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _clearItemFields();
                          // IMPORTANT: Update progress indicator after clearing
                          _updateProgressIndicator();
                          FocusScope.of(context)
                              .requestFocus(_productCodeFocusNode);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          elevation: 1,
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check, size: 18),
                            SizedBox(width: 8),
                            Text(
                              "OK, Clear Fields",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _updateProgressIndicator() {
    double totalAddedMeasurement = 0.0;
    if (_addedItems.isNotEmpty) {
      for (var item in _addedItems) {
        totalAddedMeasurement += _safeDouble(item['tot_item_meas']);
      }
    }
    final locText = locationMeasurementController.text.trim();
    _locationMeasurement = double.tryParse(locText) ?? 0.0;
    setState(() {
      _usedMeasurement = totalAddedMeasurement;
      _totalMeasurement = 0.0;
    });
  }

  _clearItemFields() {
    setState(() {
      _productCodeController.clear();
      _itemCodeController.clear();
      _itemDetailsController.clear();
      _productQtyController.clear();
      ItemMeasurementController.clear();
      _totalMeasurement = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (Responsive.isDesktop(context)) {
      // DESKTOP LAYOUT (Fixed height with internal scrolling)
      return Container(
        color: Colors.grey[50],
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(5),
            child: Container(
              decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2))
                  ]),
              padding:
                  const EdgeInsets.only(top: 5, bottom: 5, left: 5, right: 5),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      Container(
                          decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.add_location_alt_outlined,
                              size: 28, color: Colors.black)),
                      const SizedBox(width: 16),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.topbarname,
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold))
                          ]),
                    ]),
                    Row(children: [
                      Image.asset("assets/images/user.png",
                          height: 50, width: 50, fit: BoxFit.cover),
                      const SizedBox(width: 12),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(loginusername!,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black)),
                            const SizedBox(height: 2),
                            Text(_getUserRole(),
                                style: const TextStyle(
                                    fontSize: 14, color: Colors.grey)),
                          ]),
                    ]),
                  ]),
            ),
          ),
          if (_currentStage < 4) _buildWarehouseSection(),
          SizedBox(height: 10),
          if (_selectedWarehouse != null && _currentStage < 4)
            Expanded(
                child: _buildSelectionSection(
                    isScrollable: false)), // Desktop expands
          if (_currentStage == 4)
            Expanded(
                child: SingleChildScrollView(
                    child: Column(children: [
              _buildLocationCompleteSection(),
              SizedBox(height: 16),
              _buildAddItemsSection()
            ]))),
          if (_selectedWarehouse == null)
            Expanded(
              child: Center(
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                    Icon(Icons.warehouse_outlined,
                        size: 64, color: Colors.grey[300]),
                    SizedBox(height: 16),
                    Text('Select a warehouse to begin',
                        style:
                            TextStyle(fontSize: 16, color: Colors.grey[600])),
                    SizedBox(height: 32),
                    Container(
                      margin: EdgeInsets.symmetric(horizontal: 20),
                      padding: EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: const Color.fromARGB(255, 187, 222, 251),
                              width: 1)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Icon(Icons.info_outline,
                                  size: 18, color: Colors.blue[700]),
                              SizedBox(width: 8),
                              Text('Important Note',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue[800]))
                            ]),
                            SizedBox(height: 8),
                            Text(
                                'Once you select a warehouse, the process will begin. If you want to change the location, you can start over from the first step. Please select the correct location carefully.',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[700],
                                    height: 1.4)),
                          ]),
                    ),
                  ])),
            ),
        ]),
      );
    } else {
      // MOBILE / TABLET LAYOUT (Scrollable)
      return Container(
        color: Colors.grey[50],
        child: SingleChildScrollView(
          child: Column(
            children: [
              if (_currentStage < 4) _buildWarehouseSection(),
              SizedBox(height: 10),
              if (_selectedWarehouse != null && _currentStage < 4)
                _buildSelectionSection(
                    isScrollable: true), // Mobile scrolls with page
              if (_currentStage == 4) ...[
                _buildLocationCompleteSection(),
                SizedBox(height: 16),
                _buildAddItemsSection()
              ],
              if (_selectedWarehouse == null)
                Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.warehouse_outlined,
                            size: 64, color: Colors.grey[300]),
                        SizedBox(height: 16),
                        Text('Select a warehouse to begin',
                            style: TextStyle(
                                fontSize: 16, color: Colors.grey[600])),
                        SizedBox(height: 32),
                        Container(
                          margin: EdgeInsets.symmetric(horizontal: 20),
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                              color: Colors.blue[50],
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color:
                                      const Color.fromARGB(255, 187, 222, 251),
                                  width: 1)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Icon(Icons.info_outline,
                                      size: 18, color: Colors.blue[700]),
                                  SizedBox(width: 8),
                                  Text('Important Note',
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.blue[800]))
                                ]),
                                SizedBox(height: 8),
                                Text(
                                    'Once you select a warehouse, the process will begin. If you want to change the location, you can start over from the first step. Please select the correct location carefully.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                        height: 1.4)),
                              ]),
                        ),
                      ]),
                ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildWarehouseSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("Warehouse Product Barcode", style: AppStyles.sectionTitleStyle),
          SizedBox(height: 6),
          SizedBox(
            height: 32,
            width: 250,
            child: TextFormField(
              controller: barcodeController,
              focusNode: barcodeFocusNode,
              maxLength: 8,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration:
                  AppStyles.scanwarehousebarcodetextFieldDecoration.copyWith(
                hintText: "Scan barcode",
                counterText: "",
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner,
                      color: Color(0xFF718096)),
                  onPressed: () => _openQRScanner(context, (code) {
                    if (code != null) {
                      setState(() {
                        barcodeController.text = code;
                      });
                      _fetchLocationByBarcode(code);
                    }
                  }),
                ),
              ),
              onChanged: (value) {
                if (value.length == 8) _fetchLocationByBarcode(value);
              },
              style: TextStyle(fontSize: 12),
            ),
          ),
          SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Select Warehouse', style: AppStyles.sectionTitleStyle),
            if (_selectedWarehouseId != null)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: AppStyles.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: AppStyles.primaryColor.withOpacity(0.3))),
                child: Text(_selectedWarehouseId!,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppStyles.primaryColor)),
              ),
          ]),
          SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _warehouses
                .map((warehouse) => _buildWarehouseChip(
                    name: warehouse['name']!, id: warehouse['id']!))
                .toList(),
          ),
        ]),
      ),
    );
  }

  Widget _buildWarehouseChip({required String name, required String id}) {
    final bool isSelected = _selectedWarehouse == name;
    final bool isEnabled = name == loginuserwarehousename;
    return AppStyles.buildChip(
      label: '$name ($id)',
      isSelected: isSelected,
      isEnabled: isEnabled,
      onTap: isEnabled
          ? () async {
              setState(() {
                _selectedWarehouse = name;
                _selectedWarehouseId = id;
                _selectedWarehouseNo = null;
                _selectedZone = null;
                _selectedBin = null;
                _currentStage = 1;
              });
              await _loadWarehouseNumbers();
            }
          : null,
    );
  }

  Widget _buildSelectionSection({bool isScrollable = false}) {
    // If mobile (isScrollable=true), we don't want to Expand existing layout.
    // If desktop (isScrollable=false), we want Expanded inside.

    Widget content = _buildSelectionGrid();

    // If Desktop, _buildSelectionGrid returns Row with Expanded columns.
    // To fill the card vertically, we usually want Expanded around Grid if Grid returns columns.
    // However, _buildSelectionGrid returns LayoutBuilder.

    // Let's rely on _buildSelectionColumn handling its internal expansion.
    // For Desktop: _buildSelectionColumn returns Expanded.
    // So Column children are Expanded. Column needs to be Expanded or Flexible if parent is Column.

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(children: [
            _buildProgressIndicator(),
            SizedBox(height: 16),
            isScrollable ? content : Expanded(child: content),
          ])),
    );
  }

  Widget _buildProgressIndicator() {
    final steps = [
      {
        'label': 'WHR Code',
        'completed': _selectedWarehouse != null,
        'stage': 0
      },
      {
        'label': 'WHR ID',
        'completed': _selectedWarehouseNo != null,
        'stage': 1
      },
      {'label': 'Zone ID', 'completed': _selectedZone != null, 'stage': 2},
      {'label': 'Bin ID', 'completed': _selectedBin != null, 'stage': 3},
    ];
    return Row(
        children: steps.asMap().entries.map((entry) {
      final step = entry.value;
      return AppStyles.buildProgressStep(
        label: step['label'] as String,
        isCompleted: step['completed'] as bool,
        isActive: step['stage'] as int <= _currentStage,
        isLast: entry.key == steps.length - 1,
      );
    }).toList());
  }

  Widget _buildSelectionGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!Responsive.isDesktop(context)) {
          // Mobile / Tablet Vertical Layout
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSelectionColumn(
                title: 'W-No',
                items: _warehouseNumbers,
                selectedItem: _selectedWarehouseNo,
                isLoading: isLoading,
                onItemSelected: (item) async {
                  setState(() {
                    _selectedWarehouseNo = item;
                    _currentStage = 2;
                    _selectedZone = _selectedBin = null;
                    _zones.clear();
                    _bins.clear();
                  });
                  await _loadZones();
                },
                isVertical: true, // New parameter
              ),
              const Divider(height: 24),
              _buildSelectionColumn(
                title: 'Zone',
                items: _zones,
                selectedItem: _selectedZone,
                isLoading: isZoneLoading,
                onItemSelected: (item) async {
                  setState(() {
                    _selectedZone = item;
                    _currentStage = 3;
                    _selectedBin = null;
                    _bins.clear();
                    _saveLocationData(zone: item);
                  });
                  await _loadBins();
                },
                isVertical: true, // New parameter
              ),
              const Divider(height: 24),
              _buildSelectionColumn(
                title: 'Bin',
                items: _bins,
                selectedItem: _selectedBin,
                isLoading: isBinLoading,
                onItemSelected: (item) async {
                  setState(() {
                    _selectedBin = item;
                  });
                  await _fetchLocationMeasurement();
                  await _clearItemFields();
                  await _handleBinSelection(item);
                },
                isVertical: true, // New parameter
              ),
            ],
          );
        } else {
          // Desktop Horizontal Layout
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _buildSelectionColumn(
              title: 'W-No',
              items: _warehouseNumbers,
              selectedItem: _selectedWarehouseNo,
              isLoading: isLoading,
              onItemSelected: (item) async {
                setState(() {
                  _selectedWarehouseNo = item;
                  _currentStage = 2;
                  _selectedZone = _selectedBin = null;
                  _zones.clear();
                  _bins.clear();
                });
                await _loadZones();
              },
            ),
            VerticalDivider(indent: 30, endIndent: 30),
            _buildSelectionColumn(
              title: 'Zone',
              items: _zones,
              selectedItem: _selectedZone,
              isLoading: isZoneLoading,
              onItemSelected: (item) async {
                setState(() {
                  _selectedZone = item;
                  _currentStage = 3;
                  _selectedBin = null;
                  _bins.clear();
                  _saveLocationData(zone: item);
                });
                await _loadBins();
              },
            ),
            VerticalDivider(indent: 30, endIndent: 30),
            _buildSelectionColumn(
              title: 'Bin',
              items: _bins,
              selectedItem: _selectedBin,
              isLoading: isBinLoading,
              onItemSelected: (item) async {
                setState(() {
                  _selectedBin = item;
                });
                await _fetchLocationMeasurement();
                await _clearItemFields();
                await _handleBinSelection(item);
              },
            ),
          ]);
        }
      },
    );
  }

  Widget _buildSelectionColumn({
    required String title,
    required List<String> items,
    required String? selectedItem,
    required bool isLoading,
    required Function(String) onItemSelected,
    bool isVertical = false, // Default to false (Expansion behavior)
  }) {
    // If vertical (mobile), we want it to fit content height (no Expanded)
    // If horizontal (desktop), we want it to expand (Expanded)

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min, // Important for wrapping
      children: [
        Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppStyles.sectionTitleStyle),
                        Text('(${items.length})',
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey[600])),
                      ]),
                ])),
        isLoading
            ? Center(child: CircularProgressIndicator())
            : items.isEmpty
                ? Center(
                    child: Text('No $title available',
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[500])))
                : isVertical
                    // For mobile: Just Wrap, no scrolling container (will scroll with page)
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: items
                            .map((item) => _buildCompactChip(
                                  label: item,
                                  isSelected: selectedItem == item,
                                  onSelected: (selected) {
                                    if (selected) onItemSelected(item);
                                  },
                                ))
                            .toList(),
                      )
                    // For desktop: Expand and scroll internally if needed
                    : Expanded(
                        child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: items
                              .map((item) => _buildCompactChip(
                                    label: item,
                                    isSelected: selectedItem == item,
                                    onSelected: (selected) {
                                      if (selected) onItemSelected(item);
                                    },
                                  ))
                              .toList(),
                        ),
                      )),
      ],
    );

    if (isVertical) {
      return content;
    } else {
      return Expanded(child: content);
    }
  }

  Widget _buildCompactChip(
      {required String label,
      required bool isSelected,
      required ValueChanged<bool>? onSelected}) {
    return ChoiceChip(
      checkmarkColor: Colors.white,
      label: Text(label,
          style: TextStyle(
              fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
      selected: isSelected,
      onSelected: onSelected,
      backgroundColor: Colors.grey[100],
      selectedColor: AppStyles.primaryColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      labelPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 0),
    );
  }

  _handleBinSelection(String bin) {
    setState(() {
      _selectedBin = bin;
      _currentStage = 4;
      _saveLocationData(bin: bin);
    });
  }

  Widget _buildLocationCompleteSection() {
    final location =
        '$_selectedWarehouseId.$_selectedWarehouseNo.$_selectedZone.$_selectedBin';

    locationCodeController.text = location;

    final bool isMobile = MediaQuery.of(context).size.width < 600; // breakpoint

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔹 HEADER ROW
          Row(
            children: [
              Text('Selected Location:', style: AppStyles.sectionTitleStyle),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(location, style: AppStyles.locationTextStyle),
                  Text(
                    'Loc Barcode: ${barcodeController.text}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color.fromARGB(255, 13, 82, 17),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 4),

          /// 🔹 CONTENT ROW
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /// LEFT SIDE
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Location mapping complete!',
                    style: TextStyle(fontSize: 12, color: Colors.green[700]),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 150,
                    child: ElevatedButton(
                      onPressed: _resetSelection,
                      style: AppStyles.primaryButtonStyle.copyWith(
                        minimumSize:
                            MaterialStateProperty.all(const Size(120, 30)),
                      ),
                      child: const Text(
                        'Change Location',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),

              const Spacer(),

              /// RIGHT SIDE (RESPONSIVE FIX)
              if (isFetchingMeasurement)
                const CircularProgressIndicator()
              else
                isMobile
                    // 📱 MOBILE → WRAP
                    ? Flexible(
                        child: Text(
                          'Loc.Meas:  ${locationMeasurementController.text} / '
                          '${BalancelocationMeasurementController.text} m³',
                          softWrap: true,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color.fromARGB(255, 160, 4, 4),
                          ),
                        ),
                      )
                    // 🖥️ DESKTOP → END OF LINE
                    : Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Loc.Meas:  ${locationMeasurementController.text} / '
                          '${BalancelocationMeasurementController.text} m³',
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color.fromARGB(255, 160, 4, 4),
                          ),
                        ),
                      ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddItemsSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = Responsive.isDesktop(context);
        final isTablet = Responsive.isTablet(context);
        if (isDesktop) {
          return Card(
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 1, child: _buildEntryFormSection()),
                      SizedBox(width: 20),
                      Expanded(flex: 2, child: _buildItemsTable()),
                    ])),
          );
        } else {
          return Column(children: [
            Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: _buildEntryFormSection())),
            SizedBox(height: 16),
            _buildItemsTable(),
          ]);
        }
      },
    );
  }

  Widget _buildEntryFormSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, children: [
        Text('Add Items to Location',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        Padding(
          padding: const EdgeInsets.only(top: 15),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              /// 🔹 AUTO-ADJUSTING PROGRESS BAR
              Expanded(
                child: LinearProgressIndicator(
                  value: _locationMeasurement > 0
                      ? (_usedMeasurement / _locationMeasurement)
                          .clamp(0.0, 1.0)
                      : 0.0,
                  backgroundColor: Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _usedMeasurement > _locationMeasurement
                        ? Colors.red
                        : Colors.blue,
                  ),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),

              const SizedBox(width: 8),

              /// 🔹 TEXT (NO OVERFLOW)
              Text(
                '${_usedMeasurement.toStringAsFixed(2)}/${_locationMeasurement.toStringAsFixed(2)} m³',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: _usedMeasurement > _locationMeasurement
                      ? Colors.red
                      : Colors.black,
                ),
              ),
            ],
          ),
        ),
      ]),
      SizedBox(height: 16),
      _buildItemForm(),
      SizedBox(height: 16),
      Container(
          width: 150,
          child: ElevatedButton(
            onPressed: (int.tryParse(_productQtyController.text) ?? 0) > 0
                ? _addItem
                : null,
            focusNode: AdditemFocusNode,
            style: AppStyles.primaryButtonStyle,
            child: Text('Add Item',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          )),
    ]);
  }

  Widget _buildItemsTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = Responsive.isDesktop(context);
        return Card(
          elevation: 2,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
              height: 500,
              child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Text('Added Items',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                          SizedBox(width: 8),
                          Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                  color:
                                      AppStyles.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12)),
                              child: Text('${_addedItems.length}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppStyles.primaryColor))),
                          Spacer(),
                          if (_addedItems.isNotEmpty)
                            IconButton(
                              icon: Icon(Icons.delete_outline,
                                  size: 20, color: Colors.grey[600]),
                              onPressed: () {
                                setState(() => _addedItems.clear());
                                _updateProgressIndicator();
                                _showSnackBar(
                                    'All items cleared', Colors.orange);
                              },
                              tooltip: 'Clear all items',
                            ),
                        ]),
                        SizedBox(height: 12),
                        Expanded(
                            child: _addedItems.isEmpty
                                ? Center(
                                    child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                        Icon(Icons.inventory_2_outlined,
                                            size: 48, color: Colors.grey[300]),
                                        SizedBox(height: 8),
                                        Text('No items added yet',
                                            style: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey)),
                                        SizedBox(height: 4),
                                        Text('Add items using the form above',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[400])),
                                      ]))
                                : isDesktop
                                    ? _buildDesktopGrid()
                                    : _buildMobileList()),
                        SizedBox(height: 16),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            SizedBox(
                              width: 150,
                              child: ElevatedButton(
                                onPressed: _isProcessing
                                    ? null
                                    : _addedItems.isEmpty
                                        ? () => _showErrorDialog(
                                            'There is no details to save location')
                                        : _saveLocation,
                                style: AppStyles.primaryButtonStyle.copyWith(
                                  backgroundColor: MaterialStateProperty.all(
                                    _isProcessing
                                        ? const Color.fromARGB(
                                            255, 236, 234, 234)
                                        : Colors.green[600],
                                  ),
                                ),
                                child: _isProcessing
                                    ? Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: const [
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Processing...',
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      )
                                    : const Text(
                                        'Save Location',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500),
                                      ),
                              ),
                            ),
                          ],
                        )
                        // Row(
                        //     mainAxisAlignment: MainAxisAlignment.end,
                        //     children: [
                        //       Container(
                        //           width: 150,
                        //           child: ElevatedButton(
                        //             onPressed: _addedItems.isEmpty
                        //                 ? () => _showErrorDialog(
                        //                     'There is No details to save location')
                        //                 : _saveLocation,
                        //             style: AppStyles.primaryButtonStyle
                        //                 .copyWith(
                        //                     backgroundColor:
                        //                         MaterialStateProperty.all(
                        //                             Colors.green[600])),
                        //             child: Text('Save Location',
                        //                 style: TextStyle(
                        //                     fontSize: 12,
                        //                     fontWeight: FontWeight.w500)),
                        //           )),
                        //     ]),
                      ]))),
        );
      },
    );
  }

  Widget _buildDesktopGrid() {
    // FIX: Use ConstrainedBox to give GridView a fixed height
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: 400, // Adjust this based on your needs
      ),
      child: GridView.builder(
        shrinkWrap: false, // Changed from true
        physics: ClampingScrollPhysics(), // Better for nested scrolling
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: MediaQuery.of(context).size.width /
              (MediaQuery.of(context).size.height / 1.1), // Adjust as needed
        ),
        itemCount: _addedItems.length,
        itemBuilder: (context, index) {
          final item = _addedItems[index];
          return AppStyles.buildItemCard(
            item: item,
            onDelete: () {
              setState(() => _addedItems.removeAt(index));
              _updateProgressIndicator();
              _showSnackBar('Item removed', Colors.red);
            },
            context: context,
          );
        },
      ),
    );
  }

  Widget _buildMobileList() {
    return SingleChildScrollView(
      child: Column(
        children: _addedItems.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          return Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: AppStyles.buildItemCard(
              item: item,
              onDelete: () {
                setState(() => _addedItems.removeAt(index));
                _updateProgressIndicator();
                _showSnackBar('Item removed', Colors.red);
              },
              context: context,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildItemForm() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = Responsive.isDesktop(context);
        if (isDesktop) {
          return Column(children: [
            _buildFormField(
                label: 'Product Code',
                controller: _productCodeController,
                focusnode: _productCodeFocusNode,
                nextFocusNode: _itemCodeFocusNode,
                isRequired: true,
                bottomText: "",
                onSubmit: () {
                  final val = _productCodeController.text.trim();
                  if (val.isNotEmpty)
                    _fetchItemDetails(type: "barcode", value: val);
                  FocusScope.of(context).requestFocus(_productQtyFocusNode);
                },
                onSearch: () {
                  final val = _productCodeController.text.trim();
                  if (val.isNotEmpty)
                    _fetchItemDetails(type: "barcode", value: val);
                  FocusScope.of(context).requestFocus(_productQtyFocusNode);
                },
                // Add Scan Icon here
                suffix: IconButton(
                  icon: const Icon(Icons.qr_code_scanner,
                      color: Color(0xFF718096)),
                  onPressed: () => _openQRScanner(context, (code) {
                    if (code != null) {
                      setState(() {
                        _productCodeController.text = code;
                      });
                      _fetchItemDetails(type: "barcode", value: code);
                      FocusScope.of(context).requestFocus(_productQtyFocusNode);
                    }
                  }),
                ),
                onChanged: (value) {
                  _barcodeDebounce?.cancel();
                  _barcodeDebounce = Timer(Duration(milliseconds: 350), () {
                    final v = value.trim();
                    if (v.isEmpty) {
                      setState(() {
                        _itemCodeController.clear();
                        _itemDetailsController.clear();
                        ItemMeasurementController.clear();
                        _totalMeasurement = 0.0;
                      });
                      return;
                    }
                    if ([5, 6, 7, 8, 9, 10, 11, 12, 13].contains(v.length)) {
                      _fetchItemDetails(type: "barcode", value: v);
                    } else {
                      setState(() {
                        _itemCodeController.clear();
                        _itemDetailsController.clear();
                        ItemMeasurementController.clear();
                        _totalMeasurement = 0.0;
                      });
                    }
                  });
                }),
            SizedBox(height: 12),
            _buildFormField(
                label: 'Item Code',
                controller: _itemCodeController,
                focusnode: _itemCodeFocusNode,
                nextFocusNode: _itemDetailsFocusNode,
                isRequired: true,
                bottomText:
                    "Item measurement: ${ItemMeasurementController.text} m³",
                onSubmit: () {
                  if (_itemCodeController.text.isNotEmpty)
                    _fetchItemDetails(
                        type: "itemcode",
                        value: _itemCodeController.text.trim());
                  FocusScope.of(context).requestFocus(_productQtyFocusNode);
                },
                onSearch: () {
                  if (_itemCodeController.text.isNotEmpty)
                    _fetchItemDetails(
                        type: "itemcode",
                        value: _itemCodeController.text.trim());
                  FocusScope.of(context).requestFocus(_productQtyFocusNode);
                }),
            SizedBox(height: 12),
            _buildFormField(
                label: 'Item Description',
                controller: _itemDetailsController,
                focusnode: _itemDetailsFocusNode,
                nextFocusNode: _productQtyFocusNode,
                bottomText: "",
                isRequired: false,
                readonly: true),
            SizedBox(height: 12),
            _buildFormField(
                label: 'Product Qty',
                controller: _productQtyController,
                focusnode: _productQtyFocusNode,
                nextFocusNode: AdditemFocusNode,
                isRequired: true,
                keyboardType: TextInputType.number,
                bottomText: _productQtyController.text.trim().isNotEmpty
                    ? "Tot Item Meas: ${_totalMeasurement.toStringAsFixed(2)} m\u00B3"
                    : "",
                onChanged: (value) async {
                  final qty = double.tryParse(value) ?? 0.0;
                  final itemMeas =
                      double.tryParse(ItemMeasurementController.text) ?? 0.0;
                  final newTotal = qty * itemMeas;
                  setState(() => _totalMeasurement = newTotal);
                  double alreadyAddedMeasurement = 0.0;
                  if (_addedItems.isNotEmpty) {
                    for (var item in _addedItems) {
                      alreadyAddedMeasurement += item['tot_item_meas'] ?? 0.0;
                    }
                  }
                  final totalUsedMeasurement =
                      alreadyAddedMeasurement + newTotal;
                  final locText = locationMeasurementController.text.trim();
                  _locationMeasurement = double.tryParse(locText) ?? 0.0;
                  setState(() {
                    _usedMeasurement = totalUsedMeasurement;
                  });
                  if (locText.isNotEmpty &&
                      _locationMeasurement > 0.0 &&
                      totalUsedMeasurement > _locationMeasurement) {
                    final proceed = await _showCapacityExceededDialog(
                        locVal: _locationMeasurement,
                        totalMeasurement: totalUsedMeasurement,
                        alreadyAdded: alreadyAddedMeasurement,
                        newAddition: newTotal);
                    if (proceed != true) {
                      setState(() {
                        _productQtyController.clear();
                        _totalMeasurement = 0.0;
                        _usedMeasurement = alreadyAddedMeasurement;
                      });
                      FocusScope.of(context).requestFocus(_productQtyFocusNode);
                    }
                  }
                }),
          ]);
        } else {
          return Column(children: [
            Row(children: [
              Expanded(
                  child: _buildFormField(
                      label: 'Product Code',
                      controller: _productCodeController,
                      focusnode: _productCodeFocusNode,
                      nextFocusNode: _itemCodeFocusNode,
                      isRequired: true,
                      bottomText: "",
                      onSubmit: () {
                        final val = _productCodeController.text.trim();
                        if (val.isNotEmpty)
                          _fetchItemDetails(type: "barcode", value: val);
                        FocusScope.of(context)
                            .requestFocus(_productQtyFocusNode);
                      },
                      onSearch: () {
                        final val = _productCodeController.text.trim();
                        if (val.isNotEmpty)
                          _fetchItemDetails(type: "barcode", value: val);
                        FocusScope.of(context)
                            .requestFocus(_productQtyFocusNode);
                      },
                      suffix: IconButton(
                        icon: const Icon(Icons.qr_code_scanner,
                            color: Color(0xFF718096)),
                        onPressed: () => _openQRScanner(context, (code) {
                          if (code != null) {
                            setState(() {
                              _productCodeController.text = code;
                            });
                            _fetchItemDetails(type: "barcode", value: code);
                            FocusScope.of(context)
                                .requestFocus(_productQtyFocusNode);
                          }
                        }),
                      ),
                      onChanged: (value) {
                        _barcodeDebounce?.cancel();
                        _barcodeDebounce =
                            Timer(Duration(milliseconds: 350), () {
                          final v = value.trim();
                          if (v.isEmpty) {
                            setState(() {
                              _itemCodeController.clear();
                              _itemDetailsController.clear();
                              ItemMeasurementController.clear();
                              _totalMeasurement = 0.0;
                            });
                            return;
                          }
                          if ([5, 6, 7, 8, 9, 10, 11, 12, 13]
                              .contains(v.length)) {
                            _fetchItemDetails(type: "barcode", value: v);
                          } else {
                            setState(() {
                              _itemCodeController.clear();
                              _itemDetailsController.clear();
                              ItemMeasurementController.clear();
                              _totalMeasurement = 0.0;
                            });
                          }
                        });
                      })),
              SizedBox(width: 12),
              Expanded(
                  child: _buildFormField(
                      label: 'Item Code',
                      controller: _itemCodeController,
                      focusnode: _itemCodeFocusNode,
                      nextFocusNode: _itemDetailsFocusNode,
                      isRequired: true,
                      bottomText:
                          "Item measurement: ${ItemMeasurementController.text} m³",
                      onSubmit: () {
                        if (_itemCodeController.text.isNotEmpty)
                          _fetchItemDetails(
                              type: "itemcode",
                              value: _itemCodeController.text.trim());
                        FocusScope.of(context)
                            .requestFocus(_productQtyFocusNode);
                      },
                      onSearch: () {
                        if (_itemCodeController.text.isNotEmpty)
                          _fetchItemDetails(
                              type: "itemcode",
                              value: _itemCodeController.text.trim());
                        FocusScope.of(context)
                            .requestFocus(_productQtyFocusNode);
                      })),
            ]),
            SizedBox(height: 6),
            Row(children: [
              Expanded(
                  child: _buildFormField(
                      label: 'Item Description',
                      controller: _itemDetailsController,
                      focusnode: _itemDetailsFocusNode,
                      nextFocusNode: _productQtyFocusNode,
                      bottomText: "",
                      isRequired: false,
                      readonly: true)),
              SizedBox(width: 12),
              Expanded(
                  child: _buildFormField(
                      label: 'Product Qty',
                      controller: _productQtyController,
                      focusnode: _productQtyFocusNode,
                      nextFocusNode: AdditemFocusNode,
                      isRequired: true,
                      keyboardType: TextInputType.number,
                      bottomText: _productQtyController.text.trim().isNotEmpty
                          ? "Tot Item Meas: ${_totalMeasurement.toStringAsFixed(2)} m\u00B3"
                          : "",
                      onChanged: (value) async {
                        final qty = double.tryParse(value) ?? 0.0;
                        final itemMeas =
                            double.tryParse(ItemMeasurementController.text) ??
                                0.0;
                        final newTotal = qty * itemMeas;
                        setState(() => _totalMeasurement = newTotal);
                        double alreadyAddedMeasurement = 0.0;
                        if (_addedItems.isNotEmpty) {
                          for (var item in _addedItems) {
                            alreadyAddedMeasurement +=
                                _safeDouble(item['tot_item_meas']);
                          }
                        }
                        final totalUsedMeasurement =
                            alreadyAddedMeasurement + newTotal;
                        final locText =
                            locationMeasurementController.text.trim();
                        _locationMeasurement = double.tryParse(locText) ?? 0.0;
                        setState(() {
                          _usedMeasurement = totalUsedMeasurement;
                        });
                        if (locText.isNotEmpty &&
                            _locationMeasurement > 0.0 &&
                            totalUsedMeasurement > _locationMeasurement) {
                          final proceed = await _showCapacityExceededDialog(
                              locVal: _locationMeasurement,
                              totalMeasurement: totalUsedMeasurement,
                              alreadyAdded: alreadyAddedMeasurement,
                              newAddition: newTotal);
                          if (proceed != true) {
                            setState(() {
                              _productQtyController.clear();
                              _totalMeasurement = 0.0;
                              _usedMeasurement = alreadyAddedMeasurement;
                            });
                            FocusScope.of(context)
                                .requestFocus(_productQtyFocusNode);
                          }
                        }
                      })),
            ]),
          ]);
        }
      },
    );
  }

  Widget _buildFormField({
    required String label,
    required TextEditingController controller,
    required FocusNode focusnode,
    FocusNode? nextFocusNode,
    required bool isRequired,
    TextInputType keyboardType = TextInputType.text,
    VoidCallback? onSubmit,
    VoidCallback? onSearch,
    ValueChanged<String>? onChanged,
    bool readonly = false,
    String? bottomText,
    Widget? suffix,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: AppStyles.labelTextStyle),
        if (isRequired) Text(' *', style: TextStyle(color: Colors.red)),
      ]),
      SizedBox(height: 4),
      SizedBox(
          height: 30,
          child: TextFormField(
            focusNode: focusnode,
            onChanged: onChanged,
            readOnly: readonly,
            onFieldSubmitted: (_) {
              if (onSubmit != null) onSubmit();
              _fieldFocusChange(focusnode, nextFocusNode);
            },
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: keyboardType == TextInputType.number
                ? [FilteringTextInputFormatter.digitsOnly]
                : [],
            decoration: AppStyles.textFieldDecoration.copyWith(
                suffixIcon: suffix ??
                    (onSearch != null
                        ? IconButton(
                            icon: Icon(Icons.search, size: 18),
                            onPressed: onSearch)
                        : null)),
            style: TextStyle(fontSize: 12),
          )),
      if (bottomText != null) ...[
        SizedBox(height: 3),
        Text(controller.text.trim().isNotEmpty ? bottomText : "",
            style: TextStyle(
                fontSize: 11,
                color: controller.text.trim().isNotEmpty
                    ? Color.fromARGB(255, 156, 10, 0)
                    : Colors.grey,
                fontWeight: controller.text.trim().isNotEmpty
                    ? FontWeight.w500
                    : FontWeight.w400)),
      ]
    ]);
  }

  void _fieldFocusChange(FocusNode current, FocusNode? next) {
    current.unfocus();
    if (next != null) FocusScope.of(context).requestFocus(next);
  }

  Future<bool?> _showCapacityExceededDialog({
    required double locVal,
    required double totalMeasurement,
    required double alreadyAdded,
    required double newAddition,
  }) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Container(
          padding: EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
              border:
                  Border(bottom: BorderSide(color: Colors.grey, width: 0.5))),
          child: Row(children: [
            Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.warning_rounded,
                    color: Colors.orange.shade700, size: 28)),
            SizedBox(width: 16),
            Expanded(
                child: Text("Warehouse Capacity Exceeded",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
          ]),
        ),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              "The requested quantity (Measurement) exceeds available warehouse space for this item.",
              style: TextStyle(fontSize: 15, color: Colors.grey)),
          SizedBox(height: 20),
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200)),
            child: Column(children: [
              _buildCapacityRow(
                  icon: Icons.inventory_2_outlined,
                  label: "Available Warehouse Space",
                  value: "${locVal.toStringAsFixed(2)} m³",
                  color: Colors.green.shade700),
              SizedBox(height: 12),
              _buildCapacityRow(
                  icon: Icons.shopping_cart_outlined,
                  label: "Requested Quantity (Measurement)",
                  value: "${totalMeasurement.toStringAsFixed(2)} m³",
                  color: Colors.red.shade700),
              SizedBox(height: 12),
              Divider(height: 1, color: Colors.grey.shade300),
              SizedBox(height: 12),
              _buildCapacityRow(
                  icon: Icons.difference_outlined,
                  label: "Overflow Measurement",
                  value: "${(totalMeasurement - locVal).toStringAsFixed(2)} m³",
                  color: Colors.orange.shade700),
            ]),
          ),
        ]),
        actions: [
          Row(children: [
            Expanded(
                child: OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.close, size: 18),
                SizedBox(width: 8),
                Text("Reduce Quantity",
                    style: TextStyle(fontWeight: FontWeight.w500))
              ]),
            )),
            SizedBox(width: 12),
            Expanded(
                child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade600,
                  padding: EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.check, size: 18, color: Colors.white),
                SizedBox(width: 8),
                Text("Continue Anyway",
                    style: TextStyle(
                        fontWeight: FontWeight.w500, color: Colors.white))
              ]),
            )),
          ])
        ],
      ),
    );
  }

  Widget _buildCapacityRow(
      {required IconData icon,
      required String label,
      required String value,
      required Color color}) {
    return Row(children: [
      Icon(icon, size: 20, color: color),
      SizedBox(width: 12),
      Expanded(child: Text(label, style: TextStyle(fontSize: 14))),
      Text(value,
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w600, color: color)),
    ]);
  }

  double _safeDouble(dynamic value) {
    if (value == null) return 0.0;

    try {
      String cleaned = value
          .toString()
          .replaceAll("m³", "")
          .replaceAll("m2", "")
          .replaceAll("m", "")
          .replaceAll(RegExp(r"[^0-9.\-]"), "")
          .trim();

      return double.tryParse(cleaned) ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  int _safeInt(dynamic value) {
    if (value == null) return 0;
    try {
      return int.tryParse(
              value.toString().replaceAll(RegExp(r"[^0-9\-]"), "")) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  bool _isProcessing = false;
  void _saveLocation() async {
    setState(() {
      _isProcessing = true;
    });
    final now = DateTime.now();
    final formattedDate = DateFormat('yyyy-MM-dd HH:mm:ss').format(now);

    List<Map<String, dynamic>> tableDetails = _addedItems.map((item) {
      return {
        "Location_Code": item["location"] ?? "",
        "productCode": item["productCode"]?.toString() ?? "",
        "itemCode": item["itemCode"]?.toString() ?? "",
        "itemDetails": item["itemDetails"]?.toString() ?? "",
        "Item_meas": _safeDouble(item["Item_meas"]),
        "product_Type": item["product_Type"] ?? "",
        "Franchise": item["Franchise"] ?? "",
        "Item_class": item["Item_class"] ?? "",
        "Sub_Class": item["Sub_Class"] ?? "",
        "quantity": _safeInt(item["quantity"]),
        "tot_item_meas": _safeDouble(item["tot_item_meas"]),
      };
    }).toList();

    final body = {
      "Warehouse_Name": loginuserwarehousename ?? "",
      "Org_ID": _safeInt(loginorgid),
      "WHR_SuperUserNo": _safeInt(Loginuserno),
      "WHR_Super_User_Name": loginusername ?? "",
      "Location_Barcode": barcodeController.text.trim(),
      "Location_Measurement": _safeDouble(locationMeasurementController.text),
      "Creation_Date": formattedDate,
      "Created_By": loginusername ?? "",
      "Table_Details": tableDetails,
    };

    print("REQUEST BODY: $body");
    await insertWhrStock(body);
  }

  String stockManagementId =
      ""; // <-- Declare globally or inside your provider/controller
  num _safeNum(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value;
    return num.tryParse(
            value.toString().replaceAll(RegExp(r"[^0-9.\-]"), "")) ??
        0;
  }

  Future<void> insertWhrStock(Map<String, dynamic> body) async {
    final ipAddress = await getActive_Location_Mapping_IpAddress();
    final url = Uri.parse("$ipAddress/insert-whr-stock/");

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> result = jsonDecode(response.body);
        print("API RESPONSE: $result");

        // Expecting result like { "Uniq_Id": "SMT251210", ... }
        if (result["Uniq_Id"] != null) {
          // Save / assign stock management ID
          stockManagementId = result["Uniq_Id"].toString();
          print("STOCK MANAGEMENT ID SET: $stockManagementId");

          // Show success dialog (passes result in case you want to display fields)
          _showSuccessDialog(result);

          // Build dummyData from the original request body (not 'data' which was undefined)
          final source = body;

          // Safely extract item details list
          final List<Map<String, dynamic>> items = [];
          if (source['Table_Details'] is List) {
            for (final dynamic it in (source['Table_Details'] as List)) {
              if (it is Map) {
                items.add({
                  "item_code": it['itemCode']?.toString() ?? "",
                  "item_details": it['itemDetails']?.toString() ?? "",
                  "qty": _safeNumToNum(it['quantity']),
                });
              }
            }
          }
          num totalQty = 0;

          if (source['Table_Details'] is List) {
            for (final dynamic item in source['Table_Details']) {
              if (item is Map) {
                totalQty += _safeNum(item["quantity"]);
              }
            }
          }

          final Map<String, dynamic> dummyData = {
            "stock_Mng_id": stockManagementId,
            "date": source['Creation_Date']?.toString() ?? "",
            "locationcode": locationCodeController.text,
            "locationbarcode": source['Location_Barcode']?.toString() ?? "",
            "whr_superuse_name":
                source['WHR_Super_User_Name']?.toString() ?? "",
            "warehousename": source['Warehouse_Name']?.toString() ?? "",
            "remarks": source['Remarks']?.toString() ?? "",
            "itemtotalqty": totalQty,
            "items": items,
          };

          // send to your print/report function
          printReport(dummyData);
        } else {
          // No Uniq_Id - handle as error or unexpected response
          final msg =
              result['message']?.toString() ?? 'Missing Uniq_Id in response';
          print("API RESPONSE MISSING Uniq_Id: $msg");
          _showErrorDialog("Save failed: $msg");
        }
      } else {
        print("SERVER ERROR: ${response.statusCode} ${response.reasonPhrase}");
        _showErrorDialog("Server error: ${response.statusCode}");
      }
    } catch (e, st) {
      print("EXCEPTION: $e\n$st");
      _showErrorDialog("Exception: $e");
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false, // User must tap button to close
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        icon: Icon(
          Icons.warning_amber_rounded,
          color: Colors.amber[700],
          size: 48,
        ),
        iconPadding: const EdgeInsets.only(top: 20, bottom: 10),
        title: Text(
          "Warning",
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
            fontSize: 20,
          ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          message,
          style: TextStyle(
            color: Colors.grey[700],
            fontSize: 16,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.amber[700],
              side: BorderSide(color: Colors.amber[700]!),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              "Ok",
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  // Helper: safely convert numeric-ish values to num (int/double) or 0 if null/invalid
  num _safeNumToNum(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v;
    final s = v.toString();
    return num.tryParse(s) ?? 0;
  }

  void _showSuccessDialog(Map<String, dynamic> result) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.0)),
        child: Container(
          padding: const EdgeInsets.all(30),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedSuccessIcon(),
            const SizedBox(height: 25),
            Text("Item Stock Location Saved",
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800)),
            const SizedBox(height: 15),
            Text("The location has been successfully saved to the database.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey.shade700)),
            const SizedBox(height: 30),
            SizedBox(
                width: 120,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _clearForm();
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade600,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  child: const Text("OK",
                      style: TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.w600)),
                )),
          ]),
        ),
      ),
    );
  }

  void _clearForm() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
          builder: (context) =>
              MainSidebar(enabledItems: accessControl, initialPageIndex: 2001)),
    );
  }

  String _getUserRole() {
    final role = loginuserroel;
    final no = Loginuserno ?? 'ID';
    return '$role ($no)';
  }
}

class AnimatedSuccessIcon extends StatefulWidget {
  @override
  _AnimatedSuccessIconState createState() => _AnimatedSuccessIconState();
}

class _AnimatedSuccessIconState extends State<AnimatedSuccessIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _checkAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        duration: const Duration(milliseconds: 1500), vsync: this);
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.2), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 1.2, end: 0.9), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.0), weight: 40),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
    _checkAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.3, 1.0, curve: Curves.easeInOut)));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          Stack(alignment: Alignment.center, children: [
        Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
                color: Colors.green.shade50, shape: BoxShape.circle)),
        Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                    color: Colors.green.shade100, shape: BoxShape.circle))),
        Transform.scale(
            scale: _checkAnimation.value,
            child: Icon(Icons.check_circle,
                color: Colors.green.shade600, size: 60)),
        if (_controller.status == AnimationStatus.forward)
          Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: Colors.green.withOpacity(0.3), width: 2))),
      ]),
    );
  }
}

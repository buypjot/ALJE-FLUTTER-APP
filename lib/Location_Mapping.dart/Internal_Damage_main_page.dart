import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../Database/IpAddress.dart';
import '../../Database/IpAddress.dart';
import '../../components/Responsive.dart';
import '../../components/ProfessionalLoadingDialog.dart';
import 'Internal_Damage/Internal_Damage_Approval_Page.dart';
import 'Internal_Damage/Internal_Damage_Report_Page.dart';

class Inter_Damage_Main_page extends StatefulWidget {
  final String topbarname;
  const Inter_Damage_Main_page({
    Key? key,
    required this.topbarname,
  }) : super(key: key);
  @override
  State<Inter_Damage_Main_page> createState() => _Inter_Damage_Main_pageState();
}

class _Inter_Damage_Main_pageState extends State<Inter_Damage_Main_page> {
  String? loginusername = '',
      loginuserroel = '',
      loginorgid = '',
      Salessupervisorloginrole = '';
  String? SalessupervisorloginNo = '',
      Salesupervisorname = '',
      Loginuserno = '',
      loginuserwarehousename = '';

  List<String> accessControl = [];

  // Controllers for Internal Damage Tab
  final TextEditingController _productCodeController = TextEditingController();
  final TextEditingController _serialNoController = TextEditingController();
  final FocusNode _serialNoFocusNode = FocusNode(); // Focus Node for Serial No

  // Item Details Controllers
  final TextEditingController _itemCodeController = TextEditingController();
  final TextEditingController _itemDetailsController = TextEditingController();
  final TextEditingController _FranchiseController = TextEditingController();
  final TextEditingController _ItemClassController = TextEditingController();
  final TextEditingController _SubClassController = TextEditingController();
  final TextEditingController _Product_PartsController =
      TextEditingController();
  final TextEditingController ItemMeasurementController =
      TextEditingController();

  final TextEditingController _SerialNoStatusController =
      TextEditingController();

  String _searchMode = 'Product Code'; // Default mode
  final TextEditingController _manualItemCodeController =
      TextEditingController(); // For Item Code mode

  List<Map<String, dynamic>> _addedItems = [];
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _loadSalesmanName();
  }

  @override
  void dispose() {
    _productCodeController.dispose();
    _serialNoController.dispose();
    _serialNoFocusNode.dispose();
    _itemCodeController.dispose();
    _itemDetailsController.dispose();
    _FranchiseController.dispose();
    _ItemClassController.dispose();
    _SubClassController.dispose();
    _Product_PartsController.dispose();
    ItemMeasurementController.dispose();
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

      // For debugging/testing if empty
      if (Loginuserno == '') Loginuserno = 'Emp001';
      if (loginusername == 'Unknown Salesman') loginusername = 'Test User';
      if (loginuserroel == 'Unknown Salesman') loginuserroel = 'Admin';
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

  // Modified to return Future<Map<String, dynamic>?> for manual add logic
  Future<Map<String, dynamic>?> _fetchItemDetails(
      {required String type, required String value}) async {
    try {
      // Clear fields before fetching new details
      _clearItemDetailFields();

      final data = await ApiService.fetchItemDetails(type: type, value: value);
      if (data["status"] == "success") {
        setState(() {
          _productCodeController.text =
              data["product_barcode"] ?? "No Product code";
          // Populate Details
          _itemCodeController.text = data["item_code"] ?? "";
          _itemDetailsController.text = data["description"] ?? "";
          _FranchiseController.text = data["franchise"] ?? "";
          _ItemClassController.text = data["item_class"] ?? "";
          _SubClassController.text = data["subclass"] ?? "";
          _Product_PartsController.text = data["product_parts"] ?? "";
          ItemMeasurementController.text =
              data["Cubic_Meter"]?.toString() ?? "0.0";
          _SerialNoStatusController.text = data["serial_status"] ?? "";
        });

        String serialStatus = data["serial_status"] ?? "";

        if (serialStatus != 'Y') {
          // Case: Not Serialized -> Auto Add with Null Serial
          // For logic simplicity, auto add also needs location check
          // So we don't auto-add directly anymore, user must check location or we trigger it automatically.
          // To keep flow smooth:
          // If not serialized, we assume user wants to add immediately.
          // Trigger manual add logic which now includes location check.
          _checkItemLocation(data, "null");
        } else {
          // Case: Serialized -> Focus Serial No
          _serialNoFocusNode.requestFocus();
        }

        return data;
      } else {
        _showSnackBar(data["message"] ?? "No item found", Colors.orange);
        return null;
      }
    } catch (e) {
      _showSnackBar('Error fetching item details: $e', Colors.red);
      return null;
    }
  }

  Future<void> _handleManualAdd() async {
    print("Manual Add Triggered. Mode: $_searchMode");

    Map<String, dynamic> data;
    String serialNo = _serialNoController.text.trim();

    try {
      if (_searchMode == 'Product Code') {
        String productCode = _productCodeController.text.trim();
        print("Processing Product Code Mode: $productCode, Serial: $serialNo");

        if (productCode.isEmpty) {
          _showSnackBar(
              "Please enter/scan a Product Code first", Colors.orange);
          return;
        }

        data = await ApiService.fetchItemDetails(
            type: 'barcode', value: productCode);
      } else {
        // Item Code Mode
        String itemCode = _manualItemCodeController.text.trim();
        print("Processing Item Code Mode: $itemCode, Serial: $serialNo");

        if (itemCode.isEmpty) {
          _showSnackBar("Please enter the Item Code", Colors.orange);
          return;
        }

        // Fetch by Item Code directly to ensure we get the correct specific item
        // even if it has a generic product code like '00'.
        data = await ApiService.fetchItemDetails(
            type: 'itemcode', value: itemCode);
      }

      if (data["status"] == "success") {
        String serialStatus = data["serial_status"] ?? "";
        print(
            "Item Details Fetched: ${data['item_code']}, Serial Status: $serialStatus");

        // Enforce Serial No if Status is Y
        if (serialStatus == 'Y' && serialNo.isEmpty) {
          _showSnackBar("Please enter/scan a Serial No", Colors.orange);
          return;
        }

        // Proceed to check location
        _checkItemLocation(data, serialNo);
      } else {
        _showSnackBar(
            data["message"] ?? "Invalid Item/Product Code", Colors.orange);
      }
    } catch (e) {
      _showSnackBar("Error adding item: $e", Colors.red);
    }
  }

  Future<void> _checkItemLocation(
      Map<String, dynamic> itemData, String serialNo) async {
    try {
      // Use the specific Location Mapping IP address function
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final url = "$ipAddress/check-item-location-query/";

      print("Location Check URL: $url");
      print("Payload: ${json.encode({
            "item_code": itemData["item_code"],
            "product_code": itemData["product_barcode"],
            "serial_no": serialNo
          })}");

      final response = await http.post(
        Uri.parse(url),
        body: json.encode({
          "item_code": itemData["item_code"],
          "product_code": itemData["product_barcode"],
          "serial_no": serialNo
        }),
        headers: {"Content-Type": "application/json"},
      );

      print("Response Code:   ${response.statusCode}");
      // print("Response Body: ${response.body}");

      if (response.statusCode == 200) {
        final result = json.decode(response.body);
        if (result['status'] == 'success' && result['data'] != null) {
          List<dynamic> locations = result['data'];
          _showLocationSelectionDialog(itemData, serialNo, locations);
        } else {
          _showSnackBar(result['message'] ?? "No location found for this item",
              Colors.orange);
        }
      } else {
        _showSnackBar(
            "Location API Error: ${response.statusCode} - ${response.reasonPhrase}",
            Colors.red);
      }
    } catch (e) {
      _showSnackBar("Error checking location: $e", Colors.red);
    }
  }

  void _showLocationSelectionDialog(
      Map<String, dynamic> itemData, String serialNo, List<dynamic> locations) {
    Map<String, dynamic>? initialSelection;
    bool hasTrueStatus = false;

    for (var loc in locations) {
      if (loc['status'] == true) {
        initialSelection = loc;
        hasTrueStatus = true;
        break;
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        Map<String, dynamic>? selectedLocation = initialSelection;
        List<PlatformFile> selectedImages = [];

        return StatefulBuilder(builder: (context, setDialogState) {
          bool canConfirm =
              selectedLocation != null && selectedImages.isNotEmpty;

          bool isUnknownSelected =
              selectedLocation?['location_code'] == 'Unknown';

          // Responsive width calculation
          double screenWidth = MediaQuery.of(context).size.width;
          double dialogWidth = screenWidth > 550 ? 500 : screenWidth * 0.9;

          return Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Container(
              width: dialogWidth,
              padding:
                  const EdgeInsets.all(20), // Reduced buffer for small screens
              // Constrain max height to avoid full screen on tablets if content is short
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Header (Fixed) ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "Select Item Location",
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // --- Scrollable Content ---
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Unknown Location Section
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 15),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isUnknownSelected
                                  ? Colors.red.shade50
                                  : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isUnknownSelected
                                    ? Colors.red.shade300
                                    : Colors.amber.shade200,
                                width: isUnknownSelected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      isUnknownSelected
                                          ? Icons.warning_amber_rounded
                                          : Icons.info_outline,
                                      size: 20,
                                      color: isUnknownSelected
                                          ? Colors.red.shade800
                                          : Colors.amber.shade900,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      isUnknownSelected
                                          ? "Unknown Location Selected"
                                          : "Location not Unknown?",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isUnknownSelected
                                              ? Colors.red.shade900
                                              : Colors.amber.shade900),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed: () {
                                      setDialogState(() {
                                        selectedLocation = {
                                          'location_code': 'Unknown',
                                          'status': false
                                        };
                                      });
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: isUnknownSelected
                                          ? Colors.white
                                          : Colors.transparent,
                                      foregroundColor: isUnknownSelected
                                          ? Colors.red.shade800
                                          : Colors.grey[800],
                                      side: BorderSide(
                                          color: isUnknownSelected
                                              ? Colors.red.shade300
                                              : Colors.amber.shade300,
                                          width: 1),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(6)),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (isUnknownSelected)
                                          const Icon(Icons.check_circle,
                                              size: 18, color: Colors.red),
                                        if (isUnknownSelected)
                                          const SizedBox(width: 6),
                                        Text(
                                            isUnknownSelected
                                                ? "Selected: Unknown"
                                                : "Select 'Unknown Location'",
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: isUnknownSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.normal)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Text(
                            "Item: ${itemData['item_code']}",
                            style: TextStyle(
                                color: Colors.grey[800],
                                fontWeight: FontWeight.w600),
                          ),
                          Text(
                            "Serial: $serialNo",
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 13),
                          ),
                          const SizedBox(height: 15),

                          // Location Cards
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: locations.map((loc) {
                                bool isTrue = loc['status'] == true;
                                bool isSelected = selectedLocation == loc;
                                String locationCode =
                                    loc['location_code'] ?? "Unknown";
                                bool isDisabled = hasTrueStatus && !isTrue;

                                return InkWell(
                                  onTap: isDisabled
                                      ? null
                                      : () {
                                          setDialogState(() {
                                            selectedLocation = loc;
                                          });
                                        },
                                  borderRadius: BorderRadius.circular(8),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: (dialogWidth - 60) / 2 -
                                        5, // 2 columns approx
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12, horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.blue.withOpacity(0.08)
                                          : (isDisabled
                                              ? Colors.grey[100]
                                              : Colors.white),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.blue
                                            : (isTrue
                                                ? Colors.green
                                                : Colors.grey.shade300),
                                        width: isSelected || isTrue ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          isTrue
                                              ? Icons.check_circle
                                              : (isSelected
                                                  ? Icons.radio_button_checked
                                                  : Icons.location_on_outlined),
                                          color: isTrue
                                              ? Colors.green
                                              : (isSelected
                                                  ? Colors.blue
                                                  : Colors.grey),
                                          size: 24,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          locationCode,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isDisabled
                                                ? Colors.grey
                                                : Colors.black87,
                                          ),
                                        ),
                                        if (isTrue)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              "Recommended",
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.green.shade700,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          )
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Image Upload Section
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(11),
                                        topRight: Radius.circular(11)),
                                    border: Border(
                                        bottom: BorderSide(
                                            color: Colors.grey.shade200)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.camera_alt_outlined,
                                              size: 18,
                                              color: Colors.grey[700]),
                                          const SizedBox(width: 8),
                                          Text("Damage Evidence",
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.grey[800])),
                                        ],
                                      ),
                                      if (selectedImages.isNotEmpty)
                                        Text(
                                          "${selectedImages.length} images",
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.blue.shade700,
                                              fontWeight: FontWeight.bold),
                                        )
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (selectedImages.isEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: Text(
                                            "Note: You must upload at least one image of the damage to proceed.",
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.red.shade700,
                                                fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                      GridView.builder(
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3,
                                          crossAxisSpacing: 10,
                                          mainAxisSpacing: 10,
                                          childAspectRatio: 1,
                                        ),
                                        itemCount: selectedImages.length + 1,
                                        itemBuilder: (context, index) {
                                          if (index == selectedImages.length) {
                                            // Add Button
                                            return InkWell(
                                              onTap: () {
                                                showModalBottomSheet(
                                                    context: context,
                                                    shape:
                                                        const RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.vertical(
                                                              top: Radius
                                                                  .circular(
                                                                      20)),
                                                    ),
                                                    builder: (BuildContext bc) {
                                                      return SafeArea(
                                                        child: Wrap(
                                                          children: <Widget>[
                                                            ListTile(
                                                                leading: const Icon(
                                                                    Icons
                                                                        .photo_library,
                                                                    color: Colors
                                                                        .blue),
                                                                title: const Text(
                                                                    'Photo Library'),
                                                                onTap:
                                                                    () async {
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  try {
                                                                    FilePickerResult?
                                                                        result =
                                                                        await FilePicker
                                                                            .platform
                                                                            .pickFiles(
                                                                      type: FileType
                                                                          .image,
                                                                      allowMultiple:
                                                                          true,
                                                                    );
                                                                    if (result !=
                                                                        null) {
                                                                      setDialogState(
                                                                          () {
                                                                        selectedImages
                                                                            .addAll(result.files);
                                                                      });
                                                                    }
                                                                  } catch (e) {
                                                                    print(
                                                                        "Error picking files: $e");
                                                                  }
                                                                }),
                                                            ListTile(
                                                              leading: const Icon(
                                                                  Icons
                                                                      .photo_camera,
                                                                  color: Colors
                                                                      .blue),
                                                              title: const Text(
                                                                  'Camera'),
                                                              onTap: () async {
                                                                Navigator.of(
                                                                        context)
                                                                    .pop();
                                                                try {
                                                                  final ImagePicker
                                                                      picker =
                                                                      ImagePicker();
                                                                  final XFile?
                                                                      photo =
                                                                      await picker.pickImage(
                                                                          source:
                                                                              ImageSource.camera);
                                                                  if (photo !=
                                                                      null) {
                                                                    int size = await File(
                                                                            photo.path)
                                                                        .length();
                                                                    setDialogState(
                                                                        () {
                                                                      selectedImages
                                                                          .add(
                                                                              PlatformFile(
                                                                        name: photo
                                                                            .name,
                                                                        path: photo
                                                                            .path,
                                                                        size:
                                                                            size,
                                                                      ));
                                                                    });
                                                                  }
                                                                } catch (e) {
                                                                  print(
                                                                      "Error taking photo: $e");
                                                                }
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    });
                                              },
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.blue.shade50,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: Colors.blue.shade200,
                                                  ),
                                                ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Icon(
                                                        Icons
                                                            .add_a_photo_outlined,
                                                        color: Colors
                                                            .blue.shade700),
                                                    const SizedBox(height: 4),
                                                    Text("Add",
                                                        style: TextStyle(
                                                            color: Colors
                                                                .blue.shade700,
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }

                                          final file = selectedImages[index];
                                          return Stack(
                                            children: [
                                              Container(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                      color:
                                                          Colors.grey.shade300),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: SizedBox(
                                                    width: double.infinity,
                                                    height: double.infinity,
                                                    child: (file.bytes != null)
                                                        ? Image.memory(
                                                            file.bytes!,
                                                            fit: BoxFit.cover)
                                                        : (file.path != null
                                                            ? Image.file(
                                                                File(
                                                                    file.path!),
                                                                fit: BoxFit
                                                                    .cover)
                                                            : const Center(
                                                                child: Icon(Icons
                                                                    .image_not_supported))),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                right: 4,
                                                top: 4,
                                                child: InkWell(
                                                  onTap: () {
                                                    setDialogState(() {
                                                      selectedImages
                                                          .removeAt(index);
                                                    });
                                                  },
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(4),
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: Colors.red,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: const Icon(
                                                        Icons.close,
                                                        size: 14,
                                                        color: Colors.white),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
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
                  const SizedBox(height: 16),

                  // --- Footer (Fixed) ---
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: !canConfirm
                          ? null
                          : () {
                              String finalLocation =
                                  selectedLocation!['location_code'] ??
                                      "Unknown";
                              Navigator.pop(context);
                              _addItemToTable(itemData, serialNo, finalLocation,
                                  selectedImages);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            canConfirm ? Colors.blue : Colors.grey.shade200,
                        foregroundColor:
                            canConfirm ? Colors.white : Colors.grey.shade500,
                        elevation: canConfirm ? 4 : 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(
                        canConfirm
                            ? "Confirm Import"
                            : "Select Location & Upload Image",
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  )
                ],
              ),
            ),
          );
        });
      },
    );
  }

  void _addItemToTable(Map<String, dynamic> data, String? serialNo,
      String locationCode, List<PlatformFile> images) {
    // print(
    //     "Adding to Table -> Location: $locationCode, Item: ${data['item_code']}, Images: ${images.length}");
    setState(() {
      _addedItems.add({
        "location_code": locationCode,
        "product_code": data["product_barcode"] ?? _productCodeController.text,
        "serial_no": serialNo ?? "No Serial",
        "item_code": data["item_code"] ?? "",
        "description": data["description"] ?? "",
        "franchise": data["franchise"] ?? "",
        "item_class": data["item_class"] ?? "",
        "subclass": data["subclass"] ?? "",
        "part": data["product_parts"] ?? "",
        "cbm": data["Cubic_Meter"]?.toString() ?? "0.0",
        "images": images,
      });

      // Clear fields after successful addition
      _productCodeController.clear();
      _serialNoController.clear();
      _manualItemCodeController.clear(); // Ensure item code is also cleared
      _clearItemDetailFields();
    });

    // _showSnackBar("Item added successfully", Colors.green);
  }

  void _clearItemDetailFields() {
    setState(() {
      _itemCodeController.clear();
      _itemDetailsController.clear();
      _FranchiseController.clear();
      _ItemClassController.clear();
      _SubClassController.clear();
      _Product_PartsController.clear();
      ItemMeasurementController.clear();
    });
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  void _openScanner(String type) {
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
                    Text(
                      "Scan $type",
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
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
                          if (type == 'Product Code') {
                            setState(() {
                              _productCodeController.text = code;
                            });
                            // Fetch Details -> This will focus serial no
                            _fetchItemDetails(type: 'barcode', value: code)
                                .then((data) {
                              // Open Serial No Scanner Automatically after a delay ONLY if Serialized
                              if (data != null &&
                                  data['serial_status'] == 'Y') {
                                Future.delayed(
                                    const Duration(milliseconds: 600), () {
                                  _openScanner('Serial No');
                                });
                              }
                            });
                          } else if (type == 'Serial No') {
                            setState(() {
                              _serialNoController.text = code;
                            });
                            // Automatically Add to Table after Serial No Scan
                            // Note: _handleManualAdd calls _fetchItemDetails again,
                            // which is safe but slightly redundant.
                            // However, since scan flow already fetched details in the previous step (when product scanned),
                            // we can optimize here if needed, but calling _handleManualAdd is robust.
                            _handleManualAdd();
                          }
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

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          if (Responsive.isDesktop(context))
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
                                color: Colors.blue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.all(8),
                            child: const Icon(Icons.broken_image_outlined,
                                size: 28, color: Colors.blue)),
                        const SizedBox(width: 16),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.topbarname,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold))
                            ]),
                      ]),
                      Row(children: [
                        Image.asset("assets/images/user.png",
                            height: 40, width: 40, fit: BoxFit.cover),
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
                                      fontSize: 12, color: Colors.grey)),
                            ]),
                        const SizedBox(width: 10),
                      ]),
                    ]),
              ),
            ),
          Expanded(
            child: DefaultTabController(
              length: 3,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      height: 45,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade100),
                      ),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.center,
                        indicator: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        labelColor: Colors.blue.shade900,
                        unselectedLabelColor: Colors.grey.shade600,
                        indicatorSize: TabBarIndicatorSize.tab,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13),
                        tabs: const [
                          Tab(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.broken_image_outlined, size: 20),
                                  SizedBox(width: 8),
                                  Text("Internal Damage"),
                                ],
                              ),
                            ),
                          ),
                          Tab(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.sync_alt, size: 20),
                                  SizedBox(width: 8),
                                  Text("Internal Damage Approval"),
                                ],
                              ),
                            ),
                          ),
                          Tab(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.assignment, size: 20),
                                  SizedBox(width: 8),
                                  Text("Inter damage Report view"),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: TabBarView(
                        physics:
                            const NeverScrollableScrollPhysics(), // Disable swipe
                        children: [
                          _buildInternalDamageTab(),
                          const InternalDamageApprovalPage(),
                          const InternalDamageReportPage(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInternalDamageTab() {
    // Desktop View
    if (Responsive.isDesktop(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mode Selection (Segmented Control Style)
          Container(
            margin: const EdgeInsets.only(bottom: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                _buildModernModeSelector(),
              ],
            ),
          ),

          // Input Section (Single Row)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.end, // Align bottom for inputs and button
              children: [
                // Item Code / Product Code Inputs
                if (_searchMode == 'Product Code') ...[
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: _productCodeController,
                      label: "Product Code",
                      onScanTap: () => _openScanner("Product Code"),
                      onSubmitted: (val) {
                        if (val.isNotEmpty)
                          _fetchItemDetails(type: 'barcode', value: val);
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: _serialNoController,
                      focusNode: _serialNoFocusNode,
                      label: "Serial No",
                      onScanTap: () => _openScanner("Serial No"),
                      onSubmitted: (val) {
                        if (val.isNotEmpty) {
                          _handleManualAdd();
                        }
                      },
                    ),
                  ),
                ] else ...[
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: _manualItemCodeController,
                      label: "Item Code",
                      onScanTap: () {},
                      isScannerVisible: false,
                      customSuffixIcon: IconButton(
                        icon: const Icon(Icons.search, color: Colors.blue),
                        onPressed: () {
                          if (_manualItemCodeController.text.isNotEmpty) {
                            _fetchItemDetails(
                                type: 'itemcode',
                                value: _manualItemCodeController.text);
                          }
                        },
                      ),
                      onSubmitted: (val) {
                        if (val.isNotEmpty) {
                          _fetchItemDetails(type: 'itemcode', value: val);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 2,
                    child: IgnorePointer(
                      ignoring: true,
                      child: _buildTextFieldWithScan(
                        controller: _productCodeController,
                        label: "Product Code",
                        onScanTap: () {},
                        isScannerVisible: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: _serialNoController,
                      focusNode: _serialNoFocusNode,
                      label: "Serial No",
                      onScanTap: () => _openScanner("Serial No"),
                      onSubmitted: (val) {
                        if (val.isNotEmpty) {
                          _handleManualAdd();
                        }
                      },
                    ),
                  ),
                ],

                const SizedBox(width: 15),
                // Add Button
                Container(
                  height: 50, // Match typical text field height
                  child: ElevatedButton.icon(
                    onPressed: _handleManualAdd,
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text("Add Item"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),

          // Data Table Section
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12), // Cleaner look
                border: Border.all(
                    color: Colors.grey.shade300), // Slightly darker border
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.withOpacity(0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        border: Border(
                            bottom: BorderSide(color: Colors.grey.shade200)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.list_alt,
                              color: Colors.blue.shade700, size: 22),
                          const SizedBox(width: 10),
                          const Text(
                            "Scanned Details",
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Theme(
                            data: Theme.of(context)
                                .copyWith(dividerColor: Colors.grey.shade200),
                            child: DataTable(
                              headingRowColor: MaterialStateProperty.all(
                                  const Color(0xFFF8FAFC)), // Slate-50
                              headingTextStyle: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF475569), // Slate-600
                                  fontSize: 13),
                              dataRowColor:
                                  MaterialStateProperty.all(Colors.white),
                              headingRowHeight: 48,
                              dataRowHeight: 60, // Taller rows for better touch
                              columnSpacing: 28,
                              dividerThickness: 1,
                              border: TableBorder(
                                horizontalInside: BorderSide(
                                    color: Colors.grey.shade100, width: 1),
                              ),
                              columns: const [
                                DataColumn(label: Text("Location Code")),
                                DataColumn(label: Text("Product Code")),
                                DataColumn(label: Text("Item Code")),
                                DataColumn(label: Text("Description")),
                                DataColumn(label: Text("Serial No")),
                                DataColumn(label: Text("Franchise")),
                                DataColumn(label: Text("Item Class")),
                                DataColumn(label: Text("SubClass")),
                                DataColumn(label: Text("Part")),
                                DataColumn(label: Text("CBM")),
                                DataColumn(label: Text("Evidence")), // Changed
                              ],
                              rows: _addedItems.map((item) {
                                return DataRow(cells: [
                                  DataCell(Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(4)),
                                    child: Text(item['location_code'] ?? '',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.blue.shade800,
                                            fontSize: 12)),
                                  )),
                                  DataCell(Text(item['product_code'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['item_code'] ?? '',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13))),
                                  DataCell(Container(
                                    width: 180,
                                    child: Text(item['description'] ?? '',
                                        style: const TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis),
                                  )),
                                  DataCell(Text(item['serial_no'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['franchise'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['item_class'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['subclass'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['part'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['cbm'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(
                                    InkWell(
                                      onTap: () => _showImageViewer(
                                          item, () => setState(() {})),
                                      borderRadius: BorderRadius.circular(4),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: Colors.purple.shade50,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                              color: Colors.purple.shade100),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.visibility_outlined,
                                                size: 16,
                                                color: Colors.purple.shade700),
                                            const SizedBox(width: 6),
                                            Text(
                                              ((item['images'] as List?)
                                                          ?.isEmpty ??
                                                      true)
                                                  ? "Add Photos"
                                                  : "View (${(item['images'] as List).length})",
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      Colors.purple.shade800),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ]);
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_addedItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(40.0),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.assignment_outlined,
                                  size: 48, color: Colors.grey[300]),
                              const SizedBox(height: 10),
                              Text("No items scanned yet.",
                                  style:
                                      TextStyle(color: Colors.grey.shade400)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 200,
              height: 48,
              child: ElevatedButton.icon(
                onPressed:
                    _addedItems.isEmpty ? null : _submitInternalDamageDetails,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text("Submit / Save"),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
              ),
            ),
          )
        ],
      );
    }

    // Mobile/Tablet View (Unified Scroll)
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          // Mode Selection
          Container(
            margin: const EdgeInsets.only(bottom: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center, // Center for mobile
              children: [
                _buildModernModeSelector(),
              ],
            ),
          ),

          // Input Section
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _searchMode == 'Product Code'
                      ? "Scan Items (Product Code)"
                      : "Enter Item Code",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 15),
                if (_searchMode == 'Product Code')
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextFieldWithScan(
                          controller: _productCodeController,
                          label: "Product Code",
                          onScanTap: () => _openScanner("Product Code"),
                          onSubmitted: (val) {
                            if (val.isNotEmpty)
                              _fetchItemDetails(type: 'barcode', value: val);
                          },
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: _buildTextFieldWithScan(
                          controller: _serialNoController,
                          focusNode: _serialNoFocusNode,
                          label: "Serial No",
                          onScanTap: () => _openScanner("Serial No"),
                          onSubmitted: (val) {
                            if (val.isNotEmpty) {
                              _handleManualAdd();
                            }
                          },
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextFieldWithScan(
                              controller: _manualItemCodeController,
                              label: "Item Code",
                              onScanTap: () {},
                              isScannerVisible: false,
                              customSuffixIcon: IconButton(
                                icon: const Icon(Icons.search,
                                    color: Colors.blue),
                                onPressed: () {
                                  if (_manualItemCodeController
                                      .text.isNotEmpty) {
                                    _fetchItemDetails(
                                        type: 'itemcode',
                                        value: _manualItemCodeController.text);
                                  }
                                },
                              ),
                              onSubmitted: (val) {
                                if (val.isNotEmpty) {
                                  _fetchItemDetails(
                                      type: 'itemcode', value: val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          Expanded(
                            child: IgnorePointer(
                              ignoring: true, // Product Code is read-only here
                              child: _buildTextFieldWithScan(
                                controller: _productCodeController,
                                label: "Product Code",
                                onScanTap: () {},
                                isScannerVisible: false,
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: _buildTextFieldWithScan(
                              controller: _serialNoController,
                              focusNode: _serialNoFocusNode,
                              label: "Serial No",
                              onScanTap: () => _openScanner("Serial No"),
                              onSubmitted: (val) {
                                if (val.isNotEmpty) {
                                  _handleManualAdd();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                const SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _handleManualAdd,
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text("Add Item"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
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
          const SizedBox(height: 15),

          // Data Table Section (Mobile: Card View)
          // Removed Expanded to allow full scrolling
          Container(
            decoration: BoxDecoration(
              color: Colors.grey[50], // Slightly off-white background
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  "Scanned Details",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                _addedItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                size: 48, color: Colors.grey[300]),
                            const SizedBox(height: 10),
                            Text("No items scanned yet.",
                                style: TextStyle(color: Colors.grey[500])),
                          ],
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true, // Key for nesting in ScrollView
                        physics:
                            const NeverScrollableScrollPhysics(), // Disable internal scroll
                        itemCount: _addedItems.length,
                        itemBuilder: (context, index) {
                          return _buildMobileItemCard(_addedItems[index]);
                        },
                      ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: (_addedItems.isEmpty || _isProcessing)
                    ? null
                    : _submitInternalDamageDetails,
                icon: const Icon(Icons.check_circle_outline),
                label: Text(_isProcessing ? "Processing...." : "Submit / Save"),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    disabledForegroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
              ),
            ),
          ),
          const SizedBox(height: 80), // Bottom padding for FAB or aesthetics
        ],
      ),
    );
  }

  Widget _buildMobileItemCard(Map<String, dynamic> item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Location & Item Code
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.05),
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12), topRight: Radius.circular(12)),
              border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  // Wrapped in Expanded to prevent overflow
                  child: Row(
                    children: [
                      Icon(Icons.location_on,
                          size: 18, color: Colors.blue.shade700),
                      const SizedBox(width: 6),
                      Flexible(
                        // Allow location code to wrap if needed
                        child: Text(
                          item['location_code'] ?? 'Unknown',
                          style: TextStyle(
                              color: Colors.blue.shade900,
                              fontWeight: FontWeight.bold,
                              fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () =>
                            _showImageViewer(item, () => setState(() {})),
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color:
                                  ((item['images'] as List?)?.isEmpty ?? true)
                                      ? Colors.grey.shade100
                                      : Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                  color: ((item['images'] as List?)?.isEmpty ??
                                          true)
                                      ? Colors.grey.shade300
                                      : Colors.orange.shade200)),
                          child: Row(
                            children: [
                              Icon(Icons.image,
                                  size: 12,
                                  color: ((item['images'] as List?)?.isEmpty ??
                                          true)
                                      ? Colors.grey.shade600
                                      : Colors.orange.shade800),
                              const SizedBox(width: 4),
                              Text(
                                ((item['images'] as List?)?.isEmpty ?? true)
                                    ? "+"
                                    : (item['images'] as List)
                                        .length
                                        .toString(),
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        ((item['images'] as List?)?.isEmpty ??
                                                true)
                                            ? Colors.grey.shade700
                                            : Colors.orange.shade900),
                              ),
                            ],
                          ),
                        ),
                      )
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.blue.shade100),
                  ),
                  child: Text(
                    item['item_code'] ?? '',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Colors.blue.shade800),
                  ),
                ),
              ],
            ),
          ),
          // Body
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['description'] ?? 'No Description',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600),
                  // Removed maxLines and overflow to allow wrapping
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoColumn(
                          "Product Code", item['product_code']),
                    ),
                    Expanded(
                      child: _buildInfoColumn("Serial No", item['serial_no']),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: Colors.grey.shade100),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildInfoTag("Class", item['item_class']),
                    _buildInfoTag("Franchise", item['franchise']),
                    _buildInfoTag("CBM", item['cbm']),
                  ],
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoColumn(String label, String? value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
        const SizedBox(height: 2),
        Text(value ?? '-',
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
      ],
    );
  }

  Widget _buildInfoTag(String label, String? value) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[400])),
        Text(value ?? '-',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey[800])),
      ],
    );
  }

  Widget _buildModernModeSelector() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeSegment("Product Code"),
          _buildModeSegment("Item Code"),
        ],
      ),
    );
  }

  Widget _buildModeSegment(String mode) {
    final bool isSelected = _searchMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() {
          _searchMode = mode;
          // Clear inputs on mode switch
          _productCodeController.clear();
          _serialNoController.clear();
          _manualItemCodeController.clear();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        child: Text(
          mode,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.blue.shade800 : Colors.grey.shade600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildTextFieldWithScan({
    required TextEditingController controller,
    required String label,
    required VoidCallback onScanTap,
    FocusNode? focusNode,
    Function(String)? onSubmitted,
    bool isScannerVisible = true,
    Widget? customSuffixIcon,
  }) {
    // DataCell(Text(item['item_code'] ?? '')), // Example of further columns...
    // Note: The above replace modified DataRow to include Location Code first.
    // Ensure that columns and cells match in count.
    // I added 1 column at start (Location Code), so I need to make sure cells match.
    // The previous replace for rows only added the first cell.
    // Since I'm using MultiReplace, I need to check if I broke the row structure.
    // The existing row structure was:
    // Product Code, Item Code, Description, Serial No, ...
    // My replace added Location Code at start of columns.
    // My replace added Location Code at start of cells.
    // This is correct.
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        hintText: isScannerVisible ? "Enter/Scan $label" : "Enter $label",
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        suffixIcon: customSuffixIcon ??
            (isScannerVisible
                ? IconButton(
                    icon: const Icon(Icons.qr_code_scanner, color: Colors.blue),
                    onPressed: onScanTap,
                  )
                : null),
      ),
    );
  }

  Widget _buildTabContent(String title) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2))
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.layers_outlined, size: 60, color: Colors.grey[300]),
          const SizedBox(height: 20),
          Text(
            "$title",
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey[700]),
          ),
          const SizedBox(height: 10),
          Text(
            "Manage your $title here.",
            style: TextStyle(color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  void _showImageViewer(Map<String, dynamic> item, VoidCallback onUpdate) {
    List<dynamic> images = item['images'] ?? [];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, setDialogState) {
          int currentIndex = 0;
          PageController pageController = PageController();

          // Refresh images list ref
          images = item['images'] ?? [];

          // Helper to add images
          Future<void> _addImage() async {
            // Pick Image Logic (Camera or Gallery)
            showModalBottomSheet(
                context: context,
                backgroundColor: Colors.transparent,
                builder: (BuildContext bc) {
                  return Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Wrap(
                      children: <Widget>[
                        ListTile(
                            leading: const Icon(Icons.photo_library,
                                color: Colors.blue),
                            title: const Text('Photo Library'),
                            onTap: () async {
                              Navigator.of(context).pop();
                              try {
                                FilePickerResult? result =
                                    await FilePicker.platform.pickFiles(
                                  type: FileType.image,
                                  allowMultiple: true,
                                );
                                if (result != null) {
                                  setDialogState(() {
                                    images.addAll(result.files);
                                    // Make sure item map is updated if needed (it uses ref so should be fine)
                                  });
                                  onUpdate(); // Update parent UI
                                }
                              } catch (e) {
                                print("Error picking files: $e");
                              }
                            }),
                        ListTile(
                          leading:
                              const Icon(Icons.camera_alt, color: Colors.blue),
                          title: const Text('Camera'),
                          onTap: () async {
                            Navigator.of(context).pop();
                            try {
                              final ImagePicker picker = ImagePicker();
                              final XFile? photo = await picker.pickImage(
                                  source: ImageSource.camera);
                              if (photo != null) {
                                int size = await File(photo.path).length();
                                setDialogState(() {
                                  images.add(PlatformFile(
                                    name: photo.name,
                                    path: photo.path,
                                    size: size,
                                  ));
                                });
                                onUpdate(); // Update parent UI
                              }
                            } catch (e) {
                              print("Error taking photo: $e");
                            }
                          },
                        ),
                      ],
                    ),
                  );
                });
          }

          // Helper to delete image
          void _deleteImage(int index) {
            if (images.isEmpty) return;
            setDialogState(() {
              images.removeAt(index);
              if (currentIndex >= images.length && currentIndex > 0) {
                currentIndex--;
              }
              if (currentIndex >= images.length) {
                currentIndex = 0;
              }
            });
            onUpdate(); // Update parent UI
          }

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(10), // Maximize space
            child: Container(
              width: double.infinity,
              height: Responsive.isDesktop(context)
                  ? 600
                  : MediaQuery.of(context).size.height * 0.8,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                children: [
                  // --- Header ---
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          images.isEmpty
                              ? "Evidence (0/0)"
                              : "Evidence (${currentIndex + 1}/${images.length})",
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            // Add Button
                            IconButton(
                              icon: const Icon(Icons.add_a_photo,
                                  color: Colors.blueAccent),
                              tooltip: "Add Image",
                              onPressed: _addImage,
                            ),
                            const SizedBox(width: 8),
                            // Delete Button
                            IconButton(
                              icon: Icon(Icons.delete_outline,
                                  color: images.length <= 1
                                      ? Colors.grey
                                      : Colors.redAccent),
                              tooltip: "Delete current image",
                              onPressed: images.length <= 1
                                  ? null
                                  : () => _deleteImage(currentIndex),
                            ),
                            const SizedBox(width: 16),
                            // Close Button
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withOpacity(0.2)),
                                child: const Icon(Icons.close,
                                    color: Colors.white, size: 20),
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white10, height: 1),

                  // --- Main Image Area ---
                  Expanded(
                    child: images.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.image_not_supported_outlined,
                                    size: 60, color: Colors.white54),
                                const SizedBox(height: 16),
                                Text(
                                  "No images available",
                                  style: TextStyle(color: Colors.white54),
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton.icon(
                                  onPressed: _addImage,
                                  icon: const Icon(Icons.add_a_photo,
                                      color: Colors.blueAccent),
                                  label: const Text("Add Image"),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.blueAccent,
                                    side: const BorderSide(
                                        color: Colors.blueAccent),
                                  ),
                                )
                              ],
                            ),
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              PageView.builder(
                                controller: pageController,
                                itemCount: images.length,
                                onPageChanged: (idx) {
                                  setDialogState(() {
                                    currentIndex = idx;
                                  });
                                },
                                itemBuilder: (context, index) {
                                  final file = images[index];
                                  return InteractiveViewer(
                                    // Pan Enabled
                                    minScale: 0.5,
                                    maxScale: 4.0,
                                    child: Container(
                                      alignment: Alignment.center,
                                      child: (file.bytes != null)
                                          ? Image.memory(file.bytes!,
                                              fit: BoxFit.contain)
                                          : (file.path != null
                                              ? Image.file(File(file.path!),
                                                  fit: BoxFit.contain)
                                              : const Icon(Icons.broken_image,
                                                  size: 60,
                                                  color: Colors.white)),
                                    ),
                                  );
                                },
                              ),

                              // Left Arrow (Desktop)
                              if (Responsive.isDesktop(context) &&
                                  currentIndex > 0)
                                Positioned(
                                  left: 10,
                                  child: IconButton(
                                    icon: const Icon(Icons.arrow_back_ios,
                                        color: Colors.white70, size: 30),
                                    onPressed: () {
                                      pageController.previousPage(
                                          duration:
                                              const Duration(milliseconds: 300),
                                          curve: Curves.easeInOut);
                                    },
                                  ),
                                ),

                              // Right Arrow (Desktop)
                              if (Responsive.isDesktop(context) &&
                                  currentIndex < images.length - 1)
                                Positioned(
                                  right: 10,
                                  child: IconButton(
                                    icon: const Icon(Icons.arrow_forward_ios,
                                        color: Colors.white70, size: 30),
                                    onPressed: () {
                                      pageController.nextPage(
                                          duration:
                                              const Duration(milliseconds: 300),
                                          curve: Curves.easeInOut);
                                    },
                                  ),
                                ),
                            ],
                          ),
                  ),

                  // --- Thumbnail Strip ---
                  if (images.isNotEmpty)
                    Container(
                      height: 70,
                      color: Colors.black45,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final file = images[index];
                          final bool isActive = index == currentIndex;

                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                currentIndex = index;
                              });
                              pageController.animateToPage(
                                index,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOut,
                              );
                            },
                            child: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                border: isActive
                                    ? Border.all(
                                        color: Colors.blueAccent, width: 2)
                                    : null,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: (file.bytes != null)
                                    ? Image.memory(file.bytes!,
                                        fit: BoxFit.cover)
                                    : (file.path != null
                                        ? Image.file(File(file.path!),
                                            fit: BoxFit.cover)
                                        : const Icon(Icons.image,
                                            size: 20, color: Colors.white)),
                              ),
                            ),
                          );
                        },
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

  Future<void> _submitInternalDamageDetails() async {
    if (_addedItems.isEmpty) {
      _showSnackBar("No items to submit.", Colors.orange);
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      // Show Professional Loading Dialog
      ProfessionalLoadingDialog.show(context,
          message: "Getting confirm datas...");

      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final url = "$ipAddress/insert_internal_damage_details/";
      print("Submitting to URL: $url");
      List<Map<String, dynamic>> payload = [];

      for (var item in _addedItems) {
        // Handle Image Conversion
        List<PlatformFile> images =
            (item['images'] as List<dynamic>?)?.cast<PlatformFile>() ?? [];
        List<String> imageDetailsList = [];

        for (var file in images) {
          String? base64String;
          String mimeType = "image/jpeg"; // Default

          if (file.bytes != null) {
            base64String = base64.encode(file.bytes!);
          } else if (file.path != null) {
            final bytes = await File(file.path!).readAsBytes();
            base64String = base64.encode(bytes);
          }

          if (base64String != null) {
            // Determine extraction from extension if possible for MIME
            String ext = file.extension?.toLowerCase() ?? "jpg";
            if (ext == "png")
              mimeType = "image/png";
            else if (ext == "gif")
              mimeType = "image/gif";
            else if (ext == "webp") mimeType = "image/webp";

            imageDetailsList.add("data:$mimeType;base64,$base64String");
          }
        }

        // Construct Item Payload
        payload.add({
          "Org_ID": loginorgid ?? "TEST_ORG",
          "Org_Name": loginuserwarehousename ?? "Test Warehouse",
          "Warhouse_Name": loginuserwarehousename ?? "Test Warehouse",
          "WHR_Superuser_No": Loginuserno ?? "SU_TEST",
          "WHR_SuperUser_Name": Salesupervisorname ?? "Test User",
          "Item_Code": item['item_code'],
          "Item_Ddescription": item['description'],
          "Product_Code": item['product_code'],
          "Serail_No": item['serial_no'],
          "Franchse": item['franchise'],
          "Item_Class": item['item_class'],
          "Sub_Class": item['subclass'],
          "Prod_Part": item['part'],
          "Location_Code": item['location_code'],
          "Created_By": loginusername ?? "tester",
          "imageDetails": imageDetailsList
        });
      }

      // print("Sending Internal Damage Payload: ${json.encode(payload)}");

      final response = await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: json.encode(payload),
      );

      // Close Loading
      Navigator.of(context).pop();

      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        var jsonResp;
        try {
          jsonResp = json.decode(response.body);
        } catch (e) {
          jsonResp = response.body;
        }

        print("Success Response: $jsonResp");

        // Show Custom Professional Success Dialog
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: SizedBox(
              width: 300, // Fixed small width
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Success Icon with Animation/Glow
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                              color: Colors.green, shape: BoxShape.circle),
                          child: const Icon(Icons.check,
                              size: 35, color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Text Content
                    const Text(
                      "Submit Successfully",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "Internal Damage details saved successfully.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 25),

                    // Button
                    SizedBox(
                      width: double.infinity,
                      height: 35,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context); // Close dialog
                          setState(() {
                            _addedItems.clear();
                            // Clear controllers
                            _productCodeController.clear();
                            _serialNoController.clear();
                            _manualItemCodeController.clear();
                            _clearItemDetailFields();
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          "OK",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      } else {
        print("Error Response: ${response.statusCode} ");
        _showSnackBar(
            "Failed to save data. Status: ${response.statusCode}", Colors.red);
      }
    } catch (e) {
      if (Navigator.canPop(context))
        Navigator.pop(context); // Close loading if open
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
      print("Exception submitting data: $e");
      _showSnackBar("An error occurred: $e", Colors.red);
    }
  }

  String _getUserRole() {
    final role = loginuserroel;
    final no = Loginuserno ?? 'ID';
    return '$role ($no)';
  }
}

class ApiService {
  static Future<Map<String, dynamic>> fetchItemDetails(
      {required String type, required String value}) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final response = await http.post(
        Uri.parse("$IpAddress/Get_Item_Details/"),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"type": type, "value": value}),
      );
      print("API URL: $IpAddress/Get_Item_Details/");
      print("Request Body: ${json.encode({"type": type, "value": value})}");
      // print("API Response: ${response.body}");
      return json.decode(response.body);
    } catch (e) {
      print("Error in fetchItemDetails: $e");
      throw e;
    }
  }
}

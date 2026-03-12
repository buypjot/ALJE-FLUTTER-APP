import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../../Database/IpAddress.dart';
import '../services/internal_damage_api_service.dart';

class InternalDamageMainController extends ChangeNotifier {
  // --- User Details ---
  String loginusername = 'Unknown Salesman';
  String loginuserroel = 'Unknown Salesman';
  String loginorgid = 'Unknown Salesman';
  String loginuserwarehousename = 'Unknown warehouse';
  String Salessupervisorloginrole = 'Unknown commersialrole';
  String Salesupervisorname = 'Unknown commersialname';
  String SalessupervisorloginNo = 'Unknown commersialno';
  String Loginuserno = '';

  // --- Controllers ---
  final TextEditingController productCodeController = TextEditingController();
  final TextEditingController serialNoController = TextEditingController();
  final FocusNode serialNoFocusNode = FocusNode();

  final TextEditingController itemCodeController = TextEditingController();
  final TextEditingController itemDetailsController = TextEditingController();
  final TextEditingController FranchiseController = TextEditingController();
  final TextEditingController ItemClassController = TextEditingController();
  final TextEditingController SubClassController = TextEditingController();
  final TextEditingController Product_PartsController = TextEditingController();
  final TextEditingController ItemMeasurementController =
      TextEditingController();
  final TextEditingController SerialNoStatusController =
      TextEditingController();

  final TextEditingController manualItemCodeController =
      TextEditingController();

  // --- State Variables ---
  String searchMode = 'Product Code';
  List<Map<String, dynamic>> addedItems = [];
  bool isProcessing = false;

  InternalDamageMainController() {
    _loadSalesmanName();
  }

  @override
  void dispose() {
    productCodeController.dispose();
    serialNoController.dispose();
    serialNoFocusNode.dispose();
    itemCodeController.dispose();
    itemDetailsController.dispose();
    FranchiseController.dispose();
    ItemClassController.dispose();
    SubClassController.dispose();
    Product_PartsController.dispose();
    ItemMeasurementController.dispose();
    manualItemCodeController.dispose();
    SerialNoStatusController.dispose();
    super.dispose();
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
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

    if (Loginuserno == '') Loginuserno = 'Emp001';
    notifyListeners();
  }

  void setSearchMode(String mode) {
    searchMode = mode;
    clearInputs();
    notifyListeners();
  }

  void clearInputs() {
    productCodeController.clear();
    serialNoController.clear();
    manualItemCodeController.clear();
    _clearItemDetailFields();
    notifyListeners();
  }

  void _clearItemDetailFields() {
    itemCodeController.clear();
    itemDetailsController.clear();
    FranchiseController.clear();
    ItemClassController.clear();
    SubClassController.clear();
    Product_PartsController.clear();
    ItemMeasurementController.clear();
    notifyListeners();
  }

  // Fetch Item Details
  Future<Map<String, dynamic>?> fetchItemDetails(
      {required String type, required String value}) async {
    try {
      _clearItemDetailFields();
      final data = await InternalDamageApiService.fetchItemDetails(
          type: type, value: value);

      if (data["status"] == "success") {
        productCodeController.text =
            data["product_barcode"] ?? "No Product code";
        itemCodeController.text = data["item_code"] ?? "";
        itemDetailsController.text = data["description"] ?? "";
        FranchiseController.text = data["franchise"] ?? "";
        ItemClassController.text = data["item_class"] ?? "";
        SubClassController.text = data["subclass"] ?? "";
        Product_PartsController.text = data["product_parts"] ?? "";
        ItemMeasurementController.text =
            data["Cubic_Meter"]?.toString() ?? "0.0";
        SerialNoStatusController.text = data["serial_status"] ?? "";

        notifyListeners();
        return data;
      }
      return null;
    } catch (e) {
      print("Error fetching item details: $e");
      return null;
    }
  }

  // Check Location
  Future<List<dynamic>?> checkItemLocation(
      Map<String, dynamic> itemData, String serialNo) async {
    return await InternalDamageApiService.checkItemLocation(
        itemCode: itemData["item_code"],
        productBarcode: itemData["product_barcode"],
        serialNo: serialNo);
  }

  void addItem({
    required Map<String, dynamic> itemData,
    required String? serialNo,
    required String locationCode,
    required List<PlatformFile> images,
    required String remarks,
  }) {
    addedItems.add({
      "location_code": locationCode,
      "product_code": itemData["product_barcode"] ?? productCodeController.text,
      "serial_no": serialNo ?? "No Serial",
      "item_code": itemData["item_code"] ?? "",
      "description": itemData["description"] ?? "",
      "franchise": itemData["franchise"] ?? "",
      "item_class": itemData["item_class"] ?? "",
      "subclass": itemData["subclass"] ?? "",
      "part": itemData["product_parts"] ?? "",
      "cbm": itemData["Cubic_Meter"]?.toString() ?? "0.0",
      "images": images,
      "remarks": remarks,
    });

    clearInputs();
    notifyListeners();
  }

  void removeItem(int index) {
    if (index >= 0 && index < addedItems.length) {
      addedItems.removeAt(index);
      notifyListeners();
    }
  }

  void clearAllItems() {
    addedItems.clear();
    clearInputs();
    notifyListeners();
  }

  // Returns: Map result.
  // success: boolean
  // message: String (error message or success message)
  // response: full response body if success
  Future<Map<String, dynamic>> submitDamageReport() async {
    if (addedItems.isEmpty) {
      return {"success": false, "message": "No items to submit."};
    }

    isProcessing = true;
    notifyListeners();

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final url = "$ipAddress/insert_internal_damage_details/";

      List<Map<String, dynamic>> payload = [];

      for (var item in addedItems) {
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
          "Org_ID": loginorgid == 'Unknown Salesman' ? "TEST_ORG" : loginorgid,
          "Org_Name": loginuserwarehousename == 'Unknown warehouse'
              ? "Test Warehouse"
              : loginuserwarehousename,
          "Warhouse_Name": loginuserwarehousename == 'Unknown warehouse'
              ? "Test Warehouse"
              : loginuserwarehousename,
          "WHR_Superuser_No": Loginuserno == '' ? "SU_TEST" : Loginuserno,
          "WHR_SuperUser_Name": Salesupervisorname == 'Unknown commersialname'
              ? "Test User"
              : Salesupervisorname,
          "Item_Code": item['item_code'],
          "Item_Ddescription": item['description'],
          "Product_Code": item['product_code'],
          "Serail_No": item['serial_no'],
          "Franchse": item['franchise'],
          "Item_Class": item['item_class'],
          "Sub_Class": item['subclass'],
          "Prod_Part": item['part'],
          "Location_Code": item['location_code'],
          "Created_By":
              loginusername == 'Unknown Salesman' ? "tester" : loginusername,
          "Remarks": item['remarks'] ?? "",
          "imageDetails": imageDetailsList
        });
      }

      final response = await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: json.encode(payload),
      );

      isProcessing = false;
      notifyListeners();

      if (response.statusCode == 200 || response.statusCode == 201) {
        return {
          "success": true,
          "message": "Submitted Successfully",
          "data": response.body
        };
      } else {
        return {
          "success": false,
          "message": "Failed with status: ${response.statusCode}"
        };
      }
    } catch (e) {
      isProcessing = false;
      notifyListeners();
      return {"success": false, "message": "Error: $e"};
    }
  }
}

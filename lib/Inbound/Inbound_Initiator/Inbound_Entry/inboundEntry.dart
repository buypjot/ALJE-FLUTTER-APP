import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/Inbound/Models/Message_Box.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:aljeflutterapp/components/constaints.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_html/html.dart' as html;
import 'inbound_shipment_details.dart';
import 'inbound_product_info.dart';

class InboundInitiatorEntryPage extends StatefulWidget {
  const InboundInitiatorEntryPage({super.key});

  @override
  State<InboundInitiatorEntryPage> createState() =>
      _InboundInitiatorEntryPageState();
}

class _InboundInitiatorEntryPageState extends State<InboundInitiatorEntryPage> {
  final _formKey = GlobalKey<FormState>();

  // Shared Controllers - to be passed to child pages
  TextEditingController suppliersiteController = TextEditingController();
  TextEditingController houseBLController = TextEditingController();
  TextEditingController containerCountController = TextEditingController();
  TextEditingController clearanceDtController = TextEditingController();
  TextEditingController supplierNameController = TextEditingController();
  TextEditingController supplierNoController = TextEditingController();
  TextEditingController BayanController = TextEditingController();
  TextEditingController BLDateController = TextEditingController();
  TextEditingController POLController = TextEditingController();
  TextEditingController LCNoController1 = TextEditingController();
  TextEditingController LCNoController2 = TextEditingController();
  TextEditingController LCNoController3 = TextEditingController();
  TextEditingController InvoiceNo1Controller = TextEditingController();
  TextEditingController InvoiceNo1ValueController = TextEditingController();
  TextEditingController TermPaymentController = TextEditingController();
  TextEditingController BayanDateController = TextEditingController();
  TextEditingController ETDDateController = TextEditingController();
  TextEditingController PODController = TextEditingController();
  TextEditingController BillNoController = TextEditingController();
  TextEditingController InvoiceNo2Controller = TextEditingController();
  TextEditingController InvoiceNo2ValueController = TextEditingController();
  TextEditingController TermPayment2Controller = TextEditingController();
  TextEditingController MasterBLController = TextEditingController();
  TextEditingController ETAController = TextEditingController();
  TextEditingController LineNameController = TextEditingController();
  TextEditingController BillDueDateController = TextEditingController();
  TextEditingController InvoiceNo3Controller = TextEditingController();
  TextEditingController InvoiceNo3ValueController = TextEditingController();
  TextEditingController TermPayment3Controller = TextEditingController();
  TextEditingController ContainerNoController = TextEditingController();
  TextEditingController SizeControlller = TextEditingController();
  TextEditingController PoNoControlller = TextEditingController();

  // Focus Nodes
  FocusNode supplierFocus = FocusNode();
  FocusNode houseBLFocus = FocusNode();
  FocusNode containerCountFocus = FocusNode();
  FocusNode clearanceDtFocus = FocusNode();
  FocusNode supplierNameFocus = FocusNode();
  FocusNode suppliersiteFocus = FocusNode();
  FocusNode supplierNoFocus = FocusNode();
  FocusNode BayanFocus = FocusNode();
  FocusNode BLDateFocus = FocusNode();
  FocusNode POLFocus = FocusNode();
  FocusNode LCNoFocus = FocusNode();
  FocusNode LCNo2Focus = FocusNode();
  FocusNode LCNo3Focus = FocusNode();
  FocusNode InvoiceNo1Focus = FocusNode();
  FocusNode InvoiceNo1ValueFocus = FocusNode();
  FocusNode TermPaymentFocus = FocusNode();
  FocusNode BayanDateFocus = FocusNode();
  FocusNode ETDDateFocus = FocusNode();
  FocusNode PODFocus = FocusNode();
  FocusNode BillNoFocus = FocusNode();
  FocusNode InvoiceNo2Focus = FocusNode();
  FocusNode InvoiceNo2ValueFocus = FocusNode();
  FocusNode TermPayment2Focus = FocusNode();
  FocusNode MasterBLFocus = FocusNode();
  FocusNode ETAFocus = FocusNode();
  FocusNode LineNameFocus = FocusNode();
  FocusNode BillDueDateFocus = FocusNode();
  FocusNode InvoiceNo3Focus = FocusNode();
  FocusNode InvoiceNo3ValueFocus = FocusNode();
  FocusNode TermPayment3Focus = FocusNode();
  FocusNode ContainerNoFocus = FocusNode();
  FocusNode SizeFocus = FocusNode();
  FocusNode containerAddButtonFocus = FocusNode();
  FocusNode poNumberFocus = FocusNode();
  FocusNode poAddFocus = FocusNode();
  FocusNode IncoTermsFocus = FocusNode();
  FocusNode IncoTerms2Focus = FocusNode();
  FocusNode IncoTerms3Focus = FocusNode();

  // State Variables
  String _shipmentType = 'International';
  String _bayanLabel = 'Bayan No';
  String _bayanDateLabel = 'Bayan Date';
  bool _isInternational = true;
  bool _showInDialog = false;
  bool _showPoDialog = false;
  bool _fillShippedWithBalance = false;
  String? _uploadedFileName;
  int _downloadCount = 0;
  bool isLoading = false;
  List<String> existingBayanNumbers = [];
  String? _INCOTermsValue1;
  String? _INCOTermsValue2;
  String? _INCOTermsValue3;
  final List<String> INCOTerms = ['FOB', 'EXW', 'CFR', 'CIF', 'DDP'];
  List<Map<String, dynamic>> _excelSerialNumbers =
      []; // For storing serials from Sheet2

  // Product Lists
  List<Map<String, dynamic>> poList = [];
  final Map<int, TextEditingController> shippedQtyControllers = {};
  final Map<int, TextEditingController> containerNoControllers = {};

  // Container Lists
  final List<Map<String, dynamic>> _containers = [];
  List<Map<String, dynamic>> _excelContainers = [];
  Map<String, List<Map<String, dynamic>>> _poContainerMap = {};
  List<Map<String, dynamic>> _excelProducts = [];

  // Document Upload
  PlatformFile? _selectedPoDocFile;
  List<PlatformFile> _selectedPoDocs = [];
  bool _isUploading = false;
  TextEditingController _poNumberForDocController = TextEditingController();
  String _selectedPoNumberForDocs = '';

  Timer? _debounceTimer;
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();

  String? docNo = '';

  // ADD THESE VARIABLES FOR MINIO UPLOAD
  Uint8List? _excelFileBytes; // Store Excel file bytes for MinIO upload
  bool _excelUploadedToMinIO = false;
  bool _poDocsUploadedToMinIO = false;

  @override
  void initState() {
    super.initState();
    _fetchExistingBayanNumbers();
    _loadSalesmanName();
    clearanceDtController.clear();
  }

  @override
  void dispose() {
    shippedQtyControllers.values.forEach((c) => c.dispose());
    containerNoControllers.values.forEach((c) => c.dispose());
    _debounceTimer?.cancel();
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();

    // Dispose all text controllers
    suppliersiteController.dispose();
    houseBLController.dispose();
    containerCountController.dispose();
    clearanceDtController.dispose();
    supplierNameController.dispose();
    supplierNoController.dispose();
    BayanController.dispose();
    BLDateController.dispose();
    POLController.dispose();
    LCNoController1.dispose();
    LCNoController2.dispose();
    LCNoController3.dispose();
    InvoiceNo1Controller.dispose();
    InvoiceNo1ValueController.dispose();
    TermPaymentController.dispose();
    BayanDateController.dispose();
    ETDDateController.dispose();
    PODController.dispose();
    BillNoController.dispose();
    InvoiceNo2Controller.dispose();
    InvoiceNo2ValueController.dispose();
    TermPayment2Controller.dispose();
    MasterBLController.dispose();
    ETAController.dispose();
    LineNameController.dispose();
    BillDueDateController.dispose();
    InvoiceNo3Controller.dispose();
    InvoiceNo3ValueController.dispose();
    TermPayment3Controller.dispose();
    ContainerNoController.dispose();
    SizeControlller.dispose();
    PoNoControlller.dispose();
    _poNumberForDocController.dispose();

    super.dispose();
  }

  Future<void> _fetchSupplierDetails(String vendorNumber) async {
    if (vendorNumber.isEmpty) return;
    final ipAddress = await getActiveInbound_IpAddress();
    final url = '$ipAddress/supplier/$vendorNumber/';
    print("Fetching supplier details from: $url");
    try {
      final response = await http.get(Uri.parse(url));
      final data = json.decode(response.body);
      if (data['status'] == 'success') {
        setState(() {
          supplierNameController.text = data['vendor_name'] ?? '';
          suppliersiteController.text = data['vendor_site'] ?? '';
        });
      } else {
        setState(() {
          supplierNameController.text = '';
          suppliersiteController.text = '';
        });
        if (mounted) {
          CompactTopRightNotifications.showError(
            context: context,
            message: "Kindly enter a correct Supplier No",
            title: "Supplier Not Found",
          );
        }
      }
    } catch (e) {
      print('Error fetching supplier details: $e');
      if (mounted) {
        CompactTopRightNotifications.showError(
          context: context,
          message: "Error fetching supplier details. Please try again.",
          title: "Network Error",
        );
      }
    }
  }

  void _handleShipmentTypeChange(String? value) {
    if (value != null) {
      setState(() {
        _shipmentType = value;
        _isInternational = value == 'International';
        if (value == 'Domestic') {
          _bayanLabel = 'D.INO.No';
          _bayanDateLabel = 'D.INO.Date';
        } else {
          _bayanLabel = 'Bayan No';
          _bayanDateLabel = 'Bayan Date';
        }
      });
    }
  }

  Future<void> _fetchExistingBayanNumbers() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response =
          await http.get(Uri.parse('$ipAddress/get_existing_bayan_numbers/'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() => existingBayanNumbers = List<String>.from(data['data']));
      }
    } catch (e) {
      print('Error fetching existing bayan numbers: $e');
    }
  }

  Future<Map<String, dynamic>?> fetchItemDescription(String itemCode) async {
    final ipAddress = await getActiveInbound_IpAddress();
    final url = Uri.parse('$ipAddress/get-item-description/$itemCode/');
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return {
        "item_desc": data['item_desc'],
        "class": data['class'],
        "subclass": data['subclass'],
        "franchise": data['franchise'],
      };
    }
    return null;
  }

  Future<void> attachItemDescriptions() async {
    final IpAddress = await getActiveInbound_IpAddress();
    for (var item in poList) {
      final itemCode = item['ITEM_CODE']?.toString().trim();
      final poNumber = item['PO_NUMBER']?.toString().trim();
      if (itemCode == null || itemCode.isEmpty) {
        item['ITEM_DESC'] = itemCode ?? '-';
        item['CLASS'] = '-';
        item['SUBCLASS'] = '-';
        item['FRANCHISE'] = '-';
        continue;
      }
      try {
        final details = await fetchItemDescription(itemCode);
        if (details != null &&
            details['item_desc'] != null &&
            details['franchise'] != null &&
            details['class'] != null &&
            details['subclass'] != null) {
          item['ITEM_DESC'] = details['item_desc'] ?? '-';
          item['CLASS'] = details['class'] ?? '-';
          item['SUBCLASS'] = details['subclass'] ?? '-';
          item['FRANCHISE'] = details['franchise'] ?? '-';
        } else if (poNumber != null && poNumber.isNotEmpty) {
          final uri =
              Uri.parse('$IpAddress/get_pending_po/?po_number=$poNumber');
          final response = await http.get(uri);
          if (response.statusCode == 200) {
            final List<dynamic> data = jsonDecode(response.body);
            var matchingItem = data.firstWhere(
                (poItem) => poItem['ITEM_CODE']?.toString().trim() == itemCode,
                orElse: () => null);
            if (matchingItem != null) {
              item['ITEM_DESC'] =
                  matchingItem['ITEM_DESC']?.toString().trim() ?? itemCode;
              item['CLASS'] = matchingItem['CLASS']?.toString().trim() ?? '-';
              item['SUBCLASS'] =
                  matchingItem['SUBCLASS']?.toString().trim() ?? '-';
              item['FRANCHISE'] =
                  matchingItem['FRANCHISE']?.toString().trim() ?? '-';
            } else {
              item['ITEM_DESC'] = itemCode;
              item['CLASS'] = '-';
              item['SUBCLASS'] = '-';
              item['FRANCHISE'] = '-';
            }
          } else {
            item['ITEM_DESC'] = itemCode;
            item['CLASS'] = '-';
            item['SUBCLASS'] = '-';
            item['FRANCHISE'] = '-';
          }
        } else {
          item['ITEM_DESC'] = details?['item_desc'] ?? itemCode;
          item['CLASS'] = details?['class'] ?? '-';
          item['SUBCLASS'] = details?['subclass'] ?? '-';
          item['FRANCHISE'] = details?['franchise'] ?? '-';
        }
      } catch (e) {
        print("Error fetching description for $itemCode: $e");
        item['ITEM_DESC'] = itemCode;
        item['CLASS'] = '-';
        item['SUBCLASS'] = '-';
        item['FRANCHISE'] = '-';
      }
    }
    setState(() {});
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
    saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Salesman';

    saveloginno = prefs.getString('salesloginno');
    saleslogiOrgid = prefs.getString('saleslogiOrgid') ?? 'Unknown Salesman';
    saleslogiOrgwarehousename =
        prefs.getString('saleslogiOrgwarehousename') ?? 'Unknown Salesman';
  }

  Widget _buildDocumentHeader(bool isMobile) {
    return Padding(
      padding: EdgeInsets.all(8),
      child: Row(
        children: [
          Row(
            children: [
              Text('Shipment Type:',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    _buildCustomRadio('Domestic', 'Domestic'),
                    SizedBox(width: 12),
                    _buildCustomRadio('International', 'International'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomRadio(String value, String label) {
    bool isLocked = poList.isNotEmpty;
    // Visually indicate locked state
    Color activeColor = isLocked
        ? Colors.blue.shade300
        : Colors.blue.shade600; // Lighter blue if locked
    Color inactiveColor = Colors.grey.shade400;
    Color textColor = _shipmentType == value
        ? (isLocked ? Colors.blue.shade300 : Colors.blue.shade800)
        : Colors.grey.shade700;

    return GestureDetector(
      onTap: () {
        if (isLocked) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Cannot change Shipment Type after adding items. Please clear the form first.'),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }
        _handleShipmentTypeChange(value);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: _shipmentType == value ? activeColor : inactiveColor,
                width: _shipmentType == value ? 5 : 1.5,
              ),
            ),
          ),
          SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: textColor,
              fontWeight:
                  _shipmentType == value ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Scaffold(
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.inbox_rounded, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Inbound Entry',
                style: TextStyle(
                    fontSize: Responsive.isMobile(context) ? 13 : 15,
                    fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: Colors.white,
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
                        Image.asset("assets/images/user.png",
                            height: 30, width: 30, fit: BoxFit.cover),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(saveloginname ?? 'Loading...',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis),
                            Text(
                                "$saveloginrole ( $saveloginno )" ??
                                    'Loading...',
                                style: const TextStyle(
                                    fontSize: 13, color: Colors.grey),
                                overflow: TextOverflow.ellipsis),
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
      body: Padding(
        padding: const EdgeInsets.all(4.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildDocumentHeader(isMobile),
              const SizedBox(height: 5),
              Expanded(
                child: Scrollbar(
                  thumbVisibility: true,
                  trackVisibility: true,
                  thickness: 6,
                  radius: const Radius.circular(8),
                  scrollbarOrientation: ScrollbarOrientation.right,
                  interactive: true,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        // PAGE 1: Shipment Details Section
                        InboundShipmentDetails(
                          isMobile: isMobile,
                          shipmentType: _shipmentType,
                          isInternational: _isInternational,
                          isSupplierReadOnly:
                              poList.isNotEmpty, // Lock supplier if items exist
                          bayanLabel: _bayanLabel,
                          bayanDateLabel: _bayanDateLabel,
                          onShipmentTypeChange: _handleShipmentTypeChange,
                          suppliersiteController: suppliersiteController,
                          houseBLController: houseBLController,
                          containerCountController: containerCountController,
                          clearanceDtController: clearanceDtController,
                          supplierNameController: supplierNameController,
                          supplierNoController: supplierNoController,
                          BayanController: BayanController,
                          BLDateController: BLDateController,
                          POLController: POLController,
                          LCNoController1: LCNoController1,
                          LCNoController2: LCNoController2,
                          LCNoController3: LCNoController3,
                          InvoiceNo1Controller: InvoiceNo1Controller,
                          InvoiceNo1ValueController: InvoiceNo1ValueController,
                          TermPaymentController: TermPaymentController,
                          BayanDateController: BayanDateController,
                          ETDDateController: ETDDateController,
                          PODController: PODController,
                          BillNoController: BillNoController,
                          InvoiceNo2Controller: InvoiceNo2Controller,
                          InvoiceNo2ValueController: InvoiceNo2ValueController,
                          TermPayment2Controller: TermPayment2Controller,
                          MasterBLController: MasterBLController,
                          ETAController: ETAController,
                          LineNameController: LineNameController,
                          BillDueDateController: BillDueDateController,
                          InvoiceNo3Controller: InvoiceNo3Controller,
                          InvoiceNo3ValueController: InvoiceNo3ValueController,
                          TermPayment3Controller: TermPayment3Controller,
                          existingBayanNumbers: existingBayanNumbers,
                          onSupplierSubmit: (value) =>
                              _fetchSupplierDetails(value),
                          onSupplierSearchTap: () =>
                              _fetchSupplierDetails(supplierNoController.text),

                          // Focus Nodes
                          supplierFocus: supplierFocus,
                          houseBLFocus: houseBLFocus,
                          containerCountFocus: containerCountFocus,
                          clearanceDtFocus: clearanceDtFocus,
                          supplierNameFocus: supplierNameFocus,
                          suppliersiteFocus: suppliersiteFocus,
                          supplierNoFocus: supplierNoFocus,
                          BayanFocus: BayanFocus,
                          BLDateFocus: BLDateFocus,
                          POLFocus: POLFocus,
                          LCNoFocus: LCNoFocus,
                          LCNo2Focus: LCNo2Focus,
                          LCNo3Focus: LCNo3Focus,
                          InvoiceNo1Focus: InvoiceNo1Focus,
                          InvoiceNo1ValueFocus: InvoiceNo1ValueFocus,
                          TermPaymentFocus: TermPaymentFocus,
                          BayanDateFocus: BayanDateFocus,
                          ETDDateFocus: ETDDateFocus,
                          PODFocus: PODFocus,
                          BillNoFocus: BillNoFocus,
                          InvoiceNo2Focus: InvoiceNo2Focus,
                          InvoiceNo2ValueFocus: InvoiceNo2ValueFocus,
                          TermPayment2Focus: TermPayment2Focus,
                          MasterBLFocus: MasterBLFocus,
                          ETAFocus: ETAFocus,
                          LineNameFocus: LineNameFocus,
                          BillDueDateFocus: BillDueDateFocus,
                          InvoiceNo3Focus: InvoiceNo3Focus,
                          InvoiceNo3ValueFocus: InvoiceNo3ValueFocus,
                          TermPayment3Focus: TermPayment3Focus,
                          IncoTermsFocus: IncoTermsFocus,
                          IncoTerms2Focus: IncoTerms2Focus,
                          IncoTerms3Focus: IncoTerms3Focus,
                          INCOTermsValue1: _INCOTermsValue1,
                          INCOTermsValue2: _INCOTermsValue2,
                          INCOTermsValue3: _INCOTermsValue3,
                          onIncoTerms1Changed: (value) =>
                              setState(() => _INCOTermsValue1 = value),
                          onIncoTerms2Changed: (value) =>
                              setState(() => _INCOTermsValue2 = value),
                          onIncoTerms3Changed: (value) =>
                              setState(() => _INCOTermsValue3 = value),
                          INCOTerms: INCOTerms,
                        ),

                        const Divider(thickness: 1, height: 16),
                        const SizedBox(height: 5),

                        if (isMobile) ...[
                          if (_isInternational)
                            Row(
                              children: [
                                Text("Add Containers",
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[700])),
                                const SizedBox(width: 4),
                                StatefulBuilder(
                                  builder: (context, setState) {
                                    return Checkbox(
                                      value: _showInDialog,
                                      onChanged: (value) async {
                                        setState(() =>
                                            _showInDialog = value ?? false);
                                        if (value ?? false)
                                          _showContainerInfoDialog(isMobile);
                                      },
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                    );
                                  },
                                ),
                              ],
                            ),
                          // Row(
                          //   children: [
                          //     Text("Add PO",
                          //         style: TextStyle(
                          //             fontSize: 12, color: Colors.grey[700])),
                          //     const SizedBox(width: 4),
                          //     StatefulBuilder(
                          //       builder: (context, setState) {
                          //         return Checkbox(
                          //           value: _showPoDialog,
                          //           onChanged: (value) async {
                          //             setState(
                          //                 () => _showPoDialog = value ?? false);
                          //             if (value ?? false)
                          //               _showPOInfoDialog(isMobile);
                          //           },
                          //           materialTapTargetSize:
                          //               MaterialTapTargetSize.shrinkWrap,
                          //           visualDensity: VisualDensity.compact,
                          //         );
                          //       },
                          //     ),
                          //   ],
                          // ),
                          const Divider(thickness: 1, height: 16),
                        ] else ...[
                          if (_isInternational)
                            Row(
                              children: [
                                Row(
                                  children: [
                                    Text("Add Containers",
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[700])),
                                    const SizedBox(width: 4),
                                    StatefulBuilder(
                                      builder: (context, setState) {
                                        return Checkbox(
                                          value: _showInDialog,
                                          onChanged: (value) {
                                            setState(() =>
                                                _showInDialog = value ?? false);
                                            if (value ?? false)
                                              _showContainerInfoDialog(
                                                  isMobile);
                                          },
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          visualDensity: VisualDensity.compact,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          const SizedBox(width: 20),
                          // Row(
                          //   children: [
                          //     Text("Add PO",
                          //         style: TextStyle(
                          //             fontSize: 12,
                          //             color: Colors.grey[700])),
                          //     const SizedBox(width: 4),
                          //     StatefulBuilder(
                          //       builder: (context, setState) {
                          //         return Checkbox(
                          //           value: _showPoDialog,
                          //           onChanged: (value) {
                          //             setState(() =>
                          //                 _showPoDialog = value ?? false);
                          //             if (value ?? false)
                          //               _showPOInfoDialog(isMobile);
                          //           },
                          //           materialTapTargetSize:
                          //               MaterialTapTargetSize.shrinkWrap,
                          //           visualDensity: VisualDensity.compact,
                          //         );
                          //       },
                          //     ),
                          //   ],
                          // ),
                          const Divider(thickness: 1, height: 16),
                        ],

                        // PAGE 2: Product Info Section
                        InboundProductInfo(
                          isMobile: isMobile,
                          poList: poList,
                          shippedQtyControllers: shippedQtyControllers,
                          containerNoControllers: containerNoControllers,
                          isInternational: _isInternational,
                          poNoController: PoNoControlller,
                          onAddProduct: _addProduct,
                          onFillShippedChanged: (value) {
                            setState(
                                () => _fillShippedWithBalance = value ?? false);
                          },
                          fillShippedWithBalance: _fillShippedWithBalance,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
              // PAGE 3: Action Buttons
              _buildActionButtons(isMobile),
            ],
          ),
        ),
      ),
    );
  }

  // Container Dialog Methods
  Future<void> _downloadEmptyExcelTemplate() async {
    _downloadCount++;
    var excel = Excel.createExcel();
    Sheet sheetObject = excel['ContainerInfo'];
    sheetObject.appendRow(['Container No', 'Size']);
    final excelBytes = excel.encode();
    if (excelBytes == null) return;

    if (kIsWeb) {
      final blob = html.Blob([excelBytes]);
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute("download", "ContainerInfo_$_downloadCount.xlsx")
        ..click();
      html.Url.revokeObjectUrl(url);
    } else {
      Directory? directory;
      if (Platform.isAndroid || Platform.isIOS) {
        if (await Permission.storage.request().isGranted) {
          directory = await getExternalStorageDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }
      if (directory != null) {
        String fileName = 'ContainerInfo_$_downloadCount.xlsx';
        String filePath = '${directory.path}/$fileName';
        File(filePath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(excelBytes);
      }
    }
  }

  void _showContainerInfoDialog(bool isMobile) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Container(
          constraints: BoxConstraints(
            maxWidth: isMobile ? MediaQuery.of(context).size.width : 550,
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: StatefulBuilder(builder: (context, setState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        topRight: Radius.circular(12)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Container Information",
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[800])),
                      IconButton(
                          icon: const Icon(Icons.cancel, size: 20),
                          onPressed: () {
                            setState(() {
                              Navigator.pop(context);
                              _showInDialog = false;
                            });
                          }),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Align(
                                alignment: Alignment.centerRight,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    OutlinedButton.icon(
                                      icon: SvgPicture.asset(
                                          'assets/images/excel.svg',
                                          height: 16,
                                          width: 16,
                                          color: Colors.blue.shade700),
                                      label: const Text('Download',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500)),
                                      onPressed: () async {
                                        await _downloadEmptyExcelTemplate();
                                        setState(() {});
                                      },
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 20, vertical: 10),
                                        side: BorderSide(
                                            color: Colors.blue.shade700,
                                            width: 1.2),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(6)),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    OutlinedButton.icon(
                                      icon: SvgPicture.asset(
                                          'assets/images/excel.svg',
                                          height: 16,
                                          width: 16,
                                          color: Colors.blue.shade700),
                                      label: const Text('Upload',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500)),
                                      onPressed: () async {
                                        await _uploadExcelFile();
                                        setState(() {});
                                      },
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 20, vertical: 10),
                                        side: BorderSide(
                                            color: Colors.blue.shade700,
                                            width: 1.2),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(6)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        _buildUploadedFileView(),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
    if (mounted) setState(() => _showInDialog = false);
  }

  Widget _buildUploadedFileView() {
    if (_uploadedFileName == null) {
      return const Text("No file uploaded",
          style: TextStyle(color: Colors.grey, fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: Icon(Icons.insert_drive_file, color: Colors.blue),
          title: Text(_uploadedFileName!,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          subtitle: _excelProducts.isNotEmpty
              ? Text(
                  "${_excelProducts.length} products, ${_excelContainers.length} container entries",
                  style: TextStyle(fontSize: 11, color: Colors.green))
              : null,
        ),
      ],
    );
  }

  // PO Balance Validation Method
  Future<List<String>> _validatePoBalances(
      String supplierNumber, List<Map<String, dynamic>> pendingItems) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/check_po_balance/');

      // Aggregate quantities by PO + ItemCode
      Map<String, double> aggregated = {};

      for (var item in pendingItems) {
        String po = item['poNo'] ?? '';
        String itemCode = item['modelNo'] ?? ''; // Using modelNo as item_code
        double qty = (item['qty'] as num?)?.toDouble() ?? 0.0;

        if (po.isNotEmpty && itemCode.isNotEmpty && qty > 0) {
          String key = '${po}_$itemCode';
          aggregated[key] = (aggregated[key] ?? 0) + qty;
        }
      }

      if (aggregated.isEmpty) return [];

      // Prepare payload
      List<Map<String, dynamic>> poItemsPayload = [];
      aggregated.forEach((key, totalQty) {
        var parts = key.split('_');
        if (parts.length >= 2) {
          poItemsPayload.add({
            'po_number': parts[0],
            'item_code': parts[1], // Assuming modelNo is item_code
            'passed_qty': totalQty,
          });
        }
      });

      final payload = {
        'supplier_number': supplierNumber,
        'po_items': poItemsPayload,
      };

      print("🔍 Validating PO Balance Payload: ${jsonEncode(payload)}");

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      print(
          "🔍 Validation Response: ${response.statusCode} - ${response.body}");

      List<String> errors = [];

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        List<dynamic> results = data['results'] ?? [];

        for (var res in results) {
          String status = res['STATUS'] ?? 'ERROR';
          String message = res['MESSAGE'] ?? '';
          String po = res['PO_NUMBER'] ?? '';
          String item = res['ITEM_CODE'] ?? '';

          if (status != 'OK') {
            errors.add("PO $po / Item $item: $message");
          }
        }
      } else {
        errors.add("Validation API failed with status ${response.statusCode}");
      }

      return errors;
    } catch (e) {
      print("❌ Validation Exception: $e");
      return ["Validation Error: ${e.toString()}"];
    }
  }

  // Excel Upload Methods - UPDATED TO STORE BYTES
  Future<void> _uploadExcelFile() async {
    // Add validation check for supplier details
    if (supplierNoController.text.trim().isEmpty &&
        supplierNameController.text.trim().isEmpty &&
        suppliersiteController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message:
              "Kindly enter Supplier No, Name, and Site before uploading Excel file");
      return;
    }

    if (supplierNoController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Kindly enter Supplier No before uploading Excel file");
      FocusScope.of(context).requestFocus(supplierNoFocus);
      return;
    }

    if (supplierNameController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Kindly enter Supplier Name before uploading Excel file");
      FocusScope.of(context).requestFocus(supplierNameFocus);
      return;
    }

    if (suppliersiteController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Kindly enter Supplier Site before uploading Excel file");
      FocusScope.of(context).requestFocus(suppliersiteFocus);
      return;
    }

    // if (!_isInternational && BayanController.text.trim().isEmpty) {
    //   CompactTopRightNotifications.showWarning(
    //       context: context,
    //       message: "Kindly enter Bayan No before uploading Excel file");
    //   FocusScope.of(context).requestFocus(BayanFocus);
    //   return;
    // }
    //
    try {
      FilePickerResult? excelResult = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        dialogTitle: 'Select Excel File',
        allowMultiple: false,
        withData: true,
      );
      if (excelResult == null) return;

      final pickedFile = excelResult.files.single;
      Uint8List? excelBytes = pickedFile.bytes;
      String excelName = pickedFile.name;
      if (excelBytes == null && pickedFile.path != null)
        excelBytes = await File(pickedFile.path!).readAsBytes();
      if (excelBytes == null) {
        CompactTopRightNotifications.showError(
            context: context, message: "Selected Excel file is invalid.");
        return;
      }

      // STORE EXCEL BYTES FOR MINIO UPLOAD - ADD THIS LINE
      _excelFileBytes = excelBytes;
      print("📊 Excel file bytes stored: ${excelBytes.length} bytes");

      var excel = Excel.decodeBytes(excelBytes);
      Set<String> excelPoNumbers = {};
      Map<String, int> poRowCount = {};

      // Extract PO numbers from Sheet1 for validation
      if (excel.tables.containsKey('Sheet1')) {
        var sheet1 = excel.tables['Sheet1']!;
        for (int rowIndex = 1; rowIndex < sheet1.rows.length; rowIndex++) {
          var row = sheet1.rows[rowIndex];
          if (row.isNotEmpty && row.length > 0) {
            String poNo = row[0]?.value?.toString()?.trim() ?? '';
            if (poNo.isNotEmpty) {
              excelPoNumbers.add(poNo);
              poRowCount[poNo] = (poRowCount[poNo] ?? 0) + 1;
            }
          }
        }
        print("Found ${excelPoNumbers.length} unique PO numbers in Excel");
      }

      // Validate supplier and PO numbers
      final ipAddress = await getActiveInbound_IpAddress();
      final supplierNo = supplierNoController.text.trim();
      final url = Uri.parse('$ipAddress/supplier/$supplierNo/');
      List<String> validPoNumbers = [];

      try {
        final response = await http.get(url);
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success') {
            validPoNumbers = List<String>.from(data['po_numbers'] ?? []);
            print(
                "Valid POs for supplier $supplierNo: ${validPoNumbers.length}");
          } else if (data['status'] == 'not_found') {
            CompactTopRightNotifications.showWarning(
                context: context, message: "Supplier $supplierNo not found");
            return;
          }
        } else {
          CompactTopRightNotifications.showError(
              context: context, message: "Failed to fetch supplier details");
          return;
        }
      } catch (e) {
        CompactTopRightNotifications.showError(
            context: context,
            message: "Network error fetching supplier details: $e");
        return;
      }

      // Check for invalid PO numbers
      List<String> invalidPoNumbers = [];
      for (String excelPo in excelPoNumbers) {
        if (!validPoNumbers.contains(excelPo)) invalidPoNumbers.add(excelPo);
      }

      if (invalidPoNumbers.isNotEmpty) {
        CompactTopRightNotifications.showWarning(
            context: context,
            message: "${invalidPoNumbers.length} invalid PO numbers found");
        await _showInvalidPoDialog(invalidPoNumbers, poRowCount);
        return;
      }

      Set<String> uniqueContainers = {};
      int addedRows = 0;

      // Clear previous serial numbers
      _excelSerialNumbers.clear(); // Add this line
      print("🧹 Cleared previous serial numbers before new upload");

      // ============ EXTRACT SERIAL NUMBERS FROM SHEET2 ============
      if (excel.tables.containsKey('Sheet2')) {
        var sheet2 = excel.tables['Sheet2']!;
        int serialCount = 0;
        for (int rowIndex = 1; rowIndex < sheet2.rows.length; rowIndex++) {
          var row = sheet2.rows[rowIndex];
          if (row.length >= 2) {
            String modelNo = row[0]?.value?.toString()?.trim() ?? '';
            String serialNo = row[1]?.value?.toString()?.trim() ?? '';

            if (modelNo.isNotEmpty && serialNo.isNotEmpty) {
              _excelSerialNumbers.add({
                'MODEL_NO': modelNo,
                'SERIAL_NO': serialNo,
                'EXCEL_ROW': rowIndex,
                'EXTRACTED_AT': DateTime.now().toIso8601String(),
              });
              serialCount++;
            }
          }
        }
        print("✅ Extracted $serialCount serial numbers from Sheet2");
      } else {
        print("⚠️ Sheet2 not found in Excel file");
      }

      // ============ EXTRACT CONTAINER DATA FROM SHEET1 ============
      List<Map<String, dynamic>> pendingItems = [];

      if (excel.tables.containsKey('Sheet1')) {
        var sheet1 = excel.tables['Sheet1']!;
        int totalRows = sheet1.rows.length;
        print("Processing Sheet1 with $totalRows rows");

        for (int rowIndex = 1; rowIndex < totalRows; rowIndex++) {
          var row = sheet1.rows[rowIndex];
          if (row.length >= 12) {
            try {
              // Extract basic fields
              String poNo = row[0]?.value?.toString()?.trim() ?? '';
              String containerNo = row[1]?.value?.toString()?.trim() ?? '';
              String sealNo = row[2]?.value?.toString()?.trim() ?? '';
              String modelNo = row[3]?.value?.toString()?.trim() ?? '';

              // Extract ALL container-specific fields from Excel
              String hsCode = row[4]?.value?.toString()?.trim() ?? '';

              // Qty_1 (column F)
              dynamic qty1Value = row[5]?.value;
              double qty1 = 0;
              if (qty1Value != null) {
                if (qty1Value is double)
                  qty1 = qty1Value;
                else if (qty1Value is int)
                  qty1 = qty1Value.toDouble();
                else
                  qty1 = double.tryParse(qty1Value.toString().trim()) ?? 0;
              }

              // Measure_1 (column G)
              String measure1 = row[6]?.value?.toString()?.trim() ?? '';

              // Qty_2 (column H)
              dynamic qty2Value = row[7]?.value;
              double qty2 = 0;
              if (qty2Value != null) {
                if (qty2Value is double)
                  qty2 = qty2Value;
                else if (qty2Value is int)
                  qty2 = qty2Value.toDouble();
                else
                  qty2 = double.tryParse(qty2Value.toString().trim()) ?? 0;
              }

              // Measure_2 (column I)
              String measure2 = row[8]?.value?.toString()?.trim() ?? '';

              // NW (Net Weight) - column J
              dynamic nwValue = row[9]?.value;
              double nw = 0;
              if (nwValue != null) {
                if (nwValue is double)
                  nw = nwValue;
                else if (nwValue is int)
                  nw = nwValue.toDouble();
                else
                  nw = double.tryParse(nwValue.toString().trim()) ?? 0;
              }

              // GW (Gross Weight) - column K
              dynamic gwValue = row[10]?.value;
              double gw = 0;
              if (gwValue != null) {
                if (gwValue is double)
                  gw = gwValue;
                else if (gwValue is int)
                  gw = gwValue.toDouble();
                else
                  gw = double.tryParse(gwValue.toString().trim()) ?? 0;
              }

              // KGS - column L
              dynamic kgsValue = row[11]?.value;
              double kgs = 0;
              if (kgsValue != null) {
                if (kgsValue is double)
                  kgs = kgsValue;
                else if (kgsValue is int)
                  kgs = kgsValue.toDouble();
                else
                  kgs = double.tryParse(kgsValue.toString().trim()) ?? 0;
              }

              // The main quantity is Qty_1
              double qty = qty1;

              if (poNo.isNotEmpty &&
                  containerNo.isNotEmpty &&
                  modelNo.isNotEmpty &&
                  qty > 0) {
                uniqueContainers.add(containerNo);
                String rowId =
                    '${poNo}_${containerNo}_${modelNo}_${qty}_$rowIndex';

                bool alreadyExists =
                    poList.any((item) => item['EXCEL_ROW_ID'] == rowId);
                if (!alreadyExists) {
                  pendingItems.add({
                    'rowId': rowId,
                    'poNo': poNo,
                    'containerNo': containerNo,
                    'sealNo': sealNo,
                    'modelNo': modelNo,
                    'qty': qty,

                    // CONTAINER-SPECIFIC FIELDS
                    'hsCode': hsCode,
                    'qty1': qty1,
                    'measure1': measure1,
                    'qty2': qty2,
                    'measure2': measure2,
                    'nw': nw,
                    'gw': gw,
                    'kgs': kgs,

                    'excelRowIndex': rowIndex,
                    'originalExcelOrder': rowIndex,
                  });
                  addedRows++;
                }
              }
            } catch (e) {
              print("❌ Error parsing row $rowIndex: $e");
            }
          } else {
            print("⚠️ Row $rowIndex has insufficient columns: ${row.length}");
          }
        }

        print("✅ Parsed $addedRows items from Sheet1");
        print("📦 Unique containers: ${uniqueContainers.length}");

        // Process items with item descriptions
        if (pendingItems.isNotEmpty) {
          // --- BEGIN Validation Check ---
          CompactTopRightNotifications.showInfo(
              context: context, message: "Validating against PO balances...");

          List<String> validationErrors = await _validatePoBalances(
              supplierNoController.text.trim(), pendingItems);

          if (validationErrors.isNotEmpty) {
            String errorMsg = validationErrors.join("\n");

            // Show Dialog with errors
            await showDialog(
              context: context,
              barrierDismissible: false,
              builder: (BuildContext context) {
                return AlertDialog(
                  title: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.red),
                      SizedBox(width: 8),
                      Text("Validation Failed",
                          style: TextStyle(color: Colors.red)),
                    ],
                  ),
                  content: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 500,
                      maxHeight: MediaQuery.of(context).size.height * 0.6,
                    ),
                    child: SingleChildScrollView(
                      child: ListBody(
                        children: [
                          Text(
                              "The following items exceed their available PO balance:",
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          SizedBox(height: 8),
                          Text(errorMsg, style: TextStyle(fontSize: 13)),
                          SizedBox(height: 12),
                          Text("Please correct the Excel file and try again.",
                              style: TextStyle(fontStyle: FontStyle.italic)),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      child: Text("OK"),
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                );
              },
            );

            // Abort the process - do NOT add items
            return;
          }
          // --- END Validation Check ---

          pendingItems.sort((a, b) =>
              (a['excelRowIndex'] as int).compareTo(b['excelRowIndex'] as int));

          List<Future<Map<String, dynamic>>> futures = [];
          for (var itemData in pendingItems) {
            futures.add(_processExcelRowWithItemDescription(itemData, false));
          }

          List<Map<String, dynamic>> processedItems =
              await Future.wait(futures);
          processedItems.sort((a, b) => (a['EXCEL_ROW_ORDER'] as int)
              .compareTo(b['EXCEL_ROW_ORDER'] as int));

          // Clear existing items and add new ones
          setState(() {
            poList.clear();
            shippedQtyControllers.clear();
            containerNoControllers.clear();

            poList.addAll(processedItems);
            _uploadedFileName = excelName;

            if (containerCountController.text.isEmpty ||
                containerCountController.text == "0") {
              containerCountController.text =
                  uniqueContainers.length.toString();
            }

            // Initialize controllers for shipped quantities
            for (int i = 0; i < poList.length; i++) {
              shippedQtyControllers[i] = TextEditingController(
                text: poList[i]['SHIPPED_QTY'].toString(),
              );
            }
          });
        }
      } else {
        CompactTopRightNotifications.showError(
            context: context, message: "Excel file must contain 'Sheet1'");
        return;
      }

      // Show success summary
      String summary = "Excel parsed successfully!\n"
          "• $addedRows items added from Sheet1\n"
          "• ${_excelSerialNumbers.length} serials from Sheet2\n"
          "• ${uniqueContainers.length} unique containers\n"
          "Click SAVE button to save to database.";

      CompactTopRightNotifications.showSuccess(
          context: context, message: summary);

      print(
          "🎉 Upload complete: $addedRows items, ${_excelSerialNumbers.length} serials");
    } catch (e) {
      print("❌ Exception in _uploadExcelFile: $e");
      CompactTopRightNotifications.showError(
          context: context,
          message:
              "Error processing Excel file: ${e.toString().split('\n').first}");
    }
  }

  Future<Map<String, dynamic>> _processExcelRowWithItemDescription(
      Map<String, dynamic> itemData, bool addToList) async {
    try {
      String rowId = itemData['rowId'];
      String poNo = itemData['poNo'];
      String containerNo = itemData['containerNo'];
      String sealNo = itemData['sealNo'];
      String modelNo = itemData['modelNo'];
      double qty = itemData['qty'];

      int excelRowIndex = itemData['excelRowIndex'];
      int originalExcelOrder = itemData['originalExcelOrder'] ?? excelRowIndex;

      // Get item details
      final itemDetails = await fetchItemDescription(modelNo);
      String? itemDesc = itemDetails?['item_desc'];
      String? franchise = itemDetails?['franchise'];
      String? className = itemDetails?['class'];
      String? subClass = itemDetails?['subclass'];

      itemDesc = itemDesc ?? modelNo;
      franchise = franchise ?? '-';
      className = className ?? '-';
      subClass = subClass ?? '-';

      // Get container-specific fields
      String hsCode = itemData['hsCode']?.toString() ?? '';
      double qty1 = (itemData['qty1'] as double?) ?? 0.0;
      String measure1 = itemData['measure1']?.toString() ?? '';
      double qty2 = (itemData['qty2'] as double?) ?? 0.0;
      String measure2 = itemData['measure2']?.toString() ?? '';
      double nw = (itemData['nw'] as double?) ?? 0.0; // Excel column is 'NW'
      double gw = (itemData['gw'] as double?) ?? 0.0;
      double kgs = (itemData['kgs'] as double?) ?? 0.0;

      return {
        'EXCEL_ROW_ID': rowId,
        'EXCEL_ROW_ORDER': originalExcelOrder,
        'EXCEL_PO_NO': poNo,
        'EXCEL_CONTAINER_NO': containerNo,
        'EXCEL_SEAL_NO': sealNo,
        'EXCEL_MODEL_NO': modelNo,
        'EXCEL_QTY': qty,

        // Add Excel-specific container fields
        'EXCEL_HS_CODE': hsCode,
        'EXCEL_QTY_1': qty1.toString(),
        'EXCEL_MEASURE_1': measure1,
        'EXCEL_QTY_2': qty2.toString(),
        'EXCEL_MEASURE_2': measure2,
        'EXCEL_NW': nw.toString(), // Keep as NW for Excel reference
        'EXCEL_GW': gw.toString(),
        'EXCEL_KGS': kgs.toString(),

        // Regular fields
        'PO_NUMBER': poNo,
        'FRANCHISE': franchise,
        'CLASS': className,
        'SUBCLASS': subClass,
        'ITEM_CODE': modelNo,
        'ITEM_DESC': itemDesc,
        'PO_QUANTITY': qty,
        'REC_QTY': 0,
        'BALANCE_QTY': qty,
        'SHIPPED_QTY': qty,
        'CONTAINER_NO': containerNo,
        'SEAL_NO': sealNo,

        // Container fields (for direct access)
        'HS_CODE': hsCode,
        'QTY_1': qty1,
        'MEASURE_1': measure1,
        'QTY_2': qty2,
        'MEASURE_2': measure2,
        'MW': nw, // IMPORTANT: Map Excel's 'NW' to Django's 'MW'
        'GW': gw,
        'KGS': kgs,

        // Serial numbers are handled separately from Sheet2
        'SERIAL_NUMBERS': [], // Empty because serials are in Sheet2
        'SERIAL_COUNT': 0,
        'SERIAL_NO': '',
        'SHOW_SPLIT_BUTTON': false,
        'IS_SPLIT_ROW': false,
        'IS_ORIGINAL_SPLIT_ROW': false,
        'IS_SHIPPED_QTY_READONLY': true,
        'PARENT_ID': null,
        'FROM_EXCEL': true,
      };
    } catch (e) {
      print("❌ Error processing row: $e");
      return {
        'EXCEL_ROW_ID': itemData['rowId'],
        'EXCEL_ROW_ORDER':
            itemData['originalExcelOrder'] ?? itemData['excelRowIndex'],
        'EXCEL_PO_NO': itemData['poNo'],
        'EXCEL_CONTAINER_NO': itemData['containerNo'],
        'EXCEL_SEAL_NO': itemData['sealNo'],
        'EXCEL_MODEL_NO': itemData['modelNo'],
        'EXCEL_QTY': itemData['qty'],
        'PO_NUMBER': itemData['poNo'],
        'FRANCHISE': '-',
        'CLASS': '-',
        'SUBCLASS': '-',
        'ITEM_CODE': itemData['modelNo'],
        'ITEM_DESC': itemData['modelNo'],
        'PO_QUANTITY': itemData['qty'],
        'REC_QTY': 0,
        'BALANCE_QTY': itemData['qty'],
        'SHIPPED_QTY': itemData['qty'],
        'CONTAINER_NO': itemData['containerNo'],
        'SEAL_NO': itemData['sealNo'],
        'SERIAL_NUMBERS': [],
        'SERIAL_COUNT': 0,
        'SERIAL_NO': '',
        'SHOW_SPLIT_BUTTON': false,
        'IS_SPLIT_ROW': false,
        'IS_ORIGINAL_SPLIT_ROW': false,
        'IS_SHIPPED_QTY_READONLY': true,
        'PARENT_ID': null,
        'FROM_EXCEL': true,
      };
    }
  }

  Future<void> _showInvalidPoDialog(
      List<String> invalidPoNumbers, Map<String, int> poRowCount) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        insetPadding: EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 400, maxHeight: 300),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(8),
                        topRight: Radius.circular(8))),
                child: Row(
                  children: [
                    Icon(Icons.warning_rounded,
                        color: Colors.orange.shade700, size: 20),
                    SizedBox(width: 8),
                    Text("Invalid PO Numbers",
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange.shade800)),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Invalid PO numbers in Excel:",
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade700)),
                      SizedBox(height: 12),
                      Column(
                        children: invalidPoNumbers.map((po) {
                          int rowCount = poRowCount[po] ?? 0;
                          return Container(
                            margin: EdgeInsets.only(bottom: 8),
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: Colors.red.shade100, width: 1)),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                      color: Colors.red.shade100,
                                      borderRadius: BorderRadius.circular(12)),
                                  child: Center(
                                      child: Text(
                                          (invalidPoNumbers.indexOf(po) + 1)
                                              .toString(),
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.red.shade700))),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(po,
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.red.shade700)),
                                      SizedBox(height: 2),
                                      Text(
                                          "$rowCount row${rowCount > 1 ? 's' : ''}",
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade600)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                      SizedBox(height: 12),
                      Text("Check with supplier & upload corrected file.",
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                              fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    border:
                        Border(top: BorderSide(color: Colors.grey.shade200))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                          padding:
                              EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          minimumSize: Size.zero),
                      child: Text("OK",
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.blue.shade700)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addProduct() async {
    final poNumber = PoNoControlller.text.trim();
    if (poNumber.isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context, message: "Kindly enter a PO Number");
      return;
    }

    // ADD THIS: Check supplier number first
    if (supplierNoController.text.trim().isEmpty ||
        supplierNameController.text.trim().isEmpty ||
        suppliersiteController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message:
              "Kindly enter Supplier No, Name, and Site before adding products");
      return;
    }
    // ADD THIS: Validate PO belongs to supplier (for both international and domestic)
    final ipAddress = await getActiveInbound_IpAddress();
    final supplierNo = supplierNoController.text.trim();

    try {
      // First check if PO belongs to this supplier
      final checkSupplierPoUrl = Uri.parse('$ipAddress/supplier/$supplierNo/');
      final supplierResponse = await http.get(checkSupplierPoUrl);

      if (supplierResponse.statusCode == 200) {
        final supplierData = json.decode(supplierResponse.body);

        if (supplierData['status'] == 'success') {
          final validPoNumbers =
              List<String>.from(supplierData['po_numbers'] ?? []);

          if (!validPoNumbers.contains(poNumber)) {
            CompactTopRightNotifications.showWarning(
                context: context,
                message:
                    "PO $poNumber does not belong to supplier $supplierNo");
            PoNoControlller.text = "";
            return;
          }
        } else if (supplierData['status'] == 'not_found') {
          CompactTopRightNotifications.showWarning(
              context: context, message: "Supplier $supplierNo not found");
          PoNoControlller.text = "";
          return;
        }
      }
    } catch (e) {
      CompactTopRightNotifications.showError(
          context: context,
          message: "Failed to validate supplier PO relationship");
      return;
    }

    // Continue with existing PO check
    final checkUri = Uri.parse('$ipAddress/check_po_exists/$poNumber/');
    try {
      final checkResponse = await http.get(checkUri);
      final checkData = jsonDecode(checkResponse.body);
      if (checkData['exists'] == true) {
        CompactTopRightNotifications.showWarning(
            context: context, message: "PO $poNumber already saved.");
        PoNoControlller.text = "";
        return;
      }
    } catch (e) {
      CompactTopRightNotifications.showError(
          context: context, message: "Failed to check PO status.");
      return;
    }

    // Get PO details
    final uri = Uri.parse('$ipAddress/get_pending_po/?po_number=$poNumber');
    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        if (data.isNotEmpty) {
          // ADD THIS: Filter by supplier number to ensure PO belongs to this supplier
          final supplierPoCheckUri = Uri.parse(
              '$ipAddress/check_supplier_po/?supplier_no=$supplierNo&po_number=$poNumber');
          final supplierPoResponse = await http.get(supplierPoCheckUri);

          if (supplierPoResponse.statusCode == 200) {
            final supplierPoData = json.decode(supplierPoResponse.body);
            if (supplierPoData['belongs'] != true) {
              CompactTopRightNotifications.showWarning(
                  context: context,
                  message:
                      "PO $poNumber does not belong to supplier $supplierNo");
              PoNoControlller.text = "";
              return;
            }
          }

          final existingPoNumbers =
              poList.map((item) => item['PO_NUMBER']).toSet();
          final newItems = data
              .where((item) => !existingPoNumbers.contains(item['PO_NUMBER']))
              .map((item) => item as Map<String, dynamic>)
              .toList();

          // Handle domestic shipment default shipped quantity
          if (_shipmentType == 'Domestic') {
            for (var item in newItems) {
              double poQty =
                  double.tryParse(item['PO_QUANTITY']?.toString() ?? '0') ?? 0;
              double recQty =
                  double.tryParse(item['REC_QTY']?.toString() ?? '0') ?? 0;
              item['SHIPPED_QTY'] = poQty - recQty;
            }
          }

          if (newItems.isEmpty) {
            CompactTopRightNotifications.showWarning(
                context: context, message: "PO $poNumber already added.");
            return;
          }

          setState(() => poList.addAll(newItems));
          await attachItemDescriptions();
          PoNoControlller.clear();
        } else {
          CompactTopRightNotifications.showWarning(
              context: context, message: "No data found for PO $poNumber");
        }
      } else {
        CompactTopRightNotifications.showError(
            context: context,
            message: "Error fetching PO data. Please try again.");
      }
    } catch (e) {
      CompactTopRightNotifications.showError(
          context: context, message: "Network error occurred.");
    }
  }

  // PO Document Dialog
  void _showPOInfoDialog(bool isMobile) {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return Dialog(
            insetPadding: const EdgeInsets.all(20),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Container(
              width: isMobile ? double.maxFinite : 600,
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Add PO Documents",
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800])),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () {
                            Navigator.pop(context);
                            if (mounted) {
                              setState(() {
                                _showPoDialog = false;
                                _selectedPoDocs.clear();
                                _poNumberForDocController.clear();
                              });
                            }
                          },
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: supplierNoController.text.trim().isNotEmpty
                            ? Colors.green.shade50
                            : Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: supplierNoController.text.trim().isNotEmpty
                                ? Colors.green.shade100
                                : Colors.orange.shade100,
                            width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(
                              supplierNoController.text.trim().isNotEmpty
                                  ? Icons.check_circle
                                  : Icons.warning,
                              color: supplierNoController.text.trim().isNotEmpty
                                  ? Colors.green.shade600
                                  : Colors.orange.shade600,
                              size: 18),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Supplier Information",
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey[800])),
                                SizedBox(height: 2),
                                Text(
                                    supplierNoController.text.trim().isNotEmpty
                                        ? "Supplier: ${supplierNoController.text} - ${supplierNameController.text}"
                                        : "Kindly enter Supplier No first",
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: supplierNoController.text
                                                .trim()
                                                .isNotEmpty
                                            ? Colors.green.shade700
                                            : Colors.orange.shade700)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade100)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text("PO Number",
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue.shade800)),
                              SizedBox(width: 4),
                              if (supplierNoController.text.trim().isEmpty)
                                Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: Colors.orange.shade100,
                                      borderRadius: BorderRadius.circular(4)),
                                  child: Text("Enter Supplier No first",
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.orange.shade800)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _poNumberForDocController,
                            decoration: InputDecoration(
                              hintText: "Enter PO Number (e.g., 8372)",
                              hintStyle: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade500),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(6)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              suffixIcon: _poNumberForDocController
                                      .text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      onPressed: () => setStateDialog(() {
                                            _poNumberForDocController.clear();
                                            _selectedPoDocs.clear();
                                          }))
                                  : null,
                            ),
                            enabled:
                                supplierNoController.text.trim().isNotEmpty,
                            onChanged: (value) => setStateDialog(() {}),
                          ),
                          if (_poNumberForDocController.text.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                  "Documents will be named as: ${_poNumberForDocController.text}-1, ${_poNumberForDocController.text}-2, etc.",
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.green.shade700,
                                      fontStyle: FontStyle.italic)),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text("Upload PO Documents to MinIO",
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey[700])),
                              ]),
                          const SizedBox(height: 8),
                          Text(
                              "Upload multiple documents for PO ${_poNumberForDocController.text.isNotEmpty ? _poNumberForDocController.text : '[Enter PO Number]'}",
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[600])),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _isUploading ||
                                    _poNumberForDocController.text.isEmpty ||
                                    supplierNoController.text.trim().isEmpty
                                ? null
                                : () async {
                                    await _selectMultiplePODocuments();
                                    setStateDialog(() {});
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _poNumberForDocController
                                          .text.isEmpty ||
                                      supplierNoController.text.trim().isEmpty
                                  ? Colors.grey
                                  : buttonColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6)),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                            ),
                            icon: const Icon(Icons.upload_file, size: 18),
                            label: Text(_poNumberForDocController
                                        .text.isEmpty ||
                                    supplierNoController.text.trim().isEmpty
                                ? supplierNoController.text.trim().isEmpty
                                    ? "Enter Supplier No First"
                                    : "Enter PO Number First"
                                : "Select Documents for PO ${_poNumberForDocController.text}"),
                          ),
                          const SizedBox(height: 12),
                          Row(children: [
                            Text("Selected Documents:",
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700])),
                            SizedBox(width: 8),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                  color: _selectedPoDocs.isNotEmpty
                                      ? Colors.blue.shade100
                                      : Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(12)),
                              child: Text(_selectedPoDocs.length.toString(),
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: _selectedPoDocs.isNotEmpty
                                          ? Colors.blue.shade800
                                          : Colors.grey.shade600)),
                            ),
                            Spacer(),
                            if (_selectedPoDocs.isNotEmpty && !_isUploading)
                              TextButton(
                                onPressed: () => setStateDialog(
                                    () => _selectedPoDocs.clear()),
                                style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.delete_outline,
                                          size: 14, color: Colors.red),
                                      SizedBox(width: 4),
                                      Text("Clear All",
                                          style: TextStyle(
                                              fontSize: 11, color: Colors.red)),
                                    ]),
                              ),
                          ]),
                          const SizedBox(height: 8),
                          _buildDocumentList(),
                          if (_isUploading)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Column(children: [
                                LinearProgressIndicator(
                                    backgroundColor: Colors.grey[200],
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        buttonColor)),
                                SizedBox(height: 8),
                                Text(
                                    "Uploading ${_selectedPoDocs.length} documents to MinIO...",
                                    style: TextStyle(
                                        fontSize: 11, color: Colors.grey[600])),
                              ]),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // TextButton(
                        //   onPressed: _isUploading
                        //       ? null
                        //       : () {
                        //           Navigator.pop(context);
                        //           if (mounted) {
                        //             setState(() {
                        //               _showPoDialog = false;
                        //               _selectedPoDocs.clear();
                        //               _poNumberForDocController.clear();
                        //             });
                        //           }
                        //         },
                        //   child: const Text("Cancel"),
                        // ),
                        // SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: _isUploading ||
                                  _selectedPoDocs.isEmpty ||
                                  _poNumberForDocController.text.isEmpty ||
                                  supplierNoController.text.trim().isEmpty
                              ? null
                              : () async {
                                  setStateDialog(() => _isUploading = true);
                                  await _uploadMultiplePODocuments();
                                  setStateDialog(() => _isUploading = false);
                                },
                          style: ElevatedButton.styleFrom(
                              backgroundColor: buttonColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 12)),
                          child: Text(_isUploading
                              ? "Uploading..."
                              : "Upload Documents (${_selectedPoDocs.length})"),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _uploadMultiplePODocuments() async {
    if (supplierNoController.text.trim().isEmpty &&
        supplierNameController.text.trim().isEmpty &&
        suppliersiteController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Kindly enter Supplier No before uploading documents");
      return;
    }
    if (_selectedPoDocs.isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context, message: "Please select at least one document");
      return;
    }

    // If we don't have a docNo yet, we need to save the form first
    if (docNo == null || docNo!.isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Please save the form first to get a document number");
      return;
    }

    final result = await _uploadMultipleDocumentsToMinIO();
    if (result == null) return;

    if (result['status'] == 'success' ||
        result['status'] == 'partial_success') {
      final successCount = result['successful_uploads'] ?? 0;
      CompactTopRightNotifications.showSuccess(
          context: context,
          message: "Successfully uploaded $successCount documents to MinIO");

      await _showUploadResultDialog(result);

      setState(() {
        _selectedPoDocs.clear();
        _poNumberForDocController.clear();
        _showPoDialog = false;
        _isUploading = false;
      });

      Navigator.of(context, rootNavigator: true).pop();
    } else {
      CompactTopRightNotifications.showError(
          context: context,
          message: "Upload failed: ${result['error'] ?? 'Unknown error'}");
    }
  }

// Also add this helper method if it's missing
  Future<Map<String, dynamic>?> _uploadMultipleDocumentsToMinIO() async {
    if (supplierNoController.text.trim().isEmpty &&
        supplierNameController.text.trim().isEmpty &&
        suppliersiteController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Kindly enter Supplier No before uploading documents");
      return null;
    }
    if (_selectedPoDocs.isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context, message: "Please select at least one document");
      return null;
    }
    if (_poNumberForDocController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context, message: "Kindly enter PO Number");
      return null;
    }

    // Check if docNo is available
    if (docNo == null || docNo!.isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message:
              "Document number not available. Please save the form first.");
      return null;
    }

    setState(() => _isUploading = true);
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/save_po_documents_minio/';

      print("🌐 Calling PO Documents MinIO API from dialog: $url");

      var request = http.MultipartRequest('POST', Uri.parse(url));

      for (int i = 0; i < _selectedPoDocs.length; i++) {
        var doc = _selectedPoDocs[i];
        Uint8List? fileBytes;

        if (kIsWeb) {
          fileBytes = doc.bytes;
        } else if (doc.path != null) {
          File file = File(doc.path!);
          fileBytes = await file.readAsBytes();
        }

        if (fileBytes != null) {
          request.files.add(http.MultipartFile.fromBytes('document', fileBytes,
              filename: doc.name));
        }
      }

      // Use the non-null assertion since we checked above
      request.fields['doc_no'] = docNo!;
      request.fields['po_number'] = _poNumberForDocController.text.trim();
      request.fields['initiator_no'] = saveloginno ?? "unknown";
      request.fields['initiator_name'] = saveloginname ?? 'Unknown';

      var response = await request.send();
      var responseString = await response.stream.bytesToString();
      var responseData = json.decode(responseString);

      print("📊 PO Documents MinIO Response Status: ${response.statusCode}");
      print("📊 PO Documents MinIO Response Data: $responseData");

      if (response.statusCode == 201) {
        if (responseData['status'] == 'success' ||
            responseData['status'] == 'partial_success') {
          return responseData;
        }
      } else {
        CompactTopRightNotifications.showError(
            context: context,
            message:
                "Upload failed: ${responseData['error'] ?? 'Unknown error'}");
      }
      return responseData;
    } catch (e, stackTrace) {
      print("Error uploading documents: $e");
      print("Stack trace: $stackTrace");

      CompactTopRightNotifications.showError(
          context: context, message: "Upload error: ${e.toString()}");
      return null;
    } finally {
      setState(() => _isUploading = false);
    }
  }

// Also add this method if it's missing
  Future<void> _showUploadResultDialog(Map<String, dynamic> result) async {
    final successCount = result['successful_uploads'] ?? 0;
    final totalFiles = result['total_files'] ?? 0;
    final savedFiles = List<dynamic>.from(result['saved_files'] ?? []);
    final errors = List<dynamic>.from(result['errors'] ?? []);

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        insetPadding: EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 500, maxHeight: 500),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: result['status'] == 'success'
                      ? Colors.green.shade50
                      : Colors.orange.shade50,
                  borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(8),
                      topRight: Radius.circular(8)),
                ),
                child: Row(
                  children: [
                    Icon(
                        result['status'] == 'success'
                            ? Icons.check_circle
                            : Icons.warning,
                        color: result['status'] == 'success'
                            ? Colors.green.shade700
                            : Colors.orange.shade700,
                        size: 20),
                    SizedBox(width: 8),
                    Text(
                        result['status'] == 'success'
                            ? "Upload Successful"
                            : "Partial Success",
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: result['status'] == 'success'
                                ? Colors.green.shade800
                                : Colors.orange.shade800)),
                    Spacer(),
                    Text("$successCount/$totalFiles files",
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700)),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (savedFiles.isNotEmpty) ...[
                        Text("Uploaded Files:",
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800)),
                        SizedBox(height: 8),
                        ...savedFiles.map((file) {
                          return Container(
                            margin: EdgeInsets.only(bottom: 8),
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: Colors.green.shade100, width: 1)),
                            child: Row(children: [
                              Icon(Icons.check_circle,
                                  color: Colors.green.shade600, size: 16),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(file['original_name'] ?? 'Unknown',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.grey.shade800)),
                                      SizedBox(height: 2),
                                      Text(
                                          "MinIO Path: ${file['object_name'] ?? 'N/A'}",
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey.shade600),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                    ]),
                              ),
                            ]),
                          );
                        }).toList(),
                        SizedBox(height: 16),
                      ],
                      if (errors.isNotEmpty) ...[
                        Text("Failed Files:",
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.red.shade800)),
                        SizedBox(height: 8),
                        ...errors.map((error) {
                          return Container(
                            margin: EdgeInsets.only(bottom: 8),
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: Colors.red.shade100, width: 1)),
                            child: Row(children: [
                              Icon(Icons.error_outline,
                                  color: Colors.red.shade600, size: 16),
                              SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(error['file_name'] ?? 'Unknown',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.grey.shade800)),
                                      SizedBox(height: 2),
                                      Text(
                                          "Error: ${error['error'] ?? 'Unknown error'}",
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.red.shade600)),
                                    ]),
                              ),
                            ]),
                          );
                        }).toList(),
                      ],
                      SizedBox(height: 16),
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: Colors.blue.shade100, width: 1)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Upload Summary",
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue.shade800)),
                              SizedBox(height: 4),
                              Row(children: [
                                Icon(Icons.folder,
                                    color: Colors.blue.shade600, size: 14),
                                SizedBox(width: 6),
                                Text(
                                    "Bucket: ${result['bucket_name'] ?? 'N/A'}",
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade700)),
                              ]),
                            ]),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    border:
                        Border(top: BorderSide(color: Colors.grey.shade200))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: buttonColor,
                          padding: EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8)),
                      child: Text("Close",
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDocumentList() {
    if (_selectedPoDocs.isEmpty) {
      return Container(
        height: 120,
        width: double.infinity,
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.grey.shade300)),
        child: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.folder_open, size: 32, color: Colors.grey),
            SizedBox(height: 8),
            Text("No documents selected",
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ]),
        ),
      );
    }
    return Container(
      constraints: BoxConstraints(maxHeight: 200, minHeight: 50),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300)),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: _selectedPoDocs.length,
        itemBuilder: (context, index) {
          var doc = _selectedPoDocs[index];
          return Container(
            margin: EdgeInsets.only(bottom: 1),
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: index % 2 == 0 ? Colors.grey.shade50 : Colors.white,
              border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200, width: 0.5)),
            ),
            child: Row(children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                    color: _getFileColor(doc.name).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: _getFileColor(doc.name).withOpacity(0.3),
                        width: 1)),
                child: Center(
                    child: Text(_getFileIcon(doc.name),
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: _getFileColor(doc.name)))),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.name,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey[800]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    SizedBox(height: 2),
                    Row(children: [
                      Text('${(doc.size / 1024).toStringAsFixed(1)} KB',
                          style:
                              TextStyle(fontSize: 10, color: Colors.grey[600])),
                      SizedBox(width: 8),
                      Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                            color: _getFileColor(doc.name).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4)),
                        child: Text(_getFileType(doc.name),
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                                color: _getFileColor(doc.name))),
                      ),
                    ]),
                  ],
                ),
              ),
              if (!_isUploading)
                IconButton(
                  icon:
                      Icon(Icons.close, size: 16, color: Colors.grey.shade500),
                  onPressed: () =>
                      setState(() => _selectedPoDocs.removeAt(index)),
                  padding: EdgeInsets.zero,
                  constraints: BoxConstraints(minWidth: 24, minHeight: 24),
                ),
            ]),
          );
        },
      ),
    );
  }

  Future<void> _selectMultiplePODocuments() async {
    if (supplierNoController.text.trim().isEmpty ||
        supplierNameController.text.trim().isEmpty ||
        suppliersiteController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message:
              "Kindly enter Supplier No, Name, and Site before uploading documents");
      return;
    }

    if (_poNumberForDocController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context,
          message: "Kindly enter PO Number before selecting documents");
      return;
    }
    setState(
        () => _selectedPoNumberForDocs = _poNumberForDocController.text.trim());
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'jpg',
          'jpeg',
          'png',
          'doc',
          'docx',
          'xlsx',
          'xls'
        ],
        allowMultiple: true,
        dialogTitle: 'Select Documents for PO $_selectedPoNumberForDocs',
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        Set<String> existingFileNames =
            _selectedPoDocs.map((f) => f.name).toSet();
        List<PlatformFile> newFiles = result.files
            .where((file) => !existingFileNames.contains(file.name))
            .toList();
        if (newFiles.isEmpty) {
          CompactTopRightNotifications.showInfo(
              context: context,
              message: "All selected files are already in the list");
          return;
        }
        setState(() => _selectedPoDocs.addAll(newFiles));
        CompactTopRightNotifications.showSuccess(
            context: context,
            message:
                "Added ${newFiles.length} file(s) for PO $_selectedPoNumberForDocs");
      }
    } catch (e) {
      CompactTopRightNotifications.showError(
          context: context,
          message: "Error selecting documents: ${e.toString()}");
    }
  }

  bool _isSaving = false; // Add this flag
  void _saveForm() async {
    // Prevent multiple saves
    if (_isSaving || isLoading) {
      CompactTopRightNotifications.showInfo(
        context: context,
        message: "Please wait, saving in progress...",
      );
      return;
    }

    // Validate form first
    if (_formKey.currentState == null || !_formKey.currentState!.validate()) {
      return;
    }

    // Check supplier details
    if (supplierNoController.text.trim().isEmpty) {
      CompactTopRightNotifications.showWarning(
          context: context, message: "Kindly enter Supplier No before saving");
      return;
    }

    // Set saving flag to true
    setState(() {
      _isSaving = true;
      isLoading = true;
    });

    try {
      // CALL SAVE ONLY ONCE
      bool saved = await saveInboundBayanFull();

      if (saved) {
        print("✅ Save completed successfully");
      } else {
        print("❌ Save failed");
      }
    } catch (e) {
      print("Error during save: $e");
      CompactTopRightNotifications.showError(
          context: context, message: "Save failed: ${e.toString()}");
    } finally {
      // Reset flags
      setState(() {
        _isSaving = false;
        isLoading = false;
      });
    }
  }

// UPDATED SAVE FUNCTION WITH MINIO UPLOADS
  Future<bool> saveInboundBayanFull() async {
    try {
      // REMOVED DUPLICATE VALIDATION - Already done in _saveForm()
      if (!_isInternational && BayanController.text.trim().isEmpty) {
        CompactTopRightNotifications.showWarning(
            context: context, message: "Kindly Enter D.IN.No");
        setState(() {
          _isSaving = false;
          isLoading = false;
        });
        return false;
      }

      if (poList.isEmpty) {
        CompactTopRightNotifications.showWarning(
            context: context, message: "Kindly add at least one product");
        setState(() {
          _isSaving = false;
          isLoading = false;
        });
        return false;
      }

      // 1. FIRST: Save main data to database
      Map<String, dynamic> headerData = {
        "BAYAN_NO": BayanController.text.trim(),
        "MASTER_PL": MasterBLController.text.trim(),
        "HOUSE_PL": houseBLController.text.trim(),
        "BILL_NO": BillNoController.text.trim(),
        "BILL_DUE_DATE": BillDueDateController.text.trim(),
        "BAYAN_DATE": BayanDateController.text.trim(),
        "BL_DATE": BLDateController.text.trim(),
        "ETD_DATE": ETDDateController.text.trim(),
        "ETA_DATE": ETAController.text.trim(),
        "CONTAINER_COUNT": parseInt(containerCountController.text),
        "CLEARANCE_DATE": clearanceDtController.text.trim(),
        "SUPPLIER_NO": supplierNoController.text.trim(),
        "SUPPLIER_NAME": supplierNameController.text.trim(),
        "SUPPLIER_SITE": suppliersiteController.text.trim(),
        "POL": POLController.text.trim(),
        "POD": PODController.text.trim(),
        "LINE_NAME": LineNameController.text.trim(),
        "INVOICE_NO1": InvoiceNo1Controller.text.trim(),
        "LC_NO1": LCNoController1.text.trim(),
        "VALUE1": parseDouble(InvoiceNo1ValueController.text),
        "PAYMENT_TERM1": TermPaymentController.text.trim(),
        "INCOTERMS1": _INCOTermsValue1,
        "INVOICE_NO2": InvoiceNo2Controller.text.trim(),
        "LC_NO2": LCNoController2.text.trim(),
        "VALUE2": parseDouble(InvoiceNo2ValueController.text),
        "PAYMENT_TERMS2": TermPayment2Controller.text.trim(),
        "INCOTERMS2": _INCOTermsValue2,
        "INVOICE_NO3": InvoiceNo3Controller.text.trim(),
        "LC_NO3": LCNoController3.text.trim(),
        "VALUE3": parseDouble(InvoiceNo3ValueController.text),
        "PAYMENT_TERM3": TermPayment3Controller.text.trim(),
        "INCOTERMS3": _INCOTermsValue3,
        "INITIATOR_NO": saveloginno,
        "INITIATOR_NAME": saveloginname,
        "SHIPMENT_TYPE": _shipmentType,
        "IS_INTERNATIONAL": _isInternational,
      };

      // Prepare details data
      List<Map<String, dynamic>> detailsData = [];
      List<Map<String, dynamic>> serialNumbersData = [];

      // DEBUG: Print current serial numbers before processing
      print(
          "📊 DEBUG: _excelSerialNumbers count before processing: ${_excelSerialNumbers.length}");

      // Process poList for database
      for (var item in poList) {
        final poQty = parseDouble(item['PO_QUANTITY']);
        final recQty = parseDouble(item['REC_QTY']);
        final balanceQty = poQty - recQty;
        final shippedQty = parseDouble(item['SHIPPED_QTY']);

        Map<String, dynamic> detailItem = {
          "BAYAN_NO": BayanController.text.trim(),
          "PO_NUMBER": item['PO_NUMBER']?.toString() ??
              item['EXCEL_PO_NO']?.toString() ??
              "",
          "FRANCHISE": item['FRANCHISE']?.toString() ?? "-",
          "CLASS": item['CLASS']?.toString() ?? "-",
          "SUBCLASS": item['SUBCLASS']?.toString() ?? "-",
          "ITEM_CODE": item['ITEM_CODE']?.toString() ??
              item['EXCEL_MODEL_NO']?.toString() ??
              "",
          "ITEM_DESC": item['ITEM_DESC']?.toString() ??
              item['EXCEL_MODEL_NO']?.toString() ??
              "",
          "PO_QTY": poQty,
          "REC_QTY": recQty,
          "BALANCE_QTY": balanceQty,
          "SHIPPED_QTY": shippedQty,
          "CONTAINER_NO": item['CONTAINER_NO']?.toString() ??
              item['EXCEL_CONTAINER_NO']?.toString() ??
              "",
          "SEAL_NO": item['SEAL_NO']?.toString() ??
              item['EXCEL_SEAL_NO']?.toString() ??
              "",
          "HS_CODE": item['HS_CODE']?.toString() ??
              item['EXCEL_HS_CODE']?.toString() ??
              "",
          "QTY_1": parseDouble(item['QTY_1']) ??
              parseDouble(item['EXCEL_QTY_1']) ??
              0.0,
          "MEASURE_1": item['MEASURE_1']?.toString() ??
              item['EXCEL_MEASURE_1']?.toString() ??
              "",
          "QTY_2": parseDouble(item['QTY_2']) ??
              parseDouble(item['EXCEL_QTY_2']) ??
              0.0,
          "MEASURE_2": item['MEASURE_2']?.toString() ??
              item['EXCEL_MEASURE_2']?.toString() ??
              "",
          "MW": parseDouble(item['MW']) ?? parseDouble(item['EXCEL_NW']) ?? 0.0,
          "GW": parseDouble(item['GW']) ?? parseDouble(item['EXCEL_GW']) ?? 0.0,
          "KGS":
              parseDouble(item['KGS']) ?? parseDouble(item['EXCEL_KGS']) ?? 0.0,
          "ASSIGNED_QTY": parseDouble(item['ASSIGNED_QTY']),
          "SCANNED_QTY": parseDouble(item['SCANNED_QTY']),
          "TRUCK_NUMBER": "",
          "ARRIVAL_DATE": null,
          "EXIT_DATE": null,
          "DRIVER_INFO": "",
          "INITIATOR_NO": saveloginno,
          "INITIATOR_NAME": saveloginname,
          "STATUS": "H",
          "FROM_EXCEL": item['FROM_EXCEL'] ?? false,
        };

        detailsData.add(detailItem);
      }

      // ============ FIX FOR DUPLICATE SERIAL NUMBERS ============
      // Create a Set to track unique serial numbers
      Set<String> uniqueSerialKeys = {};

      if (_excelSerialNumbers.isNotEmpty) {
        String mainPoNumber = detailsData.isNotEmpty
            ? detailsData[0]['PO_NUMBER']?.toString() ?? ""
            : "";

        for (var serialItem in _excelSerialNumbers) {
          String modelNo = serialItem['MODEL_NO']?.toString()?.trim() ?? "";
          String serialNo = serialItem['SERIAL_NO']?.toString()?.trim() ?? "";

          // Create a unique key
          String uniqueKey = '$modelNo|$serialNo';

          // Skip if we've already processed this serial
          if (uniqueSerialKeys.contains(uniqueKey)) {
            print("⚠️ Skipping duplicate serial: $uniqueKey");
            continue;
          }

          if (modelNo.isNotEmpty && serialNo.isNotEmpty) {
            String poForSerial = mainPoNumber;
            for (var item in poList) {
              String itemModelNo = item['ITEM_CODE']?.toString() ??
                  item['EXCEL_MODEL_NO']?.toString() ??
                  "";
              if (itemModelNo.trim() == modelNo) {
                poForSerial = item['PO_NUMBER']?.toString() ??
                    item['EXCEL_PO_NO']?.toString() ??
                    mainPoNumber;
                break;
              }
            }

            serialNumbersData.add({
              "BAYAN_NO": BayanController.text.trim(),
              "PO_NUMBER": poForSerial,
              "MODEL_NO": modelNo,
              "SERIAL_NO": serialNo,
              "INITIATOR_NO": saveloginno,
              "INITIATOR_NAME": saveloginname,
              "DATE": DateTime.now().toString().split(' ')[0],
            });

            // Mark this serial as processed
            uniqueSerialKeys.add(uniqueKey);
          }
        }

        print("✅ Processed ${serialNumbersData.length} unique serial numbers");
      }

      // Save main data to database
      final ipAddress = await getActiveInbound_IpAddress();
      final mainSaveUrl = Uri.parse('$ipAddress/save_inbound_bayan/');

      Map<String, dynamic> payload = {
        "header": headerData,
        "details": detailsData,
        "serial_numbers": serialNumbersData,
        "user_name": saveloginname ?? "Unknown User",
      };

      print("📤 Saving main data to: $mainSaveUrl");
      print("📊 Serial numbers being sent: ${serialNumbersData.length}");

      final mainResponse = await http.post(
        mainSaveUrl,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      );

      if (mainResponse.statusCode != 200 && mainResponse.statusCode != 201) {
        CompactTopRightNotifications.showError(
            context: context,
            message: "Failed to save main data: ${mainResponse.body}");
        // Reset flags on error
        if (mounted) {
          setState(() {
            _isSaving = false;
            isLoading = false;
          });
        }
        return false;
      }

      var mainResponseData = json.decode(mainResponse.body);
      String savedDocNo = mainResponseData['doc_no'];
      print("✅ Main data saved. Document No: $savedDocNo");

      // Reset upload status
      _excelUploadedToMinIO = false;
      _poDocsUploadedToMinIO = false;

      // 2. SECOND: Upload Excel file to MinIO container bucket
      // IMPORTANT: Skip this temporarily to prevent backend 'ConnectionClosedError' due to invalid MinIO path (colons)
      bool skipExcelUploadToTestDuplicates =
          false; // Upload re-enabled after backend fix

      if (!skipExcelUploadToTestDuplicates &&
          _excelFileBytes != null &&
          _uploadedFileName != null) {
        print("📤 Uploading Excel file to container MinIO...");
        bool excelUploaded =
            await _uploadExcelToContainerMinIO(savedDocNo, _excelFileBytes!);
        _excelUploadedToMinIO = excelUploaded;
        if (excelUploaded) {
          print("✅ Excel file uploaded to container MinIO");
        } else {
          print("⚠️ Excel file upload to MinIO failed");
        }
      } else if (_excelFileBytes != null) {
        print("⏭️ Skipping Excel upload to MinIO for testing");
      }

      // 3. THIRD: Upload PO documents to MinIO PO bucket
      if (_selectedPoDocs.isNotEmpty &&
          _poNumberForDocController.text.isNotEmpty) {
        print("📤 Uploading PO documents to MinIO...");
        bool poDocsUploaded =
            await _uploadMultipleDocumentsToMinIOWithDocNo(savedDocNo);
        _poDocsUploadedToMinIO = poDocsUploaded;
        if (poDocsUploaded) {
          print("✅ PO documents uploaded to MinIO");
        } else {
          print("⚠️ PO documents upload to MinIO failed");
        }
      }

      // Show success dialog
      bool shouldClear = await _showSuccessDialog(savedDocNo,
          excelUploaded: _excelUploadedToMinIO,
          documentsUploaded: _poDocsUploadedToMinIO);

      // Clear serial numbers after successful save to prevent duplicates
      _excelSerialNumbers.clear();
      print("🧹 Cleared serial numbers after save");

      if (shouldClear) {
        _clearForm();
        _excelSerialNumbers.clear();
        _selectedPoDocs.clear();
        _poNumberForDocController.clear();
        _excelFileBytes = null;
        if (mounted) {
          setState(() => docNo = null);
        }
        return true;
      }

      return false; // This was the dead code issue - it's now reachable
    } catch (e) {
      print('❗ EXCEPTION while saving: $e');
      CompactTopRightNotifications.showError(
          context: context,
          message: "Error saving: ${e.toString().split('\n').first}");
      return false;
    } finally {
      // Ensure flags are always reset
      if (mounted && _isSaving) {
        setState(() {
          _isSaving = false;
          isLoading = false;
        });
      }
    }
  }

  // NEW FUNCTION: Upload Excel to Container MinIO
  Future<bool> _uploadExcelToContainerMinIO(
      String docNo, Uint8List excelBytes) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/container_mino_excel_upload/');

      print("🌐 Calling MinIO Container Upload API: $url");
      print(
          "📦 Uploading ${excelBytes.length} bytes as ${_uploadedFileName ?? 'excel_file.xlsx'}");

      var request = http.MultipartRequest('POST', url);

      // Add Excel file
      request.files.add(http.MultipartFile.fromBytes(
        'excel_file',
        excelBytes,
        filename: _uploadedFileName ?? 'uploaded_excel.xlsx',
      ));

      // Add form fields
      request.fields['doc_no'] = docNo;
      request.fields['bayan_no'] = BayanController.text.trim();
      request.fields['initiator_no'] = saveloginno ?? "unknown";
      request.fields['initiator_name'] = saveloginname ?? 'Unknown';

      // Add any supporting documents
      for (var doc in _selectedPoDocs) {
        Uint8List? fileBytes;
        if (kIsWeb) {
          fileBytes = doc.bytes;
        } else if (doc.path != null) {
          File file = File(doc.path!);
          fileBytes = await file.readAsBytes();
        }

        if (fileBytes != null) {
          request.files.add(http.MultipartFile.fromBytes(
            'documents',
            fileBytes,
            filename: doc.name,
          ));
        }
      }

      var response = await request.send();
      var responseString = await response.stream.bytesToString();
      var responseData = json.decode(responseString);

      print("📊 Container MinIO Response Status: ${response.statusCode}");
      print("📊 Container MinIO Response Data: $responseData");

      if (response.statusCode == 201) {
        print("✅ Excel uploaded to container MinIO successfully");
        return true;
      } else {
        print(
            "❌ Failed to upload Excel to container MinIO: ${responseData['error'] ?? 'Unknown error'}");
        return false;
      }
    } catch (e) {
      print("❌ Error uploading Excel to container MinIO: $e");
      return false;
    }
  }

  // NEW FUNCTION: Upload PO Documents to MinIO with DocNo
  Future<bool> _uploadMultipleDocumentsToMinIOWithDocNo(
      String docNoToUse) async {
    if (supplierNoController.text.trim().isEmpty ||
        _selectedPoDocs.isEmpty ||
        _poNumberForDocController.text.trim().isEmpty) {
      print("⚠️ Cannot upload PO documents: Missing required fields");
      return false;
    }

    setState(() => _isUploading = true);

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/save_po_documents_minio/';

      print("🌐 Calling PO Documents MinIO API: $url");
      print(
          "📦 Uploading ${_selectedPoDocs.length} documents for PO ${_poNumberForDocController.text}");

      var request = http.MultipartRequest('POST', Uri.parse(url));

      // Add all documents
      for (var doc in _selectedPoDocs) {
        Uint8List? fileBytes;
        if (kIsWeb) {
          fileBytes = doc.bytes;
        } else if (doc.path != null) {
          File file = File(doc.path!);
          fileBytes = await file.readAsBytes();
        }

        if (fileBytes != null) {
          request.files.add(http.MultipartFile.fromBytes(
            'document',
            fileBytes,
            filename: doc.name,
          ));
        }
      }

      // Use the provided docNo
      request.fields['doc_no'] = docNoToUse;
      request.fields['po_number'] = _poNumberForDocController.text.trim();
      request.fields['initiator_no'] = saveloginno ?? "unknown";
      request.fields['initiator_name'] = saveloginname ?? 'Unknown';

      var response = await request.send();
      var responseString = await response.stream.bytesToString();
      var responseData = json.decode(responseString);

      print("📊 PO Documents MinIO Response Status: ${response.statusCode}");
      print("📊 PO Documents MinIO Response Data: $responseData");

      if (response.statusCode == 201) {
        final successCount = responseData['successful_uploads'] ?? 0;
        CompactTopRightNotifications.showSuccess(
            context: context,
            message: "Uploaded $successCount documents to MinIO");
        return true;
      } else {
        CompactTopRightNotifications.showError(
            context: context,
            message:
                "Upload failed: ${responseData['error'] ?? 'Unknown error'}");
        return false;
      }
    } catch (e) {
      print("❌ Error uploading PO documents to MinIO: $e");
      CompactTopRightNotifications.showError(
          context: context,
          message: "Upload error: ${e.toString().split('\n').first}");
      return false;
    } finally {
      setState(() => _isUploading = false);
    }
  }

  String _getFileIcon(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    if (['pdf'].contains(ext)) return 'PDF';
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp'].contains(ext)) return 'IMG';
    if (['doc', 'docx'].contains(ext)) return 'DOC';
    if (['xlsx', 'xls', 'csv'].contains(ext)) return 'XLS';
    if (['txt'].contains(ext)) return 'TXT';
    return 'FILE';
  }

  Color _getFileColor(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    if (['pdf'].contains(ext)) return Colors.red;
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp'].contains(ext)) return Colors.green;
    if (['doc', 'docx'].contains(ext)) return Colors.blue;
    if (['xlsx', 'xls', 'csv'].contains(ext)) return Colors.green.shade800;
    if (['txt'].contains(ext)) return Colors.grey;
    return Colors.purple;
  }

  String _getFileType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    if (['pdf'].contains(ext)) return 'PDF Document';
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp'].contains(ext)) return 'Image';
    if (['doc', 'docx'].contains(ext)) return 'Word Document';
    if (['xlsx', 'xls', 'csv'].contains(ext)) return 'Excel File';
    if (['txt'].contains(ext)) return 'Text File';
    return 'Document';
  }

  // Action Buttons
  Widget _buildActionButtons(bool isMobile) {
    int poCount = _calculatePOCount();
    int containerCount = _calculateContainerCount();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              blurRadius: 5,
              offset: const Offset(0, -2))
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                _buildCounterWidget(
                    label: 'No. of Lines:',
                    value: poList.length.toString(),
                    icon: Icons.list_alt,
                    isMobile: isMobile),
                SizedBox(width: isMobile ? 15 : 30),
                _buildCounterWidget(
                    label: 'No. of PO:',
                    value: poCount.toString(),
                    icon: Icons.description,
                    isMobile: isMobile),
                SizedBox(width: isMobile ? 15 : 30),
                _buildCounterWidget(
                    label: 'No. of Container:',
                    value: containerCount.toString(),
                    icon: Icons.inventory,
                    isMobile: isMobile),
              ],
            ),
          ),
          Spacer(),
          _buildActionButton(
            'Save', Icons.save, buttonColor, _saveForm,
            isSmall: isMobile,
            isDisabled: _isSaving || isLoading, // Pass disabled state
          ),
          SizedBox(width: isMobile ? 10 : 20),
          _buildActionButton('Clear', Icons.clear, buttonColor, _clearForm,
              isSmall: isMobile),
        ],
      ),
    );
  }

  Widget _buildCounterWidget(
      {required String label,
      required String value,
      required IconData icon,
      required bool isMobile}) {
    return Row(
      children: [
        Icon(icon, size: isMobile ? 14 : 16, color: Colors.blue[800]),
        SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: isMobile ? 11 : 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700])),
        SizedBox(width: 4),
        Container(
          padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 6 : 8, vertical: isMobile ? 2 : 4),
          decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade100, width: 1)),
          child: Text(value,
              style: TextStyle(
                  fontSize: isMobile ? 12 : 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue[800])),
        ),
      ],
    );
  }

  int _calculatePOCount() {
    if (poList.isEmpty) return 0;
    Set<String> uniquePOs = {};
    for (var po in poList) {
      String? poNumber;
      if (po is Map<String, dynamic>) {
        poNumber = po['PO_NUMBER']?.toString() ??
            po['po_number']?.toString() ??
            po['poNumber']?.toString();
      } else if (po is String) poNumber = po as String?;
      if (poNumber != null && poNumber.isNotEmpty) uniquePOs.add(poNumber);
    }
    return uniquePOs.length;
  }

  int _calculateContainerCount() {
    if (poList.isEmpty) return 0;
    Set<String> uniqueContainers = {};
    for (var po in poList) {
      if (po is Map<String, dynamic>) {
        String? containerNo = po['CONTAINER_NO']?.toString() ??
            po['container_no']?.toString() ??
            po['containerNo']?.toString();
        if (containerNo != null && containerNo.isNotEmpty)
          uniqueContainers.add(containerNo);
      }
    }
    return uniqueContainers.length;
  }

  Widget _buildActionButton(
      String text, IconData icon, Color color, VoidCallback onPressed,
      {bool isSmall = false, bool isDisabled = false}) {
    return ElevatedButton.icon(
      icon: isDisabled
          ? SizedBox(
              width: isSmall ? 12 : 16,
              height: isSmall ? 12 : 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Icon(icon, size: isSmall ? 16 : 18),
      label: isDisabled
          ? Text("Saving...", style: commonWhiteStyle)
          : Text(text, style: commonWhiteStyle),
      onPressed: isDisabled ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: isDisabled ? color.withOpacity(0.5) : color,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(
            horizontal: isSmall ? 12 : 20, vertical: isSmall ? 8 : 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(0)),
      ),
    );
  }

  void _clearForm() async {
    _containers.clear();
    shippedQtyControllers.forEach((key, controller) => controller.clear());
    containerNoControllers.forEach((key, controller) => controller.clear());
    setState(() {
      _shipmentType = 'International';
      _isInternational = true;
      _bayanLabel = 'Bayan No';
      _bayanDateLabel = 'Bayan Date';
      _excelFileBytes = null;
      _uploadedFileName = null;
      _INCOTermsValue1 = null;
      _INCOTermsValue2 = null;
      _INCOTermsValue3 = null;
    });
    poList.clear();
    poList = poList
        .map((item) => {...item, 'SHIPPED_QTY': 0, 'CONTAINER_NO': ''})
        .toList();
    PoNoControlller.clear();
    ContainerNoController.clear();
    SizeControlller.clear();
    suppliersiteController.clear();
    houseBLController.clear();
    containerCountController.clear();
    clearanceDtController.clear();
    supplierNameController.clear();
    supplierNoController.clear();
    BayanController.clear();
    BLDateController.clear();
    POLController.clear();
    LCNoController1.clear();
    LCNoController2.clear();
    LCNoController3.clear();
    InvoiceNo1Controller.clear();
    InvoiceNo1ValueController.clear();
    TermPaymentController.clear();
    BayanDateController.clear();
    ETDDateController.clear();
    PODController.clear();
    BillNoController.clear();
    InvoiceNo2Controller.clear();
    InvoiceNo2ValueController.clear();
    TermPayment2Controller.clear();
    MasterBLController.clear();
    ETAController.clear();
    LineNameController.clear();
    BillDueDateController.clear();
    InvoiceNo3Controller.clear();
    InvoiceNo3ValueController.clear();
    TermPayment3Controller.clear();
    _fillShippedWithBalance = false;
    setState(() {});
  }

  double parseDouble(dynamic v) =>
      v == null || v.toString().isEmpty ? 0.0 : double.parse(v.toString());

  int? parseInt(dynamic v) =>
      v == null || v.toString().isEmpty ? null : int.parse(v.toString());

  // UPDATED SUCCESS DIALOG
  Future<bool> _showSuccessDialog(String savedDocNo,
      {bool excelUploaded = false, bool documentsUploaded = false}) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext ctx) {
            return AlertDialog(
              shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(5))),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 20, color: Colors.green),
                    const SizedBox(width: 8),
                    const Text('Successfully Saved',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.green)),
                  ]),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Text(savedDocNo,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade800)),
                  ),
                ],
              ),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Inbound Sent Successfully!',
                      style: TextStyle(fontSize: 13)),
                  SizedBox(height: 8),
                  if (excelUploaded)
                    Row(
                      children: [
                        Icon(Icons.check, size: 16, color: Colors.green),
                        SizedBox(width: 4),
                        Text('Excel file uploaded to MinIO',
                            style:
                                TextStyle(fontSize: 12, color: Colors.green)),
                      ],
                    ),
                  if (documentsUploaded)
                    Row(
                      children: [
                        Icon(Icons.check, size: 16, color: Colors.green),
                        SizedBox(width: 4),
                        Text('PO documents uploaded to MinIO',
                            style:
                                TextStyle(fontSize: 12, color: Colors.green)),
                      ],
                    ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop(true);
                  },
                  style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(2.0)),
                      backgroundColor: subcolor,
                      minimumSize: const Size(30.0, 28.0)),
                  child: const Text('OK',
                      style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ],
            );
          },
        ) ??
        false;
  }
}

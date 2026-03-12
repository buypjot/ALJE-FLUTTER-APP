import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../Database/IpAddress.dart';
import '../../components/Responsive.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class Inter_Transfer_Main_page extends StatefulWidget {
  final String topbarname;
  const Inter_Transfer_Main_page({
    Key? key,
    required this.topbarname,
  }) : super(key: key);

  @override
  State<Inter_Transfer_Main_page> createState() =>
      _Inter_Transfer_Main_pageState();
}

class _Inter_Transfer_Main_pageState extends State<Inter_Transfer_Main_page> {
  // --- USER DATA ---
  String? loginusername = '', loginuserrole = '', loginno = '';

  // --- FROM LOCATION STATE ---
  String? fromWarehouse, fromWarehouseNo, fromZone, fromBin;
  List<Map<String, String>> fromWarehouses = [];
  List<String> fromWarehouseNumbers = [], fromZones = [], fromBins = [];
  bool isLoadingFrom = false;
  bool isLoadingFromId = false;
  bool isLoadingFromZone = false;
  bool isLoadingFromBin = false;

  // --- TO LOCATION STATE ---
  String? toWarehouse, toWarehouseNo, toZone, toBin;
  List<Map<String, String>> toWarehouses = [];
  List<String> toWarehouseNumbers = [], toZones = [], toBins = [];
  bool isLoadingTo = false;
  bool isLoadingToId = false;
  bool isLoadingToZone = false;
  bool isLoadingToBin = false;

  // --- ITEM DATA ---
  List<Map<String, dynamic>> itemsList = [];
  bool isLoadingItems = false;

  // Controllers
  final ScrollController _verticalScrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  Map<String, TextEditingController> qtyControllers = {};

  // Filtered Items Getter
  List<Map<String, dynamic>> get _filteredItems {
    if (_searchQuery.isEmpty) return itemsList;
    return itemsList
        .where((item) => (item['Item_Code'] ?? '')
            .toString()
            .toLowerCase()
            .contains(_searchQuery.toLowerCase()))
        .toList();
  }

  // State for Warehouse Access Control
  String? loginWhCode;
  String? loginOrgId;
  String? loginOrgName;

  // Colors for Warehouse Cards (copied from Overall_Item_Location.dart)
  final List<Color> warehouseColors = [
    const Color(0xFF4299E1), // Blue
    const Color(0xFF48BB78), // Green
    const Color(0xFFED8936), // Orange
    const Color(0xFFF56565), // Red
    const Color(0xFF9F7AEA), // Purple
    const Color(0xFF38B2AC), // Teal
    const Color(0xFFECC94B), // Yellow
    const Color(0xFFED64A6), // Pink
    const Color(0xFF667EEA), // Indigo
    const Color(0xFF4FD1C5), // Cyan
    const Color(0xFFF687B3), // Rose
    const Color(0xFF63B3ED), // Light Blue
    const Color(0xFF68D391), // Light Green
    const Color(0xFFF6AD55), // Light Orange
    const Color(0xFFFC8181), // Light Red
    const Color(0xFFB794F4), // Light Purple
  ];

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
    _fetchWarehouses(); // Load initial warehouse list
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _searchController.dispose();
    for (var c in qtyControllers.values) c.dispose();
    super.dispose();
  }

  Future<void> _loadUserInfo() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      loginusername = prefs.getString('saveloginname') ?? 'Unknown User';
      loginuserrole = prefs.getString('salesloginrole') ?? 'Unknown Role';
      loginno = prefs.getString('salesloginno') ?? 'ID';
      loginWhCode = prefs.getString('saleslogiOrgwarehousename');
      loginOrgId = prefs.getString('saleslogiOrgid');
      loginOrgName = prefs.getString('salesloginOrgname');
    });
  }

  void _resetPage() {
    setState(() {
      // Reset From Location
      fromWarehouse = null;
      fromWarehouseNo = null;
      fromZone = null;
      fromBin = null;
      fromWarehouseNumbers = [];
      fromZones = [];
      fromBins = [];

      // Reset To Location
      toWarehouse = null;
      toWarehouseNo = null;
      toZone = null;
      toBin = null;
      toWarehouseNumbers = [];
      toZones = [];
      toBins = [];

      // Reset Items
      itemsList = [];
      _searchController.clear();
      _searchQuery = "";

      // Dispose and Clear controllers safely
      for (var c in qtyControllers.values) {
        c.dispose();
      }
      qtyControllers.clear();
    });
  }

  void _showProfessionalSuccess(
      String title, String message, VoidCallback onOk) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ]),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.green.shade50, shape: BoxShape.circle),
                child: Icon(Icons.check_circle,
                    size: 40, color: Colors.green.shade600),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onOk();
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 12)),
                  child: const Text("OK",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  // --- HELPER COLORS ---
  Color _getWarehouseColor(int index) {
    return warehouseColors[index % warehouseColors.length];
  }

  // --- PROFESSIONAL WARNING DIALOG ---
  void _showProfessionalWarning(
      String title, String message, VoidCallback? onOk) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          width: 400, // Reduced width for desktop
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.rectangle,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10.0,
                    offset: Offset(0.0, 10.0))
              ]),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: Colors.orange.shade50),
                child: Icon(Icons.warning_amber_rounded,
                    size: 40, color: Colors.orange.shade800),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    if (onOk != null) onOk();
                  },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade800,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 12)),
                  child: const Text("OK",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Color _getSelectedWarehouseColor(
      String? selectedId, List<Map<String, String>> list) {
    if (selectedId == null) return const Color(0xFF4299E1);
    final int selectedIndex = list.indexWhere((w) => w['id'] == selectedId);
    return selectedIndex >= 0
        ? warehouseColors[selectedIndex % warehouseColors.length]
        : const Color(0xFF4299E1);
  }

  // --- API HELPERS ---

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green),
    );
  }

  // --- LOCATION LOGIC ---

  Future<void> _fetchWarehouses() async {
    setState(() {
      isLoadingFrom = true;
      isLoadingTo = true;
    });
    try {
      final ip = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(Uri.parse("$ip/Get_WHR_Code/"));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        final List<Map<String, String>> list =
            data.map<Map<String, String>>((item) {
          return {
            'Physical_WHR': item['Physical_WHR']?.toString() ?? '',
            'id': item['WHR_Code']?.toString() ?? '',
            'name': item['Physical_WHR']?.toString() ?? '',
          };
        }).toList();

        setState(() {
          fromWarehouses = list;
          toWarehouses = list;
        });
      }
    } catch (e) {
      print("Error loading warehouses: $e");
    } finally {
      setState(() {
        isLoadingFrom = false;
        isLoadingTo = false;
      });
    }
  }

  Future<void> _fetchWarehouseNumbers(String whCode, bool isFrom) async {
    setState(() {
      if (isFrom) {
        isLoadingFromId = true;
        fromWarehouseNumbers = [];
        fromWarehouseNo = null;
        fromZone = null;
        fromBin = null;
        fromZones = [];
        fromBins = [];
      } else {
        isLoadingToId = true;
        toWarehouseNumbers = [];
        toWarehouseNo = null;
        toZone = null;
        toBin = null;
        toZones = [];
        toBins = [];
      }
    });

    try {
      final ip = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(Uri.parse("$ip/Get_WHR_ID/$whCode/"));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<String> list = [];
        if (data['WHR_IDs'] is List) {
          list = List<String>.from(data['WHR_IDs'].map((e) => e.toString()));
        } else if (data['WHR_IDs'] is String) {
          try {
            list = List<String>.from(
                json.decode(data['WHR_IDs']).map((e) => e.toString()));
          } catch (e) {
            list = [data['WHR_IDs'].toString()];
          }
        }

        setState(() {
          if (isFrom) {
            fromWarehouseNumbers = list;
          } else {
            toWarehouseNumbers = list;
          }
        });
      }
    } catch (e) {
      print("Error WHR_ID: $e");
    } finally {
      setState(() {
        if (isFrom)
          isLoadingFromId = false;
        else
          isLoadingToId = false;
      });
    }
  }

  Future<void> _fetchZones(String whCode, String whId, bool isFrom) async {
    setState(() {
      if (isFrom) {
        isLoadingFromZone = true;
        fromZones = [];
        fromZone = null;
        fromBin = null;
        fromBins = [];
      } else {
        isLoadingToZone = true;
        toZones = [];
        toZone = null;
        toBin = null;
        toBins = [];
      }
    });

    try {
      final ip = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(Uri.parse("$ip/Zone_Id/$whCode/$whId/"));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<String> list =
            List<String>.from(data['Zone_IDs'].map((e) => e.toString()));
        setState(() {
          if (isFrom) {
            fromZones = list;
          } else {
            toZones = list;
          }
        });
      }
    } catch (e) {
      print("Error ZONES: $e");
    } finally {
      setState(() {
        if (isFrom)
          isLoadingFromZone = false;
        else
          isLoadingToZone = false;
      });
    }
  }

  Future<void> _fetchBins(
      String whCode, String whId, String zoneId, bool isFrom) async {
    setState(() {
      if (isFrom) {
        isLoadingFromBin = true;
        fromBins = [];
        fromBin = null;
      } else {
        isLoadingToBin = true;
        toBins = [];
        toBin = null;
      }
    });

    try {
      final ip = await getActive_Location_Mapping_IpAddress();
      final response =
          await http.get(Uri.parse("$ip/Get_Bin_ID/$whCode/$whId/$zoneId/"));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<String> list = [];
        if (data['Bin_IDs'] is List) {
          list = List<String>.from(data['Bin_IDs'].map((e) => e.toString()));
        }
        setState(() {
          if (isFrom) {
            fromBins = list;
          } else {
            toBins = list;
          }
        });
      }
    } catch (e) {
      print("Error BINS: $e");
    } finally {
      setState(() {
        if (isFrom)
          isLoadingFromBin = false;
        else
          isLoadingToBin = false;
      });
    }
  }

  Future<void> _loadItemsForFromLocation() async {
    if (fromWarehouse == null ||
        fromWarehouseNo == null ||
        fromZone == null ||
        fromBin == null) return;

    final locationCode = "$fromWarehouse.$fromWarehouseNo.$fromZone.$fromBin";

    setState(() {
      isLoadingItems = true;
      itemsList = [];
      qtyControllers.clear();
    });

    final ip = await getActive_Location_Mapping_IpAddress();
    final url = "$ip/Item_Details_WHRLOC/location_code/$locationCode/";
    print("Fetching items from URL: $url");
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> raw = data['data'];
          setState(() {
            itemsList = raw.map((e) => e as Map<String, dynamic>).toList();
            for (var item in itemsList) {
              String key =
                  "${item['Uniq_Id'].toString()}_${item['Item_Code'].toString()}";
              qtyControllers[key] = TextEditingController();
            }
          });
        }
      }
    } catch (e) {
      _showError("Failed to fetch items: $e");
    } finally {
      setState(() => isLoadingItems = false);
    }
  }

  Future<void> _handleTransfer() async {
    if (fromWarehouse == null ||
        fromWarehouseNo == null ||
        fromZone == null ||
        fromBin == null) {
      _showError("Please select the source (From Location)");
      return;
    }

    if (toWarehouse == null ||
        toWarehouseNo == null ||
        toZone == null ||
        toBin == null) {
      _showError("Please select the destination (To Location)");
      return;
    }

    final toLocationCode = "$toWarehouse.$toWarehouseNo.$toZone.$toBin";
    final fromLocationCode =
        "$fromWarehouse.$fromWarehouseNo.$fromZone.$fromBin";

    List<Map<String, dynamic>> tableDetails = [];

    for (var item in itemsList) {
      String key =
          "${item['Uniq_Id'].toString()}_${item['Item_Code'].toString()}";
      String qtyText = qtyControllers[key]?.text.trim() ?? "";

      if (qtyText.isNotEmpty) {
        double? transferQty = double.tryParse(qtyText);
        double availableQty =
            double.tryParse(item['Available_Count']?.toString() ?? "0") ?? 0;

        if (transferQty != null && transferQty > 0) {
          if (transferQty > availableQty) {
            _showError("Qty exceeds available for item ${item['Item_Code']}");
            return;
          }
          tableDetails.add({
            "stock_id": item['Uniq_Id'],
            "item_code": item['Item_Code'],
            "item_details": item['Item_Description'],
            "available_qty": item['Available_Count'],
            "transfer_qty": transferQty,
          });
        }
      }
    }

    if (tableDetails.isEmpty) {
      _showError("Please enter quantity to transfer for at least one item");
      return;
    }

    // JSON Construction
    Map<String, dynamic> payload = {
      "transfer_whr_superuser_no": loginno,
      "whr_superuser_name": loginusername,
      "orgid": loginOrgId,
      "orgname": loginOrgName,
      "currenc_warehouse_name": loginWhCode,
      "selected_from_whr_code": fromLocationCode,
      "to_warehouse_code": toLocationCode,
      "creation_date": DateTime.now().toString(),
      "creation_by": loginusername,
      "table_details": tableDetails,
    };

    // Print to Terminal
    print("Transfer Payload: ${json.encode(payload)}");

    // Show Success Dialog
    _showProfessionalSuccess(
      "Transfer Successful",
      "Your transfer has been processed successfully.",
      _resetPage,
    );
  }

  // --- NEW SMALL CARD WIDGETS ---

  Widget _buildWarehouseCard(Map<String, String> item, bool isSelected,
      Color cardColor, VoidCallback onTap,
      {bool isDisabled = false, String? tooltipMessage}) {
    Widget cardContent = Container(
      decoration: BoxDecoration(
        color: isDisabled
            ? Colors.grey.shade100
            : (isSelected ? cardColor.withOpacity(0.1) : Colors.white),
        border: Border.all(
          color: isDisabled
              ? Colors.grey.shade300
              : (isSelected ? cardColor : Colors.grey.shade200),
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(8), // Small card radius
        boxShadow: [
          if (isSelected && !isDisabled)
            BoxShadow(
                color: cardColor.withOpacity(0.2),
                blurRadius: 4,
                offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isDisabled
                  ? Colors.grey.shade300
                  : (isSelected ? cardColor : cardColor.withOpacity(0.1)),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.warehouse,
                color: isDisabled
                    ? Colors.grey.shade500
                    : (isSelected ? Colors.white : cardColor),
                size: 16),
          ),
          const SizedBox(height: 4),
          Text(
            item['id'] ?? '',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isDisabled
                  ? Colors.grey.shade500
                  : (isSelected ? cardColor : const Color(0xFF2D3748)),
            ),
          ),
        ],
      ),
    );

    if (isDisabled) {
      final screenWidth = MediaQuery.of(context).size.width;
      final tooltipWidth = 300.0;
      final marginX = (screenWidth - tooltipWidth) / 2 > 10
          ? (screenWidth - tooltipWidth) / 2
          : 10.0;

      return Tooltip(
        message: tooltipMessage ?? "",
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        verticalOffset: 16,
        preferBelow: true,
        margin: EdgeInsets.symmetric(horizontal: marginX),
        decoration: BoxDecoration(
          color: Colors.blueGrey.shade900,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 8,
                offset: const Offset(0, 4))
          ],
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        textAlign: TextAlign.center,
        showDuration: const Duration(seconds: 3),
        child: AbsorbPointer(child: cardContent),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: cardContent,
    );
  }

  Widget _buildSimpleCard(
      String text, bool isSelected, Color baseColor, VoidCallback onTap,
      {IconData? icon}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? baseColor.withOpacity(0.1) : Colors.white,
          border: Border.all(
            color: isSelected ? baseColor : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon,
                  size: 14,
                  color: isSelected ? baseColor : Colors.grey.shade600),
              const SizedBox(width: 6),
            ],
            Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? baseColor : const Color(0xFF2D3748),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String number, String title) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
              color: Colors.blue.shade100,
              borderRadius: BorderRadius.circular(6)),
          child: Center(
              child: Text(number,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade800))),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildMobileItemCard(Map<String, dynamic> item) {
    String stockId = item['Uniq_Id'].toString();
    String item_code = item['Item_Code'].toString();
    double availableCount =
        double.tryParse(item['Available_Count']?.toString() ?? '0') ?? 0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 3,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TOP ROW: Item Code & Stock ID
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item['Item_Code'] ?? '',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade900),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.grey.shade300)),
                  child: Text(
                    "ID: $stockId",
                    style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.bold),
                  ),
                )
              ],
            ),
            const SizedBox(height: 8),
            // Middle: Description
            Text(
              item['Item_Description'] ?? '',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),
            // Bottom Row: Avail & Input
            Row(
              children: [
                // Available Badge
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Available",
                          style: TextStyle(
                              fontSize: 10, color: Colors.green.shade700)),
                      Text(
                        "$availableCount",
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                // Qty Input
                Expanded(
                  child: TextField(
                    controller:
                        qtyControllers["${stockId}_${item['Item_Code']}"] ??
                            TextEditingController(),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (val) {
                      double entered = double.tryParse(val) ?? 0;
                      if (entered > availableCount) {
                        _showProfessionalWarning(
                          "Quantity Limit Exceeded",
                          "You entered more than the available quantity.",
                          () {
                            qtyControllers["${stockId}_${item['Item_Code']}"]
                                ?.clear();
                          },
                        );
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Transfer Qty',
                      labelStyle: TextStyle(color: Colors.blue.shade700),
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide:
                            BorderSide(color: Colors.blue.shade400, width: 2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationSelectors(bool isFrom) {
    final warehouses = isFrom ? fromWarehouses : toWarehouses;
    final selectedWh = isFrom ? fromWarehouse : toWarehouse;
    final selectedWhNo = isFrom ? fromWarehouseNo : toWarehouseNo;
    final selectedZ = isFrom ? fromZone : toZone;
    final selectedB = isFrom ? fromBin : toBin;

    final whNumbers = isFrom ? fromWarehouseNumbers : toWarehouseNumbers;
    final zones = isFrom ? fromZones : toZones;
    final bins = isFrom ? fromBins : toBins;

    final isLoadingWh = false; // Warehouses loaded once
    final isLoadingIds = isFrom ? isLoadingFromId : isLoadingToId;
    final isLoadingZ = isFrom ? isLoadingFromZone : isLoadingToZone;
    final isLoadingB = isFrom ? isLoadingFromBin : isLoadingToBin;

    final themeColor = _getSelectedWarehouseColor(selectedWh, warehouses);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Warehouse Grid
        _buildSectionHeader('1', 'Warehouse Code'),
        const SizedBox(height: 8),
        if (warehouses.isEmpty)
          const Text("No Warehouses", style: TextStyle(color: Colors.grey)),
        GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, // 3 per row in the side panel
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.8), // Rectangular small card
            itemCount: warehouses.length,
            itemBuilder: (ctx, idx) {
              final wh = warehouses[idx];
              final isMyWh =
                  loginWhCode != null && wh['Physical_WHR'] == loginWhCode;
              final isDisabled =
                  !isMyWh; // Disable only if it's not the user's WH

              return _buildWarehouseCard(
                  wh, wh['id'] == selectedWh, _getWarehouseColor(idx), () {
                if (isDisabled) return;
                setState(() {
                  if (isFrom) {
                    fromWarehouse = wh['id'];
                    _fetchWarehouseNumbers(wh['id']!, true);
                  } else {
                    toWarehouse = wh['id'];
                    _fetchWarehouseNumbers(wh['id']!, false);
                  }
                });
              },
                  isDisabled: isDisabled,
                  tooltipMessage:
                      "You are login with $loginWhCode so you did not have the acces to another warehoude transfers.");
            }),

        const SizedBox(height: 16),

        // 2. IDs
        if (selectedWh != null) ...[
          _buildSectionHeader('2', 'Warehouse ID'),
          const SizedBox(height: 8),
          isLoadingIds
              ? const LinearProgressIndicator(minHeight: 2)
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: whNumbers
                      .map((num) => _buildSimpleCard(
                              num, num == selectedWhNo, themeColor, () {
                            setState(() {
                              if (isFrom) {
                                fromWarehouseNo = num;
                                _fetchZones(fromWarehouse!, num, true);
                              } else {
                                toWarehouseNo = num;
                                _fetchZones(toWarehouse!, num, false);
                              }
                            });
                          }))
                      .toList(),
                ),
          const SizedBox(height: 16),
        ],

        // 3. Zones
        if (selectedWhNo != null) ...[
          _buildSectionHeader('3', 'Zone'),
          const SizedBox(height: 8),
          isLoadingZ
              ? const LinearProgressIndicator(minHeight: 2)
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: zones
                      .map((z) =>
                          _buildSimpleCard(z, z == selectedZ, themeColor, () {
                            setState(() {
                              if (isFrom) {
                                fromZone = z;
                                _fetchBins(
                                    fromWarehouse!, fromWarehouseNo!, z, true);
                              } else {
                                toZone = z;
                                _fetchBins(
                                    toWarehouse!, toWarehouseNo!, z, false);
                              }
                            });
                          }, icon: Icons.grid_view // Zone icon
                              ))
                      .toList(),
                ),
          const SizedBox(height: 16),
        ],

        // 4. Bins
        if (selectedZ != null) ...[
          _buildSectionHeader('4', 'Bin'),
          const SizedBox(height: 8),
          isLoadingB
              ? const LinearProgressIndicator(minHeight: 2)
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: bins
                      .map((b) =>
                          _buildSimpleCard(b, b == selectedB, themeColor, () {
                            setState(() {
                              if (isFrom) {
                                fromBin = b;
                                _loadItemsForFromLocation();
                              } else {
                                toBin = b;
                              }
                            });
                          }, icon: Icons.inventory_2))
                      .toList(),
                ),
        ]
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = Responsive.isDesktop(context);

    // --- LEFT PANEL CONTENT (Controls) ---
    // --- LEFT PANEL CONTENT (Controls) ---
    // Split into sections for flexible mobile layout
    Widget fromSection = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.blue.shade50.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.blue.shade100)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.login, color: Colors.blue.shade800, size: 20),
            const SizedBox(width: 8),
            Text("SOURCE LOCATION",
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.blue.shade900))
          ]),
          const Divider(),
          _buildLocationSelectors(true),
        ],
      ),
    );

    Widget toSection = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.orange.shade50.withOpacity(0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange.shade100)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.logout, color: Colors.orange.shade800, size: 20),
            const SizedBox(width: 8),
            Text("DESTINATION",
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.orange.shade900))
          ]),
          const Divider(),
          _buildLocationSelectors(false),
        ],
      ),
    );

    // Combine for Desktop
    Widget controlsContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fromSection,
        const SizedBox(height: 24),
        toSection,
      ],
    );

    // --- SEARCH BOX WIDGET ---
    Widget searchBox = Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: "Search by Item Code...",
          prefixIcon: const Icon(Icons.search, color: Colors.blue),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.grey),
                  onPressed: () {
                    setState(() {
                      _searchController.clear();
                      _searchQuery = "";
                    });
                  },
                )
              : null,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.blue.shade400, width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        onChanged: (val) {
          setState(() {
            _searchQuery = val;
          });
        },
      ),
    );

    // --- RIGHT PANEL CONTENT (Table) ---
    // Professional Table for Desktop / Card List for Mobile Header
    Widget tableContentDesktop = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text("Available Items to Transfer",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ElevatedButton.icon(
              onPressed: _handleTransfer,
              icon: const Icon(Icons.send, size: 16),
              label: const Text("TRANSFER ITEMS"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade800,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            )
          ],
        ),
        const SizedBox(height: 16),
        // Add Search Box for Desktop
        searchBox,
        const SizedBox(height: 8),
        Expanded(
          child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 1,
                      blurRadius: 5)
                ],
              ),
              child: isLoadingItems
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredItems.isEmpty
                      ? Center(
                          child: Text(
                              itemsList.isEmpty
                                  ? "Select 'From' location to view items"
                                  : "No items match your search",
                              style: TextStyle(color: Colors.grey.shade400)))
                      : Scrollbar(
                          controller: _verticalScrollController,
                          thumbVisibility: true,
                          child: SingleChildScrollView(
                            controller: _verticalScrollController,
                            child: SizedBox(
                              width: double.infinity,
                              child: DataTable(
                                headingRowColor: MaterialStateProperty.all(
                                    Colors.blue.shade50),
                                headingTextStyle: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue.shade900),
                                dataRowColor: MaterialStateProperty.resolveWith(
                                    (states) => Colors.white),
                                dividerThickness: 0.5,
                                horizontalMargin: 20,
                                columnSpacing: 20,
                                columns: const [
                                  DataColumn(label: Text("Item Code")),
                                  DataColumn(label: Text("Desc")),
                                  DataColumn(label: Text("Stock ID")),
                                  DataColumn(label: Text("Avail")),
                                  DataColumn(label: Text("Transfer Qty")),
                                ],
                                rows: _filteredItems.map((item) {
                                  String stockId = item['Uniq_Id'].toString();
                                  String item_code =
                                      item['Item_Code'].toString();
                                  return DataRow(cells: [
                                    DataCell(Text(item['Item_Code'] ?? '',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600))),
                                    DataCell(Container(
                                      width: 200,
                                      child: Text(
                                          item['Item_Description'] ?? '',
                                          overflow: TextOverflow.ellipsis),
                                    )),
                                    DataCell(Text(stockId,
                                        style: const TextStyle(
                                            fontFamily: 'monospace',
                                            color: Colors.grey))),
                                    DataCell(Text(
                                        item['Available_Count']?.toString() ??
                                            '0',
                                        style: TextStyle(
                                            color: Colors.green.shade700,
                                            fontWeight: FontWeight.bold))),
                                    DataCell(Container(
                                      width: 140,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 8),
                                      child: TextField(
                                        controller: qtyControllers[
                                                "${stockId}_$item_code"] ??
                                            TextEditingController(),
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                              RegExp(r'^\d*\.?\d*'))
                                        ],
                                        onChanged: (val) {
                                          double entered =
                                              double.tryParse(val) ?? 0;
                                          double avail = double.tryParse(
                                                  item['Available_Count']
                                                          ?.toString() ??
                                                      '0') ??
                                              0;
                                          if (entered > avail) {
                                            _showProfessionalWarning(
                                                "Quantity Limit Exceeded",
                                                "You cannot enter more than the available quantity ($avail).",
                                                () {
                                              qtyControllers[
                                                      "${stockId}_$item_code"]
                                                  ?.clear();
                                            });
                                          }
                                        },
                                        decoration: InputDecoration(
                                            labelText: "Qty",
                                            labelStyle: TextStyle(
                                                color: Colors.blue.shade700,
                                                fontSize: 12),
                                            floatingLabelBehavior:
                                                FloatingLabelBehavior.always,
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: BorderSide(
                                                    color:
                                                        Colors.grey.shade300)),
                                            enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: BorderSide(
                                                    color:
                                                        Colors.grey.shade300)),
                                            focusedBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                borderSide: BorderSide(
                                                    color: Colors.blue.shade400,
                                                    width: 2)),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 12),
                                            isDense: true),
                                      ),
                                    )),
                                  ]);
                                }).toList(),
                              ),
                            ),
                          ),
                        )),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: isDesktop
          ? null
          : AppBar(
              // MOBILE APP BAR
              title: Text(widget.topbarname),
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 1,
            ),
      body: Column(
        children: [
          // DESKTOP HEADER
          if (isDesktop)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                  color: Colors.white,
                  border:
                      Border(bottom: BorderSide(color: Colors.grey.shade200))),
              child: Row(
                children: [
                  Icon(Icons.compare_arrows, color: Colors.blue.shade800),
                  const SizedBox(width: 10),
                  Text(widget.topbarname.toUpperCase(),
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade900)),
                  const Spacer(),
                  Text("$loginusername | $loginuserrole | $loginno",
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),

          // MOBILE LAYOUT (Unified Scroll)
          Expanded(
            child: isDesktop
                ? Row(
                    // DESKTOP LAYOUT
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // LEFT PANEL (Fixed Width)
                      Container(
                        width: 400,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border(
                              right: BorderSide(color: Colors.grey.shade200)),
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: controlsContent,
                        ),
                      ),
                      // RIGHT PANEL (Expanded)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: tableContentDesktop,
                        ),
                      ),
                    ],
                  )
                // MOBILE LAYOUT (Unified Scroll)
                : Container(
                    color: Colors.white,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          // 1. From Location
                          fromSection,
                          const Divider(height: 1, thickness: 1),

                          // 2. Items List
                          Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text("Available Items",
                                        style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold)),
                                    if (_filteredItems.isNotEmpty)
                                      ElevatedButton(
                                        onPressed: _handleTransfer,
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                Colors.blue.shade800,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 16, vertical: 8)),
                                        child: const Text("Transfer"),
                                      )
                                  ],
                                ),
                                const SizedBox(height: 8),
                                // Add Search Box for Mobile
                                searchBox,
                              ],
                            ),
                          ),
                          if (isLoadingItems)
                            const Padding(
                                padding: EdgeInsets.all(32),
                                child: CircularProgressIndicator())
                          else if (_filteredItems.isEmpty)
                            Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                    itemsList.isEmpty
                                        ? "No Items Found / Select Source"
                                        : "No items match your search",
                                    style: const TextStyle(color: Colors.grey)))
                          else
                            ListView.builder(
                              physics: const NeverScrollableScrollPhysics(),
                              shrinkWrap: true,
                              itemCount: _filteredItems.length,
                              itemBuilder: (context, index) {
                                return _buildMobileItemCard(
                                    _filteredItems[index]);
                              },
                            ),

                          const Divider(height: 1, thickness: 1),

                          // 3. To Location
                          toSection,
                          const SizedBox(height: 40), // Bottom padding
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // --- IMAGE LOGIC ---

  Future<void> _showImageViewer(
      Map<String, dynamic> item, VoidCallback onUpdate) async {
    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (context, setStateDialog) {
          List<dynamic> images = item['images'] ?? [];
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(16),
            child: Container(
              width: double.infinity,
              height: 500,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Item Photos",
                            style: TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                        IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close))
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  // Body
                  Expanded(
                    child: images.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.image_not_supported,
                                    size: 64, color: Colors.grey.shade300),
                                const SizedBox(height: 16),
                                const Text("No images available",
                                    style: TextStyle(color: Colors.grey)),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: () async {
                                    await _pickImage(item);
                                    setStateDialog(() {});
                                    onUpdate();
                                  },
                                  icon: const Icon(Icons.add_a_photo),
                                  label: const Text("Add Photo"),
                                )
                              ],
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8),
                            itemCount: images.length + 1, // +1 for Add button
                            itemBuilder: (context, index) {
                              if (index == images.length) {
                                return InkWell(
                                  onTap: () async {
                                    await _pickImage(item);
                                    setStateDialog(() {});
                                    onUpdate();
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.grey.shade300)),
                                    child: const Center(
                                        child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.add_a_photo,
                                            color: Colors.blue),
                                        SizedBox(height: 4),
                                        Text("Add New",
                                            style: TextStyle(
                                                color: Colors.blue,
                                                fontWeight: FontWeight.bold))
                                      ],
                                    )),
                                  ),
                                );
                              }
                              final img = images[index];
                              return Stack(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.grey.shade300),
                                        image: DecorationImage(
                                            image: (img is XFile)
                                                ? FileImage(File(img.path))
                                                : NetworkImage(img.toString())
                                                    as ImageProvider,
                                            fit: BoxFit.cover)),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: InkWell(
                                      onTap: () {
                                        // Disable delete if only 1 image? User guideline said "disable delete for last image" (previous session).
                                        // "Prevent deletion of the very last image"
                                        if (images.length <= 1) {
                                          return; // Do nothing
                                        }
                                        setStateDialog(() {
                                          images.removeAt(index);
                                        });
                                        onUpdate();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                            color: (images.length <= 1)
                                                ? Colors.grey
                                                : Colors.red,
                                            shape: BoxShape.circle),
                                        child: const Icon(Icons.delete,
                                            size: 16, color: Colors.white),
                                      ),
                                    ),
                                  )
                                ],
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

  Future<void> _pickImage(Map<String, dynamic> item) async {
    final ImagePicker picker = ImagePicker();
    // Show option for Camera or Gallery
    final source = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (ctx) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.camera_alt),
                  title: const Text("Camera"),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: const Text("Gallery"),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
              ],
            ));

    if (source != null) {
      if (source == ImageSource.gallery) {
        final List<XFile> images = await picker.pickMultiImage();
        if (images.isNotEmpty) {
          if (item['images'] == null) item['images'] = [];
          (item['images'] as List).addAll(images);
        }
      } else {
        final XFile? image = await picker.pickImage(source: source);
        if (image != null) {
          if (item['images'] == null) item['images'] = [];
          (item['images'] as List).add(image);
        }
      }
    }
  }
}

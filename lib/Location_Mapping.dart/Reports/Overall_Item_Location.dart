import 'package:aljeflutterapp/Location_Mapping.dart/Header.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Reports/Location_Check_Report.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Reports/Location_Cod_Print_Desing.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'dart:async';

import '../../Database/IpAddress.dart';
import '../../components/Responsive.dart';
import '../Stock_Mng_View.dart/Stock_Mng_Controller.dart';

class Overall_Item_Location extends StatefulWidget {
  final String topbarname;

  const Overall_Item_Location({
    Key? key,
    required this.topbarname,
  }) : super(key: key);

  @override
  State<Overall_Item_Location> createState() => _Overall_Item_LocationState();
}

class _Overall_Item_LocationState extends State<Overall_Item_Location> {
  String? selectedWarehouse;
  String? selectedWarehouseNo;
  String? selectedZone;
  String? selectedBin;
  final TextEditingController _searchController = TextEditingController();

  // Search Mode: 'warehouse' or 'barcode'
  String searchMode = 'barcode';

  // Search Type: 'Location Code', 'Item Code', 'Product Code'
  String _selectedSearchType = 'Location Code';

  // Lists for dynamic data
  List<Map<String, String>> warehouses = [];
  List<String> warehouseNumbers = [];
  List<String> zones = [];
  List<String> bins = [];

  // Loading states
  bool isLoadingWarehouses = false;
  bool isLoadingWarehouseNumbers = false;
  bool isLoadingZones = false;
  bool isLoadingBins = false;

  // Error states
  String? errorMessage;

  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // View state
  bool showSelectionView = false; // Default to table view (even if empty)
  String currentLocationPath = "";

  // Helper to update current location path string
  void _updateLocationPath() {
    List<String> parts = [];
    if (selectedWarehouse != null) parts.add(selectedWarehouse ?? '');
    if (selectedWarehouseNo != null) parts.add(selectedWarehouseNo ?? '');
    if (selectedZone != null) parts.add(selectedZone ?? '');
    if (selectedBin != null) parts.add(selectedBin ?? '');

    setState(() {
      currentLocationPath = parts.join(".");
    });
  }

  // List of colors for warehouse cards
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
    _fetchWarehouses();
    // Intentionally not fetching other levels yet
  }

  // 1. Fetch Warehouse List
  Future<void> _fetchWarehouses() async {
    setState(() {
      isLoadingWarehouses = true;
      errorMessage = null;
    });

    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(Uri.parse("$IpAddress/Get_WHR_Code/"));

      print("urlllll $IpAddress/Get_WHR_Code/");

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        final List<Map<String, String>> fetchedWarehouses =
            data.map<Map<String, String>>((item) {
          return {
            'id': item['WHR_Code']?.toString() ?? '',
            'name': item['Physical_WHR']?.toString() ?? '',
          };
        }).toList();

        setState(() {
          warehouses = fetchedWarehouses;
        });
      } else {
        throw Exception(
            "Failed to load warehouses. Status: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load warehouses: $e";
      });
      print("Error fetching warehouses: $e");
    } finally {
      setState(() {
        isLoadingWarehouses = false;
      });
    }
  }

  // 2. Fetch Warehouse Numbers
  Future<void> _fetchWarehouseNumbers(String warehouseId) async {
    setState(() {
      isLoadingWarehouseNumbers = true;
      warehouseNumbers = [];
      selectedWarehouseNo = null;
      zones = [];
      selectedZone = null;
      bins = [];
      selectedBin = null;
      errorMessage = null;
    });

    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse("$IpAddress/Get_WHR_ID/$warehouseId/"),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        List<String> numbers = [];

        if (data['WHR_IDs'] != null) {
          if (data['WHR_IDs'] is List) {
            List<dynamic> ids = data['WHR_IDs'];
            numbers = ids.map((id) => id.toString()).toList();
          } else if (data['WHR_IDs'] is String) {
            String idsString = data['WHR_IDs'];
            try {
              List<dynamic> parsed = json.decode(idsString);
              numbers = parsed.map((id) => id.toString()).toList();
            } catch (e) {
              numbers = idsString.split(',').map((id) => id.trim()).toList();
            }
          }
        }

        setState(() {
          warehouseNumbers = numbers;
        });
      } else if (response.statusCode == 404) {
        setState(() {
          warehouseNumbers = [];
        });
      } else {
        throw Exception(
            "Failed to load warehouse numbers. Status: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load warehouse numbers: $e";
      });
      print("Error fetching warehouse numbers: $e");
    } finally {
      setState(() {
        isLoadingWarehouseNumbers = false;
      });
    }
  }

  // 3. Fetch Zone List
  Future<void> _fetchZones(String warehouseId, String warehouseNo) async {
    setState(() {
      isLoadingZones = true;
      zones = [];
      selectedZone = null;
      bins = [];
      selectedBin = null;
      errorMessage = null;
    });

    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse("$IpAddress/Zone_Id/$warehouseId/$warehouseNo/"),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonResponse = json.decode(response.body);
        final List<dynamic> zoneIds = jsonResponse['Zone_IDs'] as List<dynamic>;
        final List<String> zoneList =
            zoneIds.map((zoneId) => zoneId.toString()).toList();

        setState(() {
          zones = zoneList;
        });
      } else {
        throw Exception("Failed to load zones. Status: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load zones: $e";
      });
      print("Error fetching zones: $e");
    } finally {
      setState(() {
        isLoadingZones = false;
      });
    }
  }

  // 4. Fetch Bin List
  Future<void> _fetchBins(
      String warehouseId, String warehouseNo, String zoneId) async {
    setState(() {
      isLoadingBins = true;
      bins = [];
      selectedBin = null;
      errorMessage = null;
    });

    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final url = "$IpAddress/Get_Bin_ID/$warehouseId/$warehouseNo/$zoneId/";

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        List<String> binList = [];

        if (data.containsKey('Bin_IDs') && data['Bin_IDs'] is List) {
          final List<dynamic> binIds = data['Bin_IDs'];
          binList = binIds.map<String>((item) => item.toString()).toList();
        }

        setState(() {
          bins = binList;
        });
      } else if (response.statusCode == 404) {
        setState(() {
          bins = [];
        });
      } else {
        throw Exception("Failed to load bins. Status: ${response.statusCode}");
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load bins: $e";
      });
      print("Error fetching bins: $e");
    } finally {
      setState(() {
        isLoadingBins = false;
      });
    }
  }

  // 5. Fetch Location Measurement
  Future<void> _fetchLocationMeasurement({
    required String WhrCode,
    required String whrId,
    required String zoneId,
    required String binId,
  }) async {
    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();

      final url = Uri.parse(
        "$IpAddress/Get-Location-Measurement/"
        "?wr_code=$WhrCode&whr_id=$whrId&zone_id=$zoneId&bin_id=$binId",
      );
      print("Fetching location measurement from: $url");

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final barcode = data['data']['WHR_Barcode']?.toString();
          if (barcode != null) {
            setState(() {
              _searchController.text = barcode;
            });
          }
        }
      }
    } catch (e) {
      print("Error in fetchLocationMeasurement: $e");
    }
  }

  // 6. Fetch Location by Barcode
  Future<void> _fetchLocationByBarcode(String barcode) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();
    try {
      setState(() {
        isLoadingWarehouses = true;
      });

      final url = "$IpAddress/Get_Location_By_Only_Barcode/$barcode/";
      print("Fetching location from: $url");

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print("Location Data: $data");

        if (data['status'] == 'success') {
          // Parse values
          String whCode = data['warehouse_code']?.toString() ?? "";
          String whNo = data['warehouse_id']?.toString() ?? "";
          String zoneId = data['zone_id']?.toString() ?? "";
          String binId = data['bin_id']?.toString() ?? "";

          // 1. Set Warehouse
          // Check if warehouse exists in list
          bool whExists = warehouses.any((w) => w['id'] == whCode);
          if (whExists) {
            setState(() {
              selectedWarehouse = whCode;
              // Clear subsequent selections to prepare for fresh fetches
              selectedWarehouseNo = null;
              selectedZone = null;
              selectedBin = null;
              warehouseNumbers = [];
              zones = [];
              bins = [];
              _searchController.text = barcode;
            });

            // 2. Fetch Warehouse Numbers
            await _fetchWarehouseNumbers(whCode);

            // 3. Set Warehouse Number
            // Check if it exists in the fetched numbers (optional but safer)
            // For now we assume the API result is valid for the structure
            if (warehouseNumbers.contains(whNo)) {
              setState(() {
                selectedWarehouseNo = whNo;
              });

              // 4. Fetch Zones
              await _fetchZones(whCode, whNo);

              // 5. Set Zone
              if (zones.contains(zoneId)) {
                setState(() {
                  selectedZone = zoneId;
                });

                // 6. Fetch Bins
                await _fetchBins(whCode, whNo, zoneId);

                // 7. Set Bin
                if (bins.contains(binId)) {
                  setState(() {
                    selectedBin = binId;
                    showSelectionView = false;

                    // Update path explicitly here to ensure it's ready for the view
                    List<String> parts = [];
                    parts.add(selectedWarehouse ?? '');
                    parts.add(selectedWarehouseNo ?? '');
                    parts.add(selectedZone ?? '');
                    parts.add(binId);
                    currentLocationPath = parts.join(".");
                  });
                  _showSuccess("Location found and selected!");
                }
              }
            }
          } else {
            _showError("Warehouse code '$whCode' not found in list.");
          }
        } else {
          _showError("Location not found for barcode: $barcode");
        }
      } else {
        _showError("API Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Error: $e");
      _showError("Error: $e");
    } finally {
      setState(() {
        isLoadingWarehouses = false;
      });
    }
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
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

  // Helper method to get warehouse color
  Color _getWarehouseColor(int index) {
    return warehouseColors[index % warehouseColors.length];
  }

  // Helper method to get selected warehouse color
  Color _getSelectedWarehouseColor() {
    final int selectedIndex =
        warehouses.indexWhere((w) => w['id'] == selectedWarehouse);
    return selectedIndex >= 0
        ? warehouseColors[selectedIndex % warehouseColors.length]
        : const Color(0xFF4299E1);
  }

  void _onCheck(String mode) {
    bool canProceed = false;
    if (mode == 'barcode') {
      // Proceed if bin is selected OR we have a manual barcode search
      // For manual barcode, the controller text would be set.
      // If selectedBin is set, we also implicitly have that path.
      // The original code checked `selectedBin != null`.
      // But if we scanned a barcode, `_fetchLocationByBarcode` sets the bin.
      // So `selectedBin != null` is a good check for "location selected via UI".
      // However, user might just want to view details for the barcode in search field?
      // The requirement says "enable when... bin all then call...".
      if (selectedBin != null) {
        canProceed = true;
      }
    } else if (mode == 'warehouse') {
      if (selectedWarehouse != null) {
        canProceed = true;
      }
    }

    if (canProceed) {
      _updateLocationPath();
      setState(() {
        searchMode = mode;
        showSelectionView = false;
      });
    }
  }

  void _onBackHome() {
    setState(() {
      _searchController.clear();
      selectedWarehouse = null;
      selectedWarehouseNo = null;
      selectedZone = null;
      selectedBin = null;
      searchMode = 'warehouse';
      errorMessage = null;
      currentLocationPath = "";
      // warehouses = []; // REMOVED: Keep loaded warehouses based on user request
      // Reset other lists as they depend on selection
      warehouseNumbers = [];
      zones = [];
      bins = [];
      showSelectionView = false;
    });
    // Navigator.pop(context, true); // Removed based on user feedback to just clear/reset
  }

  Future<void> _handlePrint() async {
    if (selectedWarehouse == null) return;

    final code = _getEffectiveWarehouseCode();
    String? barcodeToPrint;

    // 1. If user scanned a barcode manually, use it
    // ONLY if a bin is effectively selected, to avoid stale text from previous searches
    // appearing on Warehouse/Zone level prints.
    if (selectedBin != null && _searchController.text.isNotEmpty) {
      barcodeToPrint = _searchController.text;
    }

    // 2. If no barcode yet, try to fetch it from details API
    if (barcodeToPrint == null) {
      try {
        final ipAddress = await getActive_Location_Mapping_IpAddress();
        final url = "$ipAddress/Item_Details_WHRLOC/location_code/$code/";
        final response = await http.get(Uri.parse(url));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['status'] == 'success' &&
              data['data'] != null &&
              (data['data'] as List).isNotEmpty) {
            final firstItem = data['data'][0];
            // Try common field names for barcode
            barcodeToPrint = firstItem['location_barcode'] ??
                firstItem['Location_Barcode'] ??
                firstItem['locationbarcode'] ??
                firstItem['Barcode'];
          }
        }
      } catch (e) {
        print("Error fetching barcode for print: $e");
      }
    }

    printLocationQR(code, locationBarcode: barcodeToPrint);
  }

  void _onResetSelection() {
    setState(() {
      selectedWarehouse = null;
      selectedWarehouseNo = null;
      selectedZone = null;
      selectedBin = null;
      warehouseNumbers = [];
      zones = [];
      bins = [];
      errorMessage = null;
      _searchController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Selection has been reset'),
        backgroundColor: Color.fromARGB(255, 0, 69, 125),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Widget _buildDesktopButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    required int flex,
    required double? width,
    required Color bgColor,
    required Color fgColor,
  }) {
    return Expanded(
      flex: flex,
      child: Container(
        height: 40,
        width: width,
        child: FloatingActionButton.extended(
          heroTag: label, // Ensure unique tag
          onPressed: onPressed,
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          elevation: 0,
          label: Text(label, style: const TextStyle(fontSize: 13)),
          icon: Icon(icon, size: 16),
        ),
      ),
    );
  }

  void _onSelectWarehouseClick() {
    setState(() {
      showSelectionView = true;
    });
  }

  String _getEffectiveWarehouseCode() {
    List<String> parts = [];
    if (selectedWarehouse != null) parts.add(selectedWarehouse!);
    if (selectedWarehouseNo != null) parts.add(selectedWarehouseNo!);
    if (selectedZone != null) parts.add(selectedZone!);
    if (selectedBin != null) parts.add(selectedBin!);
    return parts.join('.');
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => Stock_Mng_View_Controller(),
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        body: Consumer<Stock_Mng_View_Controller>(
          builder: (context, controller, child) {
            // Initial load (empty or default)
            if (!controller.dataLoaded) {
              controller.dataLoaded = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                // If we want "no data" initially, maybe we shouldn't call initialize() without a query?
                // Or let it load empty. For now, calling it.
                controller.initialize();
              });
            }

            return Column(
              children: [
                if (Responsive.isDesktop(context))
                  Location_Header(
                    topname: widget.topbarname,
                    controller: controller,
                  ),
                const Divider(height: 1),

                // Custom Header Area for this page (Search + Select Toggle)
                // Custom Header Area for this page (Search + Select Toggle)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  color: Colors.white,
                  child: Responsive.isDesktop(context)
                      ? Row(
                          children: [
                            Expanded(child: _buildSearchField(context)),
                            const SizedBox(width: 16),
                            if (!showSelectionView &&
                                currentLocationPath.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDF2F7),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: const Color(0xFFCBD5E0)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Location Code",
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    Text(
                                      currentLocationPath.replaceAll('.', '.'),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF2D3748),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            InkWell(
                              onTap: showSelectionView
                                  ? _onBackHome
                                  : _onSelectWarehouseClick,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: !showSelectionView
                                        ? [
                                            const Color(0xFF4299E1),
                                            const Color(0xFF3182CE)
                                          ]
                                        : [
                                            Colors.green.shade600,
                                            Colors.green.shade500
                                          ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (!showSelectionView
                                              ? const Color(0xFF4299E1)
                                              : Colors.green)
                                          .withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.print_rounded,
                                        color: Colors.white, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      !showSelectionView
                                          ? "Print Location"
                                          : "Back Home",
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            InkWell(
                              onTap: _onSelectWarehouseClick,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 12),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: !showSelectionView
                                        ? [
                                            Colors.green.shade600,
                                            Colors.green.shade500
                                          ]
                                        : [
                                            const Color(0xFF4299E1),
                                            const Color(0xFF3182CE)
                                          ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (!showSelectionView
                                              ? Colors.green
                                              : const Color(0xFF4299E1))
                                          .withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.warehouse_rounded,
                                        color: Colors.white, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      !showSelectionView
                                          ? "View Location"
                                          : "Select Location",
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            _buildSearchField(context),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                if (!showSelectionView &&
                                    currentLocationPath.isNotEmpty) ...[
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEDF2F7),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: const Color(0xFFCBD5E0)),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "Location Code",
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey.shade600,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                          Text(
                                            currentLocationPath.replaceAll(
                                                '.', '.'),
                                            style: const TextStyle(
                                              fontSize: 14,
                                              color: Color(0xFF2D3748),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                // Added: Print Location / Back Home Button for Mobile
                                Expanded(
                                  child: InkWell(
                                    onTap: showSelectionView
                                        ? _onBackHome
                                        : _onSelectWarehouseClick,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 12),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: !showSelectionView
                                              ? [
                                                  const Color(0xFF4299E1),
                                                  const Color(0xFF3182CE)
                                                ]
                                              : [
                                                  Colors.green.shade600,
                                                  Colors.green.shade500
                                                ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: (!showSelectionView
                                                    ? const Color(0xFF4299E1)
                                                    : Colors.green)
                                                .withOpacity(0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.print_rounded,
                                              color: Colors.white, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            !showSelectionView
                                                ? "Print"
                                                : "Home",
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize:
                                                    13), // Slightly smaller text for mobile
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: InkWell(
                                    onTap: _onSelectWarehouseClick,
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 20, vertical: 12),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: !showSelectionView
                                              ? [
                                                  Colors.green.shade600,
                                                  Colors.green.shade500
                                                ]
                                              : [
                                                  const Color(0xFF4299E1),
                                                  const Color(0xFF3182CE)
                                                ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                            color: (!showSelectionView
                                                    ? Colors.green
                                                    : const Color(0xFF4299E1))
                                                .withOpacity(0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.warehouse_rounded,
                                              color: Colors.white, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            !showSelectionView
                                                ? "Change"
                                                : "Select",
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),

                Expanded(
                  child: showSelectionView
                      ? _buildSelectionView()
                      : Location_Check_Report(
                          topbarname: widget.topbarname,
                          initialWarehouse: selectedWarehouse,
                          initialWarehouseNo: selectedWarehouseNo,
                          initialZone: selectedZone,
                          initialBin: selectedBin,
                          // Dynamic Routing for Search Box
                          locationBarcode: () {
                            if (searchMode == 'warehouse') return null;
                            if (_selectedSearchType != 'Location Code') return null;
                            final text = _searchController.text.trim();
                            if (text.isEmpty) return null;

                            // Rule 1: Numeric start -> Barcode
                            if (RegExp(r'^[0-9]').hasMatch(text)) return text;

                            return null;
                          }(),

                          warehouseCode: () {
                            if (searchMode == 'warehouse') {
                              return _getEffectiveWarehouseCode();
                            }
                            if (_selectedSearchType != 'Location Code') return null;
                            final text = _searchController.text.trim();
                            if (text.isEmpty) return null;

                            // Rule 2: Not numeric -> Warehouse/Location Code
                            if (!RegExp(r'^[0-9]').hasMatch(text)) {
                              return text;
                            }

                            // Otherwise it was handled by locationBarcode
                            return null;
                          }(),
                          itemCode: () {
                             if (_selectedSearchType == 'Item Code') {
                               return _searchController.text.trim();
                             }
                             return null;
                          }(),
                          productCode: () {
                             if (_selectedSearchType == 'Product Code') {
                               return _searchController.text.trim();
                             }
                             return null;
                          }(),
                          onBack: () {
                            setState(() {
                              showSelectionView = true;
                            });
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _handleSearchInput(String text) {
    if (text.isEmpty) return;
    text = text.trim();

    // If specific search type selected, use it (results displayed via Location_Check_Report update)
    if (_selectedSearchType == 'Item Code' || _selectedSearchType == 'Product Code') {
       setState(() {
         searchMode = 'barcode'; // Switch to report view
         showSelectionView = false;
       });
       return;
    }

    // Logic to match the build method's routing:
    // Rule 1: Numeric start -> Treat as Barcode URL logic
    if (RegExp(r'^[0-9]').hasMatch(text)) {
      _fetchLocationByBarcode(text);
    } else {
      // Rule 2: Starts with Letters (e.g. JED, JED.W1) -> Treat as Warehouse Code logic
      setState(() {
        searchMode = 'barcode';
        showSelectionView = false;
      });
    }
  }

  Widget _buildSearchField(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Professional Segmented Control
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Calculate width for 3 items
              // On desktop we might want them smaller, but full width looks good for segment control
              return Row(
                children: [
                  _buildSegmentOption("Location Code", flex: 1),
                  _buildSegmentOption("Item Code", flex: 1),
                  _buildSegmentOption("Product Code", flex: 1),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _searchController,
          onChanged: (value) {
            if (_debounce?.isActive ?? false) _debounce!.cancel();

            if (value.isEmpty) {
              setState(() {
                if (_selectedSearchType == 'Location Code') {
                   selectedWarehouse = null;
                   selectedWarehouseNo = null;
                   selectedZone = null;
                   selectedBin = null;
                   warehouseNumbers = [];
                   zones = [];
                   bins = [];
                   // showSelectionView = true;
                   _updateLocationPath();
                }
                 errorMessage = null;
              });
            } else {
              _debounce = Timer(const Duration(milliseconds: 500), () {
                _handleSearchInput(value);
              });
            }
          },
          onFieldSubmitted: (value) {
            if (value.isNotEmpty) _handleSearchInput(value);
          },
          decoration: InputDecoration(
            hintText: _selectedSearchType == 'Item Code'
                ? 'Enter Item Code'
                : _selectedSearchType == 'Product Code'
                    ? 'Search Product Code'
                    : 'Enter Location Barcode or Scan...',
            prefixIcon: const Icon(Icons.search, color: Color(0xFF718096)),
            suffixIcon: _selectedSearchType == 'Item Code'
                ? null // Disable/Hide scanner for Item Code
                : IconButton(
                    icon: const Icon(Icons.qr_code_scanner, color: Color(0xFF718096)),
                    onPressed: () {
                      _openQRScanner(context, (code) {
                        if (code != null) {
                          final text = code.trim();
                          _searchController.text = text;
                          // Cancel debounce to prevent double-fetch or wrong fetch from onChanged
                          _debounce?.cancel();

                          _handleSearchInput(text);
                        }
                      });
                    },
                  ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentOption(String value, {required int flex}) {
    final bool isSelected = _selectedSearchType == value;
    return Expanded(
      flex: flex,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedSearchType = value;
            _searchController.clear();
            errorMessage = null;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ]
                : [],
          ),
          alignment: Alignment.center,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13, // Slightly smaller for better fit
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? const Color(0xFF4299E1)
                  : Colors.grey.shade600,
            ),
          ),
        ),
      ),
    );
  }

  // Refactored Selection View Wrapper
  Widget _buildSelectionView() {
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Error Display
              if (errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    border: Border.all(color: Colors.red.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error, color: Colors.red),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          errorMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          setState(() {
                            errorMessage = null;
                          });
                        },
                      ),
                    ],
                  ),
                ),

              _buildWarehouseSection(),
              const SizedBox(height: 25),
              _buildWarehouseNumbersSection(),
              const SizedBox(height: 25),
              _buildZoneSection(),
              const SizedBox(height: 25),
              _buildBinSection(),
              const SizedBox(height: 10), // Extra space for FABs if needed
            ],
          ),
        ),
      ),

      // Floating/Sticky Buttons at the Bottom
      Padding(
        padding: const EdgeInsets.all(17),
        child: Container(
          width: Responsive.isDesktop(context)
              ? MediaQuery.of(context).size.width * 0.85
              : MediaQuery.of(context).size.width * 0.95,
          child: Responsive.isDesktop(context)
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _buildDesktopButton(
                      context,
                      label: "Reset",
                      icon: Icons.restart_alt,
                      onPressed: _onResetSelection,
                      flex: 0,
                      width: 120,
                      bgColor: Colors.grey.shade300,
                      fgColor: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 8),
                    _buildDesktopButton(
                      context,
                      label: "Print Selected Warehouse",
                      icon: Icons.print,
                      onPressed:
                          selectedWarehouse != null ? _handlePrint : null,
                      flex: 0,
                      width: 220,
                      bgColor: selectedWarehouse != null
                          ? Colors.green
                          : Colors.grey.shade300,
                      fgColor: selectedWarehouse != null
                          ? Colors.white
                          : Colors.grey.shade600,
                    ),
                    const SizedBox(width: 8),
                    _buildDesktopButton(
                      context,
                      label: "View Warehouse Details",
                      icon: Icons.warehouse,
                      onPressed: selectedWarehouse != null
                          ? () => _onCheck('warehouse')
                          : null,
                      flex: 0,
                      width: 220,
                      bgColor: selectedWarehouse != null
                          ? const Color(0xFF4299E1)
                          : Colors.grey.shade300,
                      fgColor: selectedWarehouse != null
                          ? Colors.white
                          : Colors.grey.shade600,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Reset Button (Full width)
                    SizedBox(
                      height: 45,
                      child: FloatingActionButton.extended(
                        heroTag: 'resetButtonMobile',
                        onPressed: _onResetSelection,
                        backgroundColor: Colors.grey.shade300,
                        foregroundColor: Colors.grey.shade700,
                        elevation: 0,
                        label: const Text("Reset"),
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Print Button (Full width)
                    SizedBox(
                      height: 45,
                      child: FloatingActionButton.extended(
                        heroTag: 'printButtonMobile',
                        onPressed:
                            selectedWarehouse != null ? _handlePrint : null,
                        backgroundColor: selectedWarehouse != null
                            ? Colors.green
                            : Colors.grey.shade300,
                        foregroundColor: selectedWarehouse != null
                            ? Colors.white
                            : Colors.grey.shade600,
                        elevation: selectedWarehouse != null ? 2 : 0,
                        label: const Text("Print Selected Warehouse"),
                        icon: const Icon(Icons.print),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // View Details Button (Full width)
                    SizedBox(
                      height: 45,
                      child: FloatingActionButton.extended(
                        heroTag: 'viewWarehouseButtonMobile',
                        onPressed: selectedWarehouse != null
                            ? () => _onCheck('warehouse')
                            : null,
                        backgroundColor: selectedWarehouse != null
                            ? const Color(0xFF4299E1)
                            : Colors.grey.shade300,
                        foregroundColor: selectedWarehouse != null
                            ? Colors.white
                            : Colors.grey.shade600,
                        elevation: selectedWarehouse != null ? 2 : 0,
                        label: const Text("View Warehouse Details"),
                        icon: const Icon(Icons.warehouse),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ]);
  }

  Widget _buildWarehouseSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF4299E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text(
                  '1',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Select Warehouse',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isLoadingWarehouses)
          const Center(child: CircularProgressIndicator())
        else if (warehouses.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Center(
              child: Text(
                'No warehouses available',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:
                  Responsive.isDesktop(context) ? 4 : 2, // Mobile = 2 per row
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio:
                  Responsive.isDesktop(context) ? 4.8 : 2.5, // Adjusted
            ),
            itemCount: warehouses.length,
            itemBuilder: (context, index) {
              final warehouse = warehouses[index];
              final isSelected = warehouse['id'] == selectedWarehouse;
              final Color cardColor = _getWarehouseColor(index);

              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedWarehouse = warehouse['id'];
                    selectedWarehouseNo = null;
                    selectedZone = null;
                    selectedBin = null;
                    warehouseNumbers = [];
                    zones = [];
                    bins = [];
                  });
                  _fetchWarehouseNumbers(warehouse['id'] ?? "");
                },
                child: Container(
                  decoration: BoxDecoration(
                    color:
                        isSelected ? cardColor.withOpacity(0.1) : Colors.white,
                    border: Border.all(
                      color: isSelected ? cardColor : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: cardColor.withOpacity(0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? cardColor
                              : cardColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.warehouse,
                          color: isSelected ? Colors.white : cardColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            warehouse['id'] ?? '',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? cardColor
                                  : const Color(0xFF2D3748),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            warehouse['name'] ?? '',
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  isSelected ? cardColor : Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildWarehouseNumbersSection() {
    final isEnabled = selectedWarehouse != null;

    if (!isEnabled) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF4299E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text(
                  '2',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Select Warehouse Number',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isLoadingWarehouseNumbers)
          const Center(child: CircularProgressIndicator())
        else if (warehouseNumbers.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Center(
              child: Text(
                'No warehouse numbers available',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: warehouseNumbers.map((number) {
              final isSelected = number == selectedWarehouseNo;
              final Color warehouseColor = _getSelectedWarehouseColor();

              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedWarehouseNo = number;
                    selectedZone = null;
                    selectedBin = null;
                    zones = [];
                    bins = [];
                  });
                  _fetchZones(selectedWarehouse ?? "", number);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? warehouseColor.withOpacity(0.1)
                        : Colors.white,
                    border: Border.all(
                      color: isSelected ? warehouseColor : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    number,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color:
                          isSelected ? warehouseColor : const Color(0xFF2D3748),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildZoneSection() {
    final isEnabled = selectedWarehouseNo != null;

    if (!isEnabled) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF4299E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text(
                  '3',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Select Zone',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isLoadingZones)
          const Center(child: CircularProgressIndicator())
        else if (zones.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Center(
              child: Text(
                'No zones available',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: zones.map((zone) {
              final isSelected = zone == selectedZone;
              final Color warehouseColor = _getSelectedWarehouseColor();

              IconData zoneIcon;
              // Assign icons based on zone
              if (zone.contains('Z1')) {
                zoneIcon = Icons.ac_unit;
              } else if (zone.contains('Z2') || zone.contains('Dry')) {
                zoneIcon = Icons.inventory_2;
              } else if (zone.contains('Z3') || zone.contains('Hazard')) {
                zoneIcon = Icons.warning;
              } else if (zone.contains('Z4') || zone.contains('Secure')) {
                zoneIcon = Icons.security;
              } else {
                zoneIcon = Icons.category;
              }

              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedZone = zone;
                    selectedBin = null;
                    bins = [];
                  });
                  _fetchBins(
                      selectedWarehouse ?? "", selectedWarehouseNo ?? "", zone);
                },
                child: Container(
                  width: 100,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? warehouseColor.withOpacity(0.1)
                        : Colors.white,
                    border: Border.all(
                      color: isSelected ? warehouseColor : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        zoneIcon,
                        color: isSelected ? warehouseColor : warehouseColor,
                        size: 20,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        zone,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? warehouseColor
                              : const Color(0xFF2D3748),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildBinSection() {
    final isEnabled = selectedZone != null;

    if (!isEnabled) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFF4299E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text(
                  '4',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Select Bin',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isLoadingBins)
          const Center(child: CircularProgressIndicator())
        else if (bins.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Center(
              child: Text(
                'No bins available',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: bins.map((bin) {
              final isSelected = bin == selectedBin;
              final Color warehouseColor = _getSelectedWarehouseColor();

              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedBin = bin;
                  });
                  if (selectedWarehouse != null &&
                      selectedWarehouseNo != null &&
                      selectedZone != null) {
                    _fetchLocationMeasurement(
                        WhrCode: selectedWarehouse ?? "",
                        whrId: selectedWarehouseNo ?? "",
                        zoneId: selectedZone ?? "",
                        binId: bin);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? warehouseColor.withOpacity(0.1)
                        : Colors.white,
                    border: Border.all(
                      color: isSelected ? warehouseColor : Colors.grey.shade200,
                      width: isSelected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: warehouseColor.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.inventory_2,
                        color:
                            isSelected ? warehouseColor : Colors.grey.shade600,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        bin,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isSelected
                              ? warehouseColor
                              : const Color(0xFF2D3748),
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 12),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: warehouseColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.check,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../Database/IpAddress.dart';
import '../../components/Responsive.dart';
import '../Stock_Mng_View.dart/Stock_Mng_Controller.dart';
import '../Header.dart';

class Location_Check_Report extends StatefulWidget {
  final String topbarname;
  final String? initialWarehouse;
  final String? initialWarehouseNo;
  final String? initialZone;
  final String? initialBin;
  final String? locationBarcode;
  final String? warehouseCode;
  final String? itemCode;
  final String? productCode;
  final VoidCallback? onBack;

  const Location_Check_Report({
    Key? key,
    required this.topbarname,
    this.initialWarehouse,
    this.initialWarehouseNo,
    this.initialZone,
    this.initialBin,
    this.locationBarcode,
    this.warehouseCode,
    this.itemCode,
    this.productCode,
    this.onBack,
  }) : super(key: key);

  @override
  State<Location_Check_Report> createState() => _Location_Check_ReportState();
}

class _Location_Check_ReportState extends State<Location_Check_Report> {
  // Selection State
  String? selectedWarehouse;
  String? selectedWarehouseNo;
  String? selectedZone;
  String? selectedBin;

  // Data Lists
  List<Map<String, String>> warehouses = [];
  List<String> warehouseNumbers = [];
  List<String> zones = [];
  List<String> bins = [];

  // Loading States
  bool isLoadingWarehouses = false;
  bool isLoadingWarehouseNumbers = false;
  bool isLoadingZones = false;
  bool isLoadingBins = false;

  // Error State
  String? errorMessage;

  // View State
  bool showTable = false;
  final ScrollController _horizontalScrollController = ScrollController();
  String currentLocationPath = "";

  // New Data List for Table
  List<Map<String, dynamic>> overallItemDetailsList = [];
  bool isLoadingTableData = false;

  @override
  void initState() {
    super.initState();
    _fetchWarehouses();

    // Initialize with passed values if available
    if (widget.initialWarehouse != null) {
      selectedWarehouse = widget.initialWarehouse;
      if (widget.initialWarehouseNo != null) {
        selectedWarehouseNo = widget.initialWarehouseNo;
        _fetchWarehouseNumbers(selectedWarehouse ?? "");

        if (widget.initialZone != null) {
          selectedZone = widget.initialZone;
          _fetchZones(selectedWarehouse ?? "", selectedWarehouseNo ?? "");

          if (widget.initialBin != null) {
            selectedBin = widget.initialBin;
            _fetchBins(selectedWarehouse ?? "", selectedWarehouseNo ?? "",
                selectedZone ?? "");

            // Auto-show table
            showTable = true;
            _updateLocationPath();
          }
        }
      }
    }

    // Fetch table data logic
    if (widget.locationBarcode != null && widget.locationBarcode!.isNotEmpty) {
      _fetchOverallItemDetails(barcode: widget.locationBarcode!);
    } else if (widget.warehouseCode != null &&
        widget.warehouseCode!.isNotEmpty) {
      _fetchOverallItemDetails(warehouseCode: widget.warehouseCode!);
    } else if (widget.itemCode != null && widget.itemCode!.isNotEmpty) {
      _fetchOverallItemDetails(itemCode: widget.itemCode!);
    } else if (widget.productCode != null && widget.productCode!.isNotEmpty) {
      _fetchOverallItemDetails(productCode: widget.productCode!);
    }
  }

  @override
  void didUpdateWidget(Location_Check_Report oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locationBarcode != widget.locationBarcode ||
        oldWidget.warehouseCode != widget.warehouseCode ||
        oldWidget.itemCode != widget.itemCode ||
        oldWidget.productCode != widget.productCode) {
      if (widget.locationBarcode != null &&
          widget.locationBarcode!.isNotEmpty) {
        _fetchOverallItemDetails(barcode: widget.locationBarcode!);
      } else if (widget.warehouseCode != null &&
          widget.warehouseCode!.isNotEmpty) {
        _fetchOverallItemDetails(warehouseCode: widget.warehouseCode!);
      } else if (widget.itemCode != null && widget.itemCode!.isNotEmpty) {
        _fetchOverallItemDetails(itemCode: widget.itemCode!);
      } else if (widget.productCode != null && widget.productCode!.isNotEmpty) {
        _fetchOverallItemDetails(productCode: widget.productCode!);
      } else {
        setState(() {
          overallItemDetailsList = [];
        });
      }
    }
  }

  // Fetch Item Details from new API
  Future<void> _fetchOverallItemDetails(
      {String? barcode,
      String? warehouseCode,
      String? itemCode,
      String? productCode}) async {
    setState(() {
      isLoadingTableData = true;
      overallItemDetailsList = [];
    });
    final IpAddress = await getActive_Location_Mapping_IpAddress();
    String url = "";

    if (barcode != null && barcode.isNotEmpty) {
      url = "$IpAddress/Item_Details_WHRLOC/location_barcode/$barcode/";
    } else if (warehouseCode != null && warehouseCode.isNotEmpty) {
      url = "$IpAddress/Item_Details_WHRLOC/location_code/$warehouseCode./";
    } else if (itemCode != null && itemCode.isNotEmpty) {
      url = "$IpAddress/Item_Details_WHRLOC/item_code/$itemCode/";
    } else if (productCode != null && productCode.isNotEmpty) {
      url = "$IpAddress/Item_Details_WHRLOC/product_code/$productCode/";
    } else {
      setState(() {
        isLoadingTableData = false;
      });
      return;
    }

    print("Fetching item details from: $url");
    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          final List<dynamic> list = data['data'];
          setState(() {
            overallItemDetailsList =
                list.map((e) => e as Map<String, dynamic>).toList();
          });
        }
      } else {
        print("Failed to fetch item details: ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching item details: $e");
    } finally {
      setState(() {
        isLoadingTableData = false;
      });
    }
  }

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

  // 1. Fetch Warehouse List
  Future<void> _fetchWarehouses() async {
    setState(() {
      isLoadingWarehouses = true;
      errorMessage = null;
    });

    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(Uri.parse("$IpAddress/Get_WHR_Code/"));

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
      _updateLocationPath();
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
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load warehouse numbers: $e";
      });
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
      _updateLocationPath();
    });

    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse("$IpAddress/Zone_Id/$warehouseId/$warehouseNo/"),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> jsonResponse = json.decode(response.body);
        final List<dynamic> zoneIds = jsonResponse['Zone_IDs'] as List<dynamic>;

        setState(() {
          zones = zoneIds.map((zoneId) => zoneId.toString()).toList();
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load zones: $e";
      });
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
      _updateLocationPath();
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
      }
    } catch (e) {
      setState(() {
        errorMessage = "Failed to load bins: $e";
      });
    } finally {
      setState(() {
        isLoadingBins = false;
      });
    }
  }

  void _onCheck() {
    if (selectedBin != null) {
      _updateLocationPath();
      setState(() {
        showTable = true;
      });
    }
  }

  void _onAnotherLocation() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else {
      setState(() {
        showTable = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => Stock_Mng_View_Controller(),
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        body: Consumer<Stock_Mng_View_Controller>(
          builder: (context, controller, child) {
            if (showTable && controller.searchQuery != currentLocationPath) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                controller.searchQuery = currentLocationPath;
              });
            }

            if (!controller.dataLoaded) {
              controller.dataLoaded = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                controller.initialize();
              });
            }

            return Column(
              children: [
                Expanded(child: _buildTableView(controller)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTableView(Stock_Mng_View_Controller controller) {
    if (controller.isLoading && controller.filteredData.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!Responsive.isDesktop(context)) {
      return _buildMobileListView(controller);
    }

    final columnWidths = {
      'SNo': 50.0,
      'Location Code': 120.0,
      'Date': 160.0,
      'WHR SuperUser': 170.0,
      'Unique id': 100.0,
      'Item Code': 160.0,
      'Item Description': 160.0,
      'Total Qty': 120.0,
      'Available Qty': 120.0,
      'Dispatched Qty': 120.0,
      'Actions': 130.0,
    };

    final totalWidth =
        columnWidths.values.reduce((a, b) => a + b) + (columnWidths.length - 1);

    return Column(
      children: [
        // TABLE CONTENT
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Scrollbar(
              thumbVisibility: true,
              controller: _horizontalScrollController,
              child: SingleChildScrollView(
                controller: _horizontalScrollController,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: totalWidth,
                  child: Column(
                    children: [
                      // HEADER ROW
                      Container(
                        height: 45,
                        color: const Color.fromARGB(255, 0, 69, 125),
                        child: Row(
                          children: [
                            _buildHeaderCell("SNo", columnWidths['SNo']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell("Location Code",
                                columnWidths['Location Code']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell("Date", columnWidths['Date']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell("WHR SuperUser",
                                columnWidths['WHR SuperUser']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell(
                                "Unique Id", columnWidths['Unique id']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell(
                                "Item Code", columnWidths['Item Code']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell("Item Description",
                                columnWidths['Item Description']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell(
                                "Total Item Qty", columnWidths['Total Qty']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell("Available Qty",
                                columnWidths['Available Qty']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell("Dispatched Qty",
                                columnWidths['Dispatched Qty']!),
                            _buildVerticalDivider(),
                            _buildHeaderCell(
                                "Actions", columnWidths['Actions']!),
                          ],
                        ),
                      ),

                      // DATA ROWS
                      Expanded(
                        child: isLoadingTableData
                            ? const Center(child: CircularProgressIndicator())
                            : overallItemDetailsList.isEmpty
                                ? const Center(child: Text("No items found"))
                                : ListView.builder(
                                    itemCount: overallItemDetailsList.length,
                                    itemBuilder: (context, index) {
                                      final row = overallItemDetailsList[index];
                                      int sno = index + 1;
                                      final formattedDate = _formatDate(
                                          row['Creation_Date']?.toString() ??
                                              '');

                                      return Container(
                                        height: 45,
                                        decoration: BoxDecoration(
                                          color: index.isEven
                                              ? Colors.white
                                              : Colors.grey.shade100,
                                          border: const Border(
                                              bottom: BorderSide(
                                                  color: Colors.grey,
                                                  width: 0.5)),
                                        ),
                                        child: Row(
                                          children: [
                                            _dataCell(sno.toString(), null,
                                                columnWidths['SNo']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                row['Location_Code']
                                                        ?.toString() ??
                                                    '',
                                                'Location Barcode : ${row['Location_Barcode']?.toString() ?? ''}',
                                                columnWidths['Location Code']!),
                                            _buildVerticalDivider(),
                                            _dataCell(formattedDate, null,
                                                columnWidths['Date']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                              row['WHR_Super_User_Name']
                                                      ?.toString() ??
                                                  '',
                                              row['WHR_SuperUserNo']
                                                      ?.toString() ??
                                                  '',
                                              columnWidths['WHR SuperUser']!,
                                            ),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                row['Uniq_Id']?.toString() ??
                                                    '',
                                                'Stock Id ${row['Uniq_Id']?.toString()}',
                                                columnWidths['Unique id']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                row['Item_Code']?.toString() ??
                                                    '',
                                                null,
                                                columnWidths['Item Code']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                row['Item_Description']
                                                        ?.toString() ??
                                                    '',
                                                null,
                                                columnWidths[
                                                    'Item Description']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                '${row['Total_Rows_For_Item']?.toString() ?? ''}',
                                                null,
                                                columnWidths['Total Qty']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                row['Available_Count']
                                                        ?.toString() ??
                                                    '',
                                                null,
                                                columnWidths['Available Qty']!),
                                            _buildVerticalDivider(),
                                            _dataCell(
                                                row['Dispatched_Count']
                                                        ?.toString() ??
                                                    '',
                                                null,
                                                columnWidths[
                                                    'Dispatched Qty']!),
                                            _buildVerticalDivider(),
                                            _buildActionsCell(
                                                row,
                                                columnWidths['Actions']!,
                                                controller),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- MOBILE CARD VIEW IMPLEMENTATION ---
  Widget _buildMobileListView(Stock_Mng_View_Controller controller) {
    if (isLoadingTableData) {
      return const Center(child: CircularProgressIndicator());
    }
    if (overallItemDetailsList.isEmpty) {
      return const Center(
          child: Text("No items found", style: TextStyle(color: Colors.grey)));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: overallItemDetailsList.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final row = overallItemDetailsList[index];
        final formattedDate =
            _formatDate(row['Creation_Date']?.toString() ?? '');
        final itemCode = row['Item_Code']?.toString() ?? 'N/A';
        final itemDesc = row['Item_Description']?.toString() ?? 'N/A';
        final locationCode = row['Location_Code']?.toString() ?? '';
        final uniqueId = row['Uniq_Id']?.toString() ?? '';
        final dispatchQty = row['Dispatched_Count']?.toString() ?? '0';
        final availableQty = row['Available_Count']?.toString() ?? '0';
        final totalQty = row['Total_Rows_For_Item']?.toString() ?? '0';

        // Get status color logic
        Color statusColor;
        final scanStatus = row["Scan_Status"]?.toString() ?? "Not Started";
        switch (scanStatus) {
          case "Inserted Product Code":
            statusColor = const Color.fromARGB(255, 205, 123, 0);
            break;
          case "Finished Scan":
            statusColor = const Color.fromARGB(255, 9, 160, 14);
            break;
          case "Not Started":
          default:
            statusColor = const Color.fromARGB(255, 0, 69, 125);
            break;
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header stripe
              Container(
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                  border: Border(
                      bottom: BorderSide(color: statusColor.withOpacity(0.3))),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            itemCode,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            itemDesc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey.shade300)),
                      child: Text(
                        uniqueId,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildMobileRow("Location", locationCode),
                    _buildMobileRow("Date", formattedDate),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildMobileStatItem("Total", totalQty, Colors.blue),
                        _buildMobileStatItem(
                            "Available", availableQty, Colors.green),
                        _buildMobileStatItem(
                            "Dispatched", dispatchQty, Colors.orange),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          _showViewDialog(row, controller);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: statusColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.receipt_long,
                            size: 18, color: Colors.white),
                        label: const Text("View Details",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildMobileStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
      ],
    );
  }

  Widget _buildVerticalDivider() {
    return Container(width: 1, color: Colors.grey.shade400);
  }

  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
    );
  }

  Widget _dataCell(String text, String? tooltip, double width) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: tooltip != null
            ? Tooltip(
                message: tooltip,
                child: Text(text,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12)))
            : Text(text,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final dateTime = DateTime.tryParse(dateString);
      if (dateTime == null) return dateString;
      final formatter = DateFormat('dd-MMM-yyyy');
      return formatter.format(dateTime);
    } catch (e) {
      return dateString;
    }
  }

  Widget _buildActionsCell(Map<String, dynamic> row, double width,
      Stock_Mng_View_Controller controller) {
    Color buttonColor;
    final scanStatus = row["Scan_Status"]?.toString() ?? "Not Started";

    switch (scanStatus) {
      case "Inserted Product Code":
        buttonColor = const Color.fromARGB(255, 205, 123, 0);
        break;
      case "Finished Scan":
        buttonColor = const Color.fromARGB(255, 9, 160, 14);
        break;
      case "Not Started":
      default:
        buttonColor = const Color.fromARGB(255, 0, 69, 125);
        break;
    }

    return SizedBox(
      width: width,
      child: Center(
        child: SizedBox(
          height: 28,
          child: ElevatedButton.icon(
            onPressed: () {
              _showViewDialog(row, controller);
            },
            icon: const Icon(Icons.receipt_long, size: 14, color: Colors.white),
            label: const Text("Details",
                style: TextStyle(color: Colors.white, fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonColor,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ),
      ),
    );
  }

  void _showViewDialog(
      Map<String, dynamic> row, Stock_Mng_View_Controller controller) {
    final uniqId = row['Uniq_Id']?.toString();
    if (uniqId == null || uniqId.isEmpty) return;

    Color themeColor;
    final scanStatus = row["Scan_Status"]?.toString() ?? "Not Started";
    switch (scanStatus) {
      case "Inserted Product Code":
        themeColor = const Color.fromARGB(255, 205, 123, 0);
        break;
      case "Finished Scan":
        themeColor = const Color.fromARGB(255, 9, 160, 14);
        break;
      case "Not Started":
      default:
        themeColor = const Color.fromARGB(255, 0, 69, 125);
        break;
    }

    showDialog(
      context: context,
      builder: (context) => _StockDetailsDialog(
        row: row,
        controller: controller,
      ),
    );
  }

  Widget _buildDropdownSection({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3748))),
        const SizedBox(height: 12),
        child,
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildWarehouseDropdown() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedWarehouse,
          hint: isLoadingWarehouses
              ? const Text("Loading...")
              : const Text("Select Warehouse"),
          isExpanded: true,
          items: warehouses.map((w) {
            return DropdownMenuItem<String>(
              value: w['id'],
              child: Text("${w['id']} - ${w['name']}"),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                selectedWarehouse = val;
              });
              _fetchWarehouseNumbers(val);
            }
          },
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String? value,
    required List<String> items,
    required String hint,
    required bool isLoading,
    required Function(String?) onChanged,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          hint: isLoading ? const Text("Loading...") : Text(hint),
          isExpanded: true,
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

// Details Dialog Class
class _StockDetailsDialog extends StatefulWidget {
  final Map<String, dynamic> row;
  final Stock_Mng_View_Controller controller;

  const _StockDetailsDialog({
    Key? key,
    required this.row,
    required this.controller,
  }) : super(key: key);

  @override
  State<_StockDetailsDialog> createState() => _StockDetailsDialogState();
}

class _StockDetailsDialogState extends State<_StockDetailsDialog> {
  bool isLoading = true;
  List<dynamic> items = [];
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final url = Uri.parse("$IpAddress/get-WHRLOC-item-details/");

      final body = json.encode({
        "Location_Barcode": widget.row['Location_Barcode']?.toString() ?? "",
        "Item_Code": widget.row['Item_Code']?.toString() ?? "",
        "Uniq_Id": widget.row['Uniq_Id']?.toString() ?? "",
      });

      print("Fetching details from: $url");
      print("Body: $body");

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: body,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          setState(() {
            items = data['data'];
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = "No data found";
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = "API Error: ${response.statusCode}";
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = "Error: $e";
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Colors
    final blueColor =
        const Color.fromARGB(255, 190, 200, 231); // Light Purple for Available
    final purpleColor = const Color(0xFFE1BEE7); // Light Purple for Available
    final orangeColor = const Color(0xFFFFCC80); // Orange for Dispatched
    final primaryColor = const Color(0xFF2D3748);
    final accentColor = const Color(0xFF4F46E5);

    // Responsive Check
    double screenWidth = MediaQuery.of(context).size.width;
    bool isMobile = Responsive.isMobile(context);

    // Header Data (from first item or empty)
    final firstItem = items.isNotEmpty ? items.first : {};

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.0),
      ),
      insetPadding: const EdgeInsets.all(24.0),
      elevation: 4.0,
      child: Container(
        width: Responsive.isDesktop(context) ? 1000 : double.infinity,
        height: MediaQuery.of(context).size.height * 0.85,
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Column(
          children: [
            // Header with gradient
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16.0),
                  topRight: Radius.circular(16.0),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        child: const Icon(Icons.inventory_2_outlined,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 16.0),
                      const Text(
                        "Item Details",
                        style: TextStyle(
                          fontSize: 22.0,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(4.0),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: const Icon(Icons.close,
                          color: Colors.white, size: 20),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            if (isLoading)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        strokeWidth: 2.0,
                        valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                      ),
                      const SizedBox(height: 16.0),
                      Text(
                        "Loading item details...",
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14.0,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (errorMessage != null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Colors.red.shade400,
                        size: 48.0,
                      ),
                      const SizedBox(height: 16.0),
                      Text(
                        errorMessage!,
                        style: TextStyle(
                          color: Colors.red.shade600,
                          fontSize: 16.0,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              // Main Content
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Item Information Card
                      Container(
                        padding: const EdgeInsets.all(20.0),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.05),
                              blurRadius: 8.0,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Product Information",
                              style: TextStyle(
                                fontSize: 16.0,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(height: 16.0),
                            Wrap(
                              spacing: isMobile ? 16.0 : 32.0,
                              runSpacing: 16.0,
                              children: [
                                _kv("Item Code", firstItem['Item_Code'],
                                    isMobile),
                                _kv("Item Description",
                                    firstItem['Item_Description'], isMobile),
                                _kv("Franchise", firstItem['Franchise'],
                                    isMobile),
                                _kv("Class Name", firstItem['Class_Name'],
                                    isMobile),
                                _kv("Sub Class Name",
                                    firstItem['Sub_Class_Name'], isMobile),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24.0),

                      // Status Legend
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16.0, vertical: 12.0),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                        child: isMobile
                            ? Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _legendItem("Available", purpleColor),
                                      _legendItem("OnProgress", blueColor),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      _legendItem("Dispatched", orangeColor),
                                      Text(
                                        "Total Items: ${items.length}",
                                        style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 14.0,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  )
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  _legendItem("Available", purpleColor),
                                  const SizedBox(width: 24.0),
                                  _legendItem("OnProgress", blueColor),
                                  const SizedBox(width: 24.0),
                                  _legendItem("Dispatched", orangeColor),
                                  const Spacer(),
                                  Text(
                                    "Total Items: ${items.length}",
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 14.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 20.0),

                      // Inventory Table
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8.0),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.04),
                              blurRadius: 6.0,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            // Table Header (Only show on Desktop)
                            if (!isMobile)
                              Container(
                                height: 52.0,
                                decoration: BoxDecoration(
                                  color: primaryColor,
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(8.0),
                                    topRight: Radius.circular(8.0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _headerCell("Product Code", 2),
                                    _headerCell("Serial No", 2),
                                    _headerCell("Status", 1),
                                  ],
                                ),
                              ),

                            // Table Body
                            if (items.isEmpty)
                              Container(
                                height: 200.0,
                                alignment: Alignment.center,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.inbox_outlined,
                                      color: Colors.grey.shade400,
                                      size: 48.0,
                                    ),
                                    const SizedBox(height: 12.0),
                                    Text(
                                      "No items found",
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 14.0,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: items.length,
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  final status =
                                      item['Stock_status']?.toString() ?? "";
                                  Color rowColor = Colors.white;

                                  if (status == "Available") {
                                    rowColor = purpleColor.withOpacity(0.15);
                                  } else if (status == "OnProgress") {
                                    rowColor = blueColor.withOpacity(0.15);
                                  } else if (status == "Dispatched") {
                                    rowColor = orangeColor.withOpacity(0.15);
                                  } else {
                                    rowColor = index.isEven
                                        ? Colors.white
                                        : Colors.grey.shade50;
                                  }

                                  if (isMobile) {
                                    // Mobile View: Card-like item
                                    return Container(
                                      decoration: BoxDecoration(
                                        color: rowColor,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: Colors.grey.shade200,
                                            width: 0.5,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item['Product_Code']
                                                          ?.toString() ??
                                                      '',
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 14),
                                                ),
                                              ),
                                              _statusCellMobile(status),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            "Serial: ${item['SerialNo']?.toString() ?? ''}",
                                            style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.black87),
                                          ),
                                        ],
                                      ),
                                    );
                                  } else {
                                    // Desktop View: Row
                                    return Container(
                                      height: 48.0,
                                      decoration: BoxDecoration(
                                        color: rowColor,
                                        border: Border(
                                          bottom: BorderSide(
                                            color: Colors.grey.shade200,
                                            width: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          onTap: () {},
                                          highlightColor: Colors.grey.shade100,
                                          child: Row(
                                            children: [
                                              _dataCell(
                                                  item['Product_Code']
                                                          ?.toString() ??
                                                      '',
                                                  2),
                                              _dataCell(
                                                  item['SerialNo']
                                                          ?.toString() ??
                                                      '',
                                                  2),
                                              _statusCell(status),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

// Helper widget for status cell with badge styling
  Widget _statusCell(String status) {
    Color bgColor;
    Color textColor;
    String label = status;

    switch (status) {
      case "Available":
        bgColor = const Color(0xFFE1BEE7).withOpacity(0.2);
        textColor = const Color(0xFF7B1FA2);
        break;
      case "OnProgress":
        bgColor = const Color.fromARGB(255, 190, 202, 231).withOpacity(0.2);
        textColor = const Color.fromARGB(255, 42, 31, 162);
        break;
      case "Dispatched":
        bgColor = const Color(0xFFFFCC80).withOpacity(0.2);
        textColor = const Color(0xFFF57C00);
        break;
      default:
        bgColor = Colors.grey.shade100;
        textColor = Colors.grey.shade700;
    }

    return Expanded(
      flex: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: textColor.withOpacity(0.1)),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: 12.0,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _statusCellMobile(String status) {
    Color bgColor;
    Color textColor;
    String label = status;

    switch (status) {
      case "Available":
        bgColor = const Color(0xFFE1BEE7).withOpacity(0.2);
        textColor = const Color(0xFF7B1FA2);
        break;
      case "OnProgress":
        bgColor = const Color.fromARGB(255, 190, 202, 231).withOpacity(0.2);
        textColor = const Color.fromARGB(255, 42, 31, 162);
        break;
      case "Dispatched":
        bgColor = const Color(0xFFFFCC80).withOpacity(0.2);
        textColor = const Color(0xFFF57C00);
        break;
      default:
        bgColor = Colors.grey.shade100;
        textColor = Colors.grey.shade700;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: textColor.withOpacity(0.1)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 11.0,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

// Updated _legendItem for better styling
  Widget _legendItem(String text, Color color) {
    return Row(
      children: [
        Container(
          width: 12.0,
          height: 12.0,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3.0),
          ),
        ),
        const SizedBox(width: 8.0),
        Text(
          text,
          style: TextStyle(
            color: Colors.grey.shade700,
            fontSize: 14.0,
          ),
        ),
      ],
    );
  }

  // Updated _kv for better styling
  Widget _kv(String key, dynamic value, bool isMobile) {
    return SizedBox(
      width: isMobile ? double.infinity : 200.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            key,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13.0,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4.0),
          Text(
            value?.toString() ?? 'N/A',
            style: const TextStyle(
              fontSize: 15.0,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D3748),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

// Updated _headerCell for better styling
  Widget _headerCell(String text, int flex) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14.0,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

// Updated _dataCell for better styling
  Widget _dataCell(String text, int flex) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Text(
          text,
          style: TextStyle(
            color: Colors.grey.shade800,
            fontSize: 14.0,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  // Widget _kv(String k, dynamic v) {
  //   return Column(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     children: [
  //       Text(k,
  //           style: TextStyle(
  //               fontSize: 12,
  //               color: Colors.grey.shade600,
  //               fontWeight: FontWeight.w500)),
  //       const SizedBox(height: 4),
  //       Text(v?.toString() ?? '-',
  //           style: const TextStyle(
  //               fontSize: 14,
  //               fontWeight: FontWeight.bold,
  //               color: Color(0xFF2D3748))),
  //     ],
  //   );
  // }

  // Widget _legendItem(String label, Color color) {
  //   return Row(
  //     children: [
  //       Container(
  //           width: 16,
  //           height: 16,
  //           decoration: BoxDecoration(
  //               color: color, borderRadius: BorderRadius.circular(4))),
  //       const SizedBox(width: 8),
  //       Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
  //     ],
  //   );
  // }

  // Widget _headerCell(String text, int flex) {
  //   return Expanded(
  //     flex: flex,
  //     child: Container(
  //       alignment: Alignment.center,
  //       decoration: const BoxDecoration(
  //         border: Border(right: BorderSide(color: Colors.white24, width: 0.5)),
  //       ),
  //       child: Text(text,
  //           style: const TextStyle(
  //               color: Colors.white, fontWeight: FontWeight.bold)),
  //     ),
  //   );
  // }

  // Widget _dataCell(String text, int flex) {
  //   return Expanded(
  //     flex: flex,
  //     child: Container(
  //       alignment: Alignment.center,
  //       padding: EdgeInsets.symmetric(horizontal: 8),
  //       decoration: BoxDecoration(
  //         border: Border(
  //           right: BorderSide(
  //             color: const Color.fromARGB(255, 224, 224, 224),
  //             width: 0.5,
  //           ),
  //         ),
  //       ),
  //       child: Text(text,
  //           style: const TextStyle(fontSize: 13, color: Colors.black87),
  //           overflow: TextOverflow.ellipsis),
  //     ),
  //   );
  // }
}

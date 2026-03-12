import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../Database/IpAddress.dart';
import '../Print_Modules/Print_Html_Style.dart';
import 'Stock_Mng_Controller.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class Stock_Mng_View_Table extends StatefulWidget {
  final Stock_Mng_View_Controller? controller;

  const Stock_Mng_View_Table({
    super.key,
    this.controller,
  });

  @override
  State<Stock_Mng_View_Table> createState() => _Stock_Mng_View_TableState();
}

class _Stock_Mng_View_TableState extends State<Stock_Mng_View_Table> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();
  // Focus node for the first View Details button
  final FocusNode _firstButtonFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Schedule focus request and scroll after the first frame build
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Small delay to ensure layout is completely settled
      await Future.delayed(const Duration(milliseconds: 200));

      if (!mounted) return;

      // Prioritize scrolling to the end
      if (_horizontalScrollController.hasClients) {
        _horizontalScrollController.animateTo(
          _horizontalScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }

      // Then request focus if possible
      if (_firstButtonFocusNode.canRequestFocus) {
        _firstButtonFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _verticalScrollController.dispose();
    _searchController.dispose();
    _firstButtonFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller ??
        Provider.of<Stock_Mng_View_Controller>(context, listen: false);

    // Sync search text if changed externally (e.g. by tab switch)
    if (_searchController.text != controller.searchQuery) {
      _searchController.text = controller.searchQuery;
    }

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        children: [
          /// 🔍 SEARCH BAR
          _buildSearchAndFilterRow(controller),

          const SizedBox(height: 10),

          /// 📋 TABLE WITH SINGLE SCROLLBAR
          /// 📋 TABLE WITH SINGLE SCROLLBAR
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Breakpoint for mobile/tablet view
                final isMobile = constraints.maxWidth < 900;

                return Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(4),
                    color: Colors.grey[50], // Light background for contrast
                  ),
                  child: controller.isLoading && controller.filteredData.isEmpty
                      ? const Center(child: CircularProgressIndicator())
                      : controller.filteredData.isEmpty
                          ? const Center(
                              child: Text("No Stock Manager data found"),
                            )
                          : isMobile
                              ? _buildMobileCardView(controller)
                              : _buildTableWithSingleScroll(controller),
                );
              },
            ),
          ),

          const SizedBox(height: 10),

          /// 🔢 PAGINATION CONTROLS
          _buildPaginationControls(controller),
        ],
      ),
    );
  }

  Widget _buildMobileCardView(Stock_Mng_View_Controller controller) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: controller.paginatedData.length,
      itemBuilder: (context, index) {
        final row = controller.paginatedData[index];
        final formattedDate =
            _formatDate(row['Creation_Date']?.toString() ?? '');
        final uniqId = row['Uniq_Id']?.toString() ?? 'N/A';
        final status = row["Scan_Status"]?.toString() ?? "Not Started";

        // Determine card color based on scan status accnet
        Color statusColor;
        switch (status) {
          case "Inserted Product Code":
            statusColor = const Color.fromARGB(255, 205, 123, 0); // Orange
            break;
          case "Finished Scan":
            statusColor = const Color.fromARGB(255, 9, 160, 14); // Green
            break;
          case "Not Started":
          default:
            statusColor = const Color.fromARGB(255, 0, 69, 125); // Blue
            break;
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.withOpacity(0.2)),
          ),
          child: Column(
            children: [
              // Header Section
              Container(
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12),
                  ),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        uniqId,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        formattedDate,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Content Body
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Row 1: WHR User & Location Code
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildMobileRowItem(
                            "WHR SuperUser",
                            "${row['WHR_SuperUserNo'] ?? ''} - ${row['WHR_Super_User_Name'] ?? ''}",
                            icon: Icons.person_outline,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildMobileRowItem(
                            "Location Code",
                            row['Location_Code']?.toString() ?? '',
                            icon: Icons.location_on_outlined,
                            isHighlighted: true,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, thickness: 1),

                    // Row 2: Barcode & Measurement
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildMobileRowItem(
                            "Location Barcode",
                            row['Location_Barcode']?.toString() ?? '',
                            icon: Icons.qr_code,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildMobileRowItem(
                            "Measurement",
                            '${row['Location_Measurement']?.toString() ?? ''} m³',
                            icon: Icons.square_foot,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, thickness: 1),

                    // Row 3: Item Count & Total Qty
                    Row(
                      children: [
                        Expanded(
                          child: _buildMobileRowItem(
                            "Item Count",
                            row['Total_Item_Count']?.toString() ?? '',
                            icon: Icons.numbers,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Total Qty",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              RichText(
                                text: TextSpan(
                                  style: const TextStyle(fontSize: 14),
                                  children: [
                                    TextSpan(
                                      text: "${row['Total_Item_Qty'] ?? '0'}",
                                      style: const TextStyle(
                                        color: Color.fromARGB(255, 23, 111, 26),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: " / ",
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                    TextSpan(
                                      text:
                                          "${row['Filled_Serial_Count'] ?? '0'}",
                                      style: const TextStyle(
                                        color: Color.fromARGB(255, 4, 67, 118),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: " / ",
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                    TextSpan(
                                      text:
                                          "${row['Empty_Serial_Count'] ?? '0'}",
                                      style: const TextStyle(
                                        color: Color.fromARGB(255, 171, 17, 6),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Action Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          controller.markDialogOpened();
                          _showViewDialog(row, controller);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: statusColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.remove_red_eye,
                            color: Colors.white),
                        label: const Text(
                          "View / Scan",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileRowItem(String label, String value,
      {IconData? icon, bool isHighlighted = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 8),
            child: Icon(icon, size: 16, color: Colors.grey[600]),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value.isEmpty ? 'N/A' : value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w600,
                  color: isHighlighted ? Colors.black87 : Colors.black87,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTableWithSingleScroll(Stock_Mng_View_Controller controller) {
    final columnWidths = {
      'SNo': 50.0,
      'Stock Mng Id': 120.0,
      'Date': 160.0,
      'WHR SuperUser': 170.0,
      'Location Code': 160.0,
      'Location Barcode': 160.0,
      'Location Measurement': 160.0,
      'Item Count': 150.0,
      'Total Qty': 150.0,
      'Actions': 130.0,
    };

    final totalWidth =
        columnWidths.values.reduce((a, b) => a + b) + (columnWidths.length - 1);

    return Scrollbar(
      controller: _horizontalScrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _horizontalScrollController,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalWidth,
          child: Column(
            children: [
              /// TABLE HEADER (FIXED WIDTH)
              Container(
                height: 45,
                decoration: BoxDecoration(
                  color: const Color.fromARGB(255, 0, 69, 125),
                ),
                child: Row(
                  children: [
                    _buildHeaderCell("SNo", columnWidths['SNo']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell(
                        "Stock Mng Id", columnWidths['Stock Mng Id']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell("Date", columnWidths['Date']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell(
                        "WHR SuperUser", columnWidths['WHR SuperUser']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell(
                        "Location Code", columnWidths['Location Code']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell(
                        "Location Barcode", columnWidths['Location Barcode']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell(
                        "Location Meas", columnWidths['Location Measurement']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell("Item Count", columnWidths['Item Count']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell("Total Qty", columnWidths['Total Qty']!),
                    _buildVerticalDivider(),
                    _buildHeaderCell("Actions", columnWidths['Actions']!),
                  ],
                ),
              ),

              /// TABLE BODY (VERTICAL SCROLL ONLY)
              Expanded(
                child: Scrollbar(
                  controller: _verticalScrollController,
                  thumbVisibility: true,
                  child: ListView.builder(
                    controller: _verticalScrollController,
                    itemCount: controller.paginatedData.length,
                    itemBuilder: (context, index) {
                      final row = controller.paginatedData[index];
                      int sno = (controller.currentPage - 1) * 10 + (index + 1);
                      final formattedDate =
                          _formatDate(row['Creation_Date']?.toString() ?? '');

                      return Container(
                        height: 43,
                        decoration: BoxDecoration(
                          color: index.isEven
                              ? Colors.white
                              : Colors.grey.shade200,
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            _dataCell(
                                sno.toString(), null, columnWidths['SNo']!),
                            _buildVerticalDivider(),
                            _dataCell(row['Uniq_Id']?.toString() ?? '', null,
                                columnWidths['Stock Mng Id']!),
                            _buildVerticalDivider(),
                            _dataCell(
                                formattedDate, null, columnWidths['Date']!),
                            _buildVerticalDivider(),
                            _dataCell(
                                row['WHR_SuperUserNo']?.toString() ?? '',
                                row['WHR_Super_User_Name']?.toString() ?? '',
                                columnWidths['WHR SuperUser']!),
                            _buildVerticalDivider(),
                            _dataCell(row['Location_Code']?.toString() ?? '',
                                null, columnWidths['Location Code']!),
                            _buildVerticalDivider(),
                            _dataCell(row['Location_Barcode']?.toString() ?? '',
                                null, columnWidths['Location Barcode']!),
                            _buildVerticalDivider(),
                            _dataCell(
                                '${row['Location_Measurement']?.toString()} m³' ??
                                    '',
                                null,
                                columnWidths['Location Measurement']!),
                            _buildVerticalDivider(),
                            _dataCell(row['Total_Item_Count']?.toString() ?? '',
                                null, columnWidths['Item Count']!),
                            _buildVerticalDivider(),
                            _dataQtyCell(
                              row['Total_Item_Qty'],
                              ' - ${row['Filled_Serial_Count']} - ',
                              row['Empty_Serial_Count'],
                              columnWidths['Total Qty']!,
                            ),
                            _buildVerticalDivider(),
                            _buildActionsCell(row, columnWidths['Actions']!,
                                controller, index),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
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
      Stock_Mng_View_Controller controller, int index) {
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

    return Container(
      width: 100,
      height: 30,
      padding: const EdgeInsets.all(3),
      child: ElevatedButton.icon(
        focusNode: index == 0 ? _firstButtonFocusNode : null,
        autofocus: index == 0 ? true : false,
        onPressed: () {
          // Mark dialog as opened
          controller.markDialogOpened();
          _showViewDialog(row, controller);
        },
        icon: Icon(Icons.remove_red_eye, size: 16, color: Colors.white),
        label: const Text("View", style: TextStyle(color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: buttonColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }

  Future<bool> _postInsertDetails(String uniqId, String itemCode,
      String createdBy, BuildContext context) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();
    final url = Uri.parse("$IpAddress/insert-details/");

    final body = {
      "Uniq_Id": uniqId,
      "Item_Code": itemCode,
      "Creation_By": createdBy,
    };
    print("Sending insert request: $body");

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("Insert response: $data");

        if (data["status"] == "success") {
          return true;
        } else {
          return false;
        }
      } else {
        return false;
      }
    } catch (e) {
      print("Error in _postInsertDetails: $e");
      return false;
    }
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
      barrierDismissible: false,
      builder: (context) => _StockDetailsDialog(
        uniqId: uniqId,
        themeColor: themeColor,
        controller: controller,
        row: row,
      ),
    );
  }

  // Helper Methods
  Widget _buildScanInfoCell(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(value,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color themeColor) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: themeColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Text(title,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: themeColor)),
      ],
    );
  }

  Widget _buildInfoCell(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(value?.toString() ?? 'N/A',
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color themeColor) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: themeColor)),
      ],
    );
  }

  void _exportStockDetails(Map<String, dynamic> data) {
    print('Exporting stock details: ${data['Uniq_Id']}');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Exporting data for ${data['Uniq_Id']}'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      width: 1,
      height: double.infinity,
      color: Colors.grey,
    );
  }

  Widget _buildHeaderCell(String text, double width) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchAndFilterRow(Stock_Mng_View_Controller controller) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              // show close icon only when text is not empty
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear(); // clear text
                        controller.searchQuery = ""; // update search logic
                      },
                    )
                  : null,
              hintText:
                  "Search Stock Manager Data... Like : Stock Mng Id, WHR SuperUser, Location Code, Location Barcode.",
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onChanged: (value) {
              controller.searchQuery = value;

              // refresh UI so suffixIcon updates
              (controller as dynamic).update();
            },
          ),
        ),
        const SizedBox(width: 10),
        IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: () {
            controller.refreshData();
            _searchController.text = ''; // Sync search text
          },
          tooltip: "Refresh",
        ),
        const SizedBox(width: 10),

        // Status indicators
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status 1: Not Started
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 0, 69, 125),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                const Text("Awaiting Initiation",
                    style: TextStyle(fontSize: 11)),
              ],
            ),
            const SizedBox(height: 4),

            // Status 2: 50% Finished
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 205, 123, 0),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                const Text("Partial Completion",
                    style: TextStyle(fontSize: 11)),
              ],
            ),
            const SizedBox(height: 4),

            // Status 3: Fully Finished
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 9, 160, 14),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                const Text("Fully Scaned", style: TextStyle(fontSize: 11)),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _dataQtyCell(
    dynamic totalQty,
    dynamic filledCount,
    dynamic emptyCount,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: RichText(
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              style: const TextStyle(fontSize: 12),
              children: [
                /// Total Item Qty (Green)
                WidgetSpan(
                  child: Tooltip(
                    message: 'Total Item Qty',
                    child: Text(
                      totalQty?.toString() ?? '0',
                      style: const TextStyle(
                        color: Color.fromARGB(255, 23, 111, 26),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                /// Filled Serial Count (Blue)
                WidgetSpan(
                  child: Tooltip(
                    message: 'Scan Completed',
                    child: Text(
                      filledCount?.toString() ?? '0',
                      style: const TextStyle(
                        color: Color.fromARGB(255, 4, 67, 118),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                /// Empty Serial Count (Red)
                WidgetSpan(
                  child: Tooltip(
                    message: 'Pending Scan',
                    child: Text(
                      emptyCount?.toString() ?? '0',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color.fromARGB(255, 171, 17, 6),
                        fontWeight: FontWeight.w600,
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
  }

  Widget _dataCell(String text, String? tooltext, double width) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: tooltext != null && tooltext.isNotEmpty
              ? Tooltip(
                  message: tooltext,
                  child: Text(text,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
                )
              : Text(text,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12)),
        ),
      ),
    );
  }

  Widget _buildPaginationControls(Stock_Mng_View_Controller controller) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, size: 24),
            onPressed: controller.currentPage > 1
                ? () => controller.previousPage()
                : null,
            style: IconButton.styleFrom(
              backgroundColor: controller.currentPage > 1
                  ? const Color.fromARGB(255, 0, 69, 125)
                  : Colors.grey[300],
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Text(
              "Page ${controller.currentPage} / ${controller.totalPages}",
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 16),
          IconButton(
            icon: const Icon(Icons.chevron_right, size: 24),
            onPressed: controller.currentPage < controller.totalPages
                ? () => controller.nextPage()
                : null,
            style: IconButton.styleFrom(
              backgroundColor: controller.currentPage < controller.totalPages
                  ? const Color.fromARGB(255, 0, 69, 125)
                  : Colors.grey[300],
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

// Separate StatefulWidget for the dialog to properly manage state and timers
class _StockDetailsDialog extends StatefulWidget {
  final String uniqId;
  final Color themeColor;
  final Stock_Mng_View_Controller controller;
  final Map<String, dynamic> row;

  const _StockDetailsDialog({
    required this.uniqId,
    required this.themeColor,
    required this.controller,
    required this.row,
  });

  @override
  State<_StockDetailsDialog> createState() => _StockDetailsDialogState();
}

class _StockDetailsDialogState extends State<_StockDetailsDialog> {
  late Future<Map<String, dynamic>?> _stockDetailsFuture;
  late ScrollController _itemTableScrollController;
  late ScrollController _dialogContentScrollController;
  bool _hasScrolledToEnd = false;

  // Store button states for each item
  Map<String, String> _itemButtonStates = {};
  Map<String, Color> _itemButtonColors = {};
  List<dynamic> _itemDetails = []; // Store item details locally

  @override
  void initState() {
    super.initState();
    _itemTableScrollController = ScrollController();
    _dialogContentScrollController = ScrollController();
    _stockDetailsFuture = _fetchStockDetails();
  }

  @override
  void dispose() {
    _itemTableScrollController.dispose();
    _dialogContentScrollController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _fetchStockDetails() async {
    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final url = Uri.parse('$IpAddress/Get_stock_Summery/${widget.uniqId}/');
      print("Fetching stock details from: $url");
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        print("Stock details response: ${jsonData['status']}");
        if (jsonData['data'] != null && jsonData['data'].isNotEmpty) {
          final data = jsonData['data'][0] as Map<String, dynamic>;

          // Store item details
          if (data.containsKey('itemdetails') && data['itemdetails'] is List) {
            _itemDetails = data['itemdetails'];

            // Initialize button states based on item status
            for (var item in _itemDetails) {
              final itemCode = item['Item_Code']?.toString() ?? '';
              final status = item['Status']?.toString() ?? 'Not Started';

              // Determine button label
              if (status == "Not Started") {
                _itemButtonStates[itemCode] = "Scan";
                _itemButtonColors[itemCode] =
                    const Color.fromARGB(255, 0, 69, 125);
              } else if (status == "Inserted Product Code") {
                _itemButtonStates[itemCode] = "Continue";
                _itemButtonColors[itemCode] =
                    const Color.fromARGB(255, 205, 123, 0);
              } else if (status == "Finished Scan") {
                _itemButtonStates[itemCode] = "ReView";
                _itemButtonColors[itemCode] =
                    const Color.fromARGB(255, 9, 160, 14);
              } else {
                _itemButtonStates[itemCode] = "Scan";
                _itemButtonColors[itemCode] =
                    const Color.fromARGB(255, 0, 69, 125);
              }
            }
          }

          return data;
        }
      }
      return null;
    } catch (e) {
      print('Error fetching stock details: $e');
      return null;
    }
  }

  // Refresh the data
  Future<void> _refreshData() async {
    setState(() {
      _stockDetailsFuture = _fetchStockDetails();
      _hasScrolledToEnd =
          false; // Reset scroll flag so we can scroll to end again
    });
  }

  // Method to scroll to end of item table
  void _scrollToEndOfItemTable() {
    if (_itemTableScrollController.hasClients && !_hasScrolledToEnd) {
      // Wait for the table to render
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_itemTableScrollController.hasClients) {
          final maxScroll = _itemTableScrollController.position.maxScrollExtent;
          if (maxScroll > 0) {
            _itemTableScrollController.animateTo(
              maxScroll,
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOut,
            );
            _hasScrolledToEnd = true;
          } else {
            // If no scrollable content, check again after a short delay
            Future.delayed(const Duration(milliseconds: 500), () {
              if (_itemTableScrollController.hasClients) {
                final newMaxScroll =
                    _itemTableScrollController.position.maxScrollExtent;
                if (newMaxScroll > 0 && !_hasScrolledToEnd) {
                  _itemTableScrollController.animateTo(
                    newMaxScroll,
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOut,
                  );
                  _hasScrolledToEnd = true;
                }
              }
            });
          }
        }
      });
    }
  }

  Future<bool> _postInsertDetails(String uniqId, String itemCode,
      String createdBy, BuildContext context) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();
    final url = Uri.parse("$IpAddress/insert-details/");

    final body = {
      "Uniq_Id": uniqId,
      "Item_Code": itemCode,
      "Creation_By": createdBy,
    };
    print("Sending insert request: $body");

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print("Insert response: $data");

        if (data["status"] == "success") {
          // Update button state for this item
          _itemButtonStates[itemCode] = "Continue";
          _itemButtonColors[itemCode] = const Color.fromARGB(255, 205, 123, 0);
          return true;
        } else {
          return false;
        }
      } else {
        return false;
      }
    } catch (e) {
      print("Error in _postInsertDetails: $e");
      return false;
    }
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

  Future<bool> _updateScanStatus(
    String uniqId,
    String itemCode,
    String status,
    List<String> serials,
    BuildContext context,
  ) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final url = Uri.parse("$ipAddress/update-serial-numbers/");

      // Ensure serials are strings
      final serialList = serials.map((e) => e.toString()).toList();

      final body = {
        "uniq_id": uniqId,
        "item_code": itemCode,
        "status": status,
        "serials": serialList,
      };

      print("📤 Sending update body → $body");

      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      print("📥 Response Status: ${response.statusCode}");

      // Check HTTP status
      if (response.statusCode != 200) {
        print("❌ Server returned non-200 status");
        return false;
      }

      // Parse JSON
      final Map<String, dynamic> data = jsonDecode(response.body);

      // Validate success response
      if (data.containsKey("status") && data["status"] == "success") {
        print("✅ Update successful!");

        // Update button state based on final status
        if (status == "Finished Scan") {
          _itemButtonStates[itemCode] = "ReView";
          _itemButtonColors[itemCode] = const Color.fromARGB(255, 9, 160, 14);
        } else if (status == "Inserted Product Code") {
          _itemButtonStates[itemCode] = "Continue";
          _itemButtonColors[itemCode] = const Color.fromARGB(255, 205, 123, 0);
        }

        return true;
      } else {
        print("❌ Update failed: ${data["message"]}");
        return false;
      }
    } catch (e) {
      print("❌ ERROR in _updateScanStatus: $e");
      return false;
    }
  }

  // Global overlay controller to manage overlay state
  OverlayEntry? _processingOverlay;

  void _showProcessingOverlay(BuildContext context, String message) {
    // Remove any existing overlay
    _hideProcessingOverlay();

    final overlay = Overlay.of(context);
    if (overlay == null) return;

    _processingOverlay = OverlayEntry(
      builder: (context) => Positioned.fill(
        child: Material(
          color: Colors.black.withOpacity(0.5),
          child: Center(
            child: _ProcessingOverlayContent(message: message),
          ),
        ),
      ),
    );

    overlay.insert(_processingOverlay!);
  }

  void _updateProcessingOverlay(String newMessage) {
    if (_processingOverlay != null) {
      _processingOverlay?.markNeedsBuild();
    }
  }

  void _hideProcessingOverlay() {
    if (_processingOverlay != null) {
      _processingOverlay?.remove();
      _processingOverlay = null;
    }
  }

  void _scanItem(
    Map<String, dynamic> item,
    BuildContext parentContext,
    Stock_Mng_View_Controller controller,
    String uniqId,
  ) {
    final itemStatus = item['Status']?.toString() ?? "Not Started";
    final itemCode = item['Item_Code']?.toString() ?? '';
    Color themeColor;
    switch (itemStatus) {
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

// Helper method for button color logic
    Color _getButtonColor(String itemStatus, List<String> localSerials) {
      if (itemStatus == 'Finished Scan' || localSerials.isEmpty) {
        return Colors.grey;
      }
      return themeColor;
    }

    // Local lists
    List<String> remoteSerials = []; // serials fetched from server (no delete)
    List<String> localSerials =
        []; // serials that user adds in dialog (deletable)

    final totalQty =
        int.tryParse(item['Total_Item_Qty']?.toString() ?? '0') ?? 0;
    TextEditingController serialController = TextEditingController();
    FocusNode serialFocusNode = FocusNode();
    BuildContext? _scanDialogContext;

    bool limitReached() =>
        (remoteSerials.length + localSerials.length) >= totalQty;

    Timer? _debounce; // debounce timer for input

    // fetch serials from server
    Future<void> _fetchRemoteSerials(String uniqIdVal, String itemCode) async {
      try {
        final IpAddress = await getActive_Location_Mapping_IpAddress();
        final uri = Uri.parse(
          '$IpAddress/get-serial-numbers/?uniq_id=$uniqIdVal&item_code=$itemCode',
        );

        print(
            'urlll $IpAddress/get-serial-numbers/?uniq_id=$uniqIdVal&item_code=$itemCode');

        final resp = await http.get(uri).timeout(const Duration(seconds: 8));

        if (resp.statusCode == 200) {
          final data = json.decode(resp.body);

          if (data != null &&
              data['status'] == 'success' &&
              data['serial_numbers'] is List) {
            // Get values EXACTLY as in server list (including duplicates)
            final fetched = List<String>.from(
                data['serial_numbers'].map((e) => e?.toString() ?? "null"));

            remoteSerials = fetched;

            print("remoteSerials $remoteSerials");
            // Example output → ["null", "null"]
          } else {
            remoteSerials = [];
          }
        } else {
          remoteSerials = [];
        }
      } catch (e) {
        remoteSerials = [];
      }
    }

    showDialog(
      context: parentContext,
      barrierDismissible: false,
      builder: (context) {
        _scanDialogContext = context;
        // Immediately start fetch (but setState is only available inside StatefulBuilder)
        return StatefulBuilder(
          builder: (context, setState) {
            // We want to fetch remote serials once when dialog first builds.
            // Using a microtask ensures it runs after build.
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              if (remoteSerials.isEmpty && localSerials.isEmpty) {
                // show small loading indicator by setting remoteSerials to null? Instead we fetch and set.
                await _fetchRemoteSerials(uniqId, item['Item_Code'].toString());
                // after fetch, update UI
                setState(() {});
              }
            });

            bool addSerialNumber() {
              final serial = serialController.text.trim();
              if (serial.isEmpty) return false;

              if (limitReached()) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        "Limit reached! Cannot scan more than $totalQty items."),
                    backgroundColor: Colors.red,
                  ),
                );
                return false;
              }

              // Prevent duplicates across remote and local lists
              if (remoteSerials.contains(serial) ||
                  localSerials.contains(serial)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Serial number $serial already exists!'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return false;
              }

              // Add to localSerials (deletable)
              setState(() {
                localSerials.add(serial);
                serialController.clear();
              });

              // keep focus
              serialFocusNode.requestFocus();
              return true;
            }

            void handleScanLoop() {
              _openQRScanner(context, (code) {
                if (code != null) {
                  serialController.text = code;
                  // Try to add the serial number
                  if (addSerialNumber()) {
                    // If added successfully, check if we can scan more
                    if (!limitReached()) {
                      // Small delay to ensure dialog close animation finishes smoothly
                      Future.delayed(const Duration(milliseconds: 300), () {
                        if (context.mounted) {
                          handleScanLoop();
                        }
                      });
                    }
                  }
                }
              });
            }

            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              insetPadding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // HEADER
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: themeColor,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.qr_code_scanner,
                                  color: themeColor, size: 28),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Scan Serial Numbers",
                                      style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white)),
                                  const SizedBox(height: 4),
                                  Text("Item: ${item['Item_Code']}",
                                      style: TextStyle(
                                          fontSize: 14,
                                          color:
                                              Colors.white.withOpacity(0.9))),
                                ],
                              ),
                            ),
                            IconButton(
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                              onPressed: () {
                                Navigator.pop(context);
                              },
                            ),
                          ],
                        ),
                      ),

                      // CONTENT
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Item Details Summary
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.grey[50],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: const Color.fromARGB(
                                          255, 238, 238, 238)),
                                ),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.vertical,
                                  child: Column(
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          _buildScanInfoCell(
                                              "Item Code",
                                              item['Item_Code']?.toString() ??
                                                  'N/A'),
                                          _buildScanInfoCell(
                                              "Description",
                                              item['Item_Description']
                                                      ?.toString() ??
                                                  'N/A'),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          _buildScanInfoCell(
                                              "Total Quantity",
                                              item['Total_Item_Qty']
                                                      ?.toString() ??
                                                  '0'),
                                          _buildScanInfoCell("Cubic Meter",
                                              "${item['Total_Cubic_Meter']} m³"),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              // Progress Indicator
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text("Scanning Progress",
                                            style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                color: themeColor)),
                                        const SizedBox(height: 8),
                                        LinearProgressIndicator(
                                          value: totalQty > 0
                                              ? (remoteSerials.length +
                                                      localSerials.length) /
                                                  totalQty
                                              : 0,
                                          backgroundColor: Colors.grey[300],
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  themeColor),
                                          minHeight: 10,
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                                "Scanned: ${remoteSerials.length + localSerials.length} / $totalQty",
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    color: themeColor)),
                                            Text(
                                                "${totalQty > 0 ? (((remoteSerials.length + localSerials.length) / totalQty) * 100).toStringAsFixed(1) : '0'}%",
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    color: themeColor)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // Serial Number Input
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: serialController,
                                      focusNode: serialFocusNode,
                                      onChanged: (value) {
                                        // cancel previous timer
                                        if (_debounce?.isActive ?? false)
                                          _debounce!.cancel();

                                        // short debounce (300ms) to auto-add after scanning/typing
                                        _debounce = Timer(
                                            const Duration(milliseconds: 300),
                                            () {
                                          final v =
                                              serialController.text.trim();
                                          if (v.isNotEmpty && !limitReached()) {
                                            addSerialNumber();
                                          }
                                        });
                                      },
                                      decoration: InputDecoration(
                                        labelText: "Enter Serial Number",
                                        hintText:
                                            "Scan or type serial number...",
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        suffixIcon: IconButton(
                                          icon: Icon(Icons.qr_code_scanner,
                                              color: themeColor),
                                          onPressed: () {
                                            handleScanLoop();
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Tooltip(
                                    message: limitReached()
                                        ? "Limit reached ($totalQty items). Cannot add more."
                                        : "Add Serial Number",
                                    child: ElevatedButton.icon(
                                      onPressed: limitReached()
                                          ? null
                                          : () {
                                              // When user explicitly taps Add
                                              if (_debounce?.isActive ?? false)
                                                _debounce!.cancel();
                                              addSerialNumber();
                                            },
                                      icon: const Icon(Icons.add, size: 20),
                                      label: const Text("Add"),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: limitReached()
                                            ? Colors.grey
                                            : themeColor,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 24, vertical: 16),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // Scanned Serials List (remote first, then local)
                              _buildSectionHeader(
                                  "Scanned Serial Numbers", themeColor),
                              const SizedBox(height: 12),

                              Builder(builder: (context) {
                                final totalCount =
                                    remoteSerials.length + localSerials.length;
                                if (remoteSerials.isEmpty &&
                                    localSerials.isEmpty) {
                                  return Container(
                                    padding: const EdgeInsets.all(32),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[50],
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color: const Color.fromARGB(
                                              255, 238, 238, 238)),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(Icons.list_alt_outlined,
                                            size: 48, color: Colors.grey),
                                        const SizedBox(height: 12),
                                        Text("No serial numbers scanned yet",
                                            style: TextStyle(
                                                fontSize: 16,
                                                color: Colors.grey)),
                                      ],
                                    ),
                                  );
                                }

                                // Show combined lists in a single scroll area
                                final combinedCount = totalCount;
                                return Container(
                                  height: 200,
                                  decoration: BoxDecoration(
                                    border:
                                        Border.all(color: Colors.grey[300]!),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Scrollbar(
                                    child: ListView.builder(
                                      padding: const EdgeInsets.all(8),
                                      itemCount: combinedCount,
                                      itemBuilder: (context, index) {
                                        // first show remoteSerials, then localSerials
                                        if (index < remoteSerials.length) {
                                          final s = remoteSerials[index];
                                          return Card(
                                            margin: const EdgeInsets.symmetric(
                                                vertical: 4),
                                            child: ListTile(
                                              leading: CircleAvatar(
                                                backgroundColor: themeColor,
                                                child: Text('${index + 1}',
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold)),
                                              ),
                                              title: Text(s,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w500)),
                                              subtitle: const Text(
                                                  'From server (readonly)'),
                                              // no delete icon for remote items
                                            ),
                                          );
                                        } else {
                                          final localIndex =
                                              index - remoteSerials.length;
                                          final s = localSerials[localIndex];
                                          return Card(
                                            margin: const EdgeInsets.symmetric(
                                                vertical: 4),
                                            child: ListTile(
                                              leading: CircleAvatar(
                                                backgroundColor: themeColor,
                                                child: Text('${index + 1}',
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold)),
                                              ),
                                              title: Text(s,
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w500)),
                                              trailing: IconButton(
                                                icon: const Icon(Icons.delete,
                                                    color: Colors.red,
                                                    size: 20),
                                                onPressed: () {
                                                  setState(() {
                                                    localSerials
                                                        .removeAt(localIndex);
                                                  });
                                                },
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                );
                              }),

                              const SizedBox(height: 20),

                              // Action Buttons
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        localSerials.clear();
                                      });
                                    },
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 24, vertical: 12),
                                      side:
                                          BorderSide(color: Colors.grey[400]!),
                                    ),
                                    child: const Text("Clear All"),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton(
                                    onPressed: () async {
                                      if (itemStatus != 'Finished Scan') {
                                        final serialsToSend = [...localSerials];
                                        // If no serials to save, just close the dialog
                                        if (serialsToSend.isEmpty) {
                                          Navigator.pop(context);
                                          return;
                                        }
                                        if (serialsToSend.isNotEmpty) {
                                          // Status is based on total remote + local count.
                                          int totalScanned =
                                              remoteSerials.length +
                                                  localSerials.length;

                                          String newStatus =
                                              totalScanned >= totalQty
                                                  ? "Finished Scan"
                                                  : "Inserted Product Code";

                                          // Show processing
                                          _showProcessingOverlay(
                                              context, "Saving data...");

                                          // Send only local serials
                                          final success =
                                              await _updateScanStatus(
                                            uniqId,
                                            item['Item_Code'].toString(),
                                            newStatus,
                                            serialsToSend, // ONLY local serials
                                            parentContext,
                                          );

                                          // Hide overlay
                                          _hideProcessingOverlay();

                                          if (success) {
                                            // Refresh the data from server
                                            await _refreshData();

                                            // Close the scan dialog
                                            Navigator.pop(context);

                                            // Show success message
                                            ScaffoldMessenger.of(parentContext)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                    'Serial numbers saved successfully!'),
                                                backgroundColor: Colors.green,
                                                duration: Duration(seconds: 2),
                                              ),
                                            );

                                            // Scroll to end of table after refresh
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                              _scrollToEndOfItemTable();
                                            });
                                          } else {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                    'Failed to save serial numbers.'),
                                                backgroundColor: Colors.red,
                                              ),
                                            );
                                          }
                                        } else {
                                          Navigator.pop(context);
                                        }
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _getButtonColor(
                                          itemStatus, localSerials),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 24, vertical: 12),
                                    ),
                                    child: Text("Save & Close"),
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
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildScanInfoCell(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(value,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color themeColor) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: themeColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Text(title,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: themeColor)),
      ],
    );
  }

  Widget _buildInfoCell(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(value?.toString() ?? 'N/A',
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color themeColor) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: themeColor)),
      ],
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _stockDetailsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(widget.themeColor)),
                  const SizedBox(height: 20),
                  const Text('Loading Stock Details...',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          );
        }

        if (snapshot.hasError || snapshot.data == null) {
          return AlertDialog(
            title: const Text("Error"),
            content: const Text("Failed to load stock details."),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  widget.controller.markDialogClosed();
                },
                child: const Text("Close"),
              ),
            ],
          );
        }

        final data = snapshot.data!;
        // Use local _itemDetails if available, otherwise use from data
        final displayItemDetails = _itemDetails.isNotEmpty
            ? _itemDetails
            : (data['itemdetails'] as List<dynamic>? ?? []);

        // Get screen width for responsive design
        double screenWidth = MediaQuery.of(context).size.width;
        bool isMobile = screenWidth < 800;

        // Call scroll to end AFTER the widget is built and the table is rendered
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToEndOfItemTable();
        });

        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Container(
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // HEADER
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: widget.themeColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.inventory_2_outlined,
                              color: widget.themeColor, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Stock Management Details",
                                  style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white)),
                              const SizedBox(height: 4),
                              Text("Stock Mng ID: ${data['Uniq_Id']}",
                                  style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.white.withOpacity(0.9))),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () {
                            Navigator.pop(context);
                            widget.controller.markDialogClosed();
                          },
                        ),
                      ],
                    ),
                  ),

                  // CONTENT
                  Expanded(
                    child: Scrollbar(
                      controller: _dialogContentScrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _dialogContentScrollController,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // BASIC INFORMATION
                            _buildSectionHeader(
                                "Basic Information", widget.themeColor),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: const Color.fromARGB(
                                        255, 238, 238, 238)),
                              ),
                              child: isMobile
                                  ? Column(
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Warehouse:",
                                                    data['Warehouse_Name'])),
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Organization:",
                                                    data['Org_Name'])),
                                          ],
                                        ),
                                        const Divider(),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Super User:",
                                                    data[
                                                        'WHR_Super_User_Name'])),
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Super User ID:",
                                                    data['WHR_SuperUserNo'])),
                                          ],
                                        ),
                                        const Divider(),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Location Code:",
                                                    data['Location_Code'])),
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Location Barcode:",
                                                    data['Location_Barcode'])),
                                          ],
                                        ),
                                        const Divider(),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Location Measurement:",
                                                    "${data['Location_Measurement']} m³")),
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: _buildInfoCell(
                                                    "Created Date:",
                                                    _formatDate(data[
                                                        'Creation_Date']))),
                                          ],
                                        ),
                                      ],
                                    )
                                  : Table(
                                      columnWidths: const {
                                        0: FlexColumnWidth(2),
                                        1: FlexColumnWidth(3),
                                        2: FlexColumnWidth(2),
                                        3: FlexColumnWidth(3),
                                      },
                                      children: [
                                        TableRow(
                                          children: [
                                            _buildInfoCell("Warehouse:",
                                                data['Warehouse_Name']),
                                            _buildInfoCell("Organization:",
                                                data['Org_Name']),
                                            _buildInfoCell("Super User:",
                                                data['WHR_Super_User_Name']),
                                            _buildInfoCell("Super User ID:",
                                                data['WHR_SuperUserNo']),
                                          ],
                                        ),
                                        TableRow(
                                          children: [
                                            _buildInfoCell("Location Code:",
                                                data['Location_Code']),
                                            _buildInfoCell("Location Barcode:",
                                                data['Location_Barcode']),
                                            _buildInfoCell(
                                                "Location Measurement:",
                                                "${data['Location_Measurement']} m³"),
                                            _buildInfoCell(
                                                "Created Date:",
                                                _formatDate(
                                                    data['Creation_Date'])),
                                          ],
                                        ),
                                      ],
                                    ),
                            ),

                            const SizedBox(height: 24),

                            // ITEM DETAILS
                            _buildSectionHeader(
                                "Item Details (${displayItemDetails.length} Items)",
                                widget.themeColor),
                            const SizedBox(height: 16),

                            if (displayItemDetails.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(32),
                                decoration: BoxDecoration(
                                  color: Colors.grey[50],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: const Color.fromARGB(
                                          255, 238, 238, 238)),
                                ),
                                child: const Center(
                                  child: Column(
                                    children: [
                                      Icon(Icons.inventory_outlined,
                                          size: 48, color: Colors.grey),
                                      SizedBox(height: 12),
                                      Text("No item details available",
                                          style: TextStyle(
                                              fontSize: 16,
                                              color: Colors.grey)),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: widget.themeColor
                                              .withOpacity(0.5)),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      children: [
                                        Scrollbar(
                                          controller:
                                              _itemTableScrollController,
                                          thumbVisibility: true,
                                          child: SingleChildScrollView(
                                            controller:
                                                _itemTableScrollController,
                                            scrollDirection: Axis.horizontal,
                                            child: DataTable(
                                              columnSpacing: 24,
                                              headingRowColor:
                                                  MaterialStateProperty.all(
                                                      widget.themeColor),
                                              headingRowHeight: 40,
                                              dataRowHeight: 60,
                                              columns: const [
                                                DataColumn(
                                                    label: Text("Item Code",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold))),
                                                DataColumn(
                                                    label: Text("Description",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    numeric: false),
                                                DataColumn(
                                                    label: Text("Quantity",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    numeric: true),
                                                DataColumn(
                                                    label: Text("Cubic Meter",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                    numeric: true),
                                                DataColumn(
                                                    label: Text("Franchise",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold))),
                                                DataColumn(
                                                    label: Text(
                                                        "Class - Subclass",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold))),
                                                DataColumn(
                                                    label: Text("Actions",
                                                        style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold))),
                                              ],
                                              rows: displayItemDetails
                                                  .map<DataRow>((item) {
                                                final itemCode =
                                                    item['Item_Code']
                                                            ?.toString() ??
                                                        '';

                                                // Get button label from our state map
                                                final buttonLabel =
                                                    _itemButtonStates[
                                                            itemCode] ??
                                                        "Scan";
                                                final buttonColor =
                                                    _itemButtonColors[
                                                            itemCode] ??
                                                        const Color.fromARGB(
                                                            255, 0, 69, 125);

                                                return DataRow(
                                                  cells: [
                                                    DataCell(
                                                      Tooltip(
                                                        message: item[
                                                                    'Item_Code']
                                                                ?.toString() ??
                                                            '',
                                                        child: Text(
                                                            item['Item_Code']
                                                                    ?.toString() ??
                                                                '',
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis),
                                                      ),
                                                    ),
                                                    DataCell(
                                                      SizedBox(
                                                        width: 200,
                                                        child: Text(
                                                            item['Item_Description']
                                                                    ?.toString() ??
                                                                '',
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            maxLines: 2),
                                                      ),
                                                    ),
                                                    DataCell(
                                                      Align(
                                                        alignment: Alignment
                                                            .centerRight,
                                                        child: Text(
                                                            item['Total_Item_Qty']
                                                                    ?.toString() ??
                                                                '0',
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600)),
                                                      ),
                                                    ),
                                                    DataCell(
                                                      Align(
                                                        alignment: Alignment
                                                            .centerRight,
                                                        child: Text(
                                                            '${item['Total_Cubic_Meter']} m³',
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600)),
                                                      ),
                                                    ),
                                                    DataCell(Text(
                                                        item['Franchise']
                                                                ?.toString() ??
                                                            '')),
                                                    DataCell(Text(
                                                        '${item['Class_Name']} - ${item['Sub_Class']}')),
                                                    DataCell(
                                                      ElevatedButton.icon(
                                                        onPressed: () async {
                                                          print(
                                                              "Scan button pressed for item: ${item['Item_Code']}");

                                                          _showProcessingOverlay(
                                                              context,
                                                              "Preparing Scan...");

                                                          try {
                                                            final currentStatus =
                                                                item['Status']
                                                                        ?.toString() ??
                                                                    "Not Started";

                                                            // CASE 1: First time scanning → INSERT FIRST
                                                            if (currentStatus ==
                                                                "Not Started") {
                                                              _updateProcessingOverlay(
                                                                  "Inserting product details...");

                                                              final success =
                                                                  await _postInsertDetails(
                                                                data['Uniq_Id'],
                                                                item[
                                                                    'Item_Code'],
                                                                widget
                                                                    .controller
                                                                    .saveloginname!,
                                                                context,
                                                              );

                                                              if (!success) {
                                                                ScaffoldMessenger.of(
                                                                        context)
                                                                    .showSnackBar(
                                                                  const SnackBar(
                                                                    content: Text(
                                                                        "Failed to insert product details"),
                                                                    backgroundColor:
                                                                        Colors
                                                                            .red,
                                                                    duration: Duration(
                                                                        seconds:
                                                                            3),
                                                                  ),
                                                                );
                                                                return;
                                                              }

                                                              // SUCCESS MESSAGE
                                                              ScaffoldMessenger
                                                                      .of(context)
                                                                  .showSnackBar(
                                                                SnackBar(
                                                                  content: Text(
                                                                      "Product ${item['Item_Code']} inserted successfully"),
                                                                  backgroundColor:
                                                                      Colors
                                                                          .green,
                                                                  duration:
                                                                      const Duration(
                                                                          seconds:
                                                                              2),
                                                                ),
                                                              );

                                                              // Refresh the data
                                                              await _refreshData();

                                                              // Now open scan dialog
                                                              _scanItem(
                                                                {
                                                                  ...item,
                                                                  "Status":
                                                                      "Inserted Product Code"
                                                                },
                                                                context,
                                                                widget
                                                                    .controller,
                                                                data['Uniq_Id'],
                                                              );

                                                              return;
                                                            }

                                                            // CASE 2: Already inserted or finished - open scan dialog
                                                            _scanItem(
                                                              item,
                                                              context,
                                                              widget.controller,
                                                              data['Uniq_Id'],
                                                            );
                                                          } catch (e, st) {
                                                            _hideProcessingOverlay();
                                                            print(
                                                                "Error in scan button: $e\n$st");

                                                            ScaffoldMessenger
                                                                    .of(context)
                                                                .showSnackBar(
                                                              SnackBar(
                                                                content: Text(
                                                                    "Error: $e"),
                                                                backgroundColor:
                                                                    Colors.red,
                                                                duration:
                                                                    const Duration(
                                                                        seconds:
                                                                            3),
                                                              ),
                                                            );
                                                          } finally {
                                                            _hideProcessingOverlay();
                                                          }
                                                        },
                                                        icon: Icon(
                                                            Icons
                                                                .qr_code_scanner,
                                                            size: 16,
                                                            color:
                                                                Colors.white),
                                                        label: Text(
                                                          buttonLabel,
                                                          style: TextStyle(
                                                              color:
                                                                  Colors.white),
                                                        ),
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              buttonColor,
                                                          foregroundColor:
                                                              Colors.white,
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      12,
                                                                  vertical: 6),
                                                          shape: RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          6)),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              }).toList(),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                            const SizedBox(height: 24),

                            // SUMMARY
                            _buildSectionHeader("Summary", widget.themeColor),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: widget.themeColor.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: widget.themeColor.withOpacity(0.2)),
                              ),
                              child: isMobile
                                  ? Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: _buildSummaryItem(
                                                  "Total Items",
                                                  data['Total_Item_Count']
                                                          ?.toString() ??
                                                      '0',
                                                  widget.themeColor),
                                            ),
                                            Expanded(
                                              child: _buildSummaryItem(
                                                  "Total Quantity",
                                                  data['Total_Item_Qty']
                                                          ?.toString() ??
                                                      '0',
                                                  widget.themeColor),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: _buildSummaryItem(
                                                  "Total Cubic Meter",
                                                  "${data['Total_Cubic_Meter']} m³",
                                                  widget.themeColor),
                                            ),
                                            Expanded(
                                              child: _buildSummaryItem(
                                                "Location Usage",
                                                "${((int.tryParse(data['Total_Cubic_Meter']?.toString() ?? '0') ?? 0) / (int.tryParse(data['Location_Measurement']?.toString() ?? '1') ?? 1) * 100).toStringAsFixed(1)}%",
                                                widget.themeColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _buildSummaryItem(
                                            "Total Items",
                                            data['Total_Item_Count']
                                                    ?.toString() ??
                                                '0',
                                            widget.themeColor),
                                        _buildSummaryItem(
                                            "Total Quantity",
                                            data['Total_Item_Qty']
                                                    ?.toString() ??
                                                '0',
                                            widget.themeColor),
                                        _buildSummaryItem(
                                            "Total Cubic Meter",
                                            "${data['Total_Cubic_Meter']} m³",
                                            widget.themeColor),
                                        _buildSummaryItem(
                                          "Location Usage",
                                          "${((int.tryParse(data['Total_Cubic_Meter']?.toString() ?? '0') ?? 0) / (int.tryParse(data['Location_Measurement']?.toString() ?? '1') ?? 1) * 100).toStringAsFixed(1)}%",
                                          widget.themeColor,
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // FOOTER
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                      border: Border(top: BorderSide(color: Colors.grey[300]!)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            widget.controller.markDialogClosed();
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                            side: BorderSide(color: Colors.grey[400]!),
                          ),
                          child: const Text("Close"),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () {
                            Map<String, dynamic> dummyData = {
                              "stock_Mng_id": data['Uniq_Id'],
                              "date": _formatDate(data['Creation_Date']),
                              "locationcode": data['Location_Code'],
                              "locationbarcode": data['Location_Barcode'],
                              "whr_superuse_name": data['WHR_Super_User_Name'],
                              "warehousename": data['Warehouse_Name'],
                              "remarks": data['Remarks'] ?? "",
                              "itemtotalqty": data['Total_Item_Qty'],
                              "reprint": "Reprint Receipt",
                              // 🔥 Correct: Build item list from itemdetails list
                              "items": (data['itemdetails'] as List<dynamic>)
                                  .map((item) {
                                return {
                                  "item_code": item['Item_Code'],
                                  "item_details": item['Item_Description'],
                                  "qty": item['Total_Item_Qty'],
                                };
                              }).toList(),
                            };

                            printReport(dummyData);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: widget.themeColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 12),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.print, size: 18),
                              SizedBox(width: 8),
                              Text("Print Report"),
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
        );
      },
    );
  }
}

class _ProcessingOverlayContent extends StatelessWidget {
  final String message;

  const _ProcessingOverlayContent({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.3,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Animated loading spinner
          Container(
            width: 60,
            height: 60,
            margin: const EdgeInsets.only(bottom: 20),
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Theme.of(context).primaryColor,
                  ),
                  strokeWidth: 4,
                ),
                Icon(
                  Icons.qr_code_scanner,
                  color: Theme.of(context).primaryColor,
                  size: 28,
                ),
              ],
            ),
          ),

          // Processing message
          Text(
            message,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 8),

          // Subtitle
          const Text(
            "Please wait...",
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          // Progress indicator with dots animation - Updated to use local context
          _buildAnimatedDots(context), // Pass context from build method
        ],
      ),
    );
  }

  Widget _buildAnimatedDots(BuildContext context) {
    return SizedBox(
      height: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(3, (index) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.6),
              shape: BoxShape.circle,
            ),
          );
        }),
      ),
    );
  }
}

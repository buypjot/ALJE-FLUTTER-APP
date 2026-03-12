import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'Loadin_Intruck_controller.dart';
import 'package:aljeflutterapp/components/ProfessionalLoadingDialog.dart';

class Loadman_Scan_Skip_View {
  static Widget buildCardView(BuildContext context,
      LiveStagingController controller, Function togglePage) {
    print("controller.isLoadingData ${controller.isLoadingData}");

    // Use ListenableBuilder to automatically rebuild when controller changes
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        if (controller.isLoadingData) {
          return Container(
            height: 200, // Adjust height as needed
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Modern shimmer animation with gradient
                SizedBox(
                  width: 30,
                  height: 30,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        strokeWidth: 4,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).primaryColor.withOpacity(0.3),
                        ),
                      ),
                      CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).primaryColor,
                        ),
                        value:
                            null, // This creates the indeterminate spinning effect
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Optional loading text with fade animation
                AnimatedOpacity(
                  opacity: 1.0,
                  duration: const Duration(milliseconds: 500),
                  child: Text(
                    'Loading Staging data...',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Optional subtle progress indicator
                SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(
                    backgroundColor: Colors.grey[200],
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Theme.of(context).primaryColor,
                    ),
                    minHeight: 2,
                  ),
                ),
              ],
            ),
          );
        }

        final visibleData =
            controller.Loadman_Scan_Skip_filteredData.where((data) {
          final scanned =
              int.tryParse(data['scannedqty']?.toString() ?? '0') ?? 0;
          final previous =
              int.tryParse(data['previous_truck_qty']?.toString() ?? '0') ?? 0;
          return scanned != previous;
        }).toList();

        if (visibleData.isEmpty) {
          return Container(
            height: 100,
            child: const Center(
              child: Text(
                "No data available in live stage",
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ),
          );
        }

        return SingleChildScrollView(
          child: Column(
            children: visibleData.asMap().entries.map((entry) {
              int index = entry.key;
              var data = entry.value;

              var scannedqty = data['scannedqty'];
              var previous_truck_qty = data['previous_truck_qty'];
              var totalscannedqty = (data['scannedqty'] ?? 0) is num
                  ? (data['scannedqty'] ?? 0)
                  : num.tryParse(data['scannedqty']?.toString() ?? '0') ?? 0;
              var totalprevious_truck_qty =
                  (data['previous_truck_qty'] ?? 0) is num
                      ? (data['previous_truck_qty'] ?? 0)
                      : num.tryParse(
                              data['previous_truck_qty']?.toString() ?? '0') ??
                          0;

              final total_scan_count = data['total_scan_count'];
              var balanceqty = totalscannedqty - totalprevious_truck_qty;

              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                elevation: 4,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.receipt_long, color: Colors.blue),
                          SizedBox(width: 8),
                          Text("Request No: ${data['reqno']}",
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.confirmation_number,
                              color: Colors.deepPurple),
                          SizedBox(width: 8),
                          Text("Pick ID: ${data['pickid']}"),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.person, color: Colors.green),
                          SizedBox(width: 8),
                          Expanded(
                              child: Text("Customer Name: ${data['cusname']}")),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.location_on, color: Colors.redAccent),
                          SizedBox(width: 8),
                          Expanded(
                              child: Text("Customer Site: ${data['cussite']}")),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.inventory, color: Colors.orange),
                          SizedBox(width: 8),
                          RichText(
                            text: TextSpan(
                              style: TextStyle(
                                  color: Colors.black,
                                  fontFamily: 'Roboto',
                                  fontSize: 16),
                              children: [
                                TextSpan(text: "Scanned Qty: "),
                                TextSpan(
                                    text: "$total_scan_count",
                                    style: TextStyle(color: Colors.green)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_getButtonLabel(data['status']),
                              style: TextStyle(
                                  fontSize: 13,
                                  color: _getButtonColor(data['status']))),
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              color: _getButtonColor(data['status']),
                              onPressed: () async {
                                await togglePage(
                                  data['reqno'].toString(),
                                  data['pickid'].toString(),
                                  data['cusno'].toString(),
                                  data['cusname'].toString(),
                                  data['cussite'].toString(),
                                  "$balanceqty",
                                );
                              },
                              icon: Icon(Icons.qr_code_scanner,
                                  color: Colors.white),
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                backgroundColor:
                                    _getButtonColor(data['status']),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  static Widget buildTable(
      BuildContext context,
      LiveStagingController controller,
      ScrollController horizontalScrollController,
      Function togglePage,
      {Color? themeColor,
      Color? headerColor}) {
    // Use ListenableBuilder for table view too
    return ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        final isDesktop = Responsive.isDesktop(context);
        final screenWidth = MediaQuery.of(context).size.width;

        final tableWidth = isDesktop ? screenWidth * 0.8 : screenWidth;
        final columnWidths = {
          0: isDesktop ? screenWidth * 0.04 : 70.0,
          1: isDesktop ? screenWidth * 0.07 : 100.0,
          2: isDesktop ? screenWidth * 0.07 : 100.0,
          3: isDesktop ? screenWidth * 0.07 : 100.0,
          4: isDesktop ? screenWidth * 0.25 : 200.0,
          5: isDesktop ? screenWidth * 0.07 : 100.0,
          6: isDesktop ? screenWidth * 0.12 : 100.0,
          7: isDesktop ? screenWidth * 0.1 : 100.0,
        };

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey[400]!, width: 1.0),
          ),
          width: tableWidth,
          child: Stack(
            children: [
              ScrollbarTheme(
                data: ScrollbarThemeData(
                  thumbColor: MaterialStateProperty.all(Colors.grey[600]),
                  thumbVisibility: MaterialStateProperty.all(true),
                  thickness: MaterialStateProperty.all(8),
                  radius: const Radius.circular(10),
                ),
                child: Scrollbar(
                  controller: horizontalScrollController,
                  child: SingleChildScrollView(
                    controller: horizontalScrollController,
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: tableWidth),
                      child: Column(
                        children: [
                          _buildTableHeader(
                              columnWidths, isDesktop, themeColor, headerColor),
                          if (controller.isLoadingData)
                            Container(
                              height: 200, // Adjust height as needed
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Modern shimmer animation with gradient
                                  SizedBox(
                                    width: 30,
                                    height: 30,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        CircularProgressIndicator(
                                          strokeWidth: 4,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            Theme.of(context)
                                                .primaryColor
                                                .withOpacity(0.3),
                                          ),
                                        ),
                                        CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            Theme.of(context).primaryColor,
                                          ),
                                          value:
                                              null, // This creates the indeterminate spinning effect
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // Optional loading text with fade animation
                                  AnimatedOpacity(
                                    opacity: 1.0,
                                    duration: const Duration(milliseconds: 500),
                                    child: Text(
                                      'Loading Staging data...',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  // Optional subtle progress indicator
                                  SizedBox(
                                    width: 120,
                                    child: LinearProgressIndicator(
                                      backgroundColor: Colors.grey[200],
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Theme.of(context).primaryColor,
                                      ),
                                      minHeight: 2,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (controller
                              .Loadman_Scan_Skip_filteredData.isNotEmpty)
                            _buildTableBody(context, columnWidths, isDesktop,
                                controller, togglePage)
                          else
                            Container(
                                height: 100,
                                child: Center(
                                    child: Text(
                                        "No data available in live stage"))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (isDesktop) _buildScrollArrows(horizontalScrollController),
            ],
          ),
        );
      },
    );
  }

  static Widget _buildTableHeader(Map<int, double> columnWidths, bool isDesktop,
      Color? themeColor, Color? headerColor) {
    final headers = [
      {"icon": Icons.format_list_numbered, "text": "Sno"},
      {"icon": Icons.receipt_long, "text": "Req No"},
      {"icon": Icons.qr_code, "text": "Pick Id"},
      {"icon": Icons.account_circle, "text": "Cus No"},
      {"icon": Icons.person, "text": "Cus Name"},
      {"icon": Icons.person, "text": "Cus Site"},
      {"icon": Icons.info_outline, "text": "Scanned Qty"},
      {"icon": Icons.edit, "text": "Action"},
    ];

    return Container(
      padding: const EdgeInsets.only(bottom: 5.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: headers.asMap().entries.map((entry) {
          final index = entry.key;
          final header = entry.value;
          return Container(
            height: isDesktop ? 25 : 30,
            width: columnWidths[index],
            decoration: BoxDecoration(
              color: headerColor ?? Colors.blue[50],
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Icon(header["icon"] as IconData,
                        size: 15, color: themeColor ?? Colors.blue),
                    const SizedBox(width: 5),
                    Text(
                      header["text"] as String,
                      style: TextStyle(
                        fontSize: isDesktop ? 12 : 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  static Widget _buildTableBody(
      BuildContext context,
      Map<int, double> columnWidths,
      bool isDesktop,
      LiveStagingController controller,
      Function togglePage) {
    return Expanded(
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: Column(
          children: controller.Loadman_Scan_Skip_filteredData.map((data) =>
              _buildTableRow(
                  context,
                  data,
                  columnWidths,
                  isDesktop,
                  controller.Loadman_Scan_Skip_filteredData.indexOf(data),
                  togglePage,
                  controller)).toList(),
        ),
      ),
    );
  }

  static Widget _buildTableRow(
      BuildContext context,
      Map<String, dynamic> data,
      Map<int, double> columnWidths,
      bool isDesktop,
      int index,
      Function togglePage,
      LiveStagingController controller) {
    final scannedqty = int.tryParse(data['scannedqty'].toString()) ?? 0;
    final previousTruckQty =
        int.tryParse(data['previous_truck_qty'].toString()) ?? 0;

    if (scannedqty == previousTruckQty) {
      return SizedBox.shrink();
    }

    final balanceqty = scannedqty - previousTruckQty;
    final status = data['status'];
    final isEvenRow = index % 2 == 0;
    final rowColor = isEvenRow
        ? Color.fromARGB(224, 255, 255, 255)
        : Color.fromARGB(223, 239, 239, 239);

    final total_scan_count = data['total_scan_count'];
    return GestureDetector(
      onTap: () {},
      child: Container(
        color: rowColor,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildTableCell(columnWidths[0]!,
                Text((index + 1).toString(), style: TextStyle(fontSize: 12))),
            _buildTableCell(columnWidths[1]!,
                Text(data['reqno'].toString(), style: TextStyle(fontSize: 12))),
            _buildTableCell(
                columnWidths[2]!,
                Text(data['pickid'].toString(),
                    style: TextStyle(fontSize: 12))),
            _buildTableCell(columnWidths[3]!,
                Text(data['cusno'].toString(), style: TextStyle(fontSize: 12))),
            _buildTableCell(
                columnWidths[4]!,
                Tooltip(
                  message: data['cusname'].toString(),
                  child: Text(data['cusname'].toString(),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12)),
                )),
            _buildTableCell(
                columnWidths[5]!,
                Text(data['cussite'].toString(),
                    style: TextStyle(fontSize: 12))),
            _buildTableCell(
                columnWidths[6]!, _buildQuantityTableRow(data, isDesktop)),

            // _buildTableCell(
            //   columnWidths[6]!,
            //   Row(
            //     mainAxisAlignment: MainAxisAlignment.start,
            //     children: [
            //       Text(
            //         "$total_scan_count",
            //         style: TextStyle(
            //           color: Color.fromARGB(255, 154, 52, 52),
            //           fontSize: isDesktop ? 14 : 12,
            //         ),
            //       ),
            //     ],
            //   ),
            // ),
            _buildTableCell(
                columnWidths[7]!,
                _buildActionButton(
                  context,
                  data,
                  balanceqty,
                  status,
                  isDesktop,
                  togglePage,
                  controller,
                )),
          ],
        ),
      ),
    );
  }

  static Widget _buildTableCell(double width, Widget child) {
    return Container(
      height: 30,
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      decoration: BoxDecoration(
          border: Border.all(color: Color.fromARGB(255, 226, 225, 225))),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
            scrollDirection: Axis.horizontal, child: child),
      ),
    );
  }

  static Widget _buildQuantityTableRow(
      Map<String, dynamic> data, bool isDesktop) {
    final scannedqty = int.tryParse(data['scannedqty'].toString()) ?? 0;
    final previousTruckQty =
        int.tryParse(data['previous_truck_qty'].toString()) ?? 0;
    final loadscanqty = int.tryParse(data['loadscanqty'].toString()) ?? 0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        Tooltip(
            message: 'Scanned Qty',
            child: Text("$scannedqty",
                style: TextStyle(
                    color: Color.fromARGB(255, 65, 147, 72),
                    fontSize: isDesktop ? 14 : 12))),
        SizedBox(width: 10),
        Text("-", style: TextStyle(fontSize: isDesktop ? 14 : 12)),
        SizedBox(width: 10),
        Tooltip(
            message: 'Already Trucked Qty',
            child: Text("$previousTruckQty",
                style: TextStyle(
                    color: Color.fromARGB(255, 65, 147, 72),
                    fontSize: isDesktop ? 14 : 12))),
        SizedBox(width: 10),
        Text("-", style: TextStyle(fontSize: isDesktop ? 14 : 12)),
        SizedBox(width: 10),
        Tooltip(
            message: 'Load Scan Qty',
            child: Text("$loadscanqty",
                style: TextStyle(
                    color: Color.fromARGB(255, 154, 52, 52),
                    fontSize: isDesktop ? 14 : 12))),
      ],
    );
  }

  static Widget _buildActionButton(
    BuildContext context,
    Map<String, dynamic> data,
    int balanceqty,
    String status,
    bool isDesktop,
    Function togglePage,
    LiveStagingController controller,
  ) {
    return ElevatedButton(
      onPressed: () async {
        await _handleSkipAction(context, data, balanceqty, status, isDesktop,
            togglePage, controller);
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: _getButtonColor(status),
        minimumSize: Size(isDesktop ? 45.0 : 35.0, 31.0),
        padding: EdgeInsets.symmetric(horizontal: isDesktop ? 12 : 8),
      ),
      child: isDesktop
          ? Text(_getButtonLabel(status), style: commonWhiteStyle)
          : Icon(Icons.qr_code_scanner, size: 15),
    );
  }

  static Future<void> _handleSkipAction(
    BuildContext context,
    Map<String, dynamic> data,
    int balanceqty,
    String status,
    bool isDesktop,
    Function togglePage,
    LiveStagingController controller,
  ) async {
    // 1. Show Loading Dialog
    ProfessionalLoadingDialog.show(context,
        message: "Getting confirm datas...");

    final reqId = data['reqno'];
    final pickId = data['pickid'];
    List<dynamic> items = [];

    try {
      // 2. Execute POST: showButtonTruckDetails
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String salesloginno =
          prefs.getString('salesloginno') ?? 'Unknown Salesman';
      final ipAddress = await getActiveIpAddress();
      final postUrl = Uri.parse("$ipAddress/Show_button_truck_details/");
      String dispatch_id = '0';

      final postResponse = await http.post(
        postUrl,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "dispatch_id": dispatch_id,
          "reqid": reqId,
          "pickid": pickId,
          "loadman_no": salesloginno,
          "loadman_name": saveloginname,
        }),
      );

      if (postResponse.statusCode == 201) {
        print("✅ Success: ${jsonDecode(postResponse.body)['message']}");
      } else {
        print("❌ Error Post: ${postResponse.statusCode}");
        // We continue even if POST fails? Original code seemed to just log and continue to fetch.
        // User said: "after posting this function... then after getting... this then only that confirm show"
        // Implicitly implies sequence. We'll continue to GET.
      }

      // 3. Execute GET: _fetchScanDetails
      final getUrl = Uri.parse(
          "$ipAddress/get_save_truck_scan_details_by_req_pick/?reqid=$reqId&pickid=$pickId");

      final getResponse = await http.get(getUrl);

      if (getResponse.statusCode == 200) {
        items = jsonDecode(getResponse.body);
      } else {
        throw Exception("Failed to load details: ${getResponse.statusCode}");
      }

      // 4. Close Loading Dialog
      Navigator.of(context, rootNavigator: true).pop();

      // 5. Open Confirmation Dialog if we have data (or even if empty, but successful)
      if (items.isNotEmpty) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return LoadmanSkipConfirmationDialog(
              data: data,
              balanceQty: balanceqty,
              togglePage: togglePage,
              items: items,
              controller: controller,
            );
          },
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No data found for this request.")),
        );
      }
    } catch (e) {
      // Close Loading Dialog if open
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  }

  static Widget _buildScrollArrows(ScrollController controller) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(Icons.arrow_left_outlined,
                color: Colors.blueAccent, size: 30),
            onPressed: () {
              controller.animateTo(
                controller.offset - 100,
                duration: Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.arrow_right_outlined,
                color: Colors.blueAccent, size: 30),
            onPressed: () {
              controller.animateTo(
                controller.offset + 100,
                duration: Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
          ),
        ],
      ),
    );
  }

  static String _getButtonLabel(String status) {
    if (status == "Completed") {
      return "Scan Completed";
    } else if (status == "Processing") {
      return "Processing";
    } else {
      return "Load to Truck";
    }
  }

  static Color _getButtonColor(String status) {
    if (status == "Completed") {
      return Colors.green;
    } else if (status == "Processing") {
      return Colors.purple;
    } else {
      return buttonColor;
    }
  }
}

class LoadmanSkipConfirmationDialog extends StatefulWidget {
  final Map<String, dynamic> data;
  final int balanceQty;
  final Function togglePage;
  final List<dynamic> items;
  final LiveStagingController controller;

  const LoadmanSkipConfirmationDialog({
    Key? key,
    required this.data,
    required this.balanceQty,
    required this.togglePage,
    required this.items,
    required this.controller,
  }) : super(key: key);

  @override
  _LoadmanSkipConfirmationDialogState createState() =>
      _LoadmanSkipConfirmationDialogState();
}

class _LoadmanSkipConfirmationDialogState
    extends State<LoadmanSkipConfirmationDialog> {
  Map<int, TextEditingController> _controllers = {};

  // Controllers for scrolling
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _headerHorizontalController = ScrollController();
  final ScrollController _bodyHorizontalController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Initialize controllers from widget.items
    for (int i = 0; i < widget.items.length; i++) {
      _controllers[i] = TextEditingController(
          text: widget.items[i]['item_count']?.toString() ?? '0');
    }

    // Sync horizontal scrolling between header and body
    _headerHorizontalController.addListener(() {
      if (_bodyHorizontalController.hasClients &&
          _headerHorizontalController.offset !=
              _bodyHorizontalController.offset) {
        _bodyHorizontalController.jumpTo(_headerHorizontalController.offset);
      }
    });
    _bodyHorizontalController.addListener(() {
      if (_headerHorizontalController.hasClients &&
          _bodyHorizontalController.offset !=
              _headerHorizontalController.offset) {
        _headerHorizontalController.jumpTo(_bodyHorizontalController.offset);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(
          horizontal: Responsive.isDesktop(context) ? 50 : 16, vertical: 24),
      child: Container(
        width: Responsive.isDesktop(context) ? 1100 : double.maxFinite,
        height: 700,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            Expanded(child: _buildContent()),
            const SizedBox(height: 20),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.deepPurple.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.list_alt, size: 28, color: Colors.deepPurple[800]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confirm Loadman Skip',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Review item details and update confirmation quantities if necessary.',
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (widget.items.isEmpty) {
      return Center(
          child: Text("No items found.", style: TextStyle(color: Colors.grey)));
    }

    return Responsive.isDesktop(context)
        ? _buildDesktopTable()
        : _buildMobileListView();
  }

  Widget _buildDesktopTable() {
    // Define column widths
    final Map<int, double> colWidths = {
      0: 60, // No
      1: 120, // Req No
      2: 120, // Pick ID
      3: 120, // Invoice No
      4: 150, // Item Code
      5: 250, // Details
      6: 80, // Count
      7: 120, // Confirm Qty
    };

    // Calculate total width
    double totalWidth = 0;
    colWidths.forEach((k, v) => totalWidth += v);

    // Ensure minimum width to prevent constraints errors
    final double tableWidth = totalWidth < 900 ? 900 : totalWidth;

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          // Sticky Header
          Container(
            height: 50,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              controller: _headerHorizontalController,
              child: Container(
                width: tableWidth,
                // padding: EdgeInsets.symmetric(horizontal: 16), // REMOVED to fix overflow
                child: Row(
                  children: [
                    _buildHeaderCell("No", colWidths[0]!),
                    _buildHeaderCell("Req No", colWidths[1]!),
                    _buildHeaderCell("Pick ID", colWidths[2]!),
                    _buildHeaderCell("Invoice No", colWidths[3]!),
                    _buildHeaderCell("Item Code", colWidths[4]!),
                    _buildHeaderCell("Item Details", colWidths[5]!),
                    _buildHeaderCell("Count", colWidths[6]!, alignRight: true),
                    _buildHeaderCell("Confirm Qty", colWidths[7]!,
                        alignRight: true),
                  ],
                ),
              ),
            ),
          ),
          // Scrollable Body
          Expanded(
            child: Scrollbar(
              controller: _verticalScrollController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _verticalScrollController,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  controller: _bodyHorizontalController,
                  child: Container(
                    width: tableWidth,
                    // padding: EdgeInsets.symmetric(horizontal: 16), // REMOVED to fix overflow
                    child: Column(
                      children: widget.items.asMap().entries.map((entry) {
                        int index = entry.key;
                        Map<String, dynamic> item = entry.value;
                        return _buildDesktopRow(index, item, colWidths);
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCell(String text, double width,
      {bool alignRight = false}) {
    return Container(
      width: width,
      padding: EdgeInsets.symmetric(horizontal: 8),
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: Colors.grey[700],
        ),
      ),
    );
  }

  Widget _buildDesktopRow(
      int index, Map<String, dynamic> item, Map<int, double> colWidths) {
    int itemCount = item['item_count'] is int
        ? item['item_count']
        : int.tryParse(item['item_count'].toString()) ?? 0;

    bool isEven = index % 2 == 0;

    return Container(
      height: 55, // Fixed height for consistency
      decoration: BoxDecoration(
        color: isEven ? Colors.white : Colors.deepPurple.withOpacity(0.02),
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Row(
        children: [
          _buildTextCell((index + 1).toString(), colWidths[0]!),
          _buildTextCell(item['req_no']?.toString() ?? '', colWidths[1]!),
          _buildTextCell(item['pick_id']?.toString() ?? '', colWidths[2]!),
          _buildTextCell(item['invoice_no']?.toString() ?? '', colWidths[3]!),
          _buildTextCell(item['Item_code']?.toString() ?? '', colWidths[4]!,
              isBold: true),
          _buildTextCell(
              item['Item_detailas']?.toString() ?? '', colWidths[5]!),
          _buildTextCell(itemCount.toString(), colWidths[6]!,
              alignRight: true, isBold: true),
          // Input Field Cell
          Container(
            width: colWidths[7]!,
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            alignment: Alignment.centerRight,
            child: TextFormField(
              controller: _controllers[index],
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: BorderSide(color: Colors.grey[300]!)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: BorderSide(color: Colors.grey[300]!)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: BorderSide(color: Colors.deepPurple, width: 2)),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
              ),
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (value) {
                int? qty = int.tryParse(value ?? '');
                if (qty == null) return '!';
                if (qty > itemCount) return 'Max $itemCount';
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextCell(String text, double width,
      {bool alignRight = false, bool isBold = false}) {
    return Container(
      width: width,
      padding: EdgeInsets.symmetric(horizontal: 8),
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Tooltip(
        message: text,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: Colors.black87,
            fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildMobileListView() {
    return ListView.builder(
      itemCount: widget.items.length,
      padding: EdgeInsets.only(bottom: 20),
      itemBuilder: (context, index) {
        var item = widget.items[index];
        int itemCount = item['item_count'] is int
            ? item['item_count']
            : int.tryParse(item['item_count'].toString()) ?? 0;

        return Container(
          margin: EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 5,
                  offset: Offset(0, 2),
                )
              ]),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        "${item['Item_code']}",
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepPurple[800]),
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                          color: Colors.deepPurple.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4)),
                      child: Text("Count: $itemCount",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple[900])),
                    )
                  ],
                ),
                SizedBox(height: 8),
                Text(item['Item_detailas'] ?? '',
                    style: TextStyle(
                        color: Colors.grey[700], fontSize: 13, height: 1.4)),
                SizedBox(height: 12),
                Divider(height: 1),
                SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoRow("Req No", "${item['req_no']}"),
                          SizedBox(height: 4),
                          _buildInfoRow("Pick ID", "${item['pick_id']}"),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text("Confirm Qty",
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[600])),
                        SizedBox(height: 4),
                        Container(
                          width: 100,
                          child: TextFormField(
                            controller: _controllers[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 12),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                isDense: true,
                                fillColor: Colors.grey[50],
                                filled: true,
                                hintText: 'Qty'),
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            validator: (value) {
                              int? qty = int.tryParse(value ?? '');
                              if (qty == null) return 'Invalid';
                              if (qty > itemCount) return 'Max $itemCount';
                              return null;
                            },
                          ),
                        )
                      ],
                    )
                  ],
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return RichText(
        text: TextSpan(
            style: TextStyle(fontSize: 13, color: Colors.black87),
            children: [
          TextSpan(text: "$label: ", style: TextStyle(color: Colors.grey[600])),
          TextSpan(text: value, style: TextStyle(fontWeight: FontWeight.w500)),
        ]));
  }

  Widget _buildActions() {
    return Column(
      children: [
        Divider(height: 1),
        SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              onPressed: () {
                widget.controller.fetch_Loadman_Scan_Skip_Report();

                widget.controller.fetchlivestagingreports();
                Navigator.of(context).pop();
              },
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                side: BorderSide(color: Colors.grey[300]!),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: Text('Cancel',
                  style: TextStyle(
                      color: Colors.grey[700], fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: _handleConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple[800],
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 2,
              ),
              child: const Text('Confirm & Skip',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
            ),
          ],
        ),
      ],
    );
  }

  void _handleConfirm() async {
    // Validate all inputs
    bool isValid = true;
    for (int i = 0; i < widget.items.length; i++) {
      var item = widget.items[i];
      int itemCount = item['item_count'] is int
          ? item['item_count']
          : int.tryParse(item['item_count'].toString()) ?? 0;

      String value = _controllers[i]?.text ?? '0';
      int? qty = int.tryParse(value);

      if (qty == null || qty < 0 || qty > itemCount) {
        isValid = false;
        break;
      }
    }

    if (!isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              "Please ensure all Confirm Quantities are valid and do not exceed Item Count."),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Proceed logic
    // Show loading
    ProfessionalLoadingDialog.show(context, message: "Saving confirm datas...");

    // Prepare items list for body
    List<Map<String, dynamic>> confirmedItems = [];
    for (int i = 0; i < widget.items.length; i++) {
      var item = widget.items[i];
      String value = _controllers[i]?.text ?? '0';
      int qty = int.tryParse(value) ?? 0;

      if (qty > 0) {
        if (item['undel_id'] == null &&
            item['UNDEL_ID'] == null &&
            item['id'] == null) {
          print("Warning: Missing undel_id for item: $item");
        }

        confirmedItems.add({
          "undel_id": item['Udel_id'] ??
              item['UNDEL_ID'] ??
              item['id'] ??
              item['ID'] ??
              '', // Try multiple keys
          "item_code": item['Item_code'] ?? item['item_code'] ?? '',
          "qty": qty,
        });
      }
    }

    print("Confirmed Items Payload: $confirmedItems"); // Debug print

    // Call API logic from controller
    final success = await widget.controller.updateScanStatus(
      widget.data['reqno'].toString(),
      widget.data['pickid'].toString(),
      widget.data['cusno'].toString(),
      widget.data['cussite'].toString(),
      confirmedItems,
    );

    // Close loading
    Navigator.of(context, rootNavigator: true).pop();

    if (success) {
      await widget.togglePage(
        widget.data['reqno'].toString(),
        widget.data['pickid'].toString(),
        widget.data['cusno'].toString(),
        widget.data['cusname'].toString(),
        widget.data['cussite'].toString(),
        // Use original balance or maybe updated sum? original code passed balance, let's keep it consistent
        "${widget.balanceQty}",
      );
      Navigator.of(context).pop(); // Close dialog
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to process request. Please try again."),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

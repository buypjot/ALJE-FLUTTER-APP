import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/dispatch/Load_Intruck.dart/Load_Intruck_Quickbill.dart';
import 'package:flutter/material.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'Loadin_Intruck_controller.dart';
import 'Load_Intruck_widgets.dart';
import 'Loadman_Scan_Skip.dart';

class LoadInTruckPage extends StatefulWidget {
  final Function togglePage;
  final String reqno;
  final String pickno;
  final String cusno;
  final String cusname;
  final String cussite;
  final String pickedqty;

  LoadInTruckPage(this.togglePage, this.reqno, this.pickno, this.cusno,
      this.cusname, this.cussite, this.pickedqty);

  @override
  State<LoadInTruckPage> createState() => _LoadInTruckPageState();
}

class _LoadInTruckPageState extends State<LoadInTruckPage>
    with TickerProviderStateMixin {
  late LiveStagingController _controller;
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _verticalScrollController = ScrollController();
  TabController? _tabController;
  bool quickBillEnabled = false;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController!.addListener(_handleTabSelection);
    _initializeData();
    _controller = LiveStagingController();
  }

  void _handleTabSelection() {
    if (_tabController!.indexIsChanging) {
      setState(() {});
    }
  }

  Future<void> _initializeData() async {
    await _initQuickBill();
    _controller.filteredData = List.from(_controller.tableData);
    await _controller.fetchAccessControl();
    await _controller.fetchlivestagingreports();
    await _controller.fetch_Loadman_Scan_Skip_Report();
    await _controller.fetchQuickBilllivestagingreports();
    await postLogData("Live Stage", "Opened");

    _controller.scannedqtyController.text =
        _controller.filteredData.length.toString();
    print("Scanned Qty ${_controller.scannedqtyController.text}");

    // Force rebuild after data is loaded
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _initQuickBill() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    String salesloginno = prefs.getString('salesloginno') ?? 'Unknown Salesman';
    final result = await fetchQuickBillEnable(salesloginno);

    if (mounted) {
      setState(() {
        quickBillEnabled = result; // ✅ true or false
        isLoading = false;
        // Re-initialize tab controller if length changes
        int newLength = quickBillEnabled ? 3 : 2;
        if (_tabController!.length != newLength) {
          int oldIndex = _tabController!.index;
          _tabController!.dispose();
          _tabController = TabController(length: newLength, vsync: this);
          _tabController!.addListener(_handleTabSelection);
          // Try to preserve index if valid
          if (oldIndex < newLength) {
            _tabController!.animateTo(oldIndex);
          }
        }
      });
    }
    print("quickBillEnabled  $quickBillEnabled");
  }

  Future<bool> fetchQuickBillEnable(String employeeId) async {
    final ipAddress = await getActiveIpAddress();
    try {
      final url = Uri.parse(
        '$ipAddress/get-quick-bill-enable/?employee_id=$employeeId',
      );

      final response = await http.get(url).timeout(
            const Duration(seconds: 10),
          );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // ✅ Strict bool check
        if (data is Map && data.containsKey('loadman_scan_skip')) {
          return data['loadman_scan_skip'] == true;
        }
      }
    } catch (e) {
      print('Quick bill API error: $e');
    }

    // ❌ Default fallback
    return false;
  }

  @override
  void dispose() {
    _controller.ProductCodeController.dispose();
    _controller.salesserialnoController.dispose();
    _tabController?.dispose();
    postLogData("Live Stage", "Closed");
    _controller.dispose();
    super.dispose();
  }

  Color get _currentThemeColor {
    if (_tabController == null) return Colors.blue;
    switch (_tabController!.index) {
      case 0:
        return Colors.blue;
      case 1:
        return Colors.teal;
      case 2:
        return Colors.deepPurple;
      default:
        return Colors.blue;
    }
  }

  Color get _currentHeaderColor {
    if (_tabController == null) return Colors.blue[50]!;
    switch (_tabController!.index) {
      case 0:
        return Colors.blue[50]!;
      case 1:
        return Colors.teal[50]!;
      case 2:
        return Colors.deepPurple[50]!;
      default:
        return Colors.blue[50]!;
    }
  }

  @override
  Widget build(BuildContext context) {
    String scanneditems = _controller.scannedqtyController.text;
    double screenWidth = MediaQuery.of(context).size.width;
    Color themeColor = _currentThemeColor;
    Color headerColor = _currentHeaderColor;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: MediaQuery.of(context).size.width,
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: Padding(
            padding: const EdgeInsets.only(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (Responsive.isDesktop(context))
                  Padding(
                    padding: const EdgeInsets.all(5.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(
                          color: Colors.grey[400]!,
                          width: 1.0,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                SizedBox(width: 15),
                                Icon(Icons.directions_car_filled, size: 28),
                                SizedBox(width: 10),
                                Padding(
                                  padding: EdgeInsets.all(8.0),
                                  child: Text(
                                    'Live Staging Report',
                                    style: TextStyle(fontSize: 16),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Image.asset(
                                  "assets/images/user.png",
                                  height: 50,
                                  width: 50,
                                  fit: BoxFit.cover,
                                ),
                                SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.all(0),
                                      child: Text(
                                        _controller.saveloginname ??
                                            'Loading...',
                                        style: TextStyle(fontSize: 14),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.all(0),
                                      child: Text(
                                        "${_controller.saveloginrole} ( ${_controller.salesloginno} )" ??
                                            'Loading....',
                                        style: TextStyle(fontSize: 14),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(width: 30),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 5, right: 5),
                  child: Container(
                    height: MediaQuery.of(context).size.height * 0.85,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(
                        color: Colors.grey[400]!,
                        width: 1.0,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Column(
                      children: [
                        // Custom Professional Tab Bar
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.1),
                                spreadRadius: 1,
                                blurRadius: 3,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TabBar(
                            controller: _tabController,
                            isScrollable: false, // Split width usually
                            indicatorSize: TabBarIndicatorSize.tab,
                            indicator: BoxDecoration(
                              color: headerColor,
                              border: Border(
                                bottom: BorderSide(
                                  color: themeColor,
                                  width: 3,
                                ),
                              ),
                            ),
                            labelColor: themeColor,
                            unselectedLabelColor: Colors.grey[600],
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              letterSpacing: 0.5,
                            ),
                            unselectedLabelStyle: TextStyle(
                              fontWeight: FontWeight.normal,
                              fontSize: 14,
                            ),
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            tabs: [
                              Tab(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // Icon(Icons.local_shipping),
                                    // SizedBox(width: 8),
                                    Text('Loadman Process Dispatch'),
                                  ],
                                ),
                              ),
                              Tab(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    // Icon(Icons.bolt),
                                    // SizedBox(width: 8),
                                    Text('Quick Dispatch Process'),
                                  ],
                                ),
                              ),
                              if (quickBillEnabled)
                                Tab(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      // Icon(Icons.playlist_add_check),
                                      // SizedBox(width: 8),
                                      Text('Loadman Scan Skip'),
                                    ],
                                  ),
                                )
                            ],
                          ),
                        ),

                        // Tab Bar View with Different Color Themes
                        Expanded(
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              // First Tab Content - Loadman Process Dispatch
                              Container(
                                color: Colors.blue[50]!
                                    .withOpacity(0.3), // Light Blue Theme
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: Colors.blue[100],
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.local_shipping,
                                              color: Colors.blue[800],
                                              size: 17,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Staging Details',
                                            style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue[800]),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16.0),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: Responsive.isDesktop(context)
                                                ? 200
                                                : 160,
                                            height: 40,
                                            child: TextField(
                                              controller: _controller
                                                  .searchReqNoController,
                                              decoration: InputDecoration(
                                                hintText: 'Enter Request No',
                                                prefixIcon: Icon(Icons.search,
                                                    size: 20,
                                                    color: Colors.blue[300]),
                                                filled: true,
                                                fillColor: Colors.white,
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  borderSide: BorderSide(
                                                      color: Colors.grey[300]!),
                                                ),
                                                enabledBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  borderSide: BorderSide(
                                                      color: Colors.grey[300]!),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  borderSide: BorderSide(
                                                      color: Colors.blue),
                                                ),
                                                contentPadding:
                                                    EdgeInsets.symmetric(
                                                        horizontal: 10),
                                              ),
                                              onChanged: (value) {
                                                setState(() {
                                                  _controller
                                                          .SearchPickidController
                                                      .clear();
                                                });
                                                _controller.searchreqno();
                                              },
                                              style: TextStyle(fontSize: 14),
                                            ),
                                          ),
                                          const SizedBox(width: 20),
                                          SizedBox(
                                            width: Responsive.isDesktop(context)
                                                ? 200
                                                : 160,
                                            height: 40,
                                            child: TextField(
                                              controller: _controller
                                                  .SearchPickidController,
                                              decoration: InputDecoration(
                                                hintText: 'Enter Pick ID',
                                                prefixIcon: Icon(Icons.qr_code,
                                                    size: 20,
                                                    color: Colors.blue[300]),
                                                filled: true,
                                                fillColor: Colors.white,
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  borderSide: BorderSide(
                                                      color: Colors.grey[300]!),
                                                ),
                                                enabledBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  borderSide: BorderSide(
                                                      color: Colors.grey[300]!),
                                                ),
                                                focusedBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  borderSide: BorderSide(
                                                      color: Colors.blue),
                                                ),
                                                contentPadding:
                                                    EdgeInsets.symmetric(
                                                        horizontal: 10),
                                              ),
                                              onChanged: (value) {
                                                setState(() {
                                                  _controller
                                                      .searchReqNoController
                                                      .clear();
                                                });
                                                _controller.searchreqno();
                                              },
                                              style: TextStyle(fontSize: 14),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                            right: 16,
                                            left: 16,
                                            top: 16,
                                            bottom: 16),
                                        child: _buildTableView(
                                            Colors.blue[700]!,
                                            Colors.blue[50]!),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Second Tab Content - Quickbill Process
                              Container(
                                color: Colors.teal[50]!
                                    .withOpacity(0.3), // Teal Theme
                                child: Center(
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding: EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: Colors.teal[100],
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.flash_on,
                                                color: Colors.teal[800],
                                                size: 17,
                                              ),
                                            ),
                                            SizedBox(width: 10),
                                            Text(
                                              'Quick Dispatch Staging Details',
                                              style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.teal[800]),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                              right: 16,
                                              left: 16,
                                              top: 16,
                                              bottom: 16),
                                          child: _build_Quick_Bill_TableView(
                                              Colors.teal[700]!,
                                              Colors.teal[50]!),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Third Tab Content - Scan Skip
                              if (quickBillEnabled)
                                Container(
                                  color: Colors.deepPurple[50]!
                                      .withOpacity(0.3), // Purple Theme
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding: EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: Colors.deepPurple[100],
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.skip_next,
                                                color: Colors.deepPurple[800],
                                                size: 17,
                                              ),
                                            ),
                                            SizedBox(width: 10),
                                            Text(
                                              'Loadman Scan Skip Details',
                                              style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      Colors.deepPurple[800]),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                              right: 16,
                                              left: 16,
                                              top: 16,
                                              bottom: 16),
                                          child: _builddirectLoadmanTableView(
                                              Colors.deepPurple[700]!,
                                              Colors.deepPurple[50]!),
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
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTableView(Color themeColor, Color headerColor) {
    return Responsive.isDesktop(context)
        ? LiveStagingWidgets.buildTable(
            context,
            _controller,
            _horizontalScrollController,
            widget.togglePage,
            themeColor: themeColor,
            headerColor: headerColor,
          )
        : LiveStagingWidgets.buildCardView(
            context, _controller, widget.togglePage);
  }

  Widget _builddirectLoadmanTableView(Color themeColor, Color headerColor) {
    return Responsive.isDesktop(context)
        ? Loadman_Scan_Skip_View.buildTable(
            context,
            _controller,
            _horizontalScrollController,
            widget.togglePage,
            themeColor: themeColor,
            headerColor: headerColor,
          )
        : Loadman_Scan_Skip_View.buildCardView(
            context, _controller, widget.togglePage);
  }

  Widget _build_Quick_Bill_TableView(Color themeColor, Color headerColor) {
    return Responsive.isDesktop(context)
        ? LiveStaging_Quick_billWidgets.buildTable(
            context,
            _controller,
            _horizontalScrollController,
            widget.togglePage,
            themeColor: themeColor,
            headerColor: headerColor,
          )
        : LiveStaging_Quick_billWidgets.buildCardView(
            context, _controller, widget.togglePage);
  }
}

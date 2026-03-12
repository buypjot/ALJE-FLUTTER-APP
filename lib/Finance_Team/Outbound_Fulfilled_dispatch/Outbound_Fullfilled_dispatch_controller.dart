import 'dart:io'; // for File
import 'package:path_provider/path_provider.dart'; // for getApplicationDocumentsDirectory
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' hide Column, Row, Border;

import 'package:open_file/open_file.dart';
import 'package:universal_html/html.dart' show AnchorElement;
import 'package:flutter/foundation.dart' show kIsWeb;

class Outbound_FullfilledDispatchController extends ChangeNotifier {
  final Function togglePage;

  // State variables

  bool searchbuttonnnnnnnnnnnnnnnn = false;
  bool _isDisposed = false;
  bool _isLoading = true;
  bool get isLoading => _isLoading;
  List<Map<String, dynamic>> tableData = [];
  List<Map<String, dynamic>> filteredData = [];

  List<String> warehouseList = [];
  String? selectedWarehouse;

  List<Map<String, dynamic>> Oracle_CanceltableData = [];
  List<Map<String, dynamic>> Oracle_CancelfilteredData = [];

  int currentPageOracle_Cancel = 1;
  int itemsPerPageOracle_Cancel = 10;
  int totalItemsOracle_Cancel = 0;
  int currentPage = 1;
  int itemsPerPage = 10;
  int totalItems = 0;

  // Filter controllers
  TextEditingController searchReqNoController = TextEditingController();

  TextEditingController searchInvoicenooController = TextEditingController();
  TextEditingController OracleCancelsearchReqNoController =
      TextEditingController();
  TextEditingController salesmanIdController = TextEditingController();
  TextEditingController customerNoController = TextEditingController();

  TextEditingController Oracle_CancelsalesmanIdController =
      TextEditingController();
  TextEditingController fromDateController = TextEditingController(
      text: DateFormat('dd-MMM-yyyy').format(DateTime.now()));
  TextEditingController endDateController = TextEditingController(
      text: DateFormat('dd-MMM-yyyy').format(DateTime.now()));

  // User data
  String? saveloginname;
  String? saveloginrole;
  String? salesloginno;
  String? commersialname;
  String? commersialrole;
  String? commersialno;

  Outbound_FullfilledDispatchController({
    required this.togglePage,
  }) {
    _init();
  }

  Future<void> _init() async {
    await _loadSalesmanName();
    await fetchWarehouses();
    await fetchDispatchData();
  }

  Future<void> fetchWarehouses() async {
    try {
      final ipAddress = await getActiveIpAddress();
      final response =
          await http.get(Uri.parse('$ipAddress/Physical_Warehouse/'));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List results = data['results'] as List;

        final Set<String> uniqueWarehouses = {};
        for (var item in results) {
          if (item['WAREHOUSE_NAME'] != null) {
            uniqueWarehouses.add(item['WAREHOUSE_NAME'].toString());
          }
        }

        warehouseList = uniqueWarehouses.toList()..sort();
        if (!_isDisposed) notifyListeners();
      }
    } catch (e) {
      print('Error fetching warehouses: $e');
    }
  }

  void setSelectedWarehouse(String? value) {
    selectedWarehouse = value;
    fetchDispatchData(); // Re-fetch data with new filter
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    saveloginname = prefs.getString('saveloginname');
    saveloginrole = prefs.getString('salesloginrole');
    salesloginno = prefs.getString('salesloginno');
    commersialrole = prefs.getString('commersialrole');
    commersialname = prefs.getString('commersialname');
    commersialno = prefs.getString('commersialno');
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> fetchDispatchData() async {
    _isLoading = true;
    if (!_isDisposed) notifyListeners();

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? saleslogiOrgid =
          prefs.getString('saleslogiOrgwarehousename') ?? '';
      String? salesloginno = prefs.getString('salesloginno') ?? '';
      String? salesloginrole = prefs.getString('salesloginrole') ?? '';
      final ipAddress = await getActiveIpAddress();

      // ✅ New API URL (raw query)
      String url = '';
      if (selectedWarehouse != null && selectedWarehouse!.isNotEmpty) {
        url =
            '$ipAddress/dispatch-fulfilled-records/?warehouse=$selectedWarehouse&status=Fullfilled';
      } else {
        url = '$ipAddress/dispatch-fulfilled-records/?status=Fullfilled';
      }

      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> data = jsonDecode(decodedBody);

        // Filter based on warehouse and role
        List<Map<String, dynamic>> allData = [];
        for (var item in data) {
          final itemMap = Map<String, dynamic>.from(item);

          allData.add(itemMap);
        }
        // Process and group data
        tableData = await _processData(allData);

        filteredData = tableData;

        totalItems = filteredData.length;
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching data: $e');
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<List<Map<String, dynamic>>> _processData(
      List<Map<String, dynamic>> rawData) async {
    return rawData.map((item) {
      return {
        'id': item['id'],
        'salesman': item['salesman_no']?.toString() ?? '',
        'reqno': item['reqno']?.toString() ?? '',
        'commercialNo': item['commercialNo']?.toString() ?? '',
        'commercialName': item['commercialName']?.toString() ?? '',
        'salesmanName': item['salesmanName']?.toString() ?? '',
        'cusno': item['cusno']?.toString() ?? '',
        'cusname': item['cusname']?.toString() ?? '',
        'cussite': item['cussite']?.toString() ?? '',
        'dis_qty_total':
            double.tryParse(item['dis_qty_total']?.toString() ?? '0') ?? 0,
        'dis_mangerQty_total':
            double.tryParse(item['dis_mangerQty_total']?.toString() ?? '0') ??
                0,
        'balance_qty':
            double.tryParse(item['balance_qty']?.toString() ?? '0') ?? 0,
        'previous_truck_qty':
            double.tryParse(item['previous_truck_qty']?.toString() ?? '0') ?? 0,
        'picked_qty':
            double.tryParse(item['picked_qty']?.toString() ?? '0') ?? 0,
        'return_qty':
            double.tryParse(item['return_qty']?.toString() ?? '0') ?? 0,
        'date': _formatDate(item['date']),
        'deliverydate': _formatDate(item['deliverydate']),
        'invoice_no_list': item['invoice_no_list']?.toString() ?? '',
      };
    }).toList();
  }

  Future<void> fetchDispatchOracle_cancelData() async {
    _isLoading = true;
    if (!_isDisposed) notifyListeners();

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? saleslogiOrgid =
          prefs.getString('saleslogiOrgwarehousename') ?? '';
      String? salesloginno = prefs.getString('salesloginno') ?? '';
      String? salesloginrole = prefs.getString('salesloginrole') ?? '';
      final ipAddress = await getActiveIpAddress();

      // ✅ New API URL (raw query)
      String url =
          '$ipAddress/combined_dispatch_Oracle_Cancel_raw/?warehouse=$saleslogiOrgid&status=Progressing';
      print("oracle update url $url");
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> data = jsonDecode(decodedBody);

        // Filter based on warehouse and role
        List<Map<String, dynamic>> allData = [];
        for (var item in data) {
          final itemMap = Map<String, dynamic>.from(item);

          allData.add(itemMap);
        }
        // Process and group data
        Oracle_CanceltableData = await _Oracle_CancelprocessData(allData);

        Oracle_CancelfilteredData = Oracle_CanceltableData;

        totalItemsOracle_Cancel = Oracle_CancelfilteredData.length;
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching data: $e');
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<List<Map<String, dynamic>>> _Oracle_CancelprocessData(
      List<Map<String, dynamic>> rawData) async {
    return rawData.map((item) {
      return {
        'id': item['id'],
        'salesman': item['salesman_no']?.toString() ?? '',
        'reqno': item['reqno']?.toString() ?? '',
        'commercialNo': item['commercialNo']?.toString() ?? '',
        'commercialName': item['commercialName']?.toString() ?? '',
        'salesmanName': item['salesmanName']?.toString() ?? '',
        'cusno': item['cusno']?.toString() ?? '',
        'cusname': item['cusname']?.toString() ?? '',
        'cussite': item['cussite']?.toString() ?? '',
        'dis_qty_total':
            double.tryParse(item['dis_qty_total']?.toString() ?? '0') ?? 0,
        'dis_mangerQty_total':
            double.tryParse(item['dis_mangerQty_total']?.toString() ?? '0') ??
                0,
        'balance_qty':
            double.tryParse(item['balance_qty']?.toString() ?? '0') ?? 0,
        'previous_truck_qty':
            double.tryParse(item['previous_truck_qty']?.toString() ?? '0') ?? 0,
        'picked_qty':
            double.tryParse(item['picked_qty']?.toString() ?? '0') ?? 0,
        'return_qty':
            double.tryParse(item['return_qty']?.toString() ?? '0') ?? 0,
        'date': _formatDate(item['date']),
        'deliverydate': _formatDate(item['deliverydate']),
      };
    }).toList();
  }

  String _formatDate(dynamic date) {
    if (date == null) return '';
    try {
      final parsedDate = DateTime.parse(date.toString());
      return DateFormat('dd.MMM.yyyy').format(parsedDate);
    } catch (_) {
      return '';
    }
  }

  Future<void> fetchPreviousLoadCount() async {
    try {
      final ipAddress = await getActiveIpAddress();

      for (int i = 0; i < tableData.length; i++) {
        String reqno = tableData[i]['reqno'].toString();
        final truckScanUrl = '$ipAddress/Truck_scan/?REQ_ID=$reqno';

        int totalCount = 0;
        bool hasNextPage = true;
        String? nextPageUrl = truckScanUrl;

        while (hasNextPage && nextPageUrl != null) {
          final response = await http.get(Uri.parse(nextPageUrl));

          if (response.statusCode == 200) {
            final Map<String, dynamic> responseData =
                json.decode(response.body);

            if (responseData.containsKey('results')) {
              final List<dynamic> results = responseData['results'];

              // Count only items where FLAG is not 'R'
              int pageCount = results
                  .where(
                      (item) => item['FLAG']?.toString().toUpperCase() != 'R')
                  .length;

              totalCount += pageCount;
            }

            nextPageUrl = responseData['next'];
            hasNextPage = nextPageUrl != null;
          } else {
            throw Exception(
                'Failed to fetch data from $nextPageUrl. Status: ${response.statusCode}');
          }
        }

        tableData[i]['previous_truck_qty'] = totalCount;
      }

      // Update filteredData after updating previous_truck_qty
      filteredData = tableData.where((data) {
        var dis_qty_total =
            double.tryParse(data['dis_qty_total'].toString()) ?? 0;
        var previous_truck_qty =
            double.tryParse(data['previous_truck_qty'].toString()) ?? 0;
        return dis_qty_total == previous_truck_qty;
      }).toList();

      totalItems = filteredData.length;
    } catch (e) {
      print('Error fetching previous load count: $e');
      // Consider adding error state handling here
    }
    notifyListeners();
  }

  Future<void> fetchreturnCode() async {
    try {
      final ipAddress = await getActiveIpAddress();

      for (int i = 0; i < tableData.length; i++) {
        String reqno = tableData[i]['reqno'].toString();
        String cusno = tableData[i]['cusno'].toString();
        String cussite = tableData[i]['cussite'].toString();

        final url = '$ipAddress/filteredreturnView/$reqno/$cusno/$cussite/';
        final response = await http.get(Uri.parse(url));

        // print("urlll $url");
        if (response.statusCode == 200) {
          final Map<String, dynamic> responseData = json.decode(response.body);
          if (responseData.containsKey('total_count')) {
            tableData[i]['return_qty'] = responseData['total_count'];
          }
        }
      }

      // Update filteredData after updating return_qty
      filteredData = tableData.where((data) {
        var dis_qty_total =
            double.tryParse(data['dis_qty_total'].toString()) ?? 0;
        var previous_truck_qty =
            double.tryParse(data['previous_truck_qty'].toString()) ?? 0;
        return dis_qty_total == previous_truck_qty;
      }).toList();
    } catch (e) {
      print('Error fetching return code: $e');
    }
    if (!_isDisposed) notifyListeners();
  }

  Future<void> fetchPickedScanQty() async {
    try {
      final ipAddress = await getActiveIpAddress();
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? saleslogiOrgid =
          prefs.getString('saleslogiOrgwarehousename') ?? '';

      for (int i = 0; i < tableData.length; i++) {
        String reqno = tableData[i]['reqno'].toString();
        final String initialUrl =
            '$ipAddress/CompletedDispatchFilteredLivestageView/$reqno/';

        bool hasNextPage = true;
        String? nextPageUrl = initialUrl;
        double totalPickedQty = 0;

        while (hasNextPage && nextPageUrl != null) {
          final response = await http.get(Uri.parse(nextPageUrl));

          if (response.statusCode == 200) {
            final Map<String, dynamic> responseData =
                json.decode(response.body);

            if (responseData.containsKey('results')) {
              final List<dynamic> results = responseData['results'];

              for (var item in results) {
                if (item['REQ_ID'].toString() == reqno &&
                    item['FLAG'].toString() != 'R') {
                  if (item['PHYSICAL_WAREHOUSE']?.toString() ==
                      saleslogiOrgid) {
                    totalPickedQty +=
                        double.tryParse(item['PICKED_QTY'].toString()) ?? 0;
                  }
                }
              }
            }

            nextPageUrl = responseData['next'];
            hasNextPage = nextPageUrl != null;
          }
        }

        tableData[i]['picked_qty'] = totalPickedQty;
      }

      // Update filteredData after updating picked_qty
      filteredData = tableData.where((data) {
        var dis_qty_total =
            double.tryParse(data['dis_qty_total'].toString()) ?? 0;
        var previous_truck_qty =
            double.tryParse(data['previous_truck_qty'].toString()) ?? 0;
        return dis_qty_total == previous_truck_qty;
      }).toList();
    } catch (e) {
      print('Error fetching picked scan quantity: $e');
    }
    if (!_isDisposed) notifyListeners();
  }

  void setData(List<Map<String, dynamic>> data) {
    tableData = data;
    filteredData = List.from(data);
    if (!_isDisposed) notifyListeners();
  }

  void filterData() {
    filteredData = tableData.where((item) {
      bool matchesDate = true;

      if (fromDateController.text.isNotEmpty &&
          endDateController.text.isNotEmpty) {
        try {
          DateTime fromDate =
              DateFormat('dd-MMM-yyyy').parse(fromDateController.text);
          DateTime toDate =
              DateFormat('dd-MMM-yyyy').parse(endDateController.text);
          String itemDateString = item['date']?.toString() ?? '';
          DateTime itemDate = DateFormat('dd.MMM.yyyy').parse(itemDateString);

          matchesDate =
              itemDate.isAfter(fromDate.subtract(Duration(days: 1))) &&
                  itemDate.isBefore(toDate.add(Duration(days: 1)));
        } catch (e) {
          print('Error parsing dates: $e');
          return false;
        }
      }

      double disQty = double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      double prevQty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;
      return matchesDate && disQty == prevQty;
    }).toList();

    // ✅ Update totalItems and totalPages here
    totalItems = filteredData.length;

    currentPage = 1;

    if (!_isDisposed) notifyListeners();
  }

  void clearFilters() {
    searchReqNoController.clear();
    salesmanIdController.clear();
    fromDateController.text = DateFormat('dd-MMM-yyyy').format(DateTime.now());
    endDateController.text = DateFormat('dd-MMM-yyyy').format(DateTime.now());
    // When clearing filters, still maintain the dis_qty_total != previous_truck_qty condition
    filteredData = tableData.where((data) {
      var dis_qty_total =
          double.tryParse(data['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(data['previous_truck_qty'].toString()) ?? 0;
      return dis_qty_total == previous_truck_qty;
    }).toList();
    selectedWarehouse = null;
    totalItems = filteredData.length;
    currentPage = 1;
    notifyListeners();
  }

  List<Map<String, dynamic>> get paginatedData {
    int startIndex = (currentPage - 1) * itemsPerPage;
    int endIndex = startIndex + itemsPerPage;

    if (endIndex > filteredData.length) {
      endIndex = filteredData.length;
    }

    return filteredData.sublist(startIndex, endIndex);
  }

  int get totalPages => (totalItems / itemsPerPage).ceil();

  void goToPage(int page) {
    if (page >= 1 && page <= totalPages) {
      currentPage = page;
      if (!_isDisposed) notifyListeners();
    }
  }

  searchreqno() {
    String searchText = searchReqNoController.text.trim().toLowerCase();

    filteredData = tableData.where((item) {
      var dis_qty_total =
          double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;
      return (searchText.isEmpty ||
              item['reqno'].toLowerCase().contains(searchText)) &&
          dis_qty_total == previous_truck_qty;
    }).toList();

    totalItems = filteredData.length;
    currentPage = 1;
    if (!_isDisposed) notifyListeners();
  }

  searchInvoiceno() {
    String searchText = searchInvoicenooController.text.trim().toLowerCase();

    filteredData = tableData.where((item) {
      var dis_qty_total =
          double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;
      return (searchText.isEmpty ||
              item['invoice_no_list'].toLowerCase().contains(searchText)) &&
          dis_qty_total == previous_truck_qty;
    }).toList();

    totalItems = filteredData.length;
    currentPage = 1;
    if (!_isDisposed) notifyListeners();
  }

  bool _isSecondRowVisible = false;

  bool get isSecondRowVisible => _isSecondRowVisible;

  void toggleSecondRowVisibility() {
    _isSecondRowVisible = !_isSecondRowVisible;
    if (!_isDisposed) notifyListeners();
  }

  search() {
    String salesmanText = salesmanIdController.text.trim().toLowerCase();
    String customerNoText = customerNoController.text.trim().toLowerCase();

    filteredData = tableData.where((item) {
      var dis_qty_total =
          double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;
      return (salesmanText.isEmpty ||
              item['salesman'].toLowerCase().contains(salesmanText)) &&
          (customerNoText.isEmpty ||
              item['cusno'].toLowerCase().contains(customerNoText)) &&
          dis_qty_total == previous_truck_qty;
    }).toList();

    totalItems = filteredData.length;
    currentPage = 1;
    if (!_isDisposed) notifyListeners();
  }

  void Oracle_CancelfilterData() {
    String searchText =
        OracleCancelsearchReqNoController.text.trim().toLowerCase();
    String salesmanText =
        Oracle_CancelsalesmanIdController.text.trim().toLowerCase();
    print('Oracle_CancelfilteredData  $Oracle_CancelfilteredData');

    Oracle_CancelfilteredData = Oracle_CanceltableData.where((item) {
      bool matchesSearch = searchText.isEmpty ||
          item['reqno'].toString().toLowerCase().contains(searchText);

      bool matchesSalesman = salesmanText.isEmpty ||
          item['salesman'].toString().toLowerCase().contains(salesmanText);

      bool matchesDate = true;
      if (fromDateController.text.isNotEmpty &&
          endDateController.text.isNotEmpty) {
        try {
          DateTime fromDate =
              DateFormat('dd-MMM-yyyy').parse(fromDateController.text);
          DateTime toDate =
              DateFormat('dd-MMM-yyyy').parse(endDateController.text);
          DateTime itemDate = DateFormat('dd.MMM.yyyy').parse(item['date']);

          matchesDate =
              itemDate.isAfter(fromDate.subtract(const Duration(days: 1))) &&
                  itemDate.isBefore(toDate.add(const Duration(days: 1)));
        } catch (e) {
          print('Error parsing dates: $e');
          matchesDate = false;
        }
      }

      double dis_qty_total =
          double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      double previous_truck_qty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;

      bool matchesQuantityCondition = dis_qty_total == previous_truck_qty;

      return matchesSearch &&
          matchesSalesman &&
          matchesDate &&
          matchesQuantityCondition;
    }).toList();

    totalItemsOracle_Cancel = Oracle_CancelfilteredData.length;
    currentPageOracle_Cancel = 1;
    if (!_isDisposed) notifyListeners();
  }

  void Oracle_CancelclearFilters() {
    OracleCancelsearchReqNoController.clear();
    Oracle_CancelsalesmanIdController.clear();
    fromDateController.text = DateFormat('dd-MMM-yyyy').format(DateTime.now());
    endDateController.text = DateFormat('dd-MMM-yyyy').format(DateTime.now());
    // When clearing filters, still maintain the dis_qty_total != previous_truck_qty condition
    filteredData = Oracle_CancelfilteredData.where((data) {
      var dis_qty_total =
          double.tryParse(data['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(data['previous_truck_qty'].toString()) ?? 0;

      return dis_qty_total == previous_truck_qty;
    }).toList();
    totalItems = filteredData.length;
    currentPage = 1;
    if (!_isDisposed) notifyListeners();
  }

  List<Map<String, dynamic>> get Oracle_CancelpaginatedData {
    int startIndex = (currentPageOracle_Cancel - 1) * itemsPerPageOracle_Cancel;
    int endIndex = startIndex + itemsPerPageOracle_Cancel;

    if (endIndex > Oracle_CancelfilteredData.length) {
      endIndex = Oracle_CancelfilteredData.length;
    }

    return Oracle_CancelfilteredData.sublist(startIndex, endIndex);
  }

  int get Oracle_CanceltotalPages =>
      (totalItemsOracle_Cancel / itemsPerPageOracle_Cancel).ceil();

  void Oracle_CancelgoToPage(int page) {
    if (page >= 1 && page <= Oracle_CanceltotalPages) {
      currentPageOracle_Cancel = page;
      if (!_isDisposed) notifyListeners();
    }
  }

  Oracle_Cancelsearchreqno() {
    String searchText =
        OracleCancelsearchReqNoController.text.trim().toLowerCase();

    Oracle_CancelfilteredData = Oracle_CanceltableData.where((item) {
      var dis_qty_total =
          double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;
      return (searchText.isEmpty ||
          item['reqno'].toLowerCase().contains(searchText));
    }).toList();
    totalItemsOracle_Cancel = Oracle_CancelfilteredData.length;
    currentPageOracle_Cancel = 1;
    if (!_isDisposed) notifyListeners();
  }

  bool _Oracle_CancelisSecondRowVisible = false;

  bool get Oracle_CancelisSecondRowVisible => _Oracle_CancelisSecondRowVisible;

  void Oracle_CanceltoggleSecondRowVisibility() {
    _Oracle_CancelisSecondRowVisible = !_Oracle_CancelisSecondRowVisible;
    if (!_isDisposed) notifyListeners();
  }

  Oracle_Cancelsearch() {
    String salesmanText =
        Oracle_CancelsalesmanIdController.text.trim().toLowerCase();

    Oracle_CancelfilteredData = Oracle_CanceltableData.where((item) {
      var dis_qty_total =
          double.tryParse(item['dis_qty_total'].toString()) ?? 0;
      var previous_truck_qty =
          double.tryParse(item['previous_truck_qty'].toString()) ?? 0;
      return (salesmanText.isEmpty ||
          item['salesman'].toLowerCase().contains(salesmanText));
    }).toList();

    totalItemsOracle_Cancel = Oracle_CancelfilteredData.length;
    currentPageOracle_Cancel = 1;

    if (!_isDisposed) notifyListeners();
  }

  // Request wise excel export data
  Future<void> Createexcel_Outbound_FUllfilled(BuildContext context) async {
    // 1. Show Processing Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          content: Row(
            children: const [
              CircularProgressIndicator(color: Colors.blue),
              SizedBox(width: 20),
              Text(
                "Get Outbound Fulfilled Details...",
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
        );
      },
    );

    final Workbook workbook = Workbook();

    try {
      final Worksheet sheet = workbook.worksheets[0];

      // Get today's date
      final DateTime today = DateTime.now();
      final String formattedToday = DateFormat('MMM-dd-yyyy').format(today);

      // Get warehouse name from SharedPreferences
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String saleslogiOrgid =
          prefs.getString('saleslogiOrgwarehousename') ?? '';

      // -------------------------
      // 2. Use Filtered Data Directly
      // -------------------------
      List<Map<String, dynamic>> exportData = filteredData;

      // -------------------------
      // 3. Check Left Empty Data
      // -------------------------
      if (exportData.isEmpty) {
        Navigator.of(context).pop(); // Close dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No data available to export'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        workbook.dispose();
        return;
      }

      // -------------------------
      // 4. Define column mappings (keys only for row fields)
      // -------------------------
      final Map<String, String?> columnMapping = {
        'Salesman No': 'salesman',
        'Salesman Name': 'salesmanName',
        'Customer Number': 'cusno',
        'Customer Name': 'cusname',
        'Warehouse Name': null, // special case → always from prefs
        'Req id': 'reqno',
        'Date': 'date',
        'Delivery Date': 'deliverydate',
        'Delivered Qty': 'previous_truck_qty',
      };

      final List<String> columnNames = columnMapping.keys.toList();

      // -------------------------
      // 5. Title
      // -------------------------
      final Range titleRange = sheet.getRangeByIndex(1, 1);
      titleRange.setText('Outbound Fulfilled Report');
      titleRange.cellStyle
        ..fontSize = 16
        ..bold = true
        ..hAlign = HAlignType.left;
      sheet.getRangeByIndex(1, 1, 1, columnNames.length).merge();

      // -------------------------
      // 6. Sub-title (Dynamic Date)
      // -------------------------
      final Range subTitleRange = sheet.getRangeByIndex(2, 1);

      String subTitleText =
          'WMS Outbound Fulfilled Details As On : $formattedToday';
      if (searchbuttonnnnnnnnnnnnnnnn &&
          fromDateController.text.isNotEmpty &&
          endDateController.text.isNotEmpty) {
        try {
          DateTime fromDate =
              DateFormat('dd-MMM-yyyy').parse(fromDateController.text);
          DateTime toDate =
              DateFormat('dd-MMM-yyyy').parse(endDateController.text);
          String fromStr = DateFormat('MMM-dd-yyyy').format(fromDate);
          String toStr = DateFormat('MMM-dd-yyyy').format(toDate);

          subTitleText =
              'WMS Outbound Fulfilled Details From : $fromStr To : $toStr';
        } catch (_) {
          subTitleText =
              'WMS Outbound Fulfilled Details From : ${fromDateController.text} To : ${endDateController.text}';
        }
      }

      subTitleRange.setText(subTitleText);
      subTitleRange.cellStyle
        ..fontSize = 12
        ..italic = true
        ..hAlign = HAlignType.left;
      sheet.getRangeByIndex(2, 1, 2, columnNames.length).merge();

      // -------------------------
      // 7. Column Headers
      // -------------------------
      for (int colIndex = 0; colIndex < columnNames.length; colIndex++) {
        final Range range = sheet.getRangeByIndex(5, colIndex + 1);
        range.setText(columnNames[colIndex]);
        range.cellStyle
          ..backColor = '#E7F3FD'
          ..fontColor = '#000000'
          ..bold = true
          ..borders.all.lineStyle = LineStyle.thin
          ..borders.all.color = '#000000'
          ..hAlign = HAlignType.left;
      }

      // -------------------------
      // 8. Table Data (Using exportData)
      // -------------------------
      for (int rowIndex = 0; rowIndex < exportData.length; rowIndex++) {
        final row = exportData[rowIndex];
        for (int colIndex = 0; colIndex < columnNames.length; colIndex++) {
          final String columnName = columnNames[colIndex];
          final String? dataKey = columnMapping[columnName];

          dynamic cellValue;
          if (columnName == 'Balance Qty') {
            // Calculate Balance Qty: Requested Qty - Delivered Qty
            double requestedQty =
                double.tryParse(row['dis_qty_total']?.toString() ?? '0') ?? 0;
            double deliveredQty =
                double.tryParse(row['previous_truck_qty']?.toString() ?? '0') ??
                    0;
            cellValue = requestedQty - deliveredQty;
          } else {
            cellValue = (dataKey == null) ? saleslogiOrgid : row[dataKey];
          }

          // ** FIX: Convert String Dates to DateTime objects **
          if ((columnName == 'Date' || columnName == 'Delivery Date') &&
              cellValue is String &&
              cellValue.isNotEmpty) {
            try {
              // The table data strings are formatted as dd.MMM.yyyy (e.g., 10.Oct.2023)
              // We need to parse them back to DateTime so Excel can format them as MMM-dd-yyyy
              cellValue = DateFormat('dd.MMM.yyyy').parse(cellValue);
            } catch (_) {
              // If parsing fails, keep as string
            }
          }

          final Range range = sheet.getRangeByIndex(rowIndex + 6, colIndex + 1);

          if (cellValue == null) {
            range.setText('');
          } else if (cellValue is num) {
            range.setNumber(cellValue.toDouble());
            range.numberFormat =
                (cellValue % 1 == 0) ? '0' : '#,##0.00'; // int or decimal
          } else if (cellValue is DateTime) {
            range.setDateTime(cellValue);
            range.numberFormat = 'MMM-dd-yyyy';
          } else {
            range.setText(cellValue.toString());
          }

          range.cellStyle
            ..borders.all.lineStyle = LineStyle.thin
            ..borders.all.color = '#000000'
            ..hAlign = HAlignType.left;
        }
      }

      // -------------------------
      // 9. Auto-fit columns
      // -------------------------
      for (int i = 1; i <= columnNames.length; i++) {
        sheet.autoFitColumn(i);
      }

      // -------------------------
      // 10. Save & Export
      // -------------------------
      final List<int> bytes = workbook.saveAsStream();
      String timestamp =
          '$formattedToday Time ${today.hour.toString().padLeft(2, '0')}hh-${today.minute.toString().padLeft(2, '0')}mm-${today.second.toString().padLeft(2, '0')}ss';

      if (kIsWeb) {
        final blob = base64.encode(bytes);
        AnchorElement(
          href: 'data:application/octet-stream;charset=utf-16le;base64,$blob',
        )
          ..setAttribute(
              'download', 'Outbound Fulfilled Details ($timestamp).xlsx')
          ..click();
      } else {
        final String path = (await getApplicationSupportDirectory()).path;
        final String fileName = Platform.isWindows
            ? '$path\\Excel Outbound Fulfilled Details ($timestamp).xlsx'
            : '$path/Excel Outbound Fulfilled Details ($timestamp).xlsx';

        final File file = File(fileName);
        await file.writeAsBytes(bytes, flush: true);
        OpenFile.open(fileName);
      }

      Navigator.of(context).pop(); // Close processing dialog on success
    } catch (e) {
      Navigator.of(context).pop(); // Close processing dialog on error
      print('Error in createExcel: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error exporting data: $e')),
      );
    } finally {
      workbook.dispose();
    }
  }

  Future<void> Createexcel_Outbound_Fulfilled_Details(
      BuildContext context) async {
    // 1. Show Processing Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          content: Row(
            children: const [
              CircularProgressIndicator(color: Colors.blue),
              SizedBox(width: 20),
              Text(
                "Getting Outbound Fulfilled Details...",
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
        );
      },
    );

    final Workbook workbook = Workbook();

    try {
      final Worksheet sheet = workbook.worksheets[0];

      // Get today's date
      final DateTime today = DateTime.now();
      final String formattedToday = DateFormat('MMM-dd-yyyy').format(today);

      // Get warehouse name and IP
      SharedPreferences prefs = await SharedPreferences.getInstance();

      final ipAddress = await getActiveIpAddress();

      // -------------------------
      // 2. Fetch Detailed Data
      // -------------------------
      String url = '';
      if (selectedWarehouse != null && selectedWarehouse!.isNotEmpty) {
        url =
            '$ipAddress/dispatch-fulfilled-invoice-records/?warehouse=$selectedWarehouse&status=Progressing';
      } else {
        url =
            '$ipAddress/dispatch-fulfilled-invoice-records/?status=Progressing';
      }
      // print('Details Url: $url');
      final response = await http.get(Uri.parse(url));
      print('urllll $url');
      List<dynamic> allData = [];
      if (response.statusCode == 200) {
        final decodedBody = utf8.decode(response.bodyBytes);
        allData = jsonDecode(decodedBody);
      } else {
        throw Exception('Failed to load details data: ${response.statusCode}');
      }

      // -------------------------
      // 3. Filter Data
      // -------------------------
      List<dynamic> filteredExportData = allData.where((item) {
        bool matches = true;

        DateTime? getItemDate(String? dateStr) {
          if (dateStr == null) return null;
          try {
            return DateTime.parse(dateStr);
          } catch (_) {
            return null;
          }
        }

        // 1. Date Filter
        if (searchbuttonnnnnnnnnnnnnnnn &&
            fromDateController.text.isNotEmpty &&
            endDateController.text.isNotEmpty) {
          try {
            DateTime fromDate =
                DateFormat('dd-MMM-yyyy').parse(fromDateController.text);
            DateTime toDate =
                DateFormat('dd-MMM-yyyy').parse(endDateController.text);

            DateTime? itemDate = getItemDate(item['date']);

            if (itemDate != null) {
              if (!(itemDate
                      .isAfter(fromDate.subtract(const Duration(days: 1))) &&
                  itemDate.isBefore(toDate.add(const Duration(days: 1))))) {
                matches = false;
              }
            } else {
              matches = false;
            }
          } catch (e) {
            print('Error parsing dates in export details: $e');
            matches = false;
          }
        }

        if (!matches) return false;

        // 2. Request No Filter
        String searchReqNo = searchReqNoController.text.trim().toLowerCase();
        if (searchReqNo.isNotEmpty) {
          String reqno = item['reqno']?.toString().toLowerCase() ?? '';
          if (!reqno.contains(searchReqNo)) {
            matches = false;
          }
        }

        if (!matches) return false;

        // 3. Invoice No Filter - Check inside items list
        String searchInvoice =
            searchInvoicenooController.text.trim().toLowerCase();
        if (searchInvoice.isNotEmpty) {
          bool invoiceFound = false;
          if (item['items'] != null && item['items'] is List) {
            for (var subItem in item['items']) {
              String invoiceNo =
                  subItem['invoice_no']?.toString().toLowerCase() ?? '';
              if (invoiceNo.contains(searchInvoice)) {
                invoiceFound = true;
                break;
              }
            }
          }
          if (!invoiceFound) {
            matches = false;
          }
        }

        if (!matches) return false;

        // 4. Salesman Filter
        String searchSalesman = salesmanIdController.text.trim().toLowerCase();
        if (searchSalesman.isNotEmpty) {
          String salesman = item['salesman_no']?.toString().toLowerCase() ?? '';
          if (!salesman.contains(searchSalesman)) {
            matches = false;
          }
        }

        return matches;
      }).toList();

      // -------------------------
      // 4. Check Empty Data
      // -------------------------
      if (filteredExportData.isEmpty) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No details data available to export'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        workbook.dispose();
        return;
      }

      // -------------------------
      // 5. Build Excel Content
      // -------------------------

      // Title
      final Range titleRange = sheet.getRangeByIndex(1, 1);
      titleRange.setText('Outbound Fulfilled Details Report');
      titleRange.cellStyle
        ..fontSize = 16
        ..bold = true
        ..hAlign = HAlignType.left;

      // Subtitle
      final Range subTitleRange = sheet.getRangeByIndex(2, 1);
      String subTitleText =
          'WMS Outbound Fulfilled Detailed View As On : $formattedToday';
      if (searchbuttonnnnnnnnnnnnnnnn &&
          fromDateController.text.isNotEmpty &&
          endDateController.text.isNotEmpty) {
        subTitleText =
            'WMS Outbound Fulfilled Detailed View From : ${fromDateController.text} To : ${endDateController.text}';
      }
      subTitleRange.setText(subTitleText);
      subTitleRange.cellStyle
        ..fontSize = 12
        ..italic = true
        ..hAlign = HAlignType.left;

      // Define Column Headers
      final List<String> itemHeaders = [
        'Invoice No',
        'Item Code',
        'Description',
        'Dispatched Qty',
      ];

      // Global Item Headers at Row 4
      for (int i = 0; i < itemHeaders.length; i++) {
        final Range headerCell = sheet.getRangeByIndex(4, i + 1);
        headerCell.setText(itemHeaders[i]);
        headerCell.cellStyle
          ..backColor = '#E7F3FD'
          ..bold = true
          ..borders.all.lineStyle = LineStyle.thin;
      }
      int currentRow = 5;

      for (var dispatch in filteredExportData) {
        // Master Row
        final String reqNo = dispatch['reqno']?.toString() ?? '';
        final String cusName = dispatch['cusname']?.toString() ?? '';
        final String cusNo = dispatch['cusno']?.toString() ?? '';
        final String salesmanName = dispatch['salesmanName']?.toString() ?? '';
        final String salesmanNo = dispatch['salesman']?.toString() ?? '';
        final String dateStr = dispatch['date']?.toString() ?? '';
        String formattedDate = '';
        try {
          if (dateStr.isNotEmpty) {
            formattedDate =
                DateFormat('MMM-dd-yyyy').format(DateTime.parse(dateStr));
          }
        } catch (_) {}

        String headerText =
            "REQUEST NO: $reqNo  |  CUSTOMER: $cusName ($cusNo)  |  SALESMAN: $salesmanName ($salesmanNo)  |  DATE: $formattedDate";

        final Range masterRange = sheet.getRangeByIndex(
            currentRow, 1, currentRow, itemHeaders.length);
        masterRange.merge();
        masterRange.setText(headerText);
        masterRange.cellStyle
          ..backColor = '#FFFFCC' // Light Yellow/Gold for distinction
          ..bold = true
          ..borders.all.lineStyle = LineStyle.thin;

        currentRow++;

        // Items
        if (dispatch['items'] != null && dispatch['items'] is List) {
          for (var item in dispatch['items']) {
            int col = 1;

            // Invoice No
            sheet
                .getRangeByIndex(currentRow, col++)
                .setText(item['invoice_no']?.toString() ?? '');

            // Item Code
            sheet
                .getRangeByIndex(currentRow, col++)
                .setText(item['inventory_item_id']?.toString() ?? '');

            // Description
            sheet
                .getRangeByIndex(currentRow, col++)
                .setText(item['item_description']?.toString() ?? '');

            // Quantities (Numbers)
            void setNum(String key) {
              double val = double.tryParse(item[key]?.toString() ?? '0') ?? 0;
              final cell = sheet.getRangeByIndex(currentRow, col++);
              cell.setNumber(val);
              cell.numberFormat = (val % 1 == 0) ? '0' : '#,##0.00';
            }

            setNum('previous_truck_qty');

            // Borders
            sheet
                .getRangeByIndex(currentRow, 1, currentRow, itemHeaders.length)
                .cellStyle
                .borders
                .all
                .lineStyle = LineStyle.thin;

            currentRow++;
          }
        }
      }

      // 6. Professional Column Width Adjustments
      // Use explicit widths instead of autoFit to prevent "very bigger" columns

      // Col 1: Invoice No
      sheet.getRangeByIndex(1, 1).columnWidth = 25;

      // Col 2: Item Code
      sheet.getRangeByIndex(1, 2).columnWidth = 25;

      // Col 3: Description (Wrap text is enabled, so keep it reasonable width)
      sheet.getRangeByIndex(1, 3).columnWidth = 60;

      // Col 4: Ref No / Undel ID
      sheet.getRangeByIndex(1, 4).columnWidth = 25;

      // Col 5 to 10: Quantity Columns (Small width)
      for (int i = 5; i <= 10; i++) {
        sheet.getRangeByIndex(1, i).columnWidth = 15;
      }

      // Save
      final List<int> bytes = workbook.saveAsStream();
      String timestamp =
          '$formattedToday Time ${today.hour.toString().padLeft(2, '0')}hh-${today.minute.toString().padLeft(2, '0')}mm-${today.second.toString().padLeft(2, '0')}ss';

      if (kIsWeb) {
        final blob = base64.encode(bytes);
        AnchorElement(
          href: 'data:application/octet-stream;charset=utf-16le;base64,$blob',
        )
          ..setAttribute('download',
              'Outbound Fulfilled Detailed Report ($timestamp).xlsx')
          ..click();
      } else {
        final String path = (await getApplicationSupportDirectory()).path;
        final String fileName = Platform.isWindows
            ? '$path\\Outbound Fulfilled Detailed Report ($timestamp).xlsx'
            : '$path/Outbound Fulfilled Detailed Report ($timestamp).xlsx';

        final File file = File(fileName);
        await file.writeAsBytes(bytes, flush: true);
        OpenFile.open(fileName);
      }

      Navigator.of(context).pop(); // Success
    } catch (e) {
      Navigator.of(context).pop(); // Error
      print('Error in createExcelDetails: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error exporting details: $e')),
      );
    } finally {
      workbook.dispose();
    }
  }
}

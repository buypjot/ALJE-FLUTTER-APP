import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_core/theme.dart';

class ShipmentView extends StatefulWidget {
  final Function togglePage;

  const ShipmentView(this.togglePage, {super.key});

  @override
  State<ShipmentView> createState() => _ShipmentViewState();
}

class _ShipmentViewState extends State<ShipmentView> {
  List<Map<String, dynamic>> bayanList = [];
  List<Map<String, dynamic>> filteredBayanList = [];
  Map<String, List<String>> containerStatusMap = {};
  Map<String, Set<String>> containersWithGatePassMap = {};
  Map<String, List<String>> allContainersMap = {};
  Map<String, int> containerCountMap = {};
  bool isLoading = true;
  TextEditingController searchController = TextEditingController();
  DateTime? fromDate;
  DateTime? toDate;
  final DateFormat dateFormatter = DateFormat('yyyy-MM-dd');
  late BayanDataSource bayanDataSource;
  final int _rowsPerPage = 10;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    fetchShipmentDataList();
  }

  Future<void> fetchShipmentDataList() async {
    final IpAddress = await getActiveInbound_IpAddress();
    String apiUrl = "$IpAddress/get_inbound-shipments/";

    try {
      final response = await http.get(Uri.parse("$apiUrl"));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> fetchedData = data['data'];

        setState(() {
          bayanList = fetchedData
              .map((item) => {
                    'Doc.No': item['DOC_NO'].toString(),
                    'Bayan No': item['BAYAN_NO'] ?? '',
                    'Supplier': item['SUPPLIER_NAME'] ?? '',
                    'Supplier_No': item['SUPPLIER_NO'] ?? '',
                    'Container No': item['CONTAINER_NO'] ?? '',
                    'Total Containers':
                        item['CONTAINER_COUNT']?.toString() ?? '0',
                    'Clearance Date': item['CLEARANCE_DATE'] ?? '',
                    'BL Date': item['BL_DATE'] ?? '',
                    'Bayan Date': item['BAYAN_DATE'] ?? '',
                    'ETD Date': item['ETD_DATE'] ?? '',
                    'ETA Date': item['ETA_DATE'] ?? '',
                    'POD': item['POD'] ?? '',
                    'POL': item['POL'] ?? '',
                    'Date': item['DATE'] ?? '',
                    'Master PL': item['MASTER_PL'] ?? '',
                    'House PL': item['HOUSE_PL'] ?? '',
                  })
              .toList();
          filteredBayanList = List.from(bayanList);

          _fetchContainerStatusForAllDocs();
        });
      } else {
        throw Exception("Failed to load Bayans");
      }
    } catch (e) {
      print("Error fetching Bayans: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _fetchContainerStatusForAllDocs() async {
    final IpAddress = await getActiveInbound_IpAddress();

    containerStatusMap.clear();
    containersWithGatePassMap.clear();
    allContainersMap.clear();
    containerCountMap.clear();

    await _fetchAllContainersWithGatePass();

    for (var bayan in bayanList) {
      String docNo = bayan['Doc.No']?.toString() ?? '';

      if (docNo.isNotEmpty && !containerStatusMap.containsKey(docNo)) {
        await _fetchContainerAvailabilityForDoc(docNo);
      }
    }

    setState(() {
      bayanDataSource = BayanDataSource(
        bayanData: _getPaginatedData(filteredBayanList),
        containerStatusMap: containerStatusMap,
        allContainersMap: allContainersMap,
        containerCountMap: containerCountMap,
      );
      isLoading = false;
    });
  }

  Future<void> _fetchAllContainersWithGatePass() async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final url = '$IpAddress/get_all_inbound_gatepass/';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);

        for (var gatepass in data) {
          final docNo = gatepass['Doc_No']?.toString() ?? '';
          final containerNo = gatepass['Container_No']?.toString() ?? '';

          if (docNo.isNotEmpty && containerNo.isNotEmpty) {
            if (!containersWithGatePassMap.containsKey(docNo)) {
              containersWithGatePassMap[docNo] = Set<String>();
            }

            // Split by comma in case of multiple containers in one gatepass
            if (containerNo.contains(',')) {
              final List<String> parts = containerNo
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              containersWithGatePassMap[docNo]!.addAll(parts);
            } else {
              containersWithGatePassMap[docNo]!.add(containerNo.trim());
            }
          }
        }
      }
    } catch (e) {
      print('Error fetching all containers with gatepass: $e');
    }
  }

  Future<void> _fetchContainerAvailabilityForDoc(String docNo) async {
    try {
      List<String> allContainers = await _fetchAllContainersForDoc(docNo);

      allContainersMap[docNo] = allContainers;
      containerCountMap[docNo] = allContainers.length;

      Set<String> containersWithGatePass =
          containersWithGatePassMap[docNo] ?? Set<String>();

      List<String> availableContainers = allContainers
          .where((container) => !containersWithGatePass.contains(container))
          .toList();

      containerStatusMap[docNo] = availableContainers;

      print('📊 Container Availability for Doc $docNo:');
      print('   Total Containers: ${allContainers.length}');
      print('   Available Containers: ${availableContainers.length}');
    } catch (e) {
      print("Error fetching container availability for doc $docNo: $e");
      containerStatusMap[docNo] = [];
      allContainersMap[docNo] = [];
      containerCountMap[docNo] = 0;
    }
  }

  Future<List<String>> _fetchAllContainersForDoc(String docNo) async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      String apiUrl = "$IpAddress/get_shipment-details-by-docno/?doc_no=$docNo";

      final response = await http.get(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          List<String> allContainers = [];

          if ((data['bayans'] as List).isNotEmpty) {
            for (var bayan in (data['bayans'] as List)) {
              final bayanContainers = (bayan['containers'] as List)
                  .map<String>((c) => c['container_no']?.toString() ?? '')
                  .where((c) => c.isNotEmpty)
                  .toList();
              allContainers.addAll(bayanContainers);
            }

            allContainers = allContainers.toSet().toList();
          }

          return allContainers;
        }
      }
      return [];
    } catch (e) {
      print("Error fetching containers for doc $docNo: $e");
      return [];
    }
  }

  List<Map<String, dynamic>> _getPaginatedData(
      List<Map<String, dynamic>> data) {
    final startIndex = (_currentPage - 1) * _rowsPerPage;
    final endIndex = startIndex + _rowsPerPage;
    return data.sublist(
        startIndex, endIndex > data.length ? data.length : endIndex);
  }

  void _navigateToBayanDetails(
      BuildContext context, String bayanNo, String docNo) {
    List<String> availableContainers = containerStatusMap[docNo] ?? [];
    List<String> allContainers = allContainersMap[docNo] ?? [];

    if (availableContainers.isEmpty) {
      if (allContainers.isEmpty) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('No Containers'),
            content: const Text('No containers found for this document.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      } else {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('All Containers Processed'),
            content: const Text(
                'All containers for this document have already been processed with gatepasses.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } else {
      widget.togglePage(bayanNo, docNo);
    }
  }

  void _filterBayans() {
    setState(() {
      filteredBayanList = bayanList.where((bayan) {
        final searchTerm = searchController.text.toLowerCase();
        final matchesSearch = bayan['Bayan No']
                .toString()
                .toLowerCase()
                .contains(searchTerm) ||
            bayan['Doc.No'].toString().toLowerCase().contains(searchTerm) ||
            bayan['Supplier'].toString().toLowerCase().contains(searchTerm) ||
            bayan['Container No']
                .toString()
                .toLowerCase()
                .contains(searchTerm) ||
            bayan['Master PL'].toString().toLowerCase().contains(searchTerm) ||
            bayan['House PL'].toString().toLowerCase().contains(searchTerm);

        if (fromDate != null && toDate != null) {
          try {
            final bayanDate =
                bayan['Date'] != null ? DateTime.parse(bayan['Date']) : null;
            if (bayanDate == null) return matchesSearch;

            final matchesDate = bayanDate
                    .isAfter(fromDate!.subtract(const Duration(days: 1))) &&
                bayanDate.isBefore(toDate!.add(const Duration(days: 1)));
            return matchesSearch && matchesDate;
          } catch (e) {
            return matchesSearch;
          }
        }
        return matchesSearch;
      }).toList();

      _currentPage = 1;
      bayanDataSource = BayanDataSource(
        bayanData: _getPaginatedData(filteredBayanList),
        containerStatusMap: containerStatusMap,
        allContainersMap: allContainersMap,
        containerCountMap: containerCountMap,
      );
      bayanDataSource.notifyListeners();
    });
  }

  Future<void> _selectFromDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: fromDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != fromDate) {
      setState(() {
        fromDate = picked;
        _filterBayans();
      });
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: toDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != toDate) {
      setState(() {
        toDate = picked;
        _filterBayans();
      });
    }
  }

  Widget _buildMobileCard(Map<String, dynamic> bayan) {
    String docNo = bayan['Doc.No']?.toString() ?? '';
    List<String> availableContainers = containerStatusMap[docNo] ?? [];
    List<String> allContainers = allContainersMap[docNo] ?? [];
    bool hasAvailableContainers = availableContainers.isNotEmpty;
    bool hasContainers = allContainers.isNotEmpty;
    int totalContainers = allContainers.length;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      elevation: 2,
      child: InkWell(
        onTap: hasAvailableContainers
            ? () => _navigateToBayanDetails(context, bayan['Bayan No']!, docNo)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text('Bayan No: ${bayan['Bayan No']}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        overflow: TextOverflow.ellipsis),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: hasAvailableContainers
                          ? Colors.blue[800]!.withOpacity(0.1)
                          : Colors.grey[300]!.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: hasAvailableContainers
                            ? Colors.blue[800]!
                            : Colors.grey[400]!,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      hasAvailableContainers
                          ? 'View'
                          : hasContainers
                              ? 'No Available'
                              : 'No Containers',
                      style: TextStyle(
                        color: hasAvailableContainers
                            ? Colors.blue[800]
                            : hasContainers
                                ? Colors.red[600]
                                : Colors.grey[600],
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Doc No: ${bayan['Doc.No']}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              const SizedBox(height: 8),
              Text('Container No: ${bayan['Container No']}',
                  style: TextStyle(
                      color: Colors.blue[700],
                      fontSize: 12,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text('Supplier: ${bayan['Supplier']}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              Text('Date: ${bayan['Date']}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total: $totalContainers',
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pending: ${availableContainers.length}',
                        style: TextStyle(
                          color: hasAvailableContainers
                              ? Colors.green[700]
                              : Colors.red[600],
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  if (!hasAvailableContainers && hasContainers)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.orange[200]!),
                      ),
                      child: Text(
                        'All processed',
                        style: TextStyle(
                          color: Colors.orange[700],
                          fontSize: 10,
                        ),
                      ),
                    ),
                  if (!hasContainers)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Text(
                        'No containers',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaginationControls() {
    final totalPages = (filteredBayanList.length / _rowsPerPage).ceil();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _currentPage > 1
                ? () {
                    setState(() {
                      _currentPage--;
                      bayanDataSource = BayanDataSource(
                        bayanData: _getPaginatedData(filteredBayanList),
                        containerStatusMap: containerStatusMap,
                        allContainersMap: allContainersMap,
                        containerCountMap: containerCountMap,
                      );
                      bayanDataSource.notifyListeners();
                    });
                  }
                : null,
          ),
          Text('Page ${totalPages == 0 ? 0 : _currentPage} of $totalPages'),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _currentPage < totalPages
                ? () {
                    setState(() {
                      _currentPage++;
                      bayanDataSource = BayanDataSource(
                        bayanData: _getPaginatedData(filteredBayanList),
                        containerStatusMap: containerStatusMap,
                        allContainersMap: allContainersMap,
                        containerCountMap: containerCountMap,
                      );
                      bayanDataSource.notifyListeners();
                    });
                  }
                : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          // AppBar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.view_agenda, color: Colors.blue[800]),
                    const SizedBox(width: 8),
                    Text(
                      Responsive.isMobile(context) ? '' : 'Shipment View',
                      style: TextStyle(
                        fontSize: Responsive.isMobile(context) ? 13 : 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: Row(
                            children: [
                              Image.asset(
                                "assets/images/user.png",
                                height: 30,
                                width: 30,
                                fit: BoxFit.cover,
                              ),
                              const SizedBox(width: 8),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    saveloginname ?? 'Loading...',
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    "$saveloginrole ( $saveloginno )" ??
                                        'Loading...',
                                    style: const TextStyle(
                                        fontSize: 13, color: Colors.grey),
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
          ),
          // Main Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      children: [
                        // Search and Filter Row
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: searchController,
                                      onChanged: (value) => _filterBayans(),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Search by Bayan No, Doc No, Supplier, BL...',
                                        hintStyle: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey[500]),
                                        border: InputBorder.none,
                                        prefixIcon: Icon(Icons.search,
                                            color: Colors.grey[500]),
                                        suffixIcon: searchController
                                                .text.isNotEmpty
                                            ? IconButton(
                                                icon: const Icon(Icons.clear,
                                                    size: 18),
                                                onPressed: () {
                                                  searchController.clear();
                                                  _filterBayans();
                                                },
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        const Text('Date Range:',
                                            style: TextStyle(fontSize: 13)),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12),
                                            side: BorderSide(
                                                color: Colors.grey[300]!),
                                          ),
                                          onPressed: () =>
                                              _selectFromDate(context),
                                          child: Text(
                                            fromDate != null
                                                ? dateFormatter
                                                    .format(fromDate!)
                                                : 'From Date',
                                            style:
                                                const TextStyle(fontSize: 13),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12),
                                            side: BorderSide(
                                                color: Colors.grey[300]!),
                                          ),
                                          onPressed: () =>
                                              _selectToDate(context),
                                          child: Text(
                                            toDate != null
                                                ? dateFormatter.format(toDate!)
                                                : 'To Date',
                                            style:
                                                const TextStyle(fontSize: 13),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        if (fromDate != null || toDate != null)
                                          IconButton(
                                            icon: const Icon(Icons.clear,
                                                size: 18),
                                            onPressed: () {
                                              setState(() {
                                                fromDate = null;
                                                toDate = null;
                                                _filterBayans();
                                              });
                                            },
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Results count and export
                        Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Text(
                              '${filteredBayanList.length} records found',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Bayan Table or Cards
                        Expanded(
                          child: Responsive.isMobile(context)
                              ? ListView.builder(
                                  itemCount:
                                      _getPaginatedData(filteredBayanList)
                                          .length,
                                  itemBuilder: (context, index) {
                                    final bayan = _getPaginatedData(
                                        filteredBayanList)[index];
                                    return _buildMobileCard(bayan);
                                  },
                                )
                              : Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.grey.withOpacity(0.1),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: SfDataGridTheme(
                                          data: SfDataGridThemeData(
                                            headerColor: Colors.blue[50],
                                            gridLineColor: Colors.grey[200]!,
                                            gridLineStrokeWidth: 1,
                                          ),
                                          child: SfDataGrid(
                                            source: bayanDataSource,
                                            columnWidthMode:
                                                ColumnWidthMode.fill,
                                            gridLinesVisibility:
                                                GridLinesVisibility.horizontal,
                                            headerGridLinesVisibility:
                                                GridLinesVisibility.both,
                                            allowSorting: true,
                                            allowFiltering: false,
                                            selectionMode: SelectionMode.single,
                                            onCellTap: (DataGridCellTapDetails
                                                details) {
                                              if (details
                                                      .rowColumnIndex.rowIndex >
                                                  0) {
                                                final index = details
                                                        .rowColumnIndex
                                                        .rowIndex -
                                                    1;
                                                if (index >= 0 &&
                                                    index <
                                                        _getPaginatedData(
                                                                filteredBayanList)
                                                            .length) {
                                                  final bayan =
                                                      _getPaginatedData(
                                                              filteredBayanList)[
                                                          index];
                                                  String docNo = bayan['Doc.No']
                                                          ?.toString() ??
                                                      '';
                                                  List<String>
                                                      availableContainers =
                                                      containerStatusMap[
                                                              docNo] ??
                                                          [];
                                                  List<String> allContainers =
                                                      allContainersMap[docNo] ??
                                                          [];

                                                  if (availableContainers
                                                      .isNotEmpty) {
                                                    _navigateToBayanDetails(
                                                        context,
                                                        bayan['Bayan No']!,
                                                        docNo);
                                                  } else {
                                                    if (allContainers.isEmpty) {
                                                      showDialog(
                                                        context: context,
                                                        builder: (context) =>
                                                            AlertDialog(
                                                          title: const Text(
                                                              'No Containers'),
                                                          content: const Text(
                                                              'No containers found for this document.'),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                      context),
                                                              child: const Text(
                                                                  'OK'),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    } else {
                                                      showDialog(
                                                        context: context,
                                                        builder: (context) =>
                                                            AlertDialog(
                                                          title: const Text(
                                                              'All Containers Processed'),
                                                          content: const Text(
                                                              'All containers for this document have already been processed with gatepasses.'),
                                                          actions: [
                                                            TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                      context),
                                                              child: const Text(
                                                                  'OK'),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    }
                                                  }
                                                }
                                              }
                                            },
                                            columns: [
                                              GridColumn(
                                                columnName: 'Doc No',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: const Text('Doc No',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                width: 150,
                                              ),
                                              GridColumn(
                                                columnName: 'Bayan No',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: const Text('Bayan No',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                minimumWidth: 150,
                                                maximumWidth: 250,
                                              ),
                                              GridColumn(
                                                columnName: 'Supplier',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: const Text('Supplier',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                minimumWidth: 250,
                                                maximumWidth: 400,
                                              ),
                                              GridColumn(
                                                columnName: 'Date',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: const Text('Date',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                width: 150,
                                              ),
                                              GridColumn(
                                                columnName: 'Total Containers',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment: Alignment.center,
                                                  child: const Text('Total',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                width: 80,
                                              ),
                                              GridColumn(
                                                columnName: 'Pending',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment: Alignment.center,
                                                  child: const Text('Pending',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                width: 100,
                                              ),
                                              GridColumn(
                                                columnName: 'Status',
                                                label: Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  alignment: Alignment.center,
                                                  child: const Text('Status',
                                                      overflow: TextOverflow
                                                          .ellipsis),
                                                ),
                                                width: 140,
                                              ),
                                            ],
                                          ),
                                        ), // SfDataGridTheme
                                      ), // Expanded
                                    ],
                                  ), // Column
                                ), // Container
                        ),
                        _buildPaginationControls(),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class BayanDataSource extends DataGridSource {
  List<Map<String, dynamic>> _originalData = [];
  final Map<String, List<String>> _containerStatusMap;
  final Map<String, List<String>> _allContainersMap;
  final Map<String, int> _containerCountMap;

  BayanDataSource({
    required List<Map<String, dynamic>> bayanData,
    required Map<String, List<String>> containerStatusMap,
    required Map<String, List<String>> allContainersMap,
    required Map<String, int> containerCountMap,
  })  : _containerStatusMap = containerStatusMap,
        _allContainersMap = allContainersMap,
        _containerCountMap = containerCountMap {
    _originalData = bayanData;

    _bayanData = bayanData.map<DataGridRow>((e) {
      String docNo = e['Doc.No']?.toString() ?? '';
      List<String> availableContainers = _containerStatusMap[docNo] ?? [];
      int totalContainers = _containerCountMap[docNo] ?? 0;
      bool hasContainers = totalContainers > 0;
      bool hasAvailableContainers = availableContainers.isNotEmpty;

      String statusText;
      if (!hasContainers) {
        statusText = 'No Containers';
      } else if (!hasAvailableContainers) {
        statusText = 'No Available';
      } else {
        statusText = 'View Available';
      }

      return DataGridRow(cells: [
        DataGridCell<String>(columnName: 'Doc No', value: e['Doc.No'] ?? ''),
        DataGridCell<String>(
            columnName: 'Bayan No', value: e['Bayan No'] ?? ''),
        DataGridCell<String>(
            columnName: 'Supplier', value: e['Supplier'] ?? ''),
        DataGridCell<String>(columnName: 'Date', value: e['Date'] ?? ''),
        DataGridCell<String>(
            columnName: 'Total Containers', value: totalContainers.toString()),
        DataGridCell<String>(
            columnName: 'Pending',
            value: availableContainers.length.toString()),
        DataGridCell<String>(columnName: 'Status', value: statusText),
      ]);
    }).toList();
  }

  List<DataGridRow> _bayanData = [];

  @override
  List<DataGridRow> get rows => _bayanData;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    int rowIndex = rows.indexOf(row);

    Map<String, dynamic> originalData = {};
    if (rowIndex >= 0 && rowIndex < _originalData.length) {
      originalData = _originalData[rowIndex];
    }

    String docNo = originalData['Doc.No']?.toString() ?? '';
    String supplierNo = originalData['Supplier_No']?.toString() ?? 'N/A';
    int totalContainers = _containerCountMap[docNo] ?? 0;
    List<String> availableContainers = _containerStatusMap[docNo] ?? [];
    bool hasContainers = totalContainers > 0;
    bool hasAvailableContainers = availableContainers.isNotEmpty;
    int availableCount = availableContainers.length;

    return DataGridRowAdapter(
        cells: row.getCells().map<Widget>((e) {
      // Bayan No column - with tooltip
      if (e.columnName == 'Bayan No') {
        return Tooltip(
          message: e.value.toString(),
          waitDuration: const Duration(milliseconds: 500),
          showDuration: const Duration(seconds: 2),
          child: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.all(8),
            child: Text(
              e.value.toString(),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[800],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }

      // Supplier column - with tooltip
      if (e.columnName == 'Supplier') {
        return Tooltip(
          message: '${e.value.toString()}\nSupplier No: $supplierNo',
          waitDuration: const Duration(milliseconds: 500),
          showDuration: const Duration(seconds: 2),
          child: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.all(8),
            child: Text(
              e.value.toString(),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[800],
              ),
            ),
          ),
        );
      }

      // Total Containers column
      if (e.columnName == 'Total Containers') {
        return Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.blue[300]!),
            ),
            child: Text(
              totalContainers.toString(),
              style: TextStyle(
                fontSize: 12,
                color: Colors.blue[800],
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }

      // Available Containers column
      if (e.columnName == 'Pending') {
        Color containerColor;
        Color textColor;

        if (!hasContainers) {
          containerColor = Colors.grey[50]!;
          textColor = Colors.grey[600]!;
        } else if (!hasAvailableContainers) {
          containerColor = Colors.red[50]!;
          textColor = Colors.red[800]!;
        } else {
          containerColor = Colors.green[50]!;
          textColor = Colors.green[800]!;
        }

        return Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: textColor.withOpacity(0.5),
                width: 1,
              ),
            ),
            child: Text(
              availableCount.toString(),
              style: TextStyle(
                fontSize: 12,
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }

      // Status column
      if (e.columnName == 'Status') {
        Color containerColor;
        Color borderColor;
        Color textColor;
        String displayText;

        if (!hasContainers) {
          containerColor = Colors.grey[100]!;
          borderColor = Colors.grey[400]!;
          textColor = Colors.grey[600]!;
          displayText = 'No Containers';
        } else if (!hasAvailableContainers) {
          containerColor = Colors.red[50]!;
          borderColor = Colors.red[300]!;
          textColor = Colors.red[600]!;
          displayText = 'No Available';
        } else {
          containerColor = Colors.blue[50]!;
          borderColor = Colors.blue[800]!;
          textColor = Colors.blue[800]!;
          displayText = 'View Available';
        }

        return Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: containerColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: borderColor,
                width: 1,
              ),
            ),
            child: Text(
              displayText,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }

      // Default column styling
      return Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.all(8),
        child: Text(
          e.value.toString(),
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey[800],
          ),
        ),
      );
    }).toList());
  }
}

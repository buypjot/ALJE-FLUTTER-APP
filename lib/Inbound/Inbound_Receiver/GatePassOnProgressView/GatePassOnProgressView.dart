import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:syncfusion_flutter_core/theme.dart';

class GatePassOnProgressView extends StatefulWidget {
  const GatePassOnProgressView({super.key});

  @override
  State<GatePassOnProgressView> createState() => _GatePassOnProgressViewState();
}

class _GatePassOnProgressViewState extends State<GatePassOnProgressView> {
  List<Map<String, dynamic>> reportData = [];
  List<Map<String, dynamic>> filteredData = [];
  bool isLoading = true;
  String? saveloginname;
  String? saveloginno;
  String? saveloginrole;
  TextEditingController searchController = TextEditingController();
  DateTime? fromDate;
  DateTime? toDate;
  String? _selectedStatusFilter; // Added status filter variable
  late GatePassDataSource reportDataSource;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _fetchData();
  }

  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown User';
      saveloginno = prefs.getString('salesloginno') ?? 'Unknown';
      saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Role';
    });
  }

  Future<void> _fetchData() async {
    try {
      setState(() => isLoading = true);
      final ipAddress = await getActiveInbound_IpAddress();
      if (ipAddress == null) {
        throw Exception(
            "Server IP not configured. Please check connection settings.");
      }

      // 1. Fetch All Shipments
      final shipmentsUrl = "$ipAddress/get_inbound-shipments/";
      final shipmentsResponse = await http.get(Uri.parse(shipmentsUrl));

      if (shipmentsResponse.statusCode != 200) {
        throw Exception(
            "Failed to load shipments: ${shipmentsResponse.statusCode}");
      }

      final shipmentsJson = json.decode(shipmentsResponse.body);
      final List<dynamic> shipments = shipmentsJson['data'] ?? [];

      // 2. Fetch All GatePasses
      final gatePassesUrl = '$ipAddress/get_all_inbound_gatepass/';
      final gatePassesResponse = await http.get(Uri.parse(gatePassesUrl));

      if (gatePassesResponse.statusCode != 200) {
        throw Exception(
            "Failed to load gatepasses: ${gatePassesResponse.statusCode}");
      }

      final List<dynamic> gatePasses = json.decode(gatePassesResponse.body);

      // Create a map of existing gatepasses by Container_No
      Map<String, dynamic> gatePassMap = {};
      for (var gp in gatePasses) {
        final containerNo = gp['Container_No']?.toString() ?? '';
        if (containerNo.isNotEmpty) {
          gatePassMap[containerNo] = gp;
        }
      }

      // 3. Process each shipment to get containers and statuses
      List<Map<String, dynamic>> results = [];

      // To optimize, we'll fetch details for unique Doc_Nos
      Set<String> uniqueDocNos = shipments
          .map((s) => s['DOC_NO']?.toString() ?? '')
          .where((d) => d.isNotEmpty)
          .toSet();

      Map<String, List<String>> docContainers = {};

      // Fetch container details for all relevant documents
      // Batch processing to avoid overwhelming the server
      final List<String> docNoList = uniqueDocNos.toList();
      const int batchSize = 5;
      for (int i = 0; i < docNoList.length; i += batchSize) {
        final batch = docNoList.sublist(
            i,
            i + batchSize > docNoList.length
                ? docNoList.length
                : i + batchSize);
        await Future.wait(batch.map((docNo) async {
          try {
            final detailsUrl =
                "$ipAddress/get_shipment-details-by-docno/?doc_no=$docNo";
            final detailsResponse = await http
                .get(Uri.parse(detailsUrl))
                .timeout(const Duration(seconds: 15));
            if (detailsResponse.statusCode == 200) {
              final data = json.decode(detailsResponse.body);
              if (data['success'] == true) {
                List<String> containers = [];
                for (var bayan in (data['bayans'] as List)) {
                  final bayanContainers = (bayan['containers'] as List)
                      .map<String>((c) => c['container_no']?.toString() ?? '')
                      .where((c) => c.isNotEmpty)
                      .toList();
                  containers.addAll(bayanContainers);
                }
                docContainers[docNo] = containers.toSet().toList();
              }
            }
          } catch (e) {
            print("Error fetching containers for doc $docNo: $e");
          }
        }));
      }

      // Combine information
      for (var shipment in shipments) {
        final docNo = shipment['DOC_NO']?.toString() ??
            shipment['Doc.No']?.toString() ??
            '';
        final supplierNo = shipment['SUPPLIER_NO']?.toString() ??
            shipment['Supplier_No']?.toString() ??
            'N/A';
        final supplierName = shipment['SUPPLIER_NAME']?.toString() ??
            shipment['Supplier']?.toString() ??
            'N/A';
        final rawDate =
            shipment['DATE']?.toString() ?? shipment['Date']?.toString() ?? '';

        DateTime? shipmentDate;
        if (rawDate.isNotEmpty) {
          try {
            if (rawDate.contains('-')) {
              if (rawDate.split('-')[0].length == 4) {
                shipmentDate = DateFormat('yyyy-MM-dd').parse(rawDate);
              } else {
                shipmentDate = DateFormat('dd-MM-yyyy').parse(rawDate);
              }
            } else if (rawDate.contains('/')) {
              shipmentDate = DateFormat('MM/dd/yyyy').parse(rawDate);
            }
          } catch (e) {
            print("Error parsing date $rawDate: $e");
          }
        }

        final containers = docContainers[docNo] ?? [];

        for (var containerNo in containers) {
          final gatePass = gatePassMap[containerNo];
          String status = '';

          if (gatePass == null) {
            status = 'GatePass Pending';
          } else {
            final apiStatus = gatePass['Status']?.toString() ?? '';
            if (apiStatus == 'Product_Scanned_Finished') {
              continue;
            } else if (apiStatus == 'Container_QC') {
              status = 'Scanning Pending';
            } else {
              status = 'Container QC Pending';
            }
          }

          results.add({
            'docno': docNo,
            'containerno': containerNo,
            'supplierno': supplierNo,
            'suppliername': supplierName,
            'status': status,
            'date': shipmentDate,
            'displayDate': rawDate,
          });
        }
      }

      if (mounted) {
        setState(() {
          reportData = results;
          filteredData = List.from(results);
          reportDataSource = GatePassDataSource(data: filteredData);
          isLoading = false;
        });
      }
    } catch (e) {
      print("Error fetching report data: $e");
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _applyAllFilters() {
    final query = searchController.text.toLowerCase();

    setState(() {
      filteredData = reportData.where((item) {
        final matchesSearch = query.isEmpty ||
            item['docno'].toString().toLowerCase().contains(query) ||
            item['containerno'].toString().toLowerCase().contains(query) ||
            item['supplierno'].toString().toLowerCase().contains(query) ||
            item['suppliername'].toString().toLowerCase().contains(query) ||
            item['status'].toString().toLowerCase().contains(query);

        bool matchesDate = true;
        if (item['date'] != null && item['date'] is DateTime) {
          DateTime itemDate = item['date'];
          if (fromDate != null && itemDate.isBefore(fromDate!))
            matchesDate = false;
          if (toDate != null &&
              itemDate.isAfter(toDate!.add(const Duration(days: 1))))
            matchesDate = false;
        } else if (fromDate != null || toDate != null) {
          matchesDate = false;
        }

        // Status Filter
        bool matchesStatus = _selectedStatusFilter == null ||
            item['status'] == _selectedStatusFilter;

        return matchesSearch && matchesDate && matchesStatus;
      }).toList();
      reportDataSource = GatePassDataSource(data: filteredData);
    });
  }

  void _filterData(String query) {
    _applyAllFilters();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.assignment_outlined, color: Colors.blue[800]),
            const SizedBox(width: 12),
            Text(
              Responsive.isMobile(context) ? '' : 'GatePass Progress Report',
              style: TextStyle(
                fontSize: Responsive.isMobile(context) ? 13 : 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          _buildUserInfo(),
        ],
      ),
      body: Column(
        children: [
          _buildFilters(),
          _buildStatusSummary(),
          Expanded(
            child: isLoading
                ? _buildLoadingState()
                : reportData.isEmpty
                    ? _buildEmptyState()
                    : _buildTable(),
          ),
        ],
      ),
    );
  }

  Widget _buildUserInfo() {
    return Padding(
      padding: const EdgeInsets.only(right: 16.0),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.blue[50],
            child: Icon(Icons.person, color: Colors.blue[800], size: 20),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                saveloginname ?? 'Loading...',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              Text(
                saveloginrole ?? '',
                style: TextStyle(fontSize: 11, color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.white,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: searchController,
                    onChanged: _filterData,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Search...',
                      hintStyle:
                          TextStyle(color: Colors.grey[500], fontSize: 12),
                      prefixIcon:
                          Icon(Icons.search, color: Colors.grey[400], size: 18),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildDateButton('From', fromDate, (date) {
                setState(() => fromDate = date);
                _applyAllFilters();
              }),
              const SizedBox(width: 4),
              const Text('-', style: TextStyle(color: Colors.grey)),
              const SizedBox(width: 4),
              _buildDateButton('To', toDate, (date) {
                setState(() => toDate = date);
                _applyAllFilters();
              }),
              const SizedBox(width: 8),
              if (fromDate != null || toDate != null)
                IconButton(
                  onPressed: () {
                    setState(() {
                      fromDate = null;
                      toDate = null;
                    });
                    _applyAllFilters();
                  },
                  icon: const Icon(Icons.close, size: 18, color: Colors.red),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Clear Dates',
                ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _fetchData,
                icon: Icon(Icons.refresh, color: Colors.blue[800], size: 20),
                tooltip: 'Refresh',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minHeight: 36, minWidth: 36),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.blue[50],
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateButton(
      String label, DateTime? date, Function(DateTime?) onSelected) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: ColorScheme.light(
                  primary: Colors.blue[800]!,
                  onSurface: Colors.black87,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) onSelected(picked);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: date != null ? Colors.blue[50] : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color:
                  date != null ? Colors.blue[200]! : const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.calendar_today,
                size: 14,
                color: date != null ? Colors.blue[800] : Colors.grey[600]),
            const SizedBox(width: 6),
            Text(
              date != null ? DateFormat('dd/MM/yy').format(date) : label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: date != null ? FontWeight.bold : FontWeight.normal,
                color: date != null ? Colors.blue[800] : Colors.grey[700],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusSummary() {
    int pending =
        reportData.where((e) => e['status'] == 'GatePass Pending').length;
    int qc =
        reportData.where((e) => e['status'] == 'Container QC Pending').length;
    int scanning =
        reportData.where((e) => e['status'] == 'Scanning Pending').length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      color: Colors.white,
      child: Row(
        children: [
          _statusCard('GatePass Pending', pending, Colors.green),
          const SizedBox(width: 12),
          _statusCard('Container QC Pending', qc, Colors.blue),
          const SizedBox(width: 12),
          _statusCard('Scanning Pending', scanning, Colors.purple),
        ],
      ),
    );
  }

  Widget _statusCard(String label, int count, Color color) {
    final isSelected = _selectedStatusFilter == label;

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            if (_selectedStatusFilter == label) {
              _selectedStatusFilter = null; // Toggle off
            } else {
              _selectedStatusFilter = label; // Select
            }
            _applyAllFilters();
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                isSelected ? color.withOpacity(0.2) : color.withOpacity(0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color : color.withOpacity(0.2),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 16,
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isSelected) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.check_circle, size: 12, color: color),
                    const SizedBox(width: 4),
                    Text(
                      'Selected',
                      style: TextStyle(
                        fontSize: 10,
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Fetching progress data...',
              style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inbox_outlined, size: 64, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text('No data available',
              style: TextStyle(color: Colors.grey[600], fontSize: 16)),
        ],
      ),
    );
  }

  Widget _buildTable() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SfDataGridTheme(
            data: SfDataGridThemeData(
              headerColor: const Color(0xFFF8FAFC),
              gridLineColor: const Color(0xFFE2E8F0),
              gridLineStrokeWidth: 1,
            ),
            child: SfDataGrid(
              source: reportDataSource,
              columnWidthMode: ColumnWidthMode.fill,
              gridLinesVisibility: GridLinesVisibility.horizontal,
              headerGridLinesVisibility: GridLinesVisibility.both,
              columns: [
                GridColumn(
                  columnName: 'docno',
                  label: _headerCell('Doc No'),
                  width: 120,
                ),
                GridColumn(
                  columnName: 'containerno',
                  label: _headerCell('Container No'),
                  width: 150,
                ),
                GridColumn(
                  columnName: 'supplierno',
                  label: _headerCell('Supplier No'),
                  width: 120,
                ),
                GridColumn(
                  columnName: 'suppliername',
                  label: _headerCell('Supplier Name'),
                ),
                GridColumn(
                  columnName: 'status',
                  label: _headerCell('Status'),
                  width: 180,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _headerCell(String label) {
    return Container(
      padding: const EdgeInsets.all(12),
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
            fontSize: 13),
      ),
    );
  }
}

class GatePassDataSource extends DataGridSource {
  GatePassDataSource({required List<Map<String, dynamic>> data}) {
    _dataRows = data.map<DataGridRow>((e) {
      return DataGridRow(cells: [
        DataGridCell<String>(columnName: 'docno', value: e['docno']),
        DataGridCell<String>(
            columnName: 'containerno', value: e['containerno']),
        DataGridCell<String>(columnName: 'supplierno', value: e['supplierno']),
        DataGridCell<String>(
            columnName: 'suppliername', value: e['suppliername']),
        DataGridCell<String>(columnName: 'status', value: e['status']),
      ]);
    }).toList();
  }

  List<DataGridRow> _dataRows = [];

  @override
  List<DataGridRow> get rows => _dataRows;

  @override
  DataGridRowAdapter buildRow(DataGridRow row) {
    return DataGridRowAdapter(
      cells: row.getCells().map<Widget>((e) {
        if (e.columnName == 'status') {
          return _buildStatusCell(e.value.toString());
        }
        return Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.all(12),
          child: Text(
            e.value.toString(),
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStatusCell(String status) {
    Color color;
    IconData icon;

    switch (status) {
      case 'GatePass Pending':
        color = Colors.green;
        icon = Icons.pending_actions;
        break;
      case 'Container QC Pending':
        color = Colors.blue;
        icon = Icons.fact_check_outlined;
        break;
      case 'Scanning Pending':
        color = Colors.purple;
        icon = Icons.qr_code_scanner;
        break;
      default:
        color = Colors.grey;
        icon = Icons.help_outline;
    }

    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.all(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              status,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

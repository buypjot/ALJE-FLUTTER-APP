import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

class PickmanScannedReport extends StatefulWidget {
  const PickmanScannedReport({super.key});

  @override
  State<PickmanScannedReport> createState() => _PickmanScannedReportState();
}

class _PickmanScannedReportState extends State<PickmanScannedReport> {
  List<dynamic> scannedData = [];
  List<Map<String, dynamic>> groupedData = [];
  bool isLoading = true;
  DateTime? fromDate;
  DateTime? toDate;
  final DateFormat dateFormatter = DateFormat('yyyy-MM-dd');
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    fetchScannedData();
  }

  Future<void> fetchScannedData() async {
    final IpAddress = await getActiveInbound_IpAddress();
    try {
      setState(() => isLoading = true);
      final response = await http.get(
        Uri.parse('$IpAddress/get_fully_scanned_pickman_details/'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          scannedData = data['matched_pickman_rows'];
          _groupData();
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching data: $e');
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading data: ${e.toString()}')),
      );
    }
  }

  void _groupData() {
    final Map<String, Map<String, dynamic>> tempGroupedData = {};

    for (var item in scannedData) {
      final key = '${item['BAYAN_NO']}_${item['PICK_MAN']}';

      if (!tempGroupedData.containsKey(key)) {
        tempGroupedData[key] = {
          'bayanNo': item['BAYAN_NO'],
          'pickman': item['PICK_MAN'],
          'assignedQty': item['ASSIGNED_QTY'],
          'date': item['DATE'],
          'totalScanned': 0,
          'items': [],
        };
      }

      tempGroupedData[key]!['totalScanned'] += item['SCANNED_QTY'] as int;
      tempGroupedData[key]!['items'].add(item);
    }

    setState(() {
      groupedData = tempGroupedData.values.toList();
    });
  }

  void filterData() {
    _groupData();

    setState(() {
      groupedData = groupedData.where((group) {
        final dateValid = fromDate == null ||
            toDate == null ||
            (DateTime.parse(group['date'])
                    .isAfter(fromDate!.subtract(const Duration(days: 1))) &&
                DateTime.parse(group['date'])
                    .isBefore(toDate!.add(const Duration(days: 1))));

        final searchValid = _searchQuery.isEmpty ||
            group['bayanNo']
                .toString()
                .toLowerCase()
                .contains(_searchQuery.toLowerCase()) ||
            group['pickman']
                .toString()
                .toLowerCase()
                .contains(_searchQuery.toLowerCase());

        return dateValid && searchValid;
      }).toList();
    });
  }

  @override
  void dispose() {
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.person_search, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Pickman Scanned Report',
                style: TextStyle(
                  fontSize: Responsive.isMobile(context) ? 13 : 16,
                  fontWeight: FontWeight.w700,
                ),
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
                              saveloginrole ?? 'Loading...',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.grey),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.refresh, color: Colors.blue[800]),
                    onPressed: fetchScannedData,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterHeader(),
          if (isLoading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (groupedData.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 48,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No data available',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Responsive.isMobile(context)
                    ? _buildMobileCardView()
                    : _buildDataTable(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileCardView() {
    return ListView.builder(
      itemCount: groupedData.length,
      itemBuilder: (context, index) {
        final group = groupedData[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          child: InkWell(
            onTap: () => _showDetailsDialog(group['items']),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Bayan No: ${group['bayanNo']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          group['date']?.toString() ?? '-',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pickman: ${group['pickman']}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildStatItem(
                        'Assigned',
                        group['assignedQty']?.toString() ?? '0',
                        Icons.assignment,
                        Colors.blue,
                      ),
                      _buildStatItem(
                        'Scanned',
                        group['totalScanned']?.toString() ?? '0',
                        Icons.check_circle,
                        Colors.green,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _showDetailsDialog(group['items']),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View Details',
                            style: TextStyle(fontSize: 12),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.chevron_right, size: 16),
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
  }

  Widget _buildStatItem(
      String label, String value, IconData icon, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDataTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              headingRowHeight: 40,
              dataRowHeight: 36,
              horizontalMargin: 16,
              columnSpacing: 20,
              headingTextStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
              headingRowColor: MaterialStateProperty.resolveWith<Color>(
                (states) => buttonColor,
              ),
              dataTextStyle: const TextStyle(fontSize: 13),
              columns: const [
                DataColumn(label: Text('Bayan No')),
                DataColumn(label: Text('Pickman')),
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Assigned')),
                DataColumn(label: Text('Scanned')),
                DataColumn(label: Text('Actions')),
              ],
              rows: groupedData.map((group) {
                return DataRow(
                  cells: [
                    DataCell(
                      Text(
                        group['bayanNo']?.toString() ?? '-',
                        style: const TextStyle(
                            fontWeight: FontWeight.w500, fontSize: 12),
                      ),
                    ),
                    DataCell(Text(
                      group['pickman']?.toString() ?? '-',
                      style: TextStyle(fontSize: 12),
                    )),
                    DataCell(Text(
                      group['date']?.toString() ?? '-',
                      style: TextStyle(fontSize: 12),
                    )),
                    DataCell(Text(
                      group['assignedQty']?.toString() ?? '0',
                      style: TextStyle(fontSize: 12),
                    )),
                    DataCell(Text(
                      group['totalScanned']?.toString() ?? '0',
                      style: TextStyle(fontSize: 12),
                    )),
                    DataCell(
                      IconButton(
                        icon: const Icon(Icons.visibility, size: 18),
                        onPressed: () => _showDetailsDialog(group['items']),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'View details',
                      ),
                    ),
                  ],
                );
              }).toList(),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300, width: 0.5),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFilterHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border:
            const Border(bottom: BorderSide(color: Colors.grey, width: 0.5)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'Search by Bayan No or Pickman...',
                      hintStyle:
                          const TextStyle(fontSize: 12, color: Colors.grey),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                    ),
                    style: const TextStyle(fontSize: 13),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                        filterData();
                      });
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('Filters:', style: TextStyle(fontSize: 12)),
              const SizedBox(width: 8),
              _buildDateFilterButton(fromDate, 'From Date', _selectFromDate),
              const SizedBox(width: 8),
              _buildDateFilterButton(toDate, 'To Date', _selectToDate),
              const SizedBox(width: 12),
              if (fromDate != null || toDate != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        fromDate = null;
                        toDate = null;
                        filterData();
                      });
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('Clear', style: TextStyle(fontSize: 13)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilterButton(
      DateTime? date, String placeholder, Function onPressed) {
    return SizedBox(
      height: 30,
      width: 150,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          backgroundColor:
              date != null ? Colors.blue.shade50 : Colors.grey.shade200,
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        onPressed: () => onPressed(context),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Icon(
              Icons.calendar_today,
              size: 18,
              color: date != null ? Colors.blue : Colors.grey,
            ),
            const SizedBox(width: 6),
            Text(
              date != null ? dateFormatter.format(date) : placeholder,
              style: TextStyle(
                fontSize: 12,
                color: date != null ? Colors.blue : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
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
        if (toDate != null && picked.isAfter(toDate!)) {
          toDate = picked.add(const Duration(days: 1));
        }
        filterData();
      });
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: toDate ?? (fromDate ?? DateTime.now()),
      firstDate: fromDate ?? DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null && picked != toDate) {
      setState(() {
        toDate = picked;
        filterData();
      });
    }
  }

  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  void _showDetailsDialog(List<dynamic> items) {
    final bool isMobile = Responsive.isMobile(context);

    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isMobile
                ? MediaQuery.of(context).size.width * 0.95
                : MediaQuery.of(context).size.width * 0.6,
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.list, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Details for Bayan ${items.first['BAYAN_NO']}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ScrollbarTheme(
                  data: ScrollbarThemeData(
                    thumbColor: MaterialStateProperty.all(
                        const Color.fromARGB(255, 110, 109, 109)),
                    trackColor: MaterialStateProperty.all(Colors.grey.shade100),
                    thickness: MaterialStateProperty.all(6),
                    radius: const Radius.circular(6),
                  ),
                  child: Scrollbar(
                    controller: _verticalController,
                    thumbVisibility: true,
                    trackVisibility: true,
                    child: SingleChildScrollView(
                      controller: _verticalController,
                      scrollDirection: Axis.vertical,
                      child: Scrollbar(
                        controller: _horizontalController,
                        thumbVisibility: true,
                        trackVisibility: true,
                        notificationPredicate: (_) => true,
                        child: SingleChildScrollView(
                          controller: _horizontalController,
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                                minWidth: 800), // 👈 Force overflow!
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: DataTable(
                                headingRowHeight: 40,
                                dataRowHeight: 36,
                                horizontalMargin: 12,
                                columnSpacing: 25,
                                headingTextStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                                headingRowColor:
                                    MaterialStateProperty.resolveWith<Color>(
                                  (states) => Colors.blue.shade100,
                                ),
                                dataTextStyle: const TextStyle(fontSize: 12),
                                columns: const [
                                  DataColumn(
                                    label: Text('SNo'),
                                  ),
                                  DataColumn(label: Text('Pick ID')),
                                  DataColumn(label: Text('Item Code')),
                                  DataColumn(label: Text('Product Code')),
                                  DataColumn(label: Text('Serial No')),
                                  DataColumn(label: Text('Qty')),
                                  DataColumn(label: Text('Location')),
                                  DataColumn(label: Text('Damage')),
                                ],
                                rows: List<DataRow>.generate(items.length,
                                    (index) {
                                  final item =
                                      items[index]; // 👈 You missed this line

                                  return DataRow(cells: [
                                    DataCell(Text('${index + 1}')),
                                    DataCell(Text(
                                        item['PICK_ID']?.toString() ?? '-')),
                                    DataCell(
                                      Text(
                                          item['ITEM_CODE']?.toString() ?? '-'),
                                    ),
                                    DataCell(
                                      Text(
                                        item['PRODUCT_CODE']?.toString() ?? '-',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    DataCell(Text(
                                        item['SERIAL_NO']?.toString() ?? '-')),
                                    DataCell(
                                      Text(item['SCANNED_QTY']?.toString() ??
                                          '0'),
                                    ),
                                    DataCell(
                                      Text(item['LOCATION']?.toString() ?? '-'),
                                    ),
                                    DataCell(
                                      Text(item['DAMAGE']?.toString() ?? '-'),
                                    ),
                                  ]);
                                }),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Footer
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  border: const Border(
                      top: BorderSide(color: Colors.grey, width: 0.5)),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(4)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total: ${items.length} items | Scanned: ${items.fold(0, (sum, item) => sum + (int.tryParse(item['SCANNED_QTY']?.toString() ?? '0') ?? 0))}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child:
                          const Text('Close', style: TextStyle(fontSize: 12)),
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
}

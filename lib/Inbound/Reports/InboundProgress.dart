import 'dart:async';
import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:excel/excel.dart' as excel_pkg;
import 'dart:io' show File;
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:universal_html/html.dart' as html;
import 'package:flutter/foundation.dart' show kIsWeb;

class InboundProgress extends StatefulWidget {
  const InboundProgress({super.key});

  @override
  State<InboundProgress> createState() => _InboundProgressState();
}

class _InboundProgressState extends State<InboundProgress> {
  List<InboundItem> inboundItems = [];
  List<InboundItem> filteredItems = [];
  bool isLoading = false;
  bool hasMore = true;
  int currentPage = 1;
  int pageSize =
      1000; // Increased to show more data initially (API supports up to 50000)
  ScrollController verticalScrollController = ScrollController();
  ScrollController horizontalScrollController = ScrollController();
  String? searchQuery;
  String? selectedStatus;
  String sortColumn = 'PO_NUMBER';
  bool sortAscending = true;

  // User info variables - initialize them
  String saveloginname = '';
  String saveloginrole = '';
  String saveloginno = '';
  

  // Colors
  Color buttonColor = const Color(0xFF1A237E); // Added default button color

  // Status tracking order (excluding Completed for main display)
  final List<String> activeStatusOrder = [
    'In Transit',
    'Under Clearance',
    'WH Transportation',
    'Pending Offloading',
    'Pending GRN',
  ];

  final Map<String, Color> statusColors = {
    'In Transit': const Color(0xFF2196F3),
    'Under Clearance': const Color(0xFFFF9800),
    'WH Transportation': const Color(0xFF9C27B0),
    'Pending Offloading': const Color(0xFFFF5722),
    'Pending GRN': const Color(0xFFF44336),
    'Completed': const Color(0xFF4CAF50),
    'Unknown': Colors.grey,
  };

  final Map<String, IconData> statusIcons = {
    'In Transit': Icons.local_shipping,
    'Under Clearance': Icons.gavel,
    'WH Transportation': Icons.warehouse,
    'Pending Offloading': Icons.unarchive,
    'Pending GRN': Icons.pending_actions,
    'Completed': Icons.check_circle,
    'Unknown': Icons.help,
  };

  // Column widths as per your requirements
  final Map<String, double> columnWidths = {
    'PO_NUMBER': 120.0, // PO NO
    'ITEM_CODE': 200.0, // Item Code
    'SUBCLASS': 150.0, // Subclass
    'BRAND': 150.0, // Brand
    'SHIPPED_QTY': 120.0, // Shipped Qty
    'MBL': 150.0, // MBL
    'ETA_DATE': 120.0, // ETA
    'STATUS': 150.0, // Status
    'GRN': 120.0, // GRN
    'GRN_DATE': 120.0, // GRN Date
  };

  final List<Map<String, dynamic>> tableColumns = [
    {'key': 'PO_NUMBER', 'label': 'PO NO', 'sortable': true},
    {'key': 'ITEM_CODE', 'label': 'Item Code', 'sortable': true},
    {'key': 'SUBCLASS', 'label': 'Subclass', 'sortable': true},
    {'key': 'BRAND', 'label': 'Brand', 'sortable': true},
    {'key': 'SHIPPED_QTY', 'label': 'Shipped Qty', 'sortable': true},
    {'key': 'MBL', 'label': 'MBL', 'sortable': true},
    {'key': 'ETA_DATE', 'label': 'ETA', 'sortable': true},
    {'key': 'STATUS', 'label': 'Status', 'sortable': true},
    {'key': 'GRN', 'label': 'GRN', 'sortable': true},
    {'key': 'GRN_DATE', 'label': 'GRN Date', 'sortable': true},
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData(); // Load user data first
    fetchInboundData();
    verticalScrollController.addListener(_scrollListener);
  }

  @override
  void dispose() {
    verticalScrollController.dispose();
    horizontalScrollController.dispose();
    super.dispose();
  }

  void _scrollListener() {
    if (verticalScrollController.position.pixels ==
        verticalScrollController.position.maxScrollExtent) {
      if (!isLoading && hasMore) {
        loadMoreData();
      }
    }
  }

  // Load user data - you need to implement this based on your app
  // Load user data from SharedPreferences
  Future<void> _loadUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        saveloginname = prefs.getString('saveloginname') ?? 'Unknown User';
        saveloginrole = prefs.getString('saveloginrole') ?? 'Unknown Role';
        saveloginno = prefs.getString('saveloginno') ?? 'N/A';
      });
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        saveloginname = 'Unknown User';
        saveloginrole = 'Unknown Role';
        saveloginno = 'N/A';
      });
    }
  }

  Future<void> fetchInboundData({bool reset = true}) async {
    if (reset) {
      setState(() {
        isLoading = true;
        currentPage = 1;
        inboundItems.clear();
        filteredItems.clear();
      });
    } else {
      setState(() {
        isLoading = true;
      });
    }

    try {
      final IpAddress = await getActiveInbound_IpAddress();
      if (IpAddress == null || IpAddress.isEmpty) {
        throw Exception('IP address is not available');
      }

      final uri = Uri.parse('$IpAddress/get_inbound_onProgress_data/')
          .replace(queryParameters: {
        'page': currentPage.toString(),
        'page_size': pageSize.toString(),
      });

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> results = data['results'] ?? [];

        final List<InboundItem> newItems = [];
        for (var item in results) {
          try {
            final poNumber = item['PO_NUMBER']?.toString() ?? 'N/A';
            final itemCode = item['ITEM_CODE']?.toString() ?? 'N/A';
            final subclass = item['SUBCLASS']?.toString() ?? 'N/A';
            final brand = item['FRANCHISE']?.toString() ?? 'N/A';
            final shippedQtyStr = item['SHIPPED_QTY']?.toString() ?? '0';
            final shippedQty = int.tryParse(shippedQtyStr) ?? 0;
            final mblNumber = item['MASTER_PL']?.toString() ?? 'N/A';
            final etaDateStr = item['ETA_DATE']?.toString();
            final etaDate = _parseDate(etaDateStr);
            final status = item['STATUS']?.toString() ?? 'Unknown';
            final grnNumber = item['GRN']?.toString() ?? '';
            final grnDateStr = item['GRN_DATE']?.toString();
            final grnDate =
                grnNumber.isNotEmpty ? _parseDate(grnDateStr) : null;

            newItems.add(
              InboundItem(
                poNumber: poNumber,
                itemCode: itemCode,
                subclass: subclass,
                brand: brand,
                shippedQty: shippedQty,
                mblNumber: mblNumber,
                etaDate: etaDate,
                status: status,
                grnNumber: grnNumber,
                grnDate: grnDate,
              ),
            );
          } catch (e) {
            print('Error parsing item: $e');
            // Continue with other items
          }
        }

        setState(() {
          if (reset) {
            inboundItems = newItems;
          } else {
            inboundItems.addAll(newItems);
          }
          _applyFilters();
          hasMore = results.length == pageSize;
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching data: $e');
      setState(() {
        isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: ${e.toString()}'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _applyFilters() {
    try {
      List<InboundItem> filtered = List.from(inboundItems);

      // Filter out Completed items by default
      filtered = filtered.where((item) => item.status != 'Completed').toList();

      // Apply status filter
      if (selectedStatus != null && selectedStatus != 'All') {
        filtered =
            filtered.where((item) => item.status == selectedStatus).toList();
      }


      // Apply search filter
      if (searchQuery != null && searchQuery!.isNotEmpty) {
        final query = searchQuery!.toLowerCase();
        filtered = filtered.where((item) {
          return item.poNumber.toLowerCase().contains(query) ||
              item.itemCode.toLowerCase().contains(query) ||
              item.mblNumber.toLowerCase().contains(query) ||
              item.brand.toLowerCase().contains(query) ||
              item.subclass.toLowerCase().contains(query) ||
              item.grnNumber.toLowerCase().contains(query);
        }).toList();
      }

      // Sort items
      filtered.sort((a, b) {
        int comparison;
        switch (sortColumn) {
          case 'PO_NUMBER':
            comparison = a.poNumber.compareTo(b.poNumber);
            break;
          case 'ITEM_CODE':
            comparison = a.itemCode.compareTo(b.itemCode);
            break;
          case 'SUBCLASS':
            comparison = a.subclass.compareTo(b.subclass);
            break;
          case 'BRAND':
            comparison = a.brand.compareTo(b.brand);
            break;
          case 'SHIPPED_QTY':
            comparison = a.shippedQty.compareTo(b.shippedQty);
            break;
          case 'MBL':
            comparison = a.mblNumber.compareTo(b.mblNumber);
            break;
          case 'ETA_DATE':
            comparison = a.etaDate.compareTo(b.etaDate);
            break;
          case 'STATUS':
            comparison = a.status.compareTo(b.status);
            break;
          case 'GRN':
            comparison = a.grnNumber.compareTo(b.grnNumber);
            break;
          case 'GRN_DATE':
            if (a.grnDate == null && b.grnDate == null) return 0;
            if (a.grnDate == null) return 1;
            if (b.grnDate == null) return -1;
            comparison = a.grnDate!.compareTo(b.grnDate!);
            break;
          default:
            comparison = a.poNumber.compareTo(b.poNumber);
        }
        return sortAscending ? comparison : -comparison;
      });

      setState(() {
        filteredItems = filtered;
      });
    } catch (e) {
      print('Error applying filters: $e');
      setState(() {
        filteredItems = List.from(inboundItems);
      });
    }
  }

  DateTime _parseDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) {
      return DateTime.now();
    }
    try {
      // Try parsing ISO format
      if (dateString.contains('T')) {
        return DateTime.parse(dateString);
      }
      // Try parsing common formats
      List<String> formats = [
        'yyyy-MM-dd HH:mm:ss.SSS',
        'yyyy-MM-dd HH:mm:ss',
        'yyyy-MM-dd',
        'dd-MM-yyyy',
        'MM/dd/yyyy'
      ];

      for (var format in formats) {
        try {
          return DateFormat(format).parse(dateString);
        } catch (_) {
          continue;
        }
      }

      // If all parsing fails, return current date
      return DateTime.now();
    } catch (e) {
      print('Error parsing date: "$dateString" - $e');
      return DateTime.now();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.inbox_rounded, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Inbound Progress Tracking',
                style: TextStyle(
                    fontSize: Responsive.isMobile(context) ? 13 : 15,
                    fontWeight: FontWeight.w700),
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
                        Image.asset("assets/images/user.png",
                            height: 30, width: 30, fit: BoxFit.cover),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(saveloginname,
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis),
                            Text("$saveloginrole ( $saveloginno )",
                                style: const TextStyle(
                                    fontSize: 13, color: Colors.grey),
                                overflow: TextOverflow.ellipsis),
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
      body: Column(
        children: [
          // Fixed Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade300),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Search Filter', // Changed title since date filter is removed
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    IconButton(
                      onPressed: refreshData,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Refresh',
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(width: 12),
                            const Icon(Icons.search,
                                size: 20, color: Colors.grey),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                onChanged: (value) {
                                  setState(() {
                                    searchQuery = value.isEmpty ? null : value;
                                  });
                                  _applyFilters();
                                },
                                decoration: const InputDecoration(
                                  hintText: 'Search...',
                                  hintStyle: TextStyle(
                                      fontSize: 12, color: Colors.grey),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: _exportToExcel,
                      icon: const Icon(Icons.download_rounded,
                          size: 18, color: Colors.white),
                      label: const Text('Excel',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[700],
                        elevation: 2,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Status Summary Bar
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                // Total Count - Fixed
                _buildStatusChip('Total', inboundItems.length, Colors.blue),
                Container(
                  height: 24,
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: Colors.grey.shade300,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...activeStatusOrder.map((status) {
                          final count = inboundItems
                              .where((item) => item.status == status)
                              .length;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: _buildStatusChip(status, count,
                                statusColors[status] ?? Colors.grey),
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  'Showing ${filteredItems.length} items',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          // Main Table Area with Single Scroll
          Expanded(
            child: Container(
              color: Colors.white,
              child: isLoading && inboundItems.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Color(0xFF2196F3)),
                      ),
                    )
                  : filteredItems.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inventory,
                                size: 48,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No items found',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              if (searchQuery != null || selectedStatus != null)
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      searchQuery = null;
                                      selectedStatus = null;
                                    });
                                    _applyFilters();
                                  },
                                  child: const Text('Clear filters'),
                                ),
                            ],
                          ),
                        )
                      : _buildTable(),
            ),
          ),

          // Pagination Footer
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Colors.grey.shade300),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Page $currentPage • ${filteredItems.length} items',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: currentPage > 1
                          ? () {
                              setState(() {
                                currentPage--;
                              });
                              fetchInboundData(reset: true);
                            }
                          : null,
                      icon: const Icon(Icons.arrow_back_ios, size: 16),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.grey.shade100,
                        disabledBackgroundColor: Colors.grey.shade50,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2196F3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        currentPage.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: hasMore ? loadMoreData : null,
                      icon: const Icon(Icons.arrow_forward_ios, size: 16),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.grey.shade100,
                        disabledBackgroundColor: Colors.grey.shade50,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable() {
    final totalTableWidth =
        columnWidths.values.fold(0.0, (sum, width) => sum + width);

    return Scrollbar(
      controller: horizontalScrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: horizontalScrollController,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalTableWidth,
          child: Column(
            children: [
              // Fixed Table Header
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  border: Border(
                    bottom: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
                child: Row(
                  children: [
                    for (var column in tableColumns)
                      _buildHeaderCell(
                        column['label'] as String,
                        columnWidths[column['key']]!,
                        column['key'] as String,
                      ),
                  ],
                ),
              ),

              // Table Body with Vertical Scroll
              Expanded(
                child: Scrollbar(
                  controller: verticalScrollController,
                  thumbVisibility: true,
                  child: ListView.builder(
                    controller: verticalScrollController,
                    itemCount: filteredItems.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == filteredItems.length) {
                        return _buildLoader();
                      }
                      final item = filteredItems[index];
                      return Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade100),
                          ),
                        ),
                        child: Row(
                          children: _buildTableCells(item),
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

  Widget _buildHeaderCell(String text, double width, String sortKey) {
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: () {
          _sortTable(sortKey);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: buttonColor, // Now defined above
            border: Border(
              right: BorderSide(color: Colors.grey.shade300),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (sortColumn == sortKey)
                Icon(
                  sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 14,
                  color: Colors.white,
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTableCells(InboundItem item) {
    final statusColor = statusColors[item.status] ?? Colors.grey;
    final statusIcon = statusIcons[item.status] ?? Icons.help;

    return [
      // PO Number
      _buildDataCell(item.poNumber, columnWidths['PO_NUMBER']!,
          style: const TextStyle(
            color: Color(0xFF2196F3),
            fontWeight: FontWeight.w500,
          )),

      // Item Code (200px)
      _buildDataCell(item.itemCode, columnWidths['ITEM_CODE']!),

      // Subclass (150px)
      _buildDataCell(item.subclass, columnWidths['SUBCLASS']!,
          style: TextStyle(
            backgroundColor: Colors.grey.shade50,
          )),

      // Brand (150px)
      _buildDataCell(item.brand, columnWidths['BRAND']!),

      // Shipped Qty (120px)
      SizedBox(
        width: columnWidths['SHIPPED_QTY']!,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Text(
              item.shippedQty.toString(),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),

      // MBL (150px)
      _buildDataCell(item.mblNumber, columnWidths['MBL']!,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
          )),

      // ETA (120px)
      _buildDataCell(
          DateFormat('MMM dd').format(item.etaDate), columnWidths['ETA_DATE']!),

      // Status (150px)
      SizedBox(
        width: columnWidths['STATUS']!,
        child: Center(
          child: Container(
            constraints: BoxConstraints(maxWidth: columnWidths['STATUS']! - 20),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: statusColor,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  statusIcon,
                  size: 12,
                  color: statusColor,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.status,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),

      // GRN (120px)
      SizedBox(
        width: columnWidths['GRN']!,
        child: Center(
          child: item.grnNumber.isEmpty
              ? Text(
                  '-',
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontStyle: FontStyle.italic,
                  ),
                )
              : Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.green.shade100),
                  ),
                  child: Text(
                    item.grnNumber,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade700,
                    ),
                  ),
                ),
        ),
      ),

      // GRN Date (120px)
      _buildDataCell(
        item.grnDate != null ? DateFormat('MMM dd').format(item.grnDate!) : '-',
        columnWidths['GRN_DATE']!,
        style: TextStyle(
          color: item.grnDate != null ? Colors.black : Colors.grey.shade500,
        ),
      ),
    ];
  }

  Widget _buildDataCell(String text, double width, {TextStyle? style}) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(color: Colors.grey.shade100),
          ),
          color: style?.backgroundColor ?? Colors.transparent,
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: style?.color ?? Colors.grey.shade800,
            fontWeight: style?.fontWeight ?? FontWeight.normal,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status, int count, Color color) {
    final bool isSelected = (status == 'Total' && selectedStatus == null) ||
        (selectedStatus == status);

    return InkWell(
      onTap: () {
        setState(() {
          if (status == 'Total') {
            selectedStatus = null;
          } else {
            selectedStatus = status;
          }
          _applyFilters();
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : color.withOpacity(0.04),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : color.withOpacity(0.15),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              status,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '($count)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportToExcel() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Preparing Excel file..."),
        duration: Duration(seconds: 1),
      ),
    );

    try {
      var excel = excel_pkg.Excel.createExcel();
      var sheet = excel['Sheet1'];

      // Add Headers
      List<String> headers =
          tableColumns.map((col) => col['label'] as String).toList();
      sheet.appendRow(headers);

      // Add Data Rows
      for (var item in filteredItems) {
        sheet.appendRow([
          item.poNumber,
          item.itemCode,
          item.subclass,
          item.brand,
          item.shippedQty,
          item.mblNumber,
          DateFormat('MMM dd').format(item.etaDate),
          item.status,
          item.grnNumber,
          item.grnDate != null
              ? DateFormat('MMM dd').format(item.grnDate!)
              : '-',
        ]);
      }

      String statusLabel = (selectedStatus == null || selectedStatus == 'All' || selectedStatus == 'Total') 
          ? "All_Status" 
          : selectedStatus!.replaceAll(' ', '_');
      String fileNameDisplay = "Inbound_$statusLabel.xlsx";
      
      // Removed date range from filename as filter is removed

      if (kIsWeb) {
        // In excel ^2.0.0, calling save(fileName: ...) on web handles the download automatically.
        // This avoids the "FlutterExcel" default name and the double download issue.
        excel.save(fileName: fileNameDisplay);
      } else {
        var fileBytes = excel.save();
        if (fileBytes == null) throw Exception("Failed to generate Excel bytes");
        final Uint8List bytes = Uint8List.fromList(fileBytes);
        
        final directory = await getApplicationDocumentsDirectory();
        final path = directory.path;
        final fileName = '$path/$fileNameDisplay';
        final File file = File(fileName);
        await file.writeAsBytes(bytes, flush: true);
        final result = await OpenFile.open(fileName);
        if (result.type != ResultType.done) {
          throw Exception("Could not open file: ${result.message}");
        }
      }
    } catch (e) {
      print("Excel Export Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Export failed: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildLoader() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: const Center(
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  void _sortTable(String column) {
    setState(() {
      if (sortColumn == column) {
        sortAscending = !sortAscending;
      } else {
        sortColumn = column;
        sortAscending = true;
      }
      _applyFilters();
    });
  }

  Future<void> loadMoreData() async {
    if (isLoading || !hasMore) return;
    setState(() {
      currentPage++;
    });
    await fetchInboundData(reset: false);
  }

  Future<void> refreshData() async {
    await fetchInboundData(reset: true);
  }

}

class InboundItem {
  final String poNumber;
  final String itemCode;
  final String subclass;
  final String brand;
  final int shippedQty;
  final String mblNumber;
  final DateTime etaDate;
  final String status;
  final String grnNumber;
  final DateTime? grnDate;

  InboundItem({
    required this.poNumber,
    required this.itemCode,
    required this.subclass,
    required this.brand,
    required this.shippedQty,
    required this.mblNumber,
    required this.etaDate,
    required this.status,
    required this.grnNumber,
    this.grnDate,
  });
}

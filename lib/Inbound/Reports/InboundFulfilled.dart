import 'dart:async';
import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/Inbound/Reports/InboundProgress.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:excel/excel.dart' as excel_pkg;
import 'dart:io' show File;
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:universal_html/html.dart' as html;
import 'package:flutter/foundation.dart' show kIsWeb;

class InboundFulfilled extends StatefulWidget {
  const InboundFulfilled({super.key});

  @override
  State<InboundFulfilled> createState() => _InboundFulfilledState();
}

class _InboundFulfilledState extends State<InboundFulfilled> {
  List<InboundItem> inboundItems = [];
  List<InboundItem> filteredItems = [];
  bool isLoading = false;
  bool hasMore = true;
  int currentPage = 1;
  int pageSize = 1000;
  ScrollController verticalScrollController = ScrollController();
  ScrollController horizontalScrollController = ScrollController();
  String? searchQuery;
  String sortColumn = 'GRN_DATE';
  bool sortAscending = false; // Default sort by latest GRN date

  // Date filter variables
  DateTime? _fromDate;
  DateTime? _toDate;
  final TextEditingController _fromDateController = TextEditingController();
  final TextEditingController _toDateController = TextEditingController();

  final Map<String, Color> statusColors = {
    'Completed': const Color(0xFF4CAF50),
  };

  final Map<String, IconData> statusIcons = {
    'Completed': Icons.check_circle,
  };

  // Column widths
  final Map<String, double> columnWidths = {
    'PO_NUMBER': 120.0, // PO NO
    'ITEM_CODE': 200.0, // Item Code
    'SUBCLASS': 150.0, // Subclass
    'BRAND': 150.0, // Brand
    'SHIPPED_QTY': 120.0, // Shipped Qty
    'MBL': 150.0, // MBL
    'ETA_DATE': 120.0, // ETA
    'GRN': 120.0, // GRN
    'GRN_DATE': 120.0, // GRN Date
    'STATUS': 120.0, // Status
  };

  final List<Map<String, dynamic>> tableColumns = [
    {'key': 'PO_NUMBER', 'label': 'PO NO', 'sortable': true},
    {'key': 'ITEM_CODE', 'label': 'Item Code', 'sortable': true},
    {'key': 'SUBCLASS', 'label': 'Subclass', 'sortable': true},
    {'key': 'BRAND', 'label': 'Brand', 'sortable': true},
    {'key': 'SHIPPED_QTY', 'label': 'Shipped Qty', 'sortable': true},
    {'key': 'MBL', 'label': 'MBL', 'sortable': true},
    {'key': 'ETA_DATE', 'label': 'ETA', 'sortable': true},
    {'key': 'GRN', 'label': 'GRN', 'sortable': true},
    {'key': 'GRN_DATE', 'label': 'GRN Date', 'sortable': true},
    {'key': 'STATUS', 'label': 'Status', 'sortable': true},
  ];

  @override
  void initState() {
    super.initState();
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
      if (!isLoading && hasMore && inboundItems.isNotEmpty) {
        _handleLoadMore();
      }
    }
  }

  Future<void> fetchInboundData({bool reset = true}) async {
    if (reset) {
      setState(() {
        isLoading = true;
        currentPage = 1;
        inboundItems.clear();
      });
    } else {
      setState(() {
        isLoading = true;
      });
    }

    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final uri = Uri.parse('$IpAddress/get_inbound_onProgress_data/')
          .replace(queryParameters: {
        'page': currentPage.toString(),
        'page_size': pageSize.toString(),
        if (_fromDate != null)
          'from_date': DateFormat('yyyy-MM-dd').format(_fromDate!),
        if (_toDate != null)
          'to_date': DateFormat('yyyy-MM-dd').format(_toDate!),
      });

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> results = data['results'];

        // Filter only completed items
        final List<InboundItem> newItems = results
            .where((item) =>
                item['STATUS']?.toString().toLowerCase() == 'completed')
            .map((item) {
          return InboundItem(
            poNumber: item['PO_NUMBER']?.toString() ?? 'N/A',
            itemCode: item['ITEM_CODE']?.toString() ?? 'N/A',
            subclass: item['SUBCLASS']?.toString() ?? 'N/A',
            brand: item['FRANCHISE']?.toString() ?? 'N/A',
            shippedQty:
                int.tryParse(item['SHIPPED_QTY']?.toString() ?? '0') ?? 0,
            mblNumber: item['MASTER_PL']?.toString() ?? 'N/A',
            etaDate: _parseDate(item['ETA_DATE']?.toString()),
            status: item['STATUS']?.toString() ?? 'Unknown',
            grnNumber: item['GRN']?.toString() ?? '',
            grnDate: _parseDate(item['GRN_DATE']?.toString()),
          );
        }).toList();

        setState(() {
          if (reset) {
            inboundItems = newItems;
          } else {
            inboundItems.addAll(newItems);
          }
          _applyFilters();

          // Fix: Only set hasMore if we actually got items
          hasMore = newItems.isNotEmpty && results.length == pageSize;

          isLoading = false;

          // Additional fix: If we're loading more and got no items, decrement page
          if (!reset && newItems.isEmpty) {
            currentPage--;
          }
        });
      } else {
        throw Exception('Failed to load data: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching data: $e');
      setState(() {
        isLoading = false;
        // Fix: If error occurs while loading more, decrement page
        if (!reset) {
          currentPage--;
        }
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
    List<InboundItem> filtered = List.from(inboundItems);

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

    // Apply date range filter locally (as fallback/precision)
    if (_fromDate != null || _toDate != null) {
      filtered = filtered.where((item) {
        if (item.grnDate == null) return false;
        if (_fromDate != null && item.grnDate!.isBefore(_fromDate!)) {
          return false;
        }
        if (_toDate != null) {
          // Compare with end of day for toDate
          final toDateEnd =
              DateTime(_toDate!.year, _toDate!.month, _toDate!.day, 23, 59, 59);
          if (item.grnDate!.isAfter(toDateEnd)) {
            return false;
          }
        }
        return true;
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
          comparison = a.grnDate != null && b.grnDate != null
              ? b.grnDate!.compareTo(a.grnDate!) // Default: newest first
              : 0;
      }
      return sortAscending ? comparison : -comparison;
    });

    setState(() {
      filteredItems = filtered;
    });
  }

  DateTime _parseDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) {
      return DateTime.now();
    }
    try {
      if (dateString.contains('T')) {
        return DateTime.parse(dateString);
      } else {
        return DateFormat('yyyy-MM-dd HH:mm:ss.SSS').parse(dateString);
      }
    } catch (e) {
      return DateTime.now();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.blue[800]),
            const SizedBox(width: 8),
            const Text(
              'Inbound Fulfilled',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A237E),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              children: [
                Container(
                  height: 36,
                  width: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.2),
                  ),
                  child: Center(
                    child: Image.asset(
                      "assets/images/user.png",
                      height: 24,
                      width: 24,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      saveloginname ?? 'User',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      "$saveloginrole ( $saveloginno )" ?? 'Role',
                      style: const TextStyle(
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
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
                      'Filter by Date Range',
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
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildDatePicker(
                        controller: _fromDateController,
                        hint: 'From Date',
                        onTap: () => _selectDate(context, true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildDatePicker(
                        controller: _toDateController,
                        hint: 'To Date',
                        onTap: () => _selectDate(context, false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.highlight_off),
                      tooltip: 'Clear Dates',
                      color: Colors.red.shade300,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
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
                            const Icon(Icons.search, size: 20, color: Colors.grey),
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
                                  hintText: 'Search by PO, Item, GRN...',
                                  hintStyle:
                                      TextStyle(fontSize: 12, color: Colors.grey),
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

          // Summary Bar
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade300),
              ),
            ),
            child: Row(
              children: [
                _buildSummaryChip(
                  'Total Completed',
                  inboundItems.length,
                  const Color(0xFF4CAF50),
                  Icons.check_circle,
                ),
                const SizedBox(width: 16),
                _buildSummaryChip(
                  'Showing',
                  filteredItems.length,
                  Colors.blue,
                  Icons.list,
                ),
                const Spacer(),
                Text(
                  'Last Updated: ${DateFormat('MMM dd, hh:mm a').format(DateTime.now())}',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),

          // Main Table Area
          Expanded(
            child: Container(
              color: Colors.white,
              child: isLoading && inboundItems.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Color(0xFF4CAF50)),
                      ),
                    )
                  : filteredItems.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inventory_2,
                                size: 48,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                searchQuery != null
                                    ? 'No matching completed items found'
                                    : 'No completed items yet',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              if (searchQuery != null)
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      searchQuery = null;
                                    });
                                    _applyFilters();
                                  },
                                  child: const Text('Clear search'),
                                ),
                            ],
                          ),
                        )
                      : _buildTable(),
            ),
          ),

          // Pagination Footer - Only show if we have data
          if (inboundItems.isNotEmpty) _buildPaginationFooter(),
        ],
      ),
    );
  }

  Widget _buildPaginationFooter() {
    return Container(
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
            'Page $currentPage • ${filteredItems.length} completed items',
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
                  backgroundColor: currentPage > 1
                      ? Colors.grey.shade100
                      : Colors.grey.shade50,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50),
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
                onPressed:
                    hasMore && inboundItems.isNotEmpty ? () => _handleLoadMore() : null,
                icon: const Icon(Icons.arrow_forward_ios, size: 16),
                style: IconButton.styleFrom(
                  backgroundColor: hasMore && inboundItems.isNotEmpty
                      ? Colors.grey.shade100
                      : Colors.grey.shade50,
                ),
              ),
            ],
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
                      return Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color:
                              index.isEven ? Colors.white : Colors.grey.shade50,
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade100),
                          ),
                        ),
                        child: Row(
                          children: _buildTableCells(filteredItems[index]),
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
            color: buttonColor,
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
                  color: const Color(0xFF4CAF50),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTableCells(InboundItem item) {
    return [
      // PO Number
      _buildDataCell(item.poNumber, columnWidths['PO_NUMBER']!,
          style: const TextStyle(
            color: Color(0xFF1A237E),
            fontWeight: FontWeight.w500,
          )),

      // Item Code
      _buildDataCell(item.itemCode, columnWidths['ITEM_CODE']!),

      // Subclass
      _buildDataCell(item.subclass, columnWidths['SUBCLASS']!),

      // Brand
      _buildDataCell(item.brand, columnWidths['BRAND']!),

      // Shipped Qty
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

      // MBL
      _buildDataCell(item.mblNumber, columnWidths['MBL']!),

      // ETA
      _buildDataCell(
          DateFormat('MMM dd').format(item.etaDate), columnWidths['ETA_DATE']!),

      // GRN
      SizedBox(
        width: columnWidths['GRN']!,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

      // GRN Date
      _buildDataCell(
        item.grnDate != null
            ? DateFormat('MMM dd, yyyy').format(item.grnDate!)
            : '-',
        columnWidths['GRN_DATE']!,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: Color(0xFF4CAF50),
        ),
      ),

      // Status
      SizedBox(
        width: columnWidths['STATUS']!,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF4CAF50).withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF4CAF50),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle,
                  size: 12,
                  color: const Color(0xFF4CAF50),
                ),
                const SizedBox(width: 4),
                Text(
                  item.status,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF4CAF50),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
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

  Widget _buildSummaryChip(
      String label, int count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '($count)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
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

  Future<void> _handleLoadMore() async {
    // Only load more if we have data and hasMore is true
    if (isLoading || !hasMore || inboundItems.isEmpty) return;

    setState(() {
      currentPage++;
    });
    await fetchInboundData(reset: false);
  }

  Future<void> refreshData() async {
    await fetchInboundData(reset: true);
  }

  Future<void> _exportToExcel() async {
    if (filteredItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No items to export")),
      );
      return;
    }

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
          DateFormat('MMM dd, yyyy').format(item.etaDate),
          item.grnNumber,
          item.grnDate != null
              ? DateFormat('MMM dd, yyyy').format(item.grnDate!)
              : '-',
          item.status,
        ]);
      }

      String fileNameDisplay = "Inbound_Completed_Report.xlsx";
      if (_fromDate != null || _toDate != null) {
        String from =
            _fromDate != null ? DateFormat('yyyyMMdd').format(_fromDate!) : "Start";
        String to =
            _toDate != null ? DateFormat('yyyyMMdd').format(_toDate!) : "End";
        fileNameDisplay = "Inbound_Completed_${from}_to_$to.xlsx";
      }

      if (kIsWeb) {
        // Use the package's built-in web saver with our custom name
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

  Widget _buildDatePicker({
    required TextEditingController controller,
    required String hint,
    required VoidCallback onTap,
  }) {
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: TextField(
        controller: controller,
        readOnly: true,
        onTap: onTap,
        style: const TextStyle(fontSize: 12),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
          prefixIcon: const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Future<void> _selectDate(BuildContext context, bool isFromDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: (isFromDate ? _fromDate : _toDate) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );

    if (picked != null) {
      setState(() {
        if (isFromDate) {
          _fromDate = picked;
          _fromDateController.text = DateFormat('dd-MMM-yyyy').format(picked);
        } else {
          _toDate = picked;
          _toDateController.text = DateFormat('dd-MMM-yyyy').format(picked);
        }
      });
      fetchInboundData(reset: true);
    }
  }

  void _clearFilters() {
    setState(() {
      _fromDate = null;
      _toDate = null;
      _fromDateController.clear();
      _toDateController.clear();
      searchQuery = null;
    });
    fetchInboundData(reset: true);
  }
}

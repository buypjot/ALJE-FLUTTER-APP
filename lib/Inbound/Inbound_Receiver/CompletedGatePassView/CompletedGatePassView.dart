import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

class Completedgatepassview extends StatefulWidget {
  const Completedgatepassview({super.key});

  @override
  State<Completedgatepassview> createState() => _CompletedgatepassviewState();
}

class _CompletedgatepassviewState extends State<Completedgatepassview> {
  List<dynamic> _gatePassList = [];
  Map<String, Map<String, List<dynamic>>> _categorizedItems = {};

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  String _searchQuery = '';
  int _currentPage = 1;
  int _totalItems = 0;
  int _itemsPerPage = 20;
  final TextEditingController _searchController = TextEditingController();

  String? _selectedSupplier;
  List<String> _supplierList = [];
  bool _showFilters = true;

  DateTime? _fromDate;
  DateTime? _toDate;
  final TextEditingController _fromDateController = TextEditingController();
  final TextEditingController _toDateController = TextEditingController();

  bool get _isMobile => MediaQuery.of(context).size.width < 768;
  bool get _isTablet => MediaQuery.of(context).size.width < 1024;

  @override
  void initState() {
    super.initState();
    _fetchGatePassData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchGatePassData({int page = 1}) async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/get_consolidated_gatepass_data/')
          .replace(queryParameters: {
        'page': page.toString(),
        'page_size': _itemsPerPage.toString(),
        if (_fromDate != null)
          'from_date': DateFormat('yyyy-MM-dd').format(_fromDate!),
        if (_toDate != null)
          'to_date': DateFormat('yyyy-MM-dd').format(_toDate!),
      });

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['status'] == 'success') {
          final List<dynamic> gatePasses = data['data'];
          final int totalCount = data['count'] ?? gatePasses.length;

          final Set<String> suppliers = {};
          final Map<String, Map<String, List<dynamic>>> categorizedItems = {};

          for (var gatepass in gatePasses) {
            final gatePassNo = gatepass['GatePass_No']?.toString() ?? '';

            if (gatepass['Supplier_Name'] != null) {
              suppliers.add(gatepass['Supplier_Name'].toString());
            }

            final items = gatepass['ItemDetails'] as List<dynamic>? ?? [];
            List<dynamic> scanItems = [];
            List<dynamic> damageItems = [];
            List<dynamic> qcItems = [];

            for (var item in items) {
              // Inject Parent PO Number if missing or for consistency
              if (item is Map<String, dynamic>) {
                item['Po_Number'] = gatepass['Po_Number'];
              }

              final sourceTable = item['SourceTable']?.toString();
              if (sourceTable == 'SCAN') {
                scanItems.add(item);
              } else if (sourceTable == 'DAMAGE') {
                damageItems.add(item);
              } else if (sourceTable == 'QC') {
                qcItems.add(item);
              }
            }

            categorizedItems[gatePassNo] = {
              'SCAN': scanItems,
              'DAMAGE': damageItems,
              'QC': qcItems,
            };
          }

          setState(() {
            _gatePassList = gatePasses;
            _supplierList = suppliers.toList()..sort();
            _currentPage = page;
            _totalItems = totalCount;
            _categorizedItems = categorizedItems;
            _isLoading = false;
          });
        } else {
          throw Exception(data['message'] ?? 'Failed to fetch data');
        }
      } else {
        throw Exception('HTTP ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching gatepass data: $e');
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = e.toString();
      });
    }
  }

  List<dynamic> get _filteredGatePassList {
    return _gatePassList.where((gatepass) {
      final gatePassNo =
          gatepass['GatePass_No']?.toString().toLowerCase() ?? '';
      final poNumber = gatepass['Po_Number']?.toString().toLowerCase() ?? '';
      final containerNo =
          gatepass['Container_No']?.toString().toLowerCase() ?? '';
      final supplierName =
          gatepass['Supplier_Name']?.toString().toLowerCase() ?? '';
      final bayanNo = gatepass['Bayan_No']?.toString().toLowerCase() ?? '';
      bool searchMatch = _searchQuery.isEmpty ||
          gatePassNo.contains(_searchQuery.toLowerCase()) ||
          poNumber.contains(_searchQuery.toLowerCase()) ||
          containerNo.contains(_searchQuery.toLowerCase()) ||
          supplierName.contains(_searchQuery.toLowerCase()) ||
          bayanNo.contains(_searchQuery.toLowerCase());

      bool dateMatch = true;
      if (_fromDate != null || _toDate != null) {
        try {
          final entryDateStr = gatepass['Entry_Date'] ?? gatepass['DATE'];
          if (entryDateStr != null) {
            final entryDate = DateTime.parse(entryDateStr.toString());
            if (_fromDate != null && entryDate.isBefore(_fromDate!)) {
              dateMatch = false;
            }
            if (_toDate != null) {
              final toDateEnd = DateTime(
                  _toDate!.year, _toDate!.month, _toDate!.day, 23, 59, 59);
              if (entryDate.isAfter(toDateEnd)) {
                dateMatch = false;
              }
            }
          }
        } catch (e) {
          // If date parsing fails, we skip date filtering for this item
        }
      }

      bool supplierMatch = _selectedSupplier == null ||
          _selectedSupplier!.isEmpty ||
          gatepass['Supplier_Name']?.toString() == _selectedSupplier;

      return searchMatch && supplierMatch && dateMatch;
    }).toList();
  }

  // ========== RESPONSIVE WEB/TABLET TABLE ==========
  Widget _buildWebTable() {
    final double tableFontSize = _isTablet ? 12.0 : 13.0;

    List<Widget> headers = [
      _buildTableHeader('DOCUMENT', 1, tableFontSize),
      _buildTableHeader('GATE PASS', 2, tableFontSize),
      _buildTableHeader('DATE', 1, tableFontSize),
      _buildTableHeader('CONTAINER', 1, tableFontSize),
      _buildTableHeader('SUPPLIER', _isTablet ? 2 : 2, tableFontSize),
      _buildTableHeader('ACTIONS', 1, tableFontSize),
    ];

    return Container(
      margin: EdgeInsets.all(_isTablet ? 8 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          // Table Header
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: _isTablet ? 8 : 12,
              vertical: _isTablet ? 8 : 10,
            ),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Row(children: headers),
          ),

          // Table Body
          Expanded(
            child: _filteredGatePassList.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    itemCount: _filteredGatePassList.length,
                    itemBuilder: (context, index) {
                      final gatepass = _filteredGatePassList[index];
                      final gatePassNo =
                          gatepass['GatePass_No']?.toString() ?? '';
                      final categorizedItems =
                          _categorizedItems[gatePassNo] ?? {};

                      return Container(
                        decoration: BoxDecoration(
                          border: Border(
                              bottom: BorderSide(color: Colors.grey[200]!)),
                          color: index.isEven ? Colors.white : Colors.grey[50],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _showDetailsModal(gatepass),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: _isTablet ? 8 : 12,
                                vertical: _isTablet ? 8 : 10,
                              ),
                              child: Row(
                                children: [
                                  _buildTableCell(
                                      gatepass['Doc_No'], tableFontSize),
                                  _buildGatePassCell(
                                      gatepass, gatePassNo, tableFontSize),
                                  _buildTableCell(
                                      _formatDate(gatepass['Entry_Date'] ??
                                          gatepass['DATE'] ??
                                          gatepass['GatePass_Date'] ??
                                          gatepass['EntryDate']),
                                      tableFontSize),
                                  _buildTableCell(
                                      gatepass['Container_No'], tableFontSize),
                                  _buildSupplierCell(
                                      gatepass['Supplier_Name'], tableFontSize),
                                  _buildActionCell(
                                      categorizedItems, tableFontSize),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(String text, int flex, double fontSize) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildGatePassCell(
      dynamic gatepass, String gatePassNo, double fontSize) {
    return Expanded(
      flex: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            gatePassNo,
            style: TextStyle(
              fontSize: fontSize + 0.5,
              fontWeight: FontWeight.w500,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Bayan: ${gatepass['Bayan_No'] ?? 'N/A'}',
            style: TextStyle(
              fontSize: fontSize - 1,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return 'N/A';
    final dateStr = dateVal.toString();
    if (dateStr.isEmpty || dateStr == 'N/A') return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd-MM-yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  Widget _buildTableCell(dynamic value, double fontSize) {
    return Expanded(
      flex: 1,
      child: Text(
        value?.toString() ?? 'N/A',
        style: TextStyle(
          fontSize: fontSize,
          color: Colors.black87,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildSupplierCell(dynamic value, double fontSize) {
    return Expanded(
      flex: _isTablet ? 2 : 2,
      child: Tooltip(
        message: value?.toString() ?? 'N/A',
        child: Text(
          value?.toString() ?? 'N/A',
          style: TextStyle(
            fontSize: fontSize,
            color: Colors.black87,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: _isTablet ? 1 : 2,
        ),
      ),
    );
  }

  Widget _buildActionCell(
      Map<String, List<dynamic>> categorizedItems, double fontSize) {
    final scanCount = categorizedItems['SCAN']?.length ?? 0;
    final damageCount = categorizedItems['DAMAGE']?.length ?? 0;
    final qcCount = categorizedItems['QC']?.length ?? 0;
    final totalItems = scanCount + damageCount + qcCount;

    return Expanded(
      flex: 1,
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: _isTablet ? 6 : 8,
              vertical: _isTablet ? 4 : 5,
            ),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              border: Border.all(color: Colors.blue[100]!),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'View',
              style: TextStyle(
                fontSize: fontSize - 0.5,
                fontWeight: FontWeight.w500,
                color: Colors.blue,
              ),
            ),
          ),
          if (totalItems > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.green[50],
                border: Border.all(color: Colors.green[100]!),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                totalItems.toString(),
                style: TextStyle(
                  fontSize: fontSize - 1,
                  fontWeight: FontWeight.w600,
                  color: Colors.green,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long,
              size: 40,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 12),
            Text(
              'No gate passes found',
              style: TextStyle(
                fontSize: _isMobile ? 14 : 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========== IMPROVED MOBILE CARD VIEW ==========
  Widget _buildMobileCard(dynamic gatepass) {
    final double cardFontSize = 13.0;
    final gatePassNo = gatepass['GatePass_No']?.toString() ?? '';
    final categorizedItems = _categorizedItems[gatePassNo] ?? {};
    final scanCount = categorizedItems['SCAN']?.length ?? 0;
    final damageCount = categorizedItems['DAMAGE']?.length ?? 0;
    final qcCount = categorizedItems['QC']?.length ?? 0;
    final totalItems = scanCount + damageCount + qcCount;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showDetailsModal(gatepass),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Row with Gate Pass No and Item Count
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            gatePassNo,
                            style: TextStyle(
                              fontSize: cardFontSize + 2,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Bayan: ${gatepass['Bayan_No'] ?? 'N/A'}',
                            style: TextStyle(
                              fontSize: cardFontSize - 1,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Date: ${gatepass['Entry_Date'] ?? gatepass['DATE'] ?? 'N/A'}',
                            style: TextStyle(
                              fontSize: cardFontSize - 1,
                              color: Colors.blue[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (totalItems > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue[100]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.inventory_2,
                                size: 14, color: Colors.blue),
                            const SizedBox(width: 4),
                            Text(
                              '$totalItems items',
                              style: TextStyle(
                                fontSize: cardFontSize - 1,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 16),

                // Details Grid - 2 columns
                Row(
                  children: [
                    Expanded(
                      child: _buildMobileDetailColumn(
                        [
                          {
                            'label': 'PO Number',
                            'value': gatepass['Po_Number']
                          },
                          {
                            'label': 'Container',
                            'value': gatepass['Container_No']
                          },
                        ],
                        cardFontSize,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildMobileDetailColumn(
                        [
                          {
                            'label': 'Supplier',
                            'value': gatepass['Supplier_Name']
                          },
                          {'label': 'Doc No', 'value': gatepass['Doc_No']},
                        ],
                        cardFontSize,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Item Type Badges
                if (scanCount > 0 || damageCount > 0 || qcCount > 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      if (scanCount > 0)
                        _buildMobileCountBadge(Icons.check_circle, 'Scanned',
                            scanCount, Colors.green, cardFontSize),
                      if (damageCount > 0)
                        _buildMobileCountBadge(Icons.warning, 'Damaged',
                            damageCount, Colors.red, cardFontSize),
                      if (qcCount > 0)
                        _buildMobileCountBadge(Icons.verified, 'QC', qcCount,
                            Colors.blue, cardFontSize),
                    ],
                  ),

                const SizedBox(height: 16),

                // View Button
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.remove_red_eye,
                          size: 16, color: Colors.grey[700]),
                      const SizedBox(width: 8),
                      Text(
                        'VIEW DETAILS',
                        style: TextStyle(
                          fontSize: cardFontSize,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileDetailColumn(
      List<Map<String, dynamic>> details, double fontSize) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: details.map((detail) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                detail['label'],
                style: TextStyle(
                  fontSize: fontSize - 1,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail['value']?.toString() ?? 'N/A',
                style: TextStyle(
                  fontSize: fontSize + 0.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMobileCountBadge(
      IconData icon, String label, int count, Color color, double fontSize) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(height: 4),
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: fontSize + 1,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: fontSize - 1,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  // ========== DETAILS MODAL ==========
  void _showDetailsModal(dynamic gatepass) {
    final double modalFontSize = _isMobile ? 12.0 : 13.0;
    final gatePassNo = gatepass['GatePass_No']?.toString() ?? '';
    final containerNo = gatepass['Container_No']?.toString() ?? 'N/A';
    final categorizedItems = _categorizedItems[gatePassNo] ?? {};

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: EdgeInsets.symmetric(
          horizontal: _isMobile ? 8 : 16,
          vertical: _isMobile ? 8 : 16,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _isMobile ? double.infinity : 900,
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Modal Header
              Container(
                padding: EdgeInsets.all(_isMobile ? 12 : 16),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.receipt_long,
                        size: _isMobile ? 20 : 22, color: Colors.black),
                    SizedBox(width: _isMobile ? 8 : 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gate Pass: $gatePassNo | Container: $containerNo',
                            style: TextStyle(
                              fontSize: modalFontSize + 2,
                              fontWeight: FontWeight.w600,
                              color: Colors.black,
                            ),
                          ),
                          Text(
                            'Detailed Report',
                            style: TextStyle(
                              fontSize: modalFontSize,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: _isMobile ? 18 : 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: EdgeInsets.all(_isMobile ? 12 : 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Basic Information - Two Column Layout
                        _buildCompactBasicInfoSection(gatepass, modalFontSize),

                        const SizedBox(height: 16),

                        // Items Tables - QC Info First
                        if (categorizedItems['QC']?.isNotEmpty ?? false) ...[
                          _isMobile
                              ? _buildMobileItemsCardSection(
                                  'QC Info',
                                  categorizedItems['QC']!,
                                  Colors.blue,
                                  modalFontSize,
                                )
                              : _buildDesktopItemsTable(
                                  'QC Info',
                                  categorizedItems['QC']!,
                                  Colors.blue,
                                  modalFontSize,
                                ),
                          const SizedBox(height: 16),
                        ],

                        // Scanned Items
                        if (categorizedItems['SCAN']?.isNotEmpty ?? false)
                          _isMobile
                              ? _buildMobileItemsCardSection(
                                  'Scanned Items',
                                  categorizedItems['SCAN']!,
                                  Colors.green,
                                  modalFontSize,
                                )
                              : _buildDesktopItemsTable(
                                  'Scanned Items',
                                  categorizedItems['SCAN']!,
                                  Colors.green,
                                  modalFontSize,
                                ),

                        // Damaged Items
                        if (categorizedItems['DAMAGE']?.isNotEmpty ??
                            false) ...[
                          const SizedBox(height: 16),
                          _isMobile
                              ? _buildMobileItemsCardSection(
                                  'Damaged Items',
                                  categorizedItems['DAMAGE']!,
                                  Colors.red,
                                  modalFontSize,
                                )
                              : _buildDesktopItemsTable(
                                  'Damaged Items',
                                  categorizedItems['DAMAGE']!,
                                  Colors.red,
                                  modalFontSize,
                                ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // Footer
              Container(
                padding: EdgeInsets.all(_isMobile ? 12 : 16),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  border: Border(top: BorderSide(color: Colors.grey[300]!)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        'Close',
                        style: TextStyle(fontSize: modalFontSize),
                      ),
                    ),
                    SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        // Download functionality
                      },
                      child: Text(
                        'Export',
                        style: TextStyle(fontSize: modalFontSize),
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
  }

  Widget _buildCompactBasicInfoSection(dynamic gatepass, double fontSize) {
    final infoPairs = [
      {'label': 'Container No', 'value': gatepass['Container_No']},
      {'label': 'Supplier', 'value': gatepass['Supplier_Name']},
      {'label': 'Supplier Code', 'value': gatepass['Supplier_No']},
      {'label': 'Document No', 'value': gatepass['Doc_No']},
      {'label': 'Bayan No', 'value': gatepass['Bayan_No']},
      {'label': 'Initiator', 'value': gatepass['Inbound_Initiator_Name']},
      {'label': 'Generated By', 'value': gatepass['Receiver_Name']},
    ];

    // Split into two columns
    final half = (infoPairs.length / 2).ceil();
    final leftColumn = infoPairs.sublist(0, half);
    final rightColumn = infoPairs.sublist(half);

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Text(
              'Basic Information',
              style: TextStyle(
                fontSize: fontSize + 1,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: leftColumn
                        .map((pair) => _buildCompactInfoRow(
                            pair['label'], pair['value'], fontSize))
                        .toList(),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: rightColumn
                        .map((pair) => _buildCompactInfoRow(
                            pair['label'], pair['value'], fontSize))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactInfoRow(String label, dynamic value, double fontSize) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value?.toString() ?? 'N/A',
              style: TextStyle(
                fontSize: fontSize,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========== DESKTOP ITEMS TABLE (WITH FIXED DESCRIPTION COLUMN) ==========
  Widget _buildDesktopItemsTable(
      String title, List<dynamic> items, Color color, double fontSize) {
    final columns = _getTableColumnsForType(title);
    final fieldNames = _getFieldNamesForType(title);

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          collapsedBackgroundColor: color.withOpacity(0.1),
          backgroundColor: Colors.transparent,
          title: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 8),
              Text(
                '$title (${items.length})',
                style: TextStyle(
                  fontSize: fontSize + 1,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: DataTable(
                  headingRowColor: MaterialStateColor.resolveWith(
                    (states) => Colors.grey[100]!,
                  ),
                  headingRowHeight: 40,
                  dataRowHeight: 60,
                  columnSpacing: 16,
                  horizontalMargin: 8,
                  dataTextStyle: TextStyle(fontSize: fontSize - 0.5),
                  headingTextStyle: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  columns: columns.asMap().entries.map((entry) {
                    final column = entry.value;
                    final isDescriptionColumn = column == 'Desc';
                    final minWidth = isDescriptionColumn ? 200.0 : 100.0;
                    final maxWidth = isDescriptionColumn ? 300.0 : 150.0;

                    return DataColumn(
                      label: Container(
                        constraints: BoxConstraints(
                          minWidth: minWidth,
                          maxWidth: maxWidth,
                        ),
                        child: Text(
                          column,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                  }).toList(),
                  rows: items.map((item) {
                    return DataRow(
                      cells: fieldNames.map((fieldName) {
                        var value = item[fieldName]?.toString();
                        if (value == null || value.trim().isEmpty) {
                          if (fieldName.toLowerCase().contains('qty')) {
                            value = '0';
                          } else if (fieldName
                              .toLowerCase()
                              .contains('serial')) {
                            value = 'null';
                          } else {
                            value = '0';
                          }
                        }
                        final isDescriptionField = fieldName == 'Item_Desc';

                        return DataCell(
                          Container(
                            constraints: BoxConstraints(
                              maxWidth: isDescriptionField ? 300 : 150,
                              minHeight: 40,
                            ),
                            child: isDescriptionField
                                ? SingleChildScrollView(
                                    scrollDirection: Axis.vertical,
                                    child: Text(
                                      value,
                                      style:
                                          TextStyle(fontSize: fontSize - 0.5),
                                    ),
                                  )
                                : Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      value,
                                      style:
                                          TextStyle(fontSize: fontSize - 0.5),
                                      overflow: TextOverflow.ellipsis,
                                      maxLines: 2,
                                    ),
                                  ),
                          ),
                        );
                      }).toList(),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========== MOBILE ITEMS CARD SECTION (IMPROVED DESIGN) ==========
  Widget _buildMobileItemsCardSection(
      String title, List<dynamic> items, Color color, double fontSize) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          collapsedBackgroundColor: color.withOpacity(0.1),
          backgroundColor: Colors.transparent,
          title: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 8),
              Text(
                '$title (${items.length})',
                style: TextStyle(
                  fontSize: fontSize + 1,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (context, index) =>
                    Divider(height: 16, color: Colors.grey[200]),
                itemBuilder: (context, index) {
                  return _buildImprovedMobileItemCard(
                      items[index], title, fontSize);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImprovedMobileItemCard(
      dynamic item, String sectionType, double fontSize) {
    final Map<String, String> fieldMap = _getFieldMapForSection(sectionType);
    final itemCode = item['Item_Code']?.toString() ?? '';
    final itemDesc = item['Item_Desc']?.toString() ?? '';

    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: Colors.grey[200]!, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Item header section
            if (itemCode.isNotEmpty)
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      itemCode,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ],
              ),

            // Item description (with expandable if too long)
            if (itemDesc.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      itemDesc,
                      style: TextStyle(
                        fontSize: fontSize,
                        color: Colors.grey[700],
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

            // Divider
            Divider(color: Colors.grey[300], height: 16),

            // Item details in grid layout
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: fieldMap.entries.map((entry) {
                final displayName = entry.key;
                final fieldName = entry.value;
                var value = item[fieldName]?.toString();
                if (value == null || value.trim().isEmpty) {
                  if (fieldName.toLowerCase().contains('qty')) {
                    value = '0';
                  } else if (fieldName.toLowerCase().contains('serial')) {
                    value = 'null';
                  } else {
                    value = '0';
                  }
                }

                return Container(
                  width: (MediaQuery.of(context).size.width - 64) / 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName.toUpperCase(),
                        style: TextStyle(
                          fontSize: fontSize - 1,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        value,
                        style: TextStyle(
                          fontSize: fontSize + 0.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _getTableColumnsForType(String type) {
    switch (type) {
      case 'Scanned Items':
        return ['Item Code', 'Desc', 'Qty', 'Product No', 'Serial No'];
      case 'Damaged Items':
        return [
          'Item Code',
          'Desc',
          'Dmg Qty',
          'Dmg Prod No',
          'Dmg Serial No',
          'Type'
        ];
      case 'QC Info':
        return ['PO No', 'Item Code', 'Desc', 'PO Qty', 'Scan Qty'];
      default:
        return [];
    }
  }

  List<String> _getFieldNamesForType(String type) {
    switch (type) {
      case 'Scanned Items':
        return [
          'Item_Code',
          'Item_Desc',
          'Po_Scanned_Qty',
          'ProductNo',
          'SerialNo'
        ];
      case 'Damaged Items':
        return [
          'Item_Code',
          'Item_Desc',
          'Po_Damage_QTY',
          'Damage_ProductNo',
          'Damage_SerialNo',
          'Damage_Type'
        ];
      case 'QC Info':
        return [
          'Po_Number',
          'Item_Code',
          'Item_Desc',
          'PO_QTY',
          'Po_Scanned_Qty'
        ];
      default:
        return [];
    }
  }

  Map<String, String> _getFieldMapForSection(String sectionType) {
    switch (sectionType) {
      case 'Scanned Items':
        return {
          'Quantity': 'Po_Scanned_Qty',
          'Product No': 'ProductNo',
          'Serial No': 'SerialNo',
        };
      case 'Damaged Items':
        return {
          'Damage Qty': 'Po_Damage_QTY',
          'Damage Prod No': 'Damage_ProductNo',
          'Damage Serial No': 'Damage_SerialNo',
          'Damage Type': 'Damage_Type',
        };
      case 'QC Info':
        return {
          'PO No': 'Po_Number',
          'PO Qty': 'PO_QTY',
          'Scanned Qty': 'Po_Scanned_Qty',
        };
      default:
        return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          // App Bar
          Container(
            padding: EdgeInsets.fromLTRB(
              _isMobile ? 12 : 16,
              12,
              _isMobile ? 12 : 16,
              12,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(Icons.receipt_long,
                        size: _isMobile ? 22 : 24, color: Colors.black),
                    SizedBox(width: _isMobile ? 8 : 12),
                    Expanded(
                      child: Text(
                        'Completed GatePass View',
                        style: TextStyle(
                          fontSize: _isMobile ? 16 : 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    if (!_isMobile)
                      Container(
                        width: _isTablet ? 200 : 250,
                        height: 36,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          children: [
                            SizedBox(width: 8),
                            Icon(Icons.search, size: 16, color: Colors.grey),
                            SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                decoration: InputDecoration(
                                  hintText: 'Search...',
                                  border: InputBorder.none,
                                  hintStyle: TextStyle(fontSize: 13),
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal:
                                        0, // Remove horizontal padding since we have SizedBox on sides
                                    vertical:
                                        10, // Proper vertical padding for touch target
                                  ),
                                  isDense:
                                      true, // Reduces the height of the TextField
                                ),
                                style: TextStyle(fontSize: 13),
                                onChanged: (value) {
                                  setState(() => _searchQuery = value);
                                },
                              ),
                            ),
                            if (_searchQuery.isNotEmpty)
                              IconButton(
                                icon: Icon(Icons.clear, size: 14),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              ),
                          ],
                        ),
                      ),
                    SizedBox(width: 12),
                    IconButton(
                      icon: Icon(
                        _showFilters
                            ? Icons.filter_list_off
                            : Icons.filter_list,
                        size: 20,
                        color: _showFilters ? Colors.blue : Colors.black,
                      ),
                      onPressed: () {
                        setState(() => _showFilters = !_showFilters);
                      },
                      tooltip: 'Toggle Filters',
                    ),
                    IconButton(
                      icon: Icon(Icons.refresh, size: 20),
                      onPressed: () => _fetchGatePassData(page: 1),
                      tooltip: 'Refresh',
                    ),
                  ],
                ),
                if (_isMobile) ...[
                  SizedBox(height: 8),
                  Container(
                    height: 36,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 8),
                        Icon(Icons.search, size: 16, color: Colors.grey),
                        SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Search...',
                              border: InputBorder.none,
                              hintStyle: TextStyle(fontSize: 13),
                            ),
                            style: TextStyle(fontSize: 13),
                            onChanged: (value) {
                              setState(() => _searchQuery = value);
                            },
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          IconButton(
                            icon: Icon(Icons.clear, size: 14),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Filters
          if (_showFilters)
            Container(
              padding: EdgeInsets.all(_isMobile ? 12 : 16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  Text(
                    'Filter by Date Range',
                    style: TextStyle(
                      fontSize: _isMobile ? 12 : 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[700],
                    ),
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
                        onPressed: _clearDateFilters,
                        icon: const Icon(Icons.highlight_off, size: 20),
                        tooltip: 'Clear Dates',
                        color: Colors.red.shade300,
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Content
          Expanded(
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Loading...',
                          style: TextStyle(fontSize: 13, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : _hasError
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error, size: 40, color: Colors.grey),
                            SizedBox(height: 12),
                            Text(
                              'Error loading data',
                              style:
                                  TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                            SizedBox(height: 6),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 20),
                              child: Text(
                                _errorMessage,
                                textAlign: TextAlign.center,
                                style:
                                    TextStyle(fontSize: 12, color: Colors.grey),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SizedBox(height: 12),
                            TextButton(
                              onPressed: () => _fetchGatePassData(page: 1),
                              child:
                                  Text('Retry', style: TextStyle(fontSize: 13)),
                            ),
                          ],
                        ),
                      )
                    : _filteredGatePassList.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search_off,
                                    size: 40, color: Colors.grey[400]),
                                SizedBox(height: 12),
                                Text(
                                  _searchQuery.isEmpty
                                      ? 'No data available'
                                      : 'No results found',
                                  style: TextStyle(
                                      fontSize: 14, color: Colors.grey),
                                ),
                              ],
                            ),
                          )
                        : _isMobile
                            ? ListView.builder(
                                itemCount: _filteredGatePassList.length,
                                itemBuilder: (context, index) {
                                  return _buildMobileCard(
                                      _filteredGatePassList[index]);
                                },
                              )
                            : _buildWebTable(),
          ),

          // Pagination
          if (!_isLoading && !_hasError && _filteredGatePassList.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey[300]!)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Showing ${_filteredGatePassList.length} of $_totalItems',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.chevron_left, size: 18),
                        onPressed: _currentPage > 1
                            ? () => _fetchGatePassData(page: _currentPage - 1)
                            : null,
                        color: _currentPage > 1 ? Colors.black : Colors.grey,
                      ),
                      Text(
                        'Page $_currentPage',
                        style: TextStyle(fontSize: 12),
                      ),
                      IconButton(
                        icon: Icon(Icons.chevron_right, size: 18),
                        onPressed: _currentPage <
                                (_totalItems / _itemsPerPage).ceil()
                            ? () => _fetchGatePassData(page: _currentPage + 1)
                            : null,
                        color:
                            _currentPage < (_totalItems / _itemsPerPage).ceil()
                                ? Colors.black
                                : Colors.grey,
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

  Widget _buildDatePicker({
    required TextEditingController controller,
    required String hint,
    required VoidCallback onTap,
  }) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(4),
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
          prefixIcon:
              const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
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
      _fetchGatePassData(page: 1);
    }
  }

  void _clearDateFilters() {
    setState(() {
      _fromDate = null;
      _toDate = null;
      _fromDateController.clear();
      _toDateController.clear();
    });
    _fetchGatePassData(page: 1);
  }
}

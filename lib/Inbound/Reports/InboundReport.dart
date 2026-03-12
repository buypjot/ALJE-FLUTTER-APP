import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

class InboundReport extends StatefulWidget {
  const InboundReport({super.key});

  @override
  State<InboundReport> createState() => _InboundReportState();
}

class _InboundReportState extends State<InboundReport> {
  List<dynamic> _allShipments = [];
  List<dynamic> _filteredShipments = [];
  Map<String, List<dynamic>> _productsByDocNo = {};
  bool _isLoadingShipments = true;
  bool _isLoadingProducts = true;
  String _searchQueryShipments = '';
  int _currentPageShipments = 1;
  final int _itemsPerPage = 15;
  final _scrollControllerShipments = ScrollController();
  final _searchControllerShipments = TextEditingController();

  // Date filter variables
  DateTime? _fromDate;
  DateTime? _toDate;
  final TextEditingController _fromDateController = TextEditingController();
  final TextEditingController _toDateController = TextEditingController();

  String? _selectedSupplier;
  List<String> _supplierNames = [];
  bool _isLoadingSuppliers = true;

  @override
  void initState() {
    super.initState();
    _fetchShipments();
    _fetchAllProducts();
    _fetchSupplierNames();
    _scrollControllerShipments.addListener(_scrollListenerShipments);
  }

  @override
  void dispose() {
    _scrollControllerShipments.dispose();
    _searchControllerShipments.dispose();
    _fromDateController.dispose();
    _toDateController.dispose();
    super.dispose();
  }

  Future<void> _fetchSupplierNames() async {
    final IpAddress = await getActiveInbound_IpAddress();

    final url = Uri.parse("$IpAddress/get_unique_supplier/");
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        final List<dynamic> vendors = jsonData['vendors'];

        setState(() {
          VendorNameList = vendors.map((v) => v.toString()).toList();
        });
      } else {
        print("Failed to fetch vendor names");
      }
    } catch (e) {
      print("Error: $e");
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '-';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd-MMM-yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  Future<void> _fetchShipments() async {
    final ipAddress = await getActiveInbound_IpAddress();

    setState(() => _isLoadingShipments = true);
    try {
      final response = await http.get(
        Uri.parse('$ipAddress/get_inbound-shipments/'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _allShipments = data['data'];
          _filteredShipments = _allShipments;
          _isLoadingShipments = false;
        });
      } else {
        throw Exception('Failed to load: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => _isLoadingShipments = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Errorrrrrr loading shipments: ${e.toString()}')),
      );
    }
  }

  // Fetch all products and organize by DOC_NO
  Future<void> _fetchAllProducts() async {
    final ipAddress = await getActiveInbound_IpAddress();

    setState(() => _isLoadingProducts = true);
    try {
      // Try with limit parameter first
      final response = await http.get(
        Uri.parse('$ipAddress/get_all_bayan_details/?limit=5000'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['data'] != null && data['data'] is List) {
          final allProducts = data['data'] as List<dynamic>;
          final Map<String, List<dynamic>> productsByDocNo = {};

          for (var product in allProducts) {
            final docNo = product['DOC_NO']?.toString().trim();
            if (docNo != null && docNo.isNotEmpty) {
              if (!productsByDocNo.containsKey(docNo)) {
                productsByDocNo[docNo] = [];
              }
              productsByDocNo[docNo]!.add(product);
            }
          }

          setState(() {
            _productsByDocNo = productsByDocNo;
            _isLoadingProducts = false;
          });

          print(
              'Loaded ${allProducts.length} products, organized into ${productsByDocNo.length} DOC_NOs');
        } else {
          // Fallback: try without parameters
          final fallbackResponse = await http.get(
            Uri.parse('$ipAddress/get_all_bayan_details/'),
          );

          if (fallbackResponse.statusCode == 200) {
            final fallbackData = json.decode(fallbackResponse.body);

            if (fallbackData['data'] != null && fallbackData['data'] is List) {
              final allProducts = fallbackData['data'] as List<dynamic>;
              final Map<String, List<dynamic>> productsByDocNo = {};

              for (var product in allProducts) {
                final docNo = product['DOC_NO']?.toString().trim();
                if (docNo != null && docNo.isNotEmpty) {
                  if (!productsByDocNo.containsKey(docNo)) {
                    productsByDocNo[docNo] = [];
                  }
                  productsByDocNo[docNo]!.add(product);
                }
              }

              setState(() {
                _productsByDocNo = productsByDocNo;
                _isLoadingProducts = false;
              });

              print('Fallback loaded ${allProducts.length} products');
            }
          } else {
            throw Exception(
                'Failed to load products: ${fallbackResponse.statusCode}');
          }
        }
      } else {
        throw Exception('Failed to load products: ${response.statusCode}');
      }
    } catch (e) {
      print('Fetch products error: $e');
      setState(() => _isLoadingProducts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading products: ${e.toString()}')),
      );
    }
  }

  // Direct API call to get products for a specific DOC_NO
  Future<List<dynamic>> _fetchProductsByDocNo(String docNo) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();

      // First try the dedicated endpoint
      final response = await http.get(
        Uri.parse('$ipAddress/get_products_by_docno/?doc_no=$docNo'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['data'] ?? [];
      } else {
        // Fallback: filter from all products
        print('Direct API call failed, filtering from cache');
        final allProducts = _productsByDocNo.values.expand((x) => x).toList();
        return allProducts.where((product) {
          final productDocNo = product['DOC_NO']?.toString().trim();
          return productDocNo == docNo;
        }).toList();
      }
    } catch (e) {
      print('Error in direct API call: $e');
      return [];
    }
  }

  void _filterShipments(String query) {
    setState(() {
      _searchQueryShipments = query;
      _currentPageShipments = 1;
      _filteredShipments = _allShipments.where((shipment) {
        final docNo = shipment['DOC_NO']?.toString().toLowerCase() ?? '';
        final supplier =
            shipment['SUPPLIER_NAME']?.toString().toLowerCase() ?? '';
        final blNo = shipment['HOUSE_PL']?.toString().toLowerCase() ?? '';

        bool searchMatch = query.isEmpty ||
            docNo.contains(query.toLowerCase()) ||
            supplier.contains(query.toLowerCase()) ||
            blNo.contains(query.toLowerCase());

        bool supplierMatch = _selectedSupplier == null ||
            _selectedSupplier!.isEmpty ||
            supplier == _selectedSupplier!.toLowerCase();

        bool dateInRange = true;
        if (_fromDate != null || _toDate != null) {
          try {
            final shipmentDateStr = shipment['DATE'];
            if (shipmentDateStr != null && shipmentDateStr.isNotEmpty) {
              final shipmentDate = DateTime.parse(shipmentDateStr);
              if (_fromDate != null && shipmentDate.isBefore(_fromDate!)) {
                dateInRange = false;
              }
              if (_toDate != null && shipmentDate.isAfter(_toDate!)) {
                dateInRange = false;
              }
            } else {
              dateInRange = false;
            }
          } catch (e) {
            dateInRange = false;
          }
        }

        return searchMatch && supplierMatch && dateInRange;
      }).toList();
    });
  }

  Future<void> _selectFromDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _fromDate) {
      setState(() {
        _fromDate = picked;
        _fromDateController.text = DateFormat('dd-MMM-yyyy').format(picked);
        _filterShipments(_searchQueryShipments);
      });
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _toDate) {
      setState(() {
        _toDate = picked;
        _toDateController.text = DateFormat('dd-MMM-yyyy').format(picked);
        _filterShipments(_searchQueryShipments);
      });
    }
  }

  void _handleVendorSelection(String vendorName) {
    setState(() {
      VendorNameController.text = vendorName;
      _selectedSupplier = vendorName;
      _filterEnabledvendor = false;
      _selectedIndexvendor = VendorNameList.indexOf(vendorName);
    });
    _filterShipments(_searchQueryShipments);
  }

  void _clearDateFilters() {
    setState(() {
      _fromDate = null;
      _toDate = null;
      _fromDateController.clear();
      _toDateController.clear();
      _selectedSupplier = null;
      VendorNameController.clear();
      _filterShipments(_searchQueryShipments);
    });
  }

  List<dynamic> get _paginatedShipments {
    final startIndex = (_currentPageShipments - 1) * _itemsPerPage;
    if (startIndex >= _filteredShipments.length) return [];
    return _filteredShipments.sublist(
      startIndex,
      startIndex + _itemsPerPage > _filteredShipments.length
          ? _filteredShipments.length
          : startIndex + _itemsPerPage,
    );
  }

  void _scrollListenerShipments() {
    if (_scrollControllerShipments.position.pixels ==
        _scrollControllerShipments.position.maxScrollExtent) {
      if (_currentPageShipments * _itemsPerPage < _filteredShipments.length) {
        setState(() => _currentPageShipments++);
      }
    }
  }

  List<dynamic> _getProductsForShipment(String docNo) {
    final cleanDocNo = docNo.trim();

    if (_productsByDocNo.containsKey(cleanDocNo)) {
      return _productsByDocNo[cleanDocNo]!;
    } else {
      // Check if any products exist at all
      final allProducts = _productsByDocNo.values.expand((x) => x).toList();
      final filteredProducts = allProducts.where((product) {
        final productDocNo = product['DOC_NO']?.toString().trim();
        return productDocNo == cleanDocNo;
      }).toList();

      if (filteredProducts.isNotEmpty &&
          !_productsByDocNo.containsKey(cleanDocNo)) {
        // Update cache
        _productsByDocNo[cleanDocNo] = filteredProducts;
      }

      return filteredProducts;
    }
  }

  TextEditingController VendorNameController = TextEditingController();
  FocusNode VendorFocusNode = FocusNode();
  List<String> VendorNameList = [];
  int? _selectedIndexvendor;
  int? _hoveredIndexvendor;
  bool _filterEnabledvendor = true;

  Future<Map<String, dynamic>> _fetchContainerDetails(String docNo) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/document_container_report');

      final Map<String, String> params = {
        'doc_no': docNo,
        'limit': '100',
        'container_offset': '0',
        'serial_offset': '0',
        'po_info_offset': '0',
      };

      final response = await http.get(
        url.replace(queryParameters: params),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data;
        } else {
          throw Exception('API returned success: false');
        }
      } else {
        throw Exception(
            'Failed to load container details. Status code: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching container details: $e');
    }
  }

  Future<Map<String, dynamic>> _fetchSerialDetails(String docNo) async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/document_container_report');

      final Map<String, String> params = {
        'doc_no': docNo,
        'limit': '100',
        'container_offset': '0',
        'serial_offset': '0',
        'po_info_offset': '0',
      };

      final response = await http.get(
        url.replace(queryParameters: params),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data;
        } else {
          throw Exception('API returned success: false');
        }
      } else {
        throw Exception(
            'Failed to load serial details. Status code: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching serial details: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isSmallScreen = MediaQuery.of(context).size.width < 800;

    return Scaffold(
      backgroundColor: colorScheme.surfaceVariant.withOpacity(0.05),
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.edit_document, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Inbound Reports',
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
                              "$saveloginrole ( $saveloginno )" ?? 'Loading...',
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
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: () {
                      _fetchShipments();
                      _fetchAllProducts();
                    },
                    tooltip: 'Refresh',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search and Date Filter Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                )
              ],
            ),
            child: Column(
              children: [
                // Search Row
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 36,
                        child: TextField(
                          controller: _searchControllerShipments,
                          decoration: InputDecoration(
                            hintText: 'Search DOC NO, Supplier, HOUSE_PL...',
                            hintStyle: TextStyle(
                                fontSize: 13,
                                color: colorScheme.onSurface.withOpacity(0.5)),
                            prefixIcon: Icon(Icons.search,
                                size: 18,
                                color: colorScheme.onSurface.withOpacity(0.7)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor:
                                colorScheme.surfaceVariant.withOpacity(0.3),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 0),
                            isDense: true,
                          ),
                          style: const TextStyle(fontSize: 13),
                          onChanged: _filterShipments,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: buttonColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_filteredShipments.length} records',
                        style: TextStyle(
                          fontSize: 12,
                          color: buttonColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Date Filter Row
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _fromDateController,
                        decoration: InputDecoration(
                          hintText: 'From Date',
                          hintStyle: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurface.withOpacity(0.5)),
                          prefixIcon: Icon(Icons.calendar_today,
                              size: 18,
                              color: colorScheme.onSurface.withOpacity(0.7)),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor:
                              colorScheme.surfaceVariant.withOpacity(0.3),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 0),
                          isDense: true,
                        ),
                        style: const TextStyle(fontSize: 13),
                        readOnly: true,
                        onTap: () => _selectFromDate(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _toDateController,
                        decoration: InputDecoration(
                          hintText: 'To Date',
                          hintStyle: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurface.withOpacity(0.5)),
                          prefixIcon: Icon(Icons.calendar_today,
                              size: 18,
                              color: colorScheme.onSurface.withOpacity(0.7)),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor:
                              colorScheme.surfaceVariant.withOpacity(0.3),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 0),
                          isDense: true,
                        ),
                        style: const TextStyle(fontSize: 13),
                        readOnly: true,
                        onTap: () => _selectToDate(context),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(child: _buildSupplierDropdown()),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.clear, size: 20),
                      onPressed: _clearDateFilters,
                      tooltip: 'Clear Date Filters',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Data Table
          Expanded(
            child: _isLoadingShipments
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _filteredShipments.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inbox_outlined,
                                size: 48,
                                color: colorScheme.onSurface.withOpacity(0.3)),
                            const SizedBox(height: 12),
                            Text(
                              _searchQueryShipments.isEmpty
                                  ? 'No shipment data available'
                                  : 'No results found',
                              style: TextStyle(
                                color: colorScheme.onSurface.withOpacity(0.6),
                                fontSize: 14,
                              ),
                            ),
                            if (_searchQueryShipments.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  _searchControllerShipments.clear();
                                  _filterShipments('');
                                },
                                child: Text('Clear search',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: colorScheme.primary)),
                              ),
                          ],
                        ),
                      )
                    : isSmallScreen
                        ? _buildMobileShipmentsList()
                        : _buildDesktopShipmentsTable(),
          ),

          // Pagination Controls
          if (!_isLoadingShipments && _filteredShipments.isNotEmpty)
            _buildPaginationControls(
              _currentPageShipments,
              _filteredShipments.length,
              (page) => setState(() => _currentPageShipments = page),
            ),
        ],
      ),
    );
  }

  Widget _buildPaginationControls(
      int currentPage, int totalItems, Function(int) onPageChanged) {
    final colorScheme = Theme.of(context).colorScheme;
    final totalPages = (totalItems / _itemsPerPage).ceil();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
            top: BorderSide(color: colorScheme.outline.withOpacity(0.1))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_left, size: 20),
            onPressed:
                currentPage > 1 ? () => onPageChanged(currentPage - 1) : null,
            color: currentPage > 1
                ? colorScheme.primary
                : colorScheme.onSurface.withOpacity(0.3),
            padding: EdgeInsets.zero,
            iconSize: 20,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Page $currentPage of $totalPages',
              style: TextStyle(
                  fontSize: 12, color: colorScheme.onSurface.withOpacity(0.8)),
            ),
          ),
          IconButton(
            icon: Icon(Icons.chevron_right, size: 20),
            onPressed: currentPage * _itemsPerPage < totalItems
                ? () => onPageChanged(currentPage + 1)
                : null,
            color: currentPage * _itemsPerPage < totalItems
                ? colorScheme.primary
                : colorScheme.onSurface.withOpacity(0.3),
            padding: EdgeInsets.zero,
            iconSize: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopShipmentsTable() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          scrollbars: true,
        ),
        child: Scrollbar(
          thumbVisibility: true,
          trackVisibility: true,
          thickness: 7,
          radius: const Radius.circular(10),
          controller: _scrollControllerShipments,
          child: SingleChildScrollView(
            controller: _scrollControllerShipments,
            scrollDirection: Axis.horizontal,
            child: Container(
              constraints: BoxConstraints(
                minWidth: MediaQuery.of(context).size.width - 24,
              ),
              child: DataTable(
                headingRowHeight: 40,
                dataRowHeight: 48,
                horizontalMargin: 16,
                columnSpacing: 24,
                dividerThickness: 0.5,
                headingTextStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
                dataTextStyle: const TextStyle(fontSize: 12),
                headingRowColor: MaterialStateProperty.resolveWith<Color>(
                  (Set<MaterialState> states) {
                    return buttonColor;
                  },
                ),
                columns: [
                  DataColumn(label: _buildHeaderCell('DOC NO', 120)),
                  DataColumn(label: _buildHeaderCell('Bayan', 120)),
                  DataColumn(label: _buildHeaderCell('Supplier', 180)),
                  DataColumn(label: _buildHeaderCell('House PL', 140)),
                  DataColumn(
                      label: _buildHeaderCell(
                          'CountainerCount', 80, TextAlign.center)),
                  DataColumn(label: _buildHeaderCell('Clearance', 100)),
                  DataColumn(label: _buildHeaderCell('ETA', 100)),
                  DataColumn(label: _buildHeaderCell('Master PL', 100)),
                  DataColumn(label: _buildHeaderCell('Date', 100)),
                  DataColumn(label: _buildHeaderCell('More Info', 100)),
                ],
                rows: _paginatedShipments.map((shipment) {
                  final index = _paginatedShipments.indexOf(shipment);

                  return DataRow(
                    color: MaterialStateProperty.resolveWith<Color?>(
                      (Set<MaterialState> states) {
                        if (states.contains(MaterialState.selected)) {
                          return theme.colorScheme.primary.withOpacity(0.08);
                        }
                        return index.isEven
                            ? colorScheme.surfaceVariant.withOpacity(0.05)
                            : null;
                      },
                    ),
                    cells: [
                      DataCell(Text(shipment['DOC_NO'] ?? '-',
                          style: const TextStyle(fontWeight: FontWeight.w500))),
                      DataCell(Text(shipment['BAYAN_NO'] ?? '-',
                          style: const TextStyle(fontWeight: FontWeight.w500))),
                      DataCell(Text(shipment['SUPPLIER_NAME'] ?? '-',
                          overflow: TextOverflow.ellipsis)),
                      DataCell(Text(shipment['HOUSE_PL'] ?? '-',
                          overflow: TextOverflow.ellipsis)),
                      DataCell(Center(
                          child: Text(
                              shipment['CONTAINER_COUNT']?.toString() ?? '0'))),
                      DataCell(Text(_formatDate(shipment['CLEARANCE_DATE']),
                          overflow: TextOverflow.ellipsis)),
                      DataCell(Text(_formatDate(shipment['ETA_DATE']),
                          overflow: TextOverflow.ellipsis)),
                      DataCell(Text(shipment['MASTER_PL'] ?? '-',
                          overflow: TextOverflow.ellipsis)),
                      DataCell(Text(_formatDate(shipment['DATE']),
                          overflow: TextOverflow.ellipsis)),
                      DataCell(
                        TextButton(
                          onPressed: () => _showShipmentDetailDialog(shipment),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'View Details',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileShipmentsList() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView.builder(
      controller: _scrollControllerShipments,
      itemCount: _paginatedShipments.length,
      itemBuilder: (context, index) {
        final shipment = _paginatedShipments[index];

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          elevation: 1,
          child: InkWell(
            onTap: () => _showShipmentDetailDialog(shipment),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(shipment['DOC_NO'] ?? '-',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      Icon(
                        Icons.info_outline,
                        color: colorScheme.primary,
                        size: 18,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(shipment['SUPPLIER_NAME'] ?? '-',
                      style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurface.withOpacity(0.8))),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('BL: ${shipment['HOUSE_PL'] ?? '-'}',
                          style: TextStyle(fontSize: 12)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                            '${shipment['CONTAINER_COUNT']?.toString() ?? '0'} ContainerCount',
                            style: TextStyle(
                                fontSize: 11, color: colorScheme.primary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Date: ${_formatDate(shipment['DATE'])}',
                      style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showShipmentDetailDialog(Map<String, dynamic> shipment) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final docNo = shipment['DOC_NO']?.toString().trim() ?? '';
    final isMobile = Responsive.isMobile(context);

    // Get products from cache first
    List<dynamic> cachedProducts = _getProductsForShipment(docNo);

    print('Opening dialog for DOC_NO: $docNo');
    print('Cached products found: ${cachedProducts.length}');

    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: EdgeInsets.all(isMobile ? 8 : 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: _ShipmentDetailDialog(
          shipment: shipment,
          cachedProducts: cachedProducts,
          docNo: docNo,
          fetchProductsByDocNo: _fetchProductsByDocNo,
          showContainerDetailsDialog: _showContainerDetailsDialog,
          showSerialDetailsDialog: _showSerialDetailsDialog,
          formatDate: _formatDate,
        ),
      ),
    );
  }

  Widget _buildSupplierDropdown() {
    double screenWidth = MediaQuery.of(context).size.width;

    return Padding(
      padding: const EdgeInsets.only(top: 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Container(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 5),
                  Container(
                      height: 33,
                      width: Responsive.isDesktop(context)
                          ? screenWidth * 0.2
                          : screenWidth * 0.4,
                      child: SupplierDropdown()),
                ],
              ),
            ),
            SizedBox(width: 3),
          ],
        ),
      ),
    );
  }

  Widget SupplierDropdown() {
    return RawKeyboardListener(
      focusNode: FocusNode(),
      onKey: (RawKeyEvent event) {
        if (event is RawKeyDownEvent) {
          int currentIndex = VendorNameList.indexOf(VendorNameController.text);
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            if (currentIndex < VendorNameList.length - 1) {
              setState(() {
                _selectedIndexvendor = currentIndex + 1;
                VendorNameController.text =
                    VendorNameList[_selectedIndexvendor!];
                _filterEnabledvendor = false;
              });
            }
          } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            if (currentIndex > 0) {
              setState(() {
                _selectedIndexvendor = currentIndex - 1;
                VendorNameController.text =
                    VendorNameList[_selectedIndexvendor!];
                _filterEnabledvendor = false;
              });
            }
          }
        }
      },
      child: TypeAheadFormField<String>(
        textFieldConfiguration: TextFieldConfiguration(
          controller: VendorNameController,
          focusNode: VendorFocusNode,
          onSubmitted: (val) {
            _handleVendorSelection(val);
          },
          onChanged: (text) {
            setState(() {
              _filterEnabledvendor = true;
            });
          },
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.zero),
            contentPadding:
                const EdgeInsets.symmetric(vertical: 10.0, horizontal: 10.0),
            filled: true,
            hintText: 'Select Supplier Name',
            hintStyle: TextStyle(fontSize: 12, color: Colors.grey),
            fillColor: Colors.white,
            suffixIcon: const Icon(Icons.keyboard_arrow_down, size: 18),
          ),
          style: DropdownTextStyle,
        ),
        suggestionsCallback: (pattern) {
          if (_filterEnabledvendor && pattern.isNotEmpty) {
            return VendorNameList.where(
                (item) => item.toLowerCase().contains(pattern.toLowerCase()));
          } else {
            return VendorNameList;
          }
        },
        itemBuilder: (context, suggestion) {
          final index = VendorNameList.indexOf(suggestion);
          return MouseRegion(
            onEnter: (_) => setState(() {
              _hoveredIndexvendor = index;
            }),
            onExit: (_) => setState(() {
              _hoveredIndexvendor = null;
            }),
            child: Container(
              color: _selectedIndexvendor == index
                  ? Colors.grey.withOpacity(0.3)
                  : _selectedIndexvendor == null &&
                          VendorNameList.indexOf(VendorNameController.text) ==
                              index
                      ? Colors.grey.withOpacity(0.1)
                      : Colors.transparent,
              height: 28,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10.0),
                dense: true,
                title: Padding(
                  padding: const EdgeInsets.only(bottom: 5.0),
                  child: Text(suggestion, style: const TextStyle(fontSize: 13)),
                ),
              ),
            ),
          );
        },
        suggestionsBoxDecoration: const SuggestionsBoxDecoration(
          constraints: BoxConstraints(maxHeight: 150),
        ),
        onSuggestionSelected: (suggestion) {
          _handleVendorSelection(suggestion);
        },
        noItemsFoundBuilder: (context) => const Padding(
          padding: EdgeInsets.all(8.0),
          child: Text('No Items Found!!!', style: TextStyle(fontSize: 13)),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String? value) {
    final theme = Theme.of(context);
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value ?? '-',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ));
  }

  Widget _buildHeaderCell(String text, double width,
      [TextAlign align = TextAlign.left]) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        textAlign: align,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }

  void _showContainerDetailsDialog(Map<String, dynamic> shipment) async {
    final isMobile = Responsive.isMobile(context);
    final docNo = shipment['DOC_NO'] ?? '';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Center(
            child: Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: buttonColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(buttonColor),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading Container Details...',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Fetch container details
      final containerData = await _fetchContainerDetails(docNo);

      // Close loading dialog
      Navigator.of(context).pop();

      // Extract the data from the response
      final containers = containerData['containers'] ?? [];
      final totalCounts = containerData['total_counts'] ?? {};

      // Show container details dialog
      showDialog(
        context: context,
        builder: (context) => Dialog(
          insetPadding: EdgeInsets.all(isMobile ? 12 : 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 10,
          child: Container(
            constraints: BoxConstraints(
              maxWidth:
                  isMobile ? MediaQuery.of(context).size.width * 0.95 : 700,
              maxHeight:
                  isMobile ? MediaQuery.of(context).size.height * 0.85 : 750,
            ),
            decoration: BoxDecoration(
              color: buttonColor,
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  buttonColor,
                  buttonColor.withOpacity(0.95),
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with glassmorphism effect
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 16 : 20,
                    vertical: isMobile ? 12 : 16,
                  ),
                  decoration: BoxDecoration(
                    color: buttonColor.withOpacity(0.9),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(10),
                      topRight: Radius.circular(10),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: buttonColor.withOpacity(0.3),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.directions_boat_rounded,
                          color: Colors.white, size: isMobile ? 20 : 24),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Container Details • ${shipment['DOC_NO'] ?? ''}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isMobile ? 13 : 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            color: Colors.white, size: isMobile ? 20 : 24),
                        onPressed: () => Navigator.pop(context),
                        splashRadius: 20,
                      ),
                    ],
                  ),
                ),

                // Container details content
                Expanded(
                  child: Container(
                    padding: EdgeInsets.all(isMobile ? 12 : 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          colors.surface.withOpacity(0.9),
                          colors.surface.withOpacity(0.95),
                        ],
                      ),
                    ),
                    child: _buildContainerDetails(
                        containers, totalCounts, isMobile, colors),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      // Close loading dialog
      Navigator.of(context).pop();

      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load container details: $e'),
          backgroundColor: colors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );
    }
  }

  Widget _buildContainerDetails(List<dynamic> containers,
      Map<String, dynamic> totalCounts, bool isMobile, ColorScheme colors) {
    final totalCount = totalCounts['containers'] ?? containers.length;

    if (containers.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded,
                size: 48, color: colors.onSurface.withOpacity(0.4)),
            SizedBox(height: 16),
            Text(
              'No containers found',
              style: TextStyle(
                fontSize: 16,
                color: colors.onSurface.withOpacity(0.6),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header with count
        Container(
          padding: EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: colors.outline.withOpacity(0.3),
                width: 1,
              ),
            ),
          ),
          child: Row(
            children: [
              Text(
                'Containers',
                style: TextStyle(
                  fontSize: isMobile ? 13 : 13,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: buttonColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  totalCount.toString(),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: buttonColor,
                  ),
                ),
              ),
              Spacer(),
              Icon(Icons.filter_list_rounded,
                  size: 18, color: colors.onSurface.withOpacity(0.6)),
            ],
          ),
        ),

        SizedBox(height: 12),

        // Container list
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: colors.surfaceVariant.withOpacity(0.3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Scrollbar(
                thumbVisibility: true,
                thickness: 6,
                radius: Radius.circular(3),
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: containers.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.outline.withOpacity(0.2),
                  ),
                  itemBuilder: (context, index) {
                    final container = containers[index];
                    return ExpansionTile(
                      tilePadding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 12 : 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: buttonColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.directions_boat_rounded,
                            size: 20, color: buttonColor),
                      ),
                      title: Text(
                        container['CONTAINER_NO']?.toString() ?? 'N/A',
                        style: TextStyle(
                          fontSize: isMobile ? 14 : 15,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(height: 4),
                          Text(
                            'Seal: ${container['SEAL_NO']?.toString() ?? 'N/A'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurface.withOpacity(0.7),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'HS Code: ${container['HS_CODE']?.toString() ?? 'N/A'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurface.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${container['GW']?.toString() ?? 'N/A'} kg',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: buttonColor,
                            ),
                          ),
                          SizedBox(height: 2),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: buttonColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Gross Weight',
                              style: TextStyle(
                                fontSize: 10,
                                color: buttonColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      children: [
                        Container(
                          padding: EdgeInsets.all(12),
                          color: colors.surfaceVariant.withOpacity(0.1),
                          child: Column(
                            children: [
                              // First row of details
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildDetailItem('Model No',
                                      container['ITEM_CODE'], colors),
                                  _buildDetailItem(
                                      'HS Code', container['HS_CODE'], colors),
                                  _buildDetailItem(
                                      'QTY 1', container['QTY_1'], colors),
                                ],
                              ),
                              SizedBox(height: 8),
                              // Second row of details
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildDetailItem('Measure 1',
                                      container['MEASURE_1'], colors),
                                  _buildDetailItem(
                                      'QTY 2', container['QTY_2'], colors),
                                  _buildDetailItem('Measure 2',
                                      container['MEASURE_2'], colors),
                                ],
                              ),
                              SizedBox(height: 8),
                              // Third row of details
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildDetailItem(
                                      'MW', container['MW'], colors),
                                  _buildDetailItem(
                                      'GW', container['GW'], colors),
                                  _buildDetailItem(
                                      'KGS', container['KGS'], colors),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),

        // Summary footer
        if (containers.isNotEmpty) ...[
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: buttonColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: buttonColor.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Containers:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.onSurface.withOpacity(0.7),
                  ),
                ),
                Text(
                  totalCount.toString(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: buttonColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailItem(String label, dynamic value, ColorScheme colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.onSurface.withOpacity(0.6),
          ),
        ),
        SizedBox(height: 2),
        Text(
          value?.toString() ?? 'N/A',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
      ],
    );
  }

  void _showSerialDetailsDialog(Map<String, dynamic> shipment) async {
    final isMobile = Responsive.isMobile(context);
    final docNo = shipment['DOC_NO'] ?? '';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final serialData = await _fetchSerialDetails(docNo);

    // ADD DEBUG LOGGING
    print('Serial Data Response: $serialData');
    print('Serials array length: ${serialData.length}');

    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Center(
            child: Container(
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(colors.secondary),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading Serial Details...',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Fetch serial details
      final serialData = await _fetchSerialDetails(docNo);

      // Close loading dialog
      Navigator.of(context).pop();

      // Extract the data from the response
      final serials = serialData['serials'] ?? [];
      final totalCounts = serialData['total_counts'] ?? {};

      // Show serial details dialog
      showDialog(
        context: context,
        builder: (context) => Dialog(
          insetPadding: EdgeInsets.all(isMobile ? 12 : 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 10,
          child: Container(
            constraints: BoxConstraints(
              maxWidth:
                  isMobile ? MediaQuery.of(context).size.width * 0.95 : 700,
              maxHeight:
                  isMobile ? MediaQuery.of(context).size.height * 0.85 : 700,
            ),
            decoration: BoxDecoration(
              color: buttonColor,
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  buttonColor,
                  buttonColor.withOpacity(0.95),
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with glassmorphism effect
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 16 : 20,
                    vertical: isMobile ? 12 : 16,
                  ),
                  decoration: BoxDecoration(
                    color: buttonColor.withOpacity(0.9),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: buttonColor.withOpacity(0.3),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.qr_code_scanner_rounded,
                          color: Colors.white, size: isMobile ? 20 : 24),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Serial Number Details • ${shipment['DOC_NO'] ?? ''}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isMobile ? 13 : 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            color: Colors.white, size: isMobile ? 20 : 24),
                        onPressed: () => Navigator.pop(context),
                        splashRadius: 20,
                      ),
                    ],
                  ),
                ),

                // Serial details content
                Expanded(
                  child: Container(
                    padding: EdgeInsets.all(isMobile ? 12 : 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          colors.surface.withOpacity(0.9),
                          colors.surface.withOpacity(0.95),
                        ],
                      ),
                    ),
                    child: _buildSerialDetails(
                        serials, totalCounts, isMobile, colors),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      // Close loading dialog
      Navigator.of(context).pop();

      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to load serial details: $e'),
          backgroundColor: colors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      );
    }
  }

  Widget _buildSerialDetails(List<dynamic> serials,
      Map<String, dynamic> totalCounts, bool isMobile, ColorScheme colors) {
    final totalCount = totalCounts['serials'] ?? serials.length;
    String searchQuery = '';

    return StatefulBuilder(
      builder: (context, setState) {
        // Filter serials based on search query
        final filteredSerials = searchQuery.isEmpty
            ? serials
            : serials.where((serial) {
                final serialNo =
                    serial['SERIAL_NO']?.toString().toLowerCase() ?? '';
                final modelNo =
                    serial['MODEL_NO']?.toString().toLowerCase() ?? '';
                return serialNo.contains(searchQuery.toLowerCase()) ||
                    modelNo.contains(searchQuery.toLowerCase());
              }).toList();

        if (serials.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.qr_code_2_rounded,
                    size: 48, color: colors.onSurface.withOpacity(0.4)),
                SizedBox(height: 16),
                Text(
                  'No serial numbers found',
                  style: TextStyle(
                    fontSize: 16,
                    color: colors.onSurface.withOpacity(0.6),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search bar
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.surfaceVariant.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded,
                      size: 20, color: colors.onSurface.withOpacity(0.5)),
                  SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search by serial or model number...',
                        border: InputBorder.none,
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: colors.onSurface.withOpacity(0.5),
                        ),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurface,
                      ),
                      onChanged: (value) {
                        setState(() {
                          searchQuery = value;
                        });
                      },
                    ),
                  ),
                  if (searchQuery.isNotEmpty)
                    IconButton(
                      icon: Icon(Icons.clear_rounded,
                          size: 18, color: colors.onSurface.withOpacity(0.5)),
                      onPressed: () {
                        setState(() {
                          searchQuery = '';
                        });
                      },
                    ),
                ],
              ),
            ),

            SizedBox(height: 12),

            // Header with count
            Container(
              padding: EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colors.outline.withOpacity(0.3),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    'Serial Numbers',
                    style: TextStyle(
                      fontSize: isMobile ? 13 : 13,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  SizedBox(width: 8),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.secondary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${filteredSerials.length} of $totalCount',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.secondary,
                      ),
                    ),
                  ),
                  Spacer(),
                  Icon(Icons.filter_alt_rounded,
                      size: 18, color: colors.onSurface.withOpacity(0.6)),
                ],
              ),
            ),

            SizedBox(height: 12),

            // Serial list
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: colors.surfaceVariant.withOpacity(0.3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Scrollbar(
                    thumbVisibility: true,
                    thickness: 6,
                    radius: Radius.circular(3),
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: filteredSerials.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.outline.withOpacity(0.2),
                      ),
                      itemBuilder: (context, index) {
                        final serial = filteredSerials[index];
                        return Container(
                          color: index.isEven
                              ? colors.surface
                              : colors.surfaceVariant.withOpacity(0.1),
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 12 : 16,
                              vertical: 4,
                            ),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colors.secondary.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.qr_code_rounded,
                                  size: 20, color: colors.secondary),
                            ),
                            title: Text(
                              serial['SERIAL_NO']?.toString() ?? 'N/A',
                              style: TextStyle(
                                fontSize: isMobile ? 14 : 15,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurface,
                                fontFamily: 'Monospace',
                              ),
                            ),
                            subtitle: Text(
                              'Model: ${serial['MODEL_NO']?.toString() ?? 'N/A'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onSurface.withOpacity(0.7),
                              ),
                            ),
                            trailing: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: colors.secondary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'ID: ${serial['ID']?.toString() ?? 'N/A'}',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: colors.secondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            children: [
                              Container(
                                padding: EdgeInsets.all(12),
                                color: colors.surfaceVariant.withOpacity(0.1),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _buildDetailItem('Document No',
                                            serial['DOC_NO'], colors),
                                        _buildDetailItem('Bayan No',
                                            serial['BAYAN_NO'], colors),
                                      ],
                                    ),
                                    SizedBox(height: 8),
                                    // Row(
                                    //   mainAxisAlignment:
                                    //       MainAxisAlignment.spaceBetween,
                                    //   children: [
                                    //     _buildDetailItem('Initiator No',
                                    //         serial['INITIATOR_NO'], colors),
                                    //     // _buildDetailItem('Initiator Name',
                                    //     //     serial['INITIATOR_NAME'], colors),
                                    //   ],
                                    // ),
                                    // SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _buildDetailItem(
                                            'Creation Date',
                                            _formatDate(
                                                serial['CREATION_DATE']),
                                            colors),
                                        _buildDetailItem('Model No',
                                            serial['MODEL_NO'], colors),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),

            // Summary footer
            SizedBox(height: 12),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.secondary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: colors.secondary.withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Serial Numbers:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurface.withOpacity(0.7),
                        ),
                      ),
                      if (searchQuery.isNotEmpty)
                        Text(
                          'Filtered: ${filteredSerials.length}',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.secondary,
                          ),
                        ),
                    ],
                  ),
                  Text(
                    totalCount.toString(),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// New Stateful Widget for the dialog to manage its own state
class _ShipmentDetailDialog extends StatefulWidget {
  final Map<String, dynamic> shipment;
  final List<dynamic> cachedProducts;
  final String docNo;
  final Future<List<dynamic>> Function(String) fetchProductsByDocNo;
  final Function(Map<String, dynamic>) showContainerDetailsDialog;
  final Function(Map<String, dynamic>) showSerialDetailsDialog;
  final String Function(String?) formatDate;

  const _ShipmentDetailDialog({
    required this.shipment,
    required this.cachedProducts,
    required this.docNo,
    required this.fetchProductsByDocNo,
    required this.showContainerDetailsDialog,
    required this.showSerialDetailsDialog,
    required this.formatDate,
  });

  @override
  State<_ShipmentDetailDialog> createState() => _ShipmentDetailDialogState();
}

class _ShipmentDetailDialogState extends State<_ShipmentDetailDialog> {
  late List<dynamic> _products;
  bool _isLoadingProducts = false;
  bool _hasTriedDirectApi = false;

  @override
  void initState() {
    super.initState();
    _products = widget.cachedProducts;

    // If no cached products, try direct API call immediately
    if (_products.isEmpty) {
      _loadProductsFromApi();
    }
  }

  Future<void> _loadProductsFromApi() async {
    if (_hasTriedDirectApi) return;

    setState(() {
      _isLoadingProducts = true;
      _hasTriedDirectApi = true;
    });

    try {
      final apiProducts = await widget.fetchProductsByDocNo(widget.docNo);

      setState(() {
        _products = apiProducts;
        _isLoadingProducts = false;
      });

      print(
          'API loaded ${apiProducts.length} products for DOC_NO: ${widget.docNo}');
    } catch (e) {
      setState(() {
        _isLoadingProducts = false;
      });
      print('Error loading products from API: $e');
    }
  }

  Widget _buildProductsTable(
      List<dynamic> products, ColorScheme colorScheme, bool isMobile) {
    if (products.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.inventory_outlined,
                  size: 48, color: colorScheme.onSurface.withOpacity(0.3)),
              SizedBox(height: 8),
              Text(
                'No products found for this shipment',
                style: TextStyle(
                  color: colorScheme.onSurface.withOpacity(0.6),
                  fontSize: isMobile ? 12 : 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Get available fields from first product
    final firstProduct = products.isNotEmpty ? products[0] : {};

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: isMobile ? 36 : 40,
        dataRowHeight: isMobile ? 32 : 36,
        columnSpacing: isMobile ? 12 : 16,
        headingTextStyle: TextStyle(
          fontSize: isMobile ? 11 : 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        dataTextStyle: TextStyle(fontSize: isMobile ? 10 : 11),
        headingRowColor: MaterialStateProperty.resolveWith<Color>(
          (Set<MaterialState> states) => buttonColor.withOpacity(0.8),
        ),
        columns: [
          DataColumn(
              label: _buildHeaderCell('PO Number', isMobile ? 100 : 120)),
          DataColumn(
              label: _buildHeaderCell('Item Code', isMobile ? 100 : 120)),
          DataColumn(
              label: _buildHeaderCell('Item Desc', isMobile ? 150 : 200)),
          DataColumn(label: _buildHeaderCell('Class', isMobile ? 80 : 100)),
          DataColumn(label: _buildHeaderCell('Subclass', isMobile ? 80 : 100)),
          DataColumn(
              label: _buildHeaderCell(
                  'PO Qty', isMobile ? 60 : 80, TextAlign.center)),
          DataColumn(
              label: _buildHeaderCell(
                  'Rec Qty', isMobile ? 60 : 80, TextAlign.center)),
          DataColumn(
              label: _buildHeaderCell(
                  'Balance', isMobile ? 60 : 80, TextAlign.center)),
          DataColumn(
              label: _buildHeaderCell(
                  'Shipped', isMobile ? 60 : 80, TextAlign.center)),
        ],
        rows: products.map((product) {
          return DataRow(
            cells: [
              DataCell(Text(
                (product['PO_NUMBER'] ?? product['PO_NO'] ?? '-').toString(),
                style: TextStyle(fontSize: isMobile ? 10 : 11),
              )),
              DataCell(Text(
                (product['ITEM_CODE'] ?? product['MODEL_NO'] ?? '-').toString(),
                style: TextStyle(fontSize: isMobile ? 10 : 11),
              )),
              DataCell(Text(
                (product['ITEM_DESC'] ?? product['DESCRIPTION'] ?? '-')
                    .toString(),
                style: TextStyle(fontSize: isMobile ? 10 : 11),
                overflow: TextOverflow.ellipsis,
              )),
              DataCell(Text(
                (product['CLASS'] ?? '-').toString(),
                style: TextStyle(fontSize: isMobile ? 10 : 11),
              )),
              DataCell(Text(
                (product['SUBCLASS'] ?? '-').toString(),
                style: TextStyle(fontSize: isMobile ? 10 : 11),
              )),
              DataCell(Center(
                child: Text(
                  (product['PO_QTY'] ?? product['QUANTITY'] ?? '0').toString(),
                  style: TextStyle(fontSize: isMobile ? 10 : 11),
                ),
              )),
              DataCell(Center(
                child: Text(
                  (product['REC_QTY'] ?? product['RECEIVED_QTY'] ?? '0')
                      .toString(),
                  style: TextStyle(fontSize: isMobile ? 10 : 11),
                ),
              )),
              DataCell(Center(
                child: Text(
                  (product['BALANCE_QTY'] ?? product['BALANCE'] ?? '0')
                      .toString(),
                  style: TextStyle(fontSize: isMobile ? 10 : 11),
                ),
              )),
              DataCell(Center(
                child: Text(
                  (product['SHIPPED_QTY'] ?? product['SHIPPED'] ?? '0')
                      .toString(),
                  style: TextStyle(fontSize: isMobile ? 10 : 11),
                ),
              )),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildHeaderCell(String text, double width,
      [TextAlign align = TextAlign.left]) {
    return SizedBox(
      width: width,
      child: Text(
        text,
        textAlign: align,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String? value) {
    final theme = Theme.of(context);
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 120,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withOpacity(0.7),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value ?? '-',
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMobile = Responsive.isMobile(context);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isMobile
            ? MediaQuery.of(context).size.width * 0.98
            : MediaQuery.of(context).size.width * 0.9,
        maxHeight: isMobile
            ? MediaQuery.of(context).size.height * 0.95
            : MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header section
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: buttonColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(5),
                topRight: Radius.circular(5),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline,
                    color: colorScheme.onPrimary, size: isMobile ? 18 : 20),
                SizedBox(width: isMobile ? 8 : 12),
                Expanded(
                  child: Text(
                    'Shipment Details - ${widget.shipment['DOC_NO'] ?? ''}',
                    style: TextStyle(
                      color: colorScheme.onPrimary,
                      fontSize: isMobile ? 13 : 14,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          // Scrollable content area
          Expanded(
            child: Theme(
              data: Theme.of(context).copyWith(
                scrollbarTheme: ScrollbarThemeData(
                  thumbColor: MaterialStateProperty.all(
                      const Color.fromARGB(255, 87, 86, 86)),
                  trackColor: MaterialStateProperty.all(Colors.grey.shade300),
                  thickness: MaterialStateProperty.all(6),
                  radius: const Radius.circular(8),
                ),
              ),
              child: Scrollbar(
                thumbVisibility: true,
                trackVisibility: true,
                interactive: true,
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isMobile ? 12 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Shipment details
                      if (isMobile) ...[
                        _buildDetailRow(
                            'Supplier', widget.shipment['SUPPLIER_NAME']),
                        SizedBox(height: 6),
                        _buildDetailRow(
                            'House PL', widget.shipment['HOUSE_PL']),
                        SizedBox(height: 6),
                        _buildDetailRow(
                            'Master PL', widget.shipment['MASTER_PL']),
                        SizedBox(height: 6),
                        _buildDetailRow('Containers',
                            widget.shipment['CONTAINER_COUNT']?.toString()),
                        SizedBox(height: 6),
                        _buildDetailRow(
                            'Date', widget.formatDate(widget.shipment['DATE'])),
                        SizedBox(height: 6),
                        _buildDetailRow(
                            'Clearance Date',
                            widget
                                .formatDate(widget.shipment['CLEARANCE_DATE'])),
                        SizedBox(height: 6),
                        _buildDetailRow('ETA Date',
                            widget.formatDate(widget.shipment['ETA_DATE'])),
                        SizedBox(height: 6),
                        _buildDetailRow('POL', widget.shipment['POL']),
                        SizedBox(height: 6),
                        _buildDetailRow('POD', widget.shipment['POD']),
                        SizedBox(height: 6),
                        _buildDetailRow('Line', widget.shipment['LINE_NAME']),
                        SizedBox(height: 12),
                      ] else ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildDetailRow('Supplier',
                                      widget.shipment['SUPPLIER_NAME']),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'House PL', widget.shipment['HOUSE_PL']),
                                  SizedBox(height: 8),
                                  _buildDetailRow('Master PL',
                                      widget.shipment['MASTER_PL']),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'Containers',
                                      widget.shipment['CONTAINER_COUNT']
                                          ?.toString()),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'Date',
                                      widget
                                          .formatDate(widget.shipment['DATE'])),
                                  SizedBox(height: 8),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildDetailRow(
                                      'Clearance Date',
                                      widget.formatDate(
                                          widget.shipment['CLEARANCE_DATE'])),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'ETA Date',
                                      widget.formatDate(
                                          widget.shipment['ETA_DATE'])),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'POL', widget.shipment['POL']),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'POD', widget.shipment['POD']),
                                  SizedBox(height: 8),
                                  _buildDetailRow(
                                      'Line', widget.shipment['LINE_NAME']),
                                  SizedBox(height: 16),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],

                      // Products section
                      Row(
                        children: [
                          Text(
                            'Products (${_products.length})',
                            style: TextStyle(
                              fontSize: isMobile ? 13 : 14,
                              fontWeight: FontWeight.bold,
                              color: colorScheme.primary,
                            ),
                          ),
                          if (_isLoadingProducts) ...[
                            SizedBox(width: 8),
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                          Spacer(),
                          TextButton(
                            onPressed: () {
                              widget
                                  .showContainerDetailsDialog(widget.shipment);
                            },
                            child: Text(
                              'Container Details',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          SizedBox(width: 5),
                          TextButton(
                            onPressed: () {
                              widget.showSerialDetailsDialog(widget.shipment);
                            },
                            child: Text(
                              'SerialNo Details',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: isMobile ? 6 : 8),

                      if (_isLoadingProducts)
                        Padding(
                          padding: EdgeInsets.symmetric(
                              vertical: isMobile ? 12 : 16),
                          child: Center(
                            child: Column(
                              children: [
                                CircularProgressIndicator(strokeWidth: 2),
                                SizedBox(height: 8),
                                Text(
                                  'Loading products...',
                                  style: TextStyle(
                                    fontSize: isMobile ? 12 : 13,
                                    color:
                                        colorScheme.onSurface.withOpacity(0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: isMobile
                                ? MediaQuery.of(context).size.height * 0.4
                                : 300,
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.vertical,
                            child: _buildProductsTable(
                                _products, colorScheme, isMobile),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Footer with close button
          Container(
            padding: EdgeInsets.fromLTRB(isMobile ? 12 : 16, isMobile ? 6 : 8,
                isMobile ? 12 : 16, isMobile ? 12 : 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (_products.isEmpty && !_isLoadingProducts)
                  TextButton(
                    onPressed: _loadProductsFromApi,
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.primary,
                      padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 12 : 16,
                          vertical: isMobile ? 6 : 8),
                    ),
                    child: Text(
                      'Load Products',
                      style: TextStyle(fontSize: isMobile ? 13 : 14),
                    ),
                  ),
                SizedBox(width: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.primary,
                    padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 12 : 16,
                        vertical: isMobile ? 6 : 8),
                  ),
                  child: Text(
                    'Close',
                    style: TextStyle(fontSize: isMobile ? 13 : 14),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

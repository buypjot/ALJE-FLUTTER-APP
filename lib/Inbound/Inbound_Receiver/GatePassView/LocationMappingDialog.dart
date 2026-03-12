import 'package:flutter/material.dart';
import '../../../Location_Mapping.dart/Api_Config.dart';
import '../../../Location_Mapping.dart/styles.dart';

class LocationMappingDialog extends StatefulWidget {
  final int totalScannedQty;
  final String? allowedWarehouseName;
  final String itemCode;
  final Function(List<Map<String, dynamic>>) onConfirm;

  const LocationMappingDialog({
    Key? key,
    required this.totalScannedQty,
    this.previouslySavedQty = 0,
    this.allowedWarehouseName,
    required this.itemCode,
    required this.onConfirm,
  }) : super(key: key);

  final int previouslySavedQty;

  @override
  State<LocationMappingDialog> createState() => _LocationMappingDialogState();
}

class _LocationMappingDialogState extends State<LocationMappingDialog> {
  // Selection State
  String? _selectedWarehouse;
  String? _selectedWarehouseId;
  String? _selectedWarehouseNo;
  String? _selectedZone;
  String? _selectedBin;

  // Data Lists
  List<Map<String, String>> _warehouses = [];
  List<String> _warehouseNumbers = [];
  List<String> _zones = [];
  List<String> _bins = [];

  // Loading States
  bool isWarehouseLoading = false;
  bool isNumbersLoading = false;
  bool isZoneLoading = false;
  bool isBinLoading = false;

  // Allocation State
  final List<Map<String, dynamic>> _allocations = [];
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController locationMeasurementController =
      TextEditingController();
  final TextEditingController ItemMeasurementController =
      TextEditingController();
  final TextEditingController barcodeController =
      TextEditingController(); // Location Barcode

  // Store extended item details
  String _franchise = "";
  String _itemClass = "";
  String _subClass = "";
  String _productParts = "";

  int _currentStage = 0;

  @override
  void initState() {
    super.initState();
    _loadWarehousesList().then((_) {
      if (widget.allowedWarehouseName != null && mounted) {
        final wh = _warehouses.firstWhere(
            (e) => e['name'] == widget.allowedWarehouseName,
            orElse: () => {});
        if (wh.isNotEmpty) {
          _selectWarehouse(wh);
        }
      }
    });
    _qtyController.text = widget.totalScannedQty.toString();
    // Use 'itemcode' lowercase as per user snippet pattern
    _fetchItemDetails(type: "itemcode", value: widget.itemCode);
  }

  void _selectWarehouse(Map<String, String> wh) {
    final val = wh['name'];
    setState(() {
      _selectedWarehouse = val;
      _selectedWarehouseId = wh['id'];
      _selectedWarehouseNo = null;
      _selectedZone = null;
      _selectedBin = null;
      _warehouseNumbers.clear();
      _zones.clear();
      _bins.clear();
      _currentStage = 1;
    });
    _loadWarehouseNumbers();
  }

  // ================= API CALLS =================

  Future<void> _loadWarehousesList() async {
    setState(() => isWarehouseLoading = true);
    try {
      _warehouses = await ApiService.fetchWarehouseList();
    } catch (e) {
      _showSnackBar('Error loading warehouses: $e', Colors.red);
    } finally {
      setState(() => isWarehouseLoading = false);
    }
  }

  Future<void> _loadWarehouseNumbers() async {
    if (_selectedWarehouseId == null) return;
    setState(() => isNumbersLoading = true);
    try {
      _warehouseNumbers =
          await ApiService.fetchWarehouseNumbers(_selectedWarehouseId!);
      _warehouseNumbers.sort((a, b) {
        int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });
    } catch (e) {
      _showSnackBar('Error loading warehouse numbers', Colors.red);
    } finally {
      setState(() => isNumbersLoading = false);
    }
  }

  Future<void> _loadZones() async {
    if (_selectedWarehouseId == null || _selectedWarehouseNo == null) return;
    setState(() => isZoneLoading = true);
    try {
      _zones = await ApiService.fetchZoneList(
          _selectedWarehouseId!, _selectedWarehouseNo!);
      _zones.sort((a, b) {
        int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });
    } catch (e) {
      _showSnackBar('Error loading zones', Colors.red);
    } finally {
      setState(() => isZoneLoading = false);
    }
  }

  Future<void> _loadBins() async {
    if (_selectedWarehouseId == null ||
        _selectedWarehouseNo == null ||
        _selectedZone == null) return;
    setState(() => isBinLoading = true);
    try {
      _bins = await ApiService.fetchBinList(
          _selectedWarehouseId!, _selectedWarehouseNo!, _selectedZone!);
      _bins.sort((a, b) {
        int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
        return numA.compareTo(numB);
      });
    } catch (e) {
      _showSnackBar('Error loading bins', Colors.red);
    } finally {
      setState(() => isBinLoading = false);
    }
  }

  // ================= LOGIC =================

  int get _totalAllocated =>
      _allocations.fold(0, (sum, item) => sum + (item['quantity'] as int));

  int get _remainingQty => widget.totalScannedQty - _totalAllocated;

  double _safeDouble(dynamic value) {
    if (value == null) return 0.0;
    try {
      String cleaned = value
          .toString()
          .replaceAll("m³", "")
          .replaceAll("m2", "")
          .replaceAll("m", "")
          .replaceAll(RegExp(r"[^0-9.\-]"), "")
          .trim();
      return double.tryParse(cleaned) ?? 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  // 5. Fetch Location Measurement
  Future<void> _fetchLocationMeasurement() async {
    if (_selectedWarehouseId == null ||
        _selectedWarehouseNo == null ||
        _selectedZone == null ||
        _selectedBin == null) return;

    try {
      final data = await ApiService.fetchLocationMeasurement(
        WhrCode: _selectedWarehouseId!,
        whrId: _selectedWarehouseNo!,
        zoneId: _selectedZone!,
        binId: _selectedBin!,
      );
      print("📍 Location Measurement Response: $data"); // DEBUG

      if (data["status"] == "success" && data["data"] != null) {
        final measurementData = data["data"] as Map<String, dynamic>;

        setState(() {
          barcodeController.text =
              measurementData["WHR_Barcode"]?.toString() ?? "";
          print("Set Barcode: ${barcodeController.text}"); // DEBUG

          if (measurementData["LOC_Measurement"] != null) {
            final locMeasurement =
                (measurementData["LOC_Measurement"] as num).toDouble();
            // final usedlocMeasurement = (measurementData["Used_Cubic_Meter"] as num).toDouble();

            // Ensure we display something meaningful, user snippet had calculations but we'll show just raw for now or as requested
            locationMeasurementController.text =
                locMeasurement.toStringAsFixed(2);
          }
        });
      }
    } catch (e) {
      print("Error fetching location measurement: $e");
      setState(() {
        locationMeasurementController.text = "0.0";
        barcodeController.text = "";
      });
    }
  }

  // 6. Fetch Item Details
  Future<void> _fetchItemDetails(
      {required String type, required String value}) async {
    print("📦 Fetching Item Details - Type: $type, Value: $value"); // DEBUG
    try {
      final data = await ApiService.fetchItemDetails(type: type, value: value);
      print("📦 Item Details Response: $data"); // DEBUG

      if (data["status"] == "success") {
        setState(() {
          // Store item details as needed. For now just measurement
          ItemMeasurementController.text =
              data["Cubic_Meter"]?.toString() ?? "0.0";

          // Store other details
          _franchise = data["franchise"]?.toString() ?? "";
          _itemClass = data["item_class"]?.toString() ?? "";
          _subClass = data["subclass"]?.toString() ?? "";
          _productParts = data["product_parts"]?.toString() ?? "";

          print(
              "Saved Item Details - Meas: ${ItemMeasurementController.text}, Franch: $_franchise, Class: $_itemClass"); // DEBUG
        });
      } else {
        _showSnackBar(data["message"] ?? "No item found", Colors.orange);
      }
    } catch (e) {
      _showSnackBar('Error fetching item details', Colors.red);
    }
  }

  Future<void> _addAllocation() async {
    if (_selectedWarehouseId == null ||
        _selectedWarehouseNo == null ||
        _selectedZone == null ||
        _selectedBin == null) {
      _showSnackBar('Please complete selection', Colors.red);
      return;
    }

    // Validation: Check if Location Barcode is valid
    final barcode = barcodeController.text.trim();
    if (barcode.isEmpty || barcode == '0' || barcode == '00') {
      final shouldProceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 8),
              Text('Missing Location Info'),
            ],
          ),
          content: Text(
              'Location Barcode is missing or zero ($barcode).\nMeasurement: ${locationMeasurementController.text}\n\nDo you want to proceed anyway?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Proceed'),
            ),
          ],
        ),
      );

      if (shouldProceed != true) return;
    }

    final int qtyToAdd = int.tryParse(_qtyController.text) ?? 0;

    if (qtyToAdd <= 0) {
      _showSnackBar('Please enter a valid quantity.', Colors.red);
      return;
    }

    if (qtyToAdd > _remainingQty) {
      _showSnackBar('Quantity exceeds remaining scanned items.', Colors.red);
      return;
    }

    // Check if location already exists in allocations
    final existingIndex = _allocations.indexWhere((a) =>
        a['warehouseId'] == _selectedWarehouseId &&
        a['warehouseNo'] == _selectedWarehouseNo &&
        a['zone'] == _selectedZone &&
        a['bin'] == _selectedBin);

    setState(() {
      if (existingIndex != -1) {
        // Update existing
        _allocations[existingIndex]['quantity'] =
            (_allocations[existingIndex]['quantity'] as int) + qtyToAdd;
      } else {
        // Add new
        _allocations.add({
          'warehouseId': _selectedWarehouseId,
          'warehouseName': _selectedWarehouse,
          'warehouseNo': _selectedWarehouseNo,
          'zone': _selectedZone,
          'bin': _selectedBin,
          'quantity': qtyToAdd,
          'locationCode':
              '$_selectedWarehouseId.$_selectedWarehouseNo.$_selectedZone.$_selectedBin',
          'locationBarcode': barcodeController.text,
          'locationMeasurement':
              _safeDouble(locationMeasurementController.text),
          'itemMeasurement': _safeDouble(ItemMeasurementController.text),
          'franchise': _franchise,
          'itemClass': _itemClass,
          'subClass': _subClass,
          'productParts': _productParts,
        });
      }

      // Update remaining qty input
      _qtyController.text =
          (widget.totalScannedQty - _totalAllocated).toString();
    });
  }

  void _removeAllocation(int index) {
    setState(() {
      _allocations.removeAt(index);
      _qtyController.text =
          (widget.totalScannedQty - _totalAllocated).toString();
    });
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ================= UI BUILDER =================

  @override
  Widget build(BuildContext context) {
    final bool isTally = _totalAllocated == widget.totalScannedQty;
    final size = MediaQuery.of(context).size;
    final bool isMobile = size.width < 850;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: isMobile ? size.width : 900,
        height: isMobile ? size.height : 700,
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: 750,
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Map Location to Items',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      RichText(
                        text: TextSpan(
                          style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                          children: [
                            const TextSpan(text: 'Total Scanned Items: '),
                            TextSpan(
                              text: '${widget.previouslySavedQty}',
                              style: const TextStyle(
                                color: Colors.red, // Previously Saved (Red as requested)
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const TextSpan(text: ' + '),
                            TextSpan(
                              text: '${widget.totalScannedQty}',
                              style: const TextStyle(
                                color: Colors.green, // New Items (Green)
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(height: 32),

            // Main Content: Split View
            Expanded(
              child: Flex(
                direction: isMobile ? Axis.vertical : Axis.horizontal,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LEFT: Selection
                  Expanded(
                    flex: isMobile ? 5 : 4,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Warehouse Selection (Chips)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Warehouse',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF475569)),
                              ),
                              const SizedBox(height: 8),
                              isWarehouseLoading
                                  ? const SizedBox(
                                      height: 48,
                                      child: Center(
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2)))
                                  : Wrap(
                                      spacing: 8.0,
                                      runSpacing: 8.0,
                                      children: _warehouses.map((wh) {
                                        final isSelected =
                                            _selectedWarehouse == wh['name'];
                                        final isAllowed =
                                            widget.allowedWarehouseName ==
                                                    null ||
                                                wh['name'] ==
                                                    widget.allowedWarehouseName;

                                        return ChoiceChip(
                                          label: Text(wh['name']!),
                                          selected: isSelected,
                                          onSelected: isAllowed
                                              ? (selected) {
                                                  if (selected) {
                                                    _selectWarehouse(wh);
                                                  }
                                                }
                                              : null,
                                          backgroundColor: Colors.white,
                                          selectedColor:
                                              const Color(0xFF3B82F6),
                                          disabledColor: Colors.grey[200],
                                          labelStyle: TextStyle(
                                            color: isSelected
                                                ? Colors.white
                                                : isAllowed
                                                    ? Colors.black87
                                                    : Colors.grey[500],
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            side: BorderSide(
                                              color: isSelected
                                                  ? Colors.transparent
                                                  : isAllowed
                                                      ? Colors.grey[300]!
                                                      : Colors.grey[200]!,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          if (_selectedWarehouse != null) ...[
                            // Warehouse No Selection
                            _buildSelectionColumn(
                              title: 'Warehouse No',
                              items: _warehouseNumbers,
                              selectedItem: _selectedWarehouseNo,
                              isLoading: isNumbersLoading,
                              onItemSelected: (item) async {
                                setState(() {
                                  _selectedWarehouseNo = item;
                                  _currentStage = 2;
                                  _selectedZone = null;
                                  _selectedBin = null;
                                  _zones.clear();
                                  _bins.clear();
                                });
                                await _loadZones();
                              },
                              isCompleted: _selectedWarehouseNo != null,
                            ),
                            const Divider(height: 24),

                            // Zone Selection
                            if (_currentStage >= 2 &&
                                _selectedWarehouseNo != null) ...[
                              _buildSelectionColumn(
                                title: 'Zone',
                                items: _zones,
                                selectedItem: _selectedZone,
                                isLoading: isZoneLoading,
                                onItemSelected: (item) async {
                                  setState(() {
                                    _selectedZone = item;
                                    _currentStage = 3;
                                    _selectedBin = null;
                                    _bins.clear();
                                  });
                                  await _loadBins();
                                },
                                isCompleted: _selectedZone != null,
                              ),
                              const Divider(height: 24),
                            ],

                            // Bin Selection
                            if (_currentStage >= 3 &&
                                _selectedZone != null) ...[
                              _buildSelectionColumn(
                                title: 'Bin',
                                items: _bins,
                                selectedItem: _selectedBin,
                                isLoading: isBinLoading,
                                onItemSelected: (item) async {
                                  setState(() {
                                    _selectedBin = item;
                                  });
                                  setState(() {
                                    _selectedBin = item;
                                  });
                                  _fetchLocationMeasurement(); // Create Fetch Loop
                                },
                                isCompleted: _selectedBin != null,
                              ),
                              const SizedBox(height: 16),

                              // Display Fetched Location Details
                              if (_selectedBin != null)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withOpacity(0.05),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.blue.withOpacity(0.2)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Location Details',
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.blue[800])),
                                          InkWell(
                                            onTap: _fetchLocationMeasurement,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.all(4.0),
                                              child: Icon(Icons.refresh,
                                                  size: 16,
                                                  color: Colors.blue[800]),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text('Barcode',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: Colors.grey)),
                                                Text(
                                                    barcodeController
                                                            .text.isEmpty
                                                        ? '--'
                                                        : barcodeController
                                                            .text,
                                                    style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600)),
                                              ],
                                            ),
                                          ),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text('Measurement',
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        color: Colors.grey)),
                                                Text(
                                                    locationMeasurementController
                                                            .text.isEmpty
                                                        ? '--'
                                                        : '${locationMeasurementController.text} m³',
                                                    style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              const SizedBox(height: 24),
                            ],
                          ],

                          const Text(
                            'Quantity to Allocate',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _qtyController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 14),
                                    hintText: 'Qty',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: _addAllocation,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue[600],
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 14),
                                ),
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                          if (_remainingQty > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Remaining to allocate: $_remainingQty',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.orange[800],
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                  if (isMobile)
                    const Divider(height: 24, thickness: 1)
                  else
                    const VerticalDivider(width: 48),

                  // RIGHT: Allocated List
                  Expanded(
                    flex: isMobile ? 4 : 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Allocated Items',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              border: Border.all(color: Colors.grey[200]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: _allocations.isEmpty
                                ? Center(
                                    child: Text(
                                      'No locations mapped yet.',
                                      style: TextStyle(color: Colors.grey[400]),
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.all(12),
                                    itemCount: _allocations.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      final item = _allocations[index];
                                      return Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withOpacity(0.03),
                                              blurRadius: 2,
                                              offset: const Offset(0, 1),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Wrap(
                                                    spacing: 8,
                                                    runSpacing: 4,
                                                    children: [
                                                      _buildLocationChip(
                                                          item['warehouseName'],
                                                          Colors.blue[50]!,
                                                          Colors.blue[700]!),
                                                      _buildLocationChip(
                                                          'No: ${item['warehouseNo']}',
                                                          Colors.orange[50]!,
                                                          Colors.orange[800]!),
                                                      _buildLocationChip(
                                                          'Zone: ${item['zone']}',
                                                          Colors.purple[50]!,
                                                          Colors.purple[700]!),
                                                      _buildLocationChip(
                                                          'Bin: ${item['bin']}',
                                                          Colors.teal[50]!,
                                                          Colors.teal[700]!),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    'Quantity: ${item['quantity']}',
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            Colors.grey[700]),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete,
                                                  color: Colors.red, size: 20),
                                              onPressed: () =>
                                                  _removeAllocation(index),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Footer / Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!isTally)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Text(
                      'Allocate all items to confirm ($_remainingQty remaining)',
                      style: const TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                  ),
                ElevatedButton(
                  onPressed:
                      isTally ? () => widget.onConfirm(_allocations) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[600],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Save',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionColumn({
    required String title,
    required List<String> items,
    required String? selectedItem,
    required bool isLoading,
    required Function(String) onItemSelected,
    required bool isCompleted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(title, style: AppStyles.sectionTitleStyle),
                            const SizedBox(width: 8),
                            if (isCompleted)
                              const Icon(Icons.check_circle,
                                  size: 14, color: Colors.green)
                          ],
                        ),
                        Text('(${items.length})',
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey[600])),
                      ]),
                ])),
        isLoading
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
                ? Center(
                    child: Text('No $title available',
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[500])))
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: items
                        .map((item) => _buildCompactChip(
                              label: item,
                              isSelected: selectedItem == item,
                              onSelected: (selected) {
                                if (selected) onItemSelected(item);
                              },
                            ))
                        .toList(),
                  ),
      ],
    );
  }

  Widget _buildCompactChip(
      {required String label,
      required bool isSelected,
      required ValueChanged<bool>? onSelected}) {
    return ChoiceChip(
      checkmarkColor: Colors.white,
      label: Text(label,
          style: TextStyle(
              fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
      selected: isSelected,
      onSelected: onSelected,
      backgroundColor: Colors.grey[100],
      selectedColor: AppStyles.primaryColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      labelPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
    );
  }

  Widget _buildLocationChip(String label, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: textColor.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}

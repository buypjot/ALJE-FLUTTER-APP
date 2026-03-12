import 'dart:async';

import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:iconsax/iconsax.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

class ShipmentContainerDetails extends StatefulWidget {
  const ShipmentContainerDetails({super.key});

  @override
  State<ShipmentContainerDetails> createState() =>
      _ShipmentContainerDetailsState();
}

class _ShipmentContainerDetailsState extends State<ShipmentContainerDetails> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'Doc No';
  bool _isLoading = false;
  String _errorMessage = '';

  // Data from API
  Map<String, dynamic> _poHeaderInfo = {};
  List<dynamic> _documents = [];
  List<dynamic> _containers = [];
  List<dynamic> _serials = [];
  List<dynamic> _poInfo = [];

  // Pagination
  int _currentContainerPage = 1;
  int _currentSerialPage = 1;
  int _currentPoInfoPage = 1;
  final int _itemsPerPage = 10;
  Map<String, int> _totalCounts = {
    'containers': 0,
    'serials': 0,
    'poInfo': 0,
  };

  // UI state
  Map<String, bool> _downloadingFiles = {};
  Map<String, bool> _sectionExpanded = {
    'poHeader': false,
    'documents': false,
    'containers': false,
    'serials': false,
    'poInfo': false,
  };

  // Editing state
  bool _isEditing = false;
  Map<String, TextEditingController> _editingControllers = {};

  // List of fields that cannot be edited
  final List<String> _nonEditableFields = [
    // 'BAYAN_NO',
    'DOC_NO',
    'SUPPLIER_NAME',
    'SUPPLIER_SITE',
    'INITIATOR_NO',
    'INITIATOR_NAME',
  ];

  // Scroll controllers for each table
  final ScrollController _containerScrollController = ScrollController();
  final ScrollController _serialScrollController = ScrollController();
  final ScrollController _poInfoScrollController = ScrollController();

  // File editing state
  bool _isEditingFiles = false;
  List<PlatformFile> _selectedFiles = [];

  // Editing state for PO Information table
  bool _isEditingPoInfo = false;
  Map<String, TextEditingController> _poInfoEditingControllers = {};
  int? _editingPoInfoIndex;

  @override
  void initState() {
    super.initState();
    _sectionExpanded = {
      'poHeader': true,
      'documents': false,
      'containers': false,
      'serials': false,
      'poInfo': false,
    };
  }

  @override
  void dispose() {
    // Dispose all editing controllers
    _editingControllers.values.forEach((controller) => controller.dispose());
    _poInfoEditingControllers.values
        .forEach((controller) => controller.dispose());

    // Dispose scroll controllers
    _containerScrollController.dispose();
    _serialScrollController.dispose();
    _poInfoScrollController.dispose();
    _bayanNoCheckTimer?.cancel();

    super.dispose();
  }

  Future<List<String>> _getExistingBayanNumbers() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/get_existing_bayan_numbers/');

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['data'] != null) {
          // Convert to list of strings and clean them
          return List<String>.from(data['data'])
              .where((b) => b != null && b.toString().trim().isNotEmpty)
              .map((b) => b.toString().trim())
              .toList();
        }
      }
      return [];
    } catch (e) {
      print('Error fetching existing bayan numbers: $e');
      return [];
    }
  }

  Future<void> _fetchData({
    int containerOffset = 0,
    int serialOffset = 0,
    int poInfoOffset = 0,
  }) async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final searchValue = _searchController.text.trim();
      if (searchValue.isEmpty) {
        setState(() {
          _errorMessage = 'Kindly enter a search value';
          _isLoading = false;
        });
        return;
      }

      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/document_container_report');

      final Map<String, String> params = {
        'limit': _itemsPerPage.toString(),
        'container_offset': containerOffset.toString(),
        'serial_offset': serialOffset.toString(),
        'po_info_offset': poInfoOffset.toString(),
      };

      if (_selectedFilter == 'Doc No') {
        params['doc_no'] = searchValue;
      } else {
        params['bayan_no'] = searchValue;
      }

      final response = await http.get(url.replace(queryParameters: params));
      print('API Response: ${response.statusCode}');
      print('API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            _poHeaderInfo = data['po_header_info'] ?? {};
            _documents = data['documents'] ?? [];
            _containers = data['containers'] ?? [];
            _serials = data['serials'] ?? [];
            _poInfo = data['po_info'] ?? [];

            // Update total counts if provided by API
            if (data['total_counts'] != null) {
              _totalCounts = Map<String, int>.from(data['total_counts']);
            }

            // Initialize editing controllers with current values
            _initializeEditingControllers();

            // Reset PO Info editing state
            _editingPoInfoIndex = null;
            _initializePoInfoEditingControllers();
          });
        } else {
          setState(() {
            _errorMessage = data['error'] ?? 'Failed to fetch data';
          });
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _initializeEditingControllers() {
    // Dispose existing controllers
    _editingControllers.values.forEach((controller) => controller.dispose());
    // Define NON-EDITABLE fields. We reset this every time to ensure fresh state
    // We start with the base list of always non-editable fields
    _nonEditableFields.clear();
    _nonEditableFields.addAll([
      'DOC_NO',
      'SUPPLIER_NAME',
      'SUPPLIER_SITE',
      'INITIATOR_NO',
      'INITIATOR_NAME',
    ]);

    // Define all possible fields that should be editable (matching getAllPOHeaderFields)
    final List<String> allPossibleFields = [
      'BAYAN_NO', // Added back since it's not in non-editable fields
      'POL',
      'POD',
      'LINE_NAME',
      'HOUSE_PL',
      'MASTER_PL',
      'ETD_DATE',
      'ETA_DATE',
      'BL_DATE',
      'BAYAN_DATE',
      'BILL_DUE_DATE',
      'CLEARANCE_DATE', // ADDED BACK
      'INVOICE_NO1',
      'INVOICE_NO2',
      'INVOICE_NO3',
      'VALUE1',
      'VALUE2',
      'VALUE3',
      'LC_NO1',
      'LC_NO2',
      'LC_NO3',
      'PAYMENT_TERM1',
      'PAYMENT_TERM2',
      'PAYMENT_TERM3',
      'INCOTERMS1',
      'INCOTERMS2',
      'INCOTERMS3',
      'TOTAL_VALUE',
      'SUPPLIER_NO',
      'STATUS',
    ];

    // Check for 'Pending Offloading' status in items
    bool anyPendingOffloading = _poInfo.isNotEmpty &&
        _poInfo.any((item) => item['STATUS'] == 'Pending Offloading');

    print('Any Pending Offloading: $anyPendingOffloading');

    // Get current header status
    String headerStatus = _poHeaderInfo['STATUS']?.toString() ?? '';

    // Condition 1: ANY Item is Pending Offloading OR Header is Pending Offloading -> Enable RECEIPT_DATE
    if (anyPendingOffloading || headerStatus == 'Pending Offloading') {
      if (!allPossibleFields.contains('RECEIPT_DATE')) {
        allPossibleFields.add('RECEIPT_DATE');
      }
    }

    // Condition 2: Header Status is Pending GRN -> Enable GRN & GRN_DATE
    if (headerStatus == 'Pending GRN') {
      if (!allPossibleFields.contains('GRN')) allPossibleFields.add('GRN');
      if (!allPossibleFields.contains('GRN_DATE'))
        allPossibleFields.add('GRN_DATE');
    }

    // --- NEW LOGIC: Make fields non-editable if they already have values ---

    // 1. RECEIPT_DATE: If it has a value, make it non-editable
    String receiptDateVal = _poHeaderInfo['RECEIPT_DATE']?.toString() ?? '';
    if (receiptDateVal.isNotEmpty &&
        !_nonEditableFields.contains('RECEIPT_DATE')) {
      _nonEditableFields.add('RECEIPT_DATE');
    }

    // 2. GRN: If it has a value, make it non-editable
    String grnVal = _poHeaderInfo['GRN']?.toString() ?? '';
    if (grnVal.isNotEmpty && !_nonEditableFields.contains('GRN')) {
      _nonEditableFields.add('GRN');
    }

    // 3. GRN_DATE: If it has a value, make it non-editable
    String grnDateVal = _poHeaderInfo['GRN_DATE']?.toString() ?? '';
    if (grnDateVal.isNotEmpty && !_nonEditableFields.contains('GRN_DATE')) {
      _nonEditableFields.add('GRN_DATE');
    }

    // 4. BAYAN_NO: If it has a value, make it non-editable
    String bayanNoVal = _poHeaderInfo['BAYAN_NO']?.toString() ?? '';
    if (bayanNoVal.isNotEmpty && !_nonEditableFields.contains('BAYAN_NO')) {
      _nonEditableFields.add('BAYAN_NO');
    }

    // 5. CLEARANCE_DATE: If it has a value, make it non-editable
    String clearanceDateVal = _poHeaderInfo['CLEARANCE_DATE']?.toString() ?? '';
    if (clearanceDateVal.isNotEmpty &&
        !_nonEditableFields.contains('CLEARANCE_DATE')) {
      _nonEditableFields.add('CLEARANCE_DATE');
    }
    // -----------------------------------------------------------------------

    // Create controllers for all possible fields, even if they don't exist yet
    for (var field in allPossibleFields) {
      if (!_nonEditableFields.contains(field)) {
        _editingControllers[field] = TextEditingController(
          text: _poHeaderInfo[field]?.toString() ?? '',
        );
      }
    }

    // Also create controllers for any existing fields not in the predefined list
    _poHeaderInfo.forEach((key, value) {
      if (!_nonEditableFields.contains(key) &&
          !_editingControllers.containsKey(key)) {
        _editingControllers[key] =
            TextEditingController(text: value?.toString() ?? '');
      }
    });

    // Debug: Print all controllers
    print('Initialized ${_editingControllers.length} editing controllers');
  }

  void _initializePoInfoEditingControllers() {
    // Dispose existing controllers
    _poInfoEditingControllers.values
        .forEach((controller) => controller.dispose());
    _poInfoEditingControllers.clear();

    // Create controllers for each PO Info item
    for (int i = 0; i < _poInfo.length; i++) {
      final item = _poInfo[i];
      _poInfoEditingControllers['SHIPPED_QTY_$i'] =
          TextEditingController(text: item['SHIPPED_QTY']?.toString() ?? '');
    }
  }

  Future<void> _updatePOHeaderInfo() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/update_po_header/');

      // Check for changes
      bool hasChanges = false;
      for (var entry in _editingControllers.entries) {
        final key = entry.key;
        final controller = entry.value;

        // Skip non-editable fields
        if (!_nonEditableFields.contains(key)) {
          final currentValue = controller.text.trim();
          final initialValue = _poHeaderInfo[key]?.toString().trim() ?? '';

          if (currentValue != initialValue) {
            hasChanges = true;
            break;
          }
        }
      }

      if (!hasChanges) {
        setState(() {
          _isLoading = false;
          _isEditing = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No changes to update'),
            backgroundColor: Colors.blue,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      // Prepare the update data - include ALL editable fields
      final Map<String, dynamic> updateData = {};

      // Check if RECEIPT_DATE is being updated
      bool isUpdatingReceiptDate = false;
      String? newReceiptDate;

      // Check if BAYAN_NO is being updated or is already set
      bool isUpdatingBayanNo = false;
      bool hasExistingBayanNo = false;
      String? newBayanNo;

      // Get current BAYAN_NO from controller
      final bayanNoController = _editingControllers['BAYAN_NO'];
      String? currentBayanNoInController;
      if (bayanNoController != null) {
        currentBayanNoInController = bayanNoController.text.trim();
        isUpdatingBayanNo = currentBayanNoInController.isNotEmpty;
        newBayanNo = currentBayanNoInController;
      }

      // Validate: Bayan No cannot be all zeros
      if (isUpdatingBayanNo &&
          newBayanNo != null &&
          RegExp(r'^0+\$').hasMatch(newBayanNo)) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Invalid Doc No'),
            content: const Text(
              'Doc No cannot consist of only zeros.\nPlease enter a valid number.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );

        setState(() {
          _errorMessage = 'Invalid Doc No: Cannot be all zeros';
          _isLoading = false;
        });
        return;
      }

      // Check if BAYAN_NO exists in current data (not being updated)
      final currentBayanNoInData =
          _poHeaderInfo['BAYAN_NO']?.toString()?.trim();
      hasExistingBayanNo =
          currentBayanNoInData != null && currentBayanNoInData.isNotEmpty;

      // Add all editable fields (even if empty)
      for (var entry in _editingControllers.entries) {
        final key = entry.key;
        final controller = entry.value;

        // Only add if it's editable and not in non-editable list
        if (!_nonEditableFields.contains(key)) {
          String value = controller.text.trim();

          // Check if RECEIPT_DATE is being updated
          if (key == 'RECEIPT_DATE' && value.isNotEmpty) {
            isUpdatingReceiptDate = true;
            newReceiptDate = value;
          }

          // Validate date format if it's a date field
          if (_isDateField(key) && value.isNotEmpty) {
            final parsedDate = _parseDate(value);
            if (parsedDate == null) {
              setState(() {
                _errorMessage = 'Invalid date format for $key. Use DD-MMM-YYYY';
                _isLoading = false;
              });

              // Show error snackbar
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: Colors.red,
                  content: Text(_errorMessage),
                  duration: const Duration(seconds: 3),
                ),
              );
              return;
            }
          }

          updateData[key] = value;
        }
      }

      // ====== FIXED DUPLICATE CHECK ======
      // Only check for duplicates if:
      // 1. User is updating BAYAN_NO field
      // 2. The new BAYAN_NO is different from the current one
      if (isUpdatingBayanNo && newBayanNo != null && newBayanNo.isNotEmpty) {
        // Get current BAYAN_NO from the data (before editing)
        final originalBayanNo = _poHeaderInfo['BAYAN_NO']?.toString()?.trim();

        // Only check for duplicates if the user is actually changing the BAYAN_NO
        if (originalBayanNo != newBayanNo) {
          // Get ALL existing bayan numbers from API
          final existingBayanNumbers = await _getExistingBayanNumbers();

          // Check if the new bayan number already exists
          if (existingBayanNumbers.contains(newBayanNo.trim())) {
            // Show error dialog
            await showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Duplicate Doc No'),
                content: Text(
                  'Doc No "$newBayanNo" already exists in the system.\n\nPlease enter a unique Doc No.',
                  style: const TextStyle(fontSize: 14),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
            );

            // Set state and return without showing success message
            setState(() {
              _errorMessage =
                  'Doc No "$newBayanNo" already exists. Please use a different Doc No.';
              _isLoading = false;
            });
            return;
          }
        }
      }
      // ====== END DUPLICATE CHECK ======

      // Validate: Cannot update RECEIPT_DATE if BAYAN_NO is empty
      if (isUpdatingReceiptDate && !isUpdatingBayanNo && !hasExistingBayanNo) {
        // Show dialog with warning
        await showDialog(
          context: context,
          builder: (context) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.30,
                minWidth: 200,
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.orange.shade100,
                      ),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        size: 40,
                        color: Colors.orange.shade800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Warning!',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'Cannot update RECEIPT_DATE.\nDoc No field is empty.\n\nKindly update Doc No first.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          _editingControllers['RECEIPT_DATE']?.text = '';
                          Navigator.of(context).pop();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.shade800,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text(
                          'OK',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        setState(() {
          _errorMessage =
              'Cannot update RECEIPT_DATE. Doc No is empty. Please update Doc No first.';
          _isLoading = false;
        });
        return;
      }

      // Validate: If updating both BAYAN_NO and RECEIPT_DATE, ensure BAYAN_NO is not empty
      if (isUpdatingReceiptDate &&
          isUpdatingBayanNo &&
          (newBayanNo == null || newBayanNo.isEmpty)) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Warning'),
            content: const Text(
                'Please enter a valid Doc No before updating RECEIPT_DATE.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );

        setState(() {
          _errorMessage =
              'Cannot update RECEIPT_DATE. Please enter a valid Doc No first.';
          _isLoading = false;
        });
        return;
      }

      // Add the identifier (bayan_no or doc_no)
      final searchValue = _searchController.text.trim();
      if (_selectedFilter == 'Doc No') {
        updateData['doc_no'] = searchValue;
      } else {
        updateData['bayan_no'] = searchValue;
      }

      // Add initiator info
      updateData['initiator_no'] = saveloginname ?? '';
      updateData['initiator_name'] = saveloginrole ?? '';

      print('Sending update data: $updateData');

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(updateData),
      );

      print('Update response status: ${response.statusCode}');
      print('Update response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          // Update the local data with the new values
          setState(() {
            // Update existing fields
            for (var entry in _editingControllers.entries) {
              final key = entry.key;
              final controller = entry.value;

              if (!_nonEditableFields.contains(key)) {
                // Update or add the field to _poHeaderInfo
                _poHeaderInfo[key] = controller.text.isNotEmpty
                    ? controller.text
                    : null; // Set to null if empty
              }
            }

            _isEditing = false;
          });

          // Show success message ONLY HERE
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: Colors.green,
              content: Text('PO Header updated successfully'),
              duration: Duration(seconds: 2),
            ),
          );

          // Refresh data to get updated values from server
          await _fetchData();
        } else {
          setState(() {
            _errorMessage =
                data['error'] ?? 'Update response body: ${response.body}';
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Colors.red,
              content: Text(_errorMessage),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } else {
        setState(() {
          _errorMessage = 'Update response body: ${response.body}';
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text(_errorMessage),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error updating PO Header: $e';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text(_errorMessage),
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _checkBayanNoDuplication(String bayanNo) async {
    if (bayanNo.isEmpty) return;

    // Get the original BAYAN_NO from the data (before editing)
    final originalBayanNo = _poHeaderInfo['BAYAN_NO']?.toString()?.trim();

    // Only check for duplicates if the user is actually changing the BAYAN_NO
    if (originalBayanNo != bayanNo.trim()) {
      final existingBayanNumbers = await _getExistingBayanNumbers();

      if (existingBayanNumbers.contains(bayanNo.trim())) {
        // Show immediate feedback
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text('Doc No "$bayanNo" already exists!'),
            duration: const Duration(seconds: 3),
          ),
        );

        // Clear the field
        _editingControllers['BAYAN_NO']?.text = originalBayanNo ?? '';
      }
    }
  }

// And keep your debounced check:
  Timer? _bayanNoCheckTimer;

  void _debouncedBayanNoCheck(String value) {
    // Cancel previous timer
    _bayanNoCheckTimer?.cancel();

    // Start new timer (1 second delay)
    _bayanNoCheckTimer = Timer(const Duration(milliseconds: 1000), () {
      if (value.isNotEmpty) {
        _checkBayanNoDuplication(value);
      }
    });
  }

  Future<void> _downloadDocument(Map<String, dynamic> document) async {
    final String documentId = document['id'].toString();
    final String fileName = document['DOCUMENT_NAME'] ?? 'document_$documentId';

    setState(() {
      _downloadingFiles[documentId] = true;
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/download_document/$documentId/';

      if (await canLaunch(url)) {
        await launch(url);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch download URL')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error downloading: $e')),
      );
    } finally {
      setState(() {
        _downloadingFiles.remove(documentId);
      });
    }
  }

  Future<void> _editContainerDocuments() async {
    if (_selectedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kindly select at least one file')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/edit_container_document/');

      // Create multipart request
      var request = http.MultipartRequest('POST', url);

      // Add form fields
      request.fields['bayan_no'] = _poHeaderInfo['BAYAN_NO']?.toString() ?? '';
      request.fields['doc_no'] = _poHeaderInfo['DOC_NO']?.toString() ?? '';
      request.fields['initiator_no'] = saveloginname ?? '';
      request.fields['initiator_name'] = saveloginrole ?? '';

      // Add files
      for (var file in _selectedFiles) {
        if (file.name.endsWith('.xlsx') || file.name.endsWith('.xls')) {
          // Excel file - handle web vs other platforms
          if (file.bytes != null) {
            // Web platform - use bytes
            request.files.add(http.MultipartFile.fromBytes(
              'excel_file',
              file.bytes!,
              filename: file.name,
            ));
          } else if (file.path != null) {
            // Mobile/desktop platform - use path
            request.files.add(await http.MultipartFile.fromPath(
              'excel_file',
              file.path!,
              filename: file.name,
            ));
          }
        } else {
          // Supporting documents - handle web vs other platforms
          if (file.bytes != null) {
            // Web platform - use bytes
            request.files.add(http.MultipartFile.fromBytes(
              'documents',
              file.bytes!,
              filename: file.name,
            ));
          } else if (file.path != null) {
            // Mobile/desktop platform - use path
            request.files.add(await http.MultipartFile.fromPath(
              'documents',
              file.path!,
              filename: file.name,
            ));
          }
        }
      }

      // Send request
      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      final data = json.decode(responseData);

      if (response.statusCode == 201) {
        // Refresh data after successful update
        await _fetchData();
        setState(() {
          _isEditingFiles = false;
          _selectedFiles.clear();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              backgroundColor: Colors.green,
              content: Text('Documents updated successfully')),
        );
      } else {
        setState(() {
          _errorMessage = data['error'] ?? 'Failed to update documents';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error updating documents: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  DateTime? _parseDate(String dateString) {
    try {
      // Try built-in parsing first (ISO 8601, YYYY-MM-DD, etc)
      final isoDate = DateTime.tryParse(dateString);
      if (isoDate != null) return isoDate;

      // Try custom formats
      if (dateString.contains('-')) {
        final parts = dateString.split('-');
        if (parts.length == 3) {
          // Handle DD-MMM-YYYY format (e.g., 12-Dec-2024)
          final monthNames = [
            "Jan",
            "Feb",
            "Mar",
            "Apr",
            "May",
            "Jun",
            "Jul",
            "Aug",
            "Sep",
            "Oct",
            "Nov",
            "Dec"
          ];
          final monthIndex = monthNames.indexWhere(
              (month) => month.toLowerCase() == parts[1].toLowerCase());
          if (monthIndex != -1) {
            try {
              return DateTime(
                int.parse(parts[2]),
                monthIndex + 1,
                int.parse(parts[0]),
              );
            } catch (_) {}
          }
        }
      }
      return null;
    } catch (e) {
      print('Error parsing date: $e');
      return null;
    }
  }

  String _formatDateForDisplay(DateTime date) {
    final monthNames = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec"
    ];
    return '${date.day.toString().padLeft(2, '0')}-${monthNames[date.month - 1]}-${date.year}';
  }

  Widget _buildDatePickerField(
      String label, TextEditingController? controller, dynamic initialValue) {
    // Parse the initial date if exists
    DateTime? initialDate;
    if (initialValue != null && initialValue.toString().isNotEmpty) {
      try {
        initialDate = _parseDate(initialValue.toString());
      } catch (e) {
        initialDate = DateTime.now();
      }
    }

    return GestureDetector(
      onTap: () async {
        // Open date picker
        final DateTime? pickedDate = await showDatePicker(
          context: context,
          initialDate: initialDate ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          builder: (BuildContext context, Widget? child) {
            return Theme(
              data: ThemeData.light().copyWith(
                colorScheme: ColorScheme.light(
                  primary: Colors.blue.shade800,
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Colors.black,
                ),
                dialogBackgroundColor: Colors.white,
              ),
              child: child!,
            );
          },
        );

        if (pickedDate != null) {
          // Format and set the date
          final formattedDate = _formatDateForDisplay(pickedDate);
          if (controller != null) {
            controller.text = formattedDate;
          } else {
            // If no controller, update the editing controllers map
            _editingControllers[label]?.text = formattedDate;
          }
        }
      },
      child: Container(
        height: 26, // Increased height from 30 to 48
        child: AbsorbPointer(
          child: TextFormField(
            controller: controller ??
                TextEditingController(text: initialValue?.toString() ?? ''),
            decoration: InputDecoration(
              hintText: 'Select Date',
              hintStyle: TextStyle(
                fontSize: 11, // Increased font size
                color: Colors.grey.shade500,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide(color: Colors.grey.shade400, width: 1.0),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide(color: Colors.blue.shade600, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(5),
                borderSide: BorderSide(
                    color: (initialValue == null ||
                            initialValue.toString().isEmpty)
                        ? Colors.orange.shade400
                        : Colors.grey.shade400,
                    width: 1.0),
              ),
              contentPadding: EdgeInsets.symmetric(
                  horizontal: 12, vertical: 14), // Increased padding
              isDense: false, // Changed to false for bigger field
              filled: true,
              fillColor:
                  (initialValue == null || initialValue.toString().isEmpty)
                      ? Colors.orange.shade50
                      : Colors.white,
              suffixIconConstraints:
                  BoxConstraints(maxHeight: 40, maxWidth: 40),
              suffixIcon: Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.calendar_today,
                  size: 20, // Increased icon size
                  color: Colors.blue.shade700,
                ),
              ),
            ),
            style: TextStyle(
              fontSize: 12, // Increased font size
              fontWeight: FontWeight.w500,
              color: (initialValue == null || initialValue.toString().isEmpty)
                  ? Colors.grey.shade700
                  : Colors.black,
            ),
            readOnly: true,
          ),
        ),
      ),
    );
  }

  Future<void> _selectFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: [
          'xlsx',
          'xls',
          'pdf',
          'doc',
          'docx',
          'jpg',
          'jpeg',
          'png'
        ],
      );

      if (result != null) {
        setState(() {
          _selectedFiles = result.files;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error selecting files: $e')),
      );
    }
  }

  void _toggleEditing() {
    if (_isEditing) {
      // If we're canceling editing, reset the controllers to original values
      _initializeEditingControllers();
    } else {
      // If we're starting editing, ensure all fields have controllers
      final allFields = _getAllPOHeaderFields();
      for (var field in allFields) {
        if (!_nonEditableFields.contains(field) &&
            !_editingControllers.containsKey(field)) {
          _editingControllers[field] = TextEditingController(
            text: _poHeaderInfo[field]?.toString() ?? '',
          );
        }
      }
    }

    setState(() {
      _isEditing = !_isEditing;
    });
  }

  void _toggleFileEditing() {
    setState(() {
      _isEditingFiles = !_isEditingFiles;
      if (!_isEditingFiles) {
        _selectedFiles.clear();
      }
    });
  }

  Widget _buildSearchSection() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Search',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 150,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(0),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedFilter,
                    items: ['Doc No', 'Bayan No']
                        .map((option) => DropdownMenuItem<String>(
                              value: option,
                              child: Text(option,
                                  style: const TextStyle(fontSize: 14)),
                            ))
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedFilter = value!;
                        _searchController.clear();
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Enter $_selectedFilter',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(0),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onSubmitted: (_) => _fetchData(),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: _fetchData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.shade800,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(0),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Search'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataSection(
      String title, String sectionKey, List<dynamic> data, Widget content,
      {int currentPage = 1, int totalItems = 0, Function(int)? onPageChanged}) {
    final totalPages = (totalItems / _itemsPerPage).ceil();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ExpansionTile(
        initiallyExpanded: _sectionExpanded[sectionKey] ?? false,
        onExpansionChanged: (expanded) {
          setState(() {
            _sectionExpanded[sectionKey] = expanded;
          });
        },
        leading: Icon(
          _getSectionIcon(sectionKey),
          color: Colors.blue.shade800,
          size: 20,
        ),
        title: Text(
          '$title (${data.length} of $totalItems)',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        trailing: sectionKey == 'documents' && _documents.isNotEmpty
            ? _buildDocumentActions()
            : sectionKey == 'poHeader' && _poHeaderInfo.isNotEmpty
                ? _buildPOHeaderActions()
                : totalPages > 1
                    ? _buildPaginationControls(
                        currentPage: currentPage,
                        totalPages: totalPages,
                        onPageChanged: onPageChanged,
                      )
                    : null,
        children: [content],
      ),
    );
  }

  Widget _buildPOHeaderActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Row(
            children: [
              Icon(
                _isEditing ? Icons.close : Icons.edit,
                size: 20,
                color: _isEditing ? Colors.red : Colors.blue.shade800,
              ),
              const SizedBox(width: 4),
              Text(
                _isEditing ? 'Close' : 'Update',
                style: TextStyle(
                  fontSize: 11,
                  color: _isEditing ? Colors.red : Colors.blue.shade800,
                ),
              )
            ],
          ),
          onPressed: _toggleEditing,
          tooltip: _isEditing ? 'Cancel Editing' : 'Edit PO Header',
        ),
        if (_isEditing)
          IconButton(
            icon: Row(
              children: [
                const Icon(Icons.save, size: 20, color: Colors.green),
                const SizedBox(width: 4),
                Text(
                  'Save',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.green,
                  ),
                )
              ],
            ),
            onPressed: _updatePOHeaderInfo,
            tooltip: 'Save Changes',
          ),
      ],
    );
  }

  Widget _buildDocumentActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Row(
            children: [
              Icon(
                _isEditingFiles ? Icons.close : Icons.edit,
                size: 20,
                color: _isEditingFiles ? Colors.red : Colors.blue.shade800,
              ),
              const SizedBox(width: 4),
              Text(
                _isEditingFiles ? 'Close' : 'Update',
                style: TextStyle(
                  fontSize: 11,
                  color: _isEditingFiles ? Colors.red : Colors.blue.shade800,
                ),
              )
            ],
          ),
          onPressed: _toggleFileEditing,
          tooltip: _isEditingFiles ? 'Cancel Editing' : 'Edit Documents',
        ),
        if (_isEditingFiles)
          IconButton(
            icon: Row(
              children: [
                const Icon(Icons.upload_file, size: 20, color: Colors.blue),
                const SizedBox(width: 4),
                Text(
                  'Select',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.blue,
                  ),
                )
              ],
            ),
            onPressed: _selectFiles,
            tooltip: 'Select Files',
          ),
        if (_isEditingFiles && _selectedFiles.isNotEmpty)
          IconButton(
            icon: Row(
              children: [
                const Icon(Icons.save, size: 20, color: Colors.green),
                const SizedBox(width: 4),
                Text(
                  'Save',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.green,
                  ),
                )
              ],
            ),
            onPressed: _editContainerDocuments,
            tooltip: 'Save Documents',
          ),
      ],
    );
  }

  Widget _buildPaginationControls({
    required int currentPage,
    required int totalPages,
    required Function(int)? onPageChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 16),
          onPressed: currentPage > 1
              ? () => onPageChanged?.call(currentPage - 1)
              : null,
        ),
        Text('$currentPage/$totalPages', style: const TextStyle(fontSize: 12)),
        IconButton(
          icon: const Icon(Icons.arrow_forward_ios, size: 16),
          onPressed: currentPage < totalPages
              ? () => onPageChanged?.call(currentPage + 1)
              : null,
        ),
      ],
    );
  }

  IconData _getSectionIcon(String sectionKey) {
    switch (sectionKey) {
      case 'poHeader':
        return Iconsax.document_text;
      case 'documents':
        return Iconsax.document_download;
      case 'containers':
        return Iconsax.box;
      case 'serials':
        return Iconsax.barcode;
      case 'poInfo':
        return Icons.document_scanner;
      default:
        return Iconsax.document;
    }
  }

  List<TextInputFormatter> _getInputFormatters(String label) {
    // Numeric fields
    if (['VALUE1', 'VALUE2', 'VALUE3', 'TOTAL_VALUE'].contains(label)) {
      return [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ];
    }

    // Remarks can have any characters
    if (label == 'REMARKS') {
      return [];
    }

    // Default: Alphanumeric with common separators (space, dash, slash, dot)
    // This prevents "symbols" like !@#$%^&*()_+= etc.
    return [
      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s\-\/\.]')),
    ];
  }

  List<String> _getAllPOHeaderFields() {
    // Return a comprehensive list of all possible PO header fields (UNIQUE)
    return [
      'DOC_NO',
      'BAYAN_NO',
      'SUPPLIER_NAME',
      'SUPPLIER_SITE',
      'SUPPLIER_NO',
      'POL',
      'POD',
      'LINE_NAME',
      'HOUSE_PL',
      'MASTER_PL',
      'ETD_DATE',
      'ETA_DATE',
      'BL_DATE',
      'BAYAN_DATE',
      'BILL_DUE_DATE',
      'CLEARANCE_DATE', // ADDED BACK
      'INVOICE_NO1',
      'INVOICE_NO2',
      'INVOICE_NO3',
      'VALUE1',
      'VALUE2',
      'VALUE3',
      'LC_NO1',
      'LC_NO2',
      'LC_NO3',
      'PAYMENT_TERM1',
      'PAYMENT_TERM2',
      'PAYMENT_TERM3',
      'INCOTERMS1',
      'INCOTERMS2',
      'INCOTERMS3',
      'TOTAL_VALUE',
      'STATUS',
      'CREATION_DATE',
      'CREATED_BY',
      'UPDATION_DATE',
      'UPDATED_BY',
      'INITIATOR_NO',
      'INITIATOR_NAME',
      'REMARKS',
    ];
  }

  Widget _buildPOHeaderInfo() {
    if (_poHeaderInfo.isEmpty) return const SizedBox();

    // Get all possible fields without duplicates
    final List<String> allFields = _getAllPOHeaderFields();

    // Get current header status
    String headerStatus = _poHeaderInfo['STATUS']?.toString() ?? '';

    // Check if ANY items in Po Info are "Pending Offloading"
    bool anyPendingOffloading = _poInfo.isNotEmpty &&
        _poInfo.any((item) => item['STATUS'] == 'Pending Offloading');

    if (anyPendingOffloading || headerStatus == 'Pending Offloading') {
      if (!allFields.contains('RECEIPT_DATE')) allFields.add('RECEIPT_DATE');
    }

    // Condition 2: Header Status is Pending GRN -> Enable GRN & GRN_DATE
    if (headerStatus == 'Pending GRN') {
      if (!allFields.contains('GRN')) allFields.add('GRN');
      if (!allFields.contains('GRN_DATE')) allFields.add('GRN_DATE');
    }

    // Filter to show only fields that exist in data or should be displayed
    // Also remove duplicates by converting to Set and back to List
    final Set<String> uniqueFields = Set<String>.from(allFields);
    final List<String> displayFields = uniqueFields.toList();

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PO Header Information',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 6,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            children: displayFields.map((field) {
              // Get value from _poHeaderInfo or null if not present
              final value = _poHeaderInfo[field];
              return _buildInfoItem(field, value);
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String label, dynamic value) {
    // Convert label to more readable format
    String formattedLabel = label
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isNotEmpty
            ? word[0].toUpperCase() + word.substring(1).toLowerCase()
            : '')
        .join(' ');

    // Check if this field is editable
    bool isEditable = !_nonEditableFields.contains(label);

    // Check if value is empty
    bool isEmpty = value == null || value.toString().trim().isEmpty;

    // Get controller for this field (create if doesn't exist)
    TextEditingController? controller = _editingControllers[label];
    if (controller == null && _isEditing && isEditable) {
      controller = TextEditingController(text: value?.toString() ?? '');
      _editingControllers[label] = controller;
    }

    // Check if this is BAYAN_NO field and it's empty
    bool isBayanNoEmpty = label == 'BAYAN_NO' && isEmpty;

    // Check if CLEARANCE_DATE is being edited and BAYAN_NO is empty
    bool isClearingBayanNoWarning = _isEditing &&
        _editingControllers['CLEARANCE_DATE']?.text.isNotEmpty == true &&
        isBayanNoEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isClearingBayanNoWarning
            ? Colors.orange.shade50
            : (isEditable ? Colors.blue.shade50 : (isEmpty ? Colors.grey.shade50 : Colors.white)),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isClearingBayanNoWarning
              ? Colors.orange.shade300
              : (isEditable
                  ? Colors.blue.shade200
                  : (isEmpty ? Colors.grey.shade300 : Colors.grey.shade200)),
          width: 1.0,
        ),
        boxShadow: isEmpty ? null : [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: _isEditing && isEditable
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formattedLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isClearingBayanNoWarning
                              ? Colors.orange.shade800
                              : const Color.fromARGB(255, 84, 81, 81),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isEmpty || isClearingBayanNoWarning)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: isClearingBayanNoWarning
                              ? Colors.orange.shade200
                              : Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          isClearingBayanNoWarning ? 'Required' : 'Empty',
                          style: TextStyle(
                            fontSize: 8,
                            color: isClearingBayanNoWarning
                                ? Colors.orange.shade900
                                : Colors.orange.shade800,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                _isDateField(label)
                    ? _buildDatePickerField(label, controller, value)
                    : Container(
                        height: 26,
                        child: TextField(
                          controller: controller ??
                              TextEditingController(
                                  text: value?.toString() ?? ''),
                          inputFormatters: _getInputFormatters(label),
                          decoration: InputDecoration(
                            hintText: 'Enter $formattedLabel',
                            hintStyle: TextStyle(
                                fontSize: 12, color: Colors.grey.shade500),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(
                                    color: isClearingBayanNoWarning
                                        ? Colors.orange.shade300
                                        : Colors.blue.shade300,
                                    width: 1.0)),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(
                                    color: isClearingBayanNoWarning
                                        ? Colors.orange.shade500
                                        : Colors.blue.shade500,
                                    width: 1.5)),
                            enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(
                                    color: isEmpty
                                        ? Colors.orange.shade300
                                        : Colors.grey.shade400,
                                    width: 1.0)),
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                            filled: true,
                            fillColor:
                                isEmpty ? Colors.orange.shade50 : Colors.white,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color:
                                isEmpty ? Colors.grey.shade700 : Colors.black,
                          ),
                          // remove controller.text = text
                          onChanged: (text) {
                            // Handle only logic, no controller assignment
                            if (label == 'BAYAN_NO' && text.isNotEmpty) {
                              // Debounced check for duplicates
                              _debouncedBayanNoCheck(text);
                            }
                          },
                        ),
                      ),
                // Add warning text for BAYAN_NO if needed
                if (isClearingBayanNoWarning)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Kindly update BAYAN_NO before CLEARANCE_DATE',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.orange.shade700,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formattedLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isEmpty && isEditable)
                      Container(
                        margin: EdgeInsets.only(left: 4),
                        padding:
                            EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'Empty',
                          style: TextStyle(
                            fontSize: 8,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  constraints: BoxConstraints(
                    minHeight: 20,
                  ),
                  child: Text(
                    isEmpty
                        ? 'Not set'
                        : _isDateField(label)
                            ? _formatDateForDisplayFromString(
                                value.toString()) // CHANGE HERE
                            : value.toString(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isEmpty
                          ? Colors.grey.shade400
                          : (isEditable ? Colors.black : Colors.grey.shade600),
                      fontStyle: isEmpty ? FontStyle.italic : FontStyle.normal,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
    );
  }

  String _formatDateForDisplayFromString(String dateString) {
    if (dateString.isEmpty) return 'Not set';

    try {
      // First try to parse the date
      final DateTime? parsedDate = _parseDate(dateString);
      if (parsedDate != null) {
        // If parsed successfully, format it
        return _formatDateForDisplay(parsedDate);
      } else {
        // If can't parse, try to format as-is
        // Handle different date formats that might come from API
        if (dateString.contains('T')) {
          // ISO format like "2025-12-27T00:00:00Z"
          final isoDate = DateTime.tryParse(dateString);
          if (isoDate != null) {
            return _formatDateForDisplay(isoDate);
          }
        }

        // Return the original string if we can't parse it
        return dateString;
      }
    } catch (e) {
      print('Error formatting date string "$dateString": $e');
      return dateString; // Return original string on error
    }
  }

  Widget _buildDocumentsList() {
    if (_isEditingFiles) {
      return Column(
        children: [
          if (_selectedFiles.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                'No files selected. Click the upload button to select files.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ),
          if (_selectedFiles.isNotEmpty)
            ..._selectedFiles.map((file) => ListTile(
                  leading: const Icon(Iconsax.document,
                      color: Colors.blue, size: 20),
                  title: Text(
                    file.name,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    '${(file.size / 1024).toStringAsFixed(1)} KB',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  ),
                )),
          const SizedBox(height: 16),
        ],
      );
    } else {
      return Column(
        children: _documents.map((doc) => _buildDocumentItem(doc)).toList(),
      );
    }
  }

  Widget _buildDocumentItem(Map<String, dynamic> doc) {
    final String documentId = doc['id'].toString();
    final bool isDownloading = _downloadingFiles[documentId] == true;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Iconsax.document, color: Colors.blue, size: 20),
      ),
      title: Text(
        doc['DOCUMENT_NAME'] ?? 'Unknown Document',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        'Uploaded: ${doc['UPLOAD_DATE'] ?? 'N/A'}',
        style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
      ),
      trailing: isDownloading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              icon: const Icon(Icons.download, color: Colors.blue, size: 18),
              onPressed: () => _downloadDocument(doc),
            ),
    );
  }

  Widget _buildDataTable(
      List<dynamic> data, List<String> columns, String sectionKey) {
    if (data.isEmpty) return const SizedBox();

    // Get all available columns from the first item if no specific columns are provided
    final allColumns = data.isNotEmpty ? data[0].keys.toList() : [];
    final displayColumns = columns.isEmpty ? allColumns : columns;

    // Get the appropriate scroll controller for this section
    ScrollController scrollController;
    switch (sectionKey) {
      case 'containers':
        scrollController = _containerScrollController;
        break;
      case 'serials':
        scrollController = _serialScrollController;
        break;
      case 'poInfo':
        scrollController = _poInfoScrollController;
        break;
      default:
        scrollController = ScrollController();
    }

    return Container(
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Scrollbar(
        controller: scrollController,
        thumbVisibility: true,
        trackVisibility: true,
        thickness: 5,
        child: SingleChildScrollView(
          controller: scrollController,
          scrollDirection: Axis.horizontal,
          child: DataTable(
            horizontalMargin: 12,
            columnSpacing: 16,
            dataRowMinHeight: 40,
            dataRowMaxHeight: 40,
            headingRowHeight: 50,
            headingTextStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.blue.shade800,
            ),
            dataTextStyle: const TextStyle(fontSize: 11),
            columns: [
              DataColumn(
                label: SizedBox(
                  width: 50,
                  child: Center(
                    child: Text(
                      'S.No',
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade800,
                      ),
                    ),
                  ),
                ),
              ),
              ...displayColumns.map((col) => DataColumn(
                    label: SizedBox(
                      width: _getColumnWidth(col, data),
                      child: Text(
                        _formatColumnName(col),
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade800,
                        ),
                      ),
                    ),
                  )),
              // Add action column for PO Info table
              if (sectionKey == 'poInfo')
                DataColumn(
                  label: SizedBox(
                    width: 80,
                    child: Center(
                      child: Text(
                        'Actions',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            rows: data.asMap().entries.map<DataRow>((entry) {
              final index = entry.key;
              final item = entry.value;
              return DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 50,
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          textAlign: TextAlign.left,
                        ),
                      ),
                    ),
                  ),
                  ...displayColumns.map<DataCell>((col) {
                    if (sectionKey == 'poInfo' &&
                        col == 'SHIPPED_QTY' &&
                        _editingPoInfoIndex == index) {
                      // Show text field for editing SHIPPED_QTY
                      return DataCell(
                        SizedBox(
                          width: _getColumnWidth(col, data),
                          child: TextField(
                            controller:
                                _poInfoEditingControllers['SHIPPED_QTY_$index'],
                            decoration: InputDecoration(
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(
                                    color: Colors.blue.shade300, width: 1.0),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 8),
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      );
                    } else {
                      // Normal text display
                      return DataCell(
                        SizedBox(
                          width: _getColumnWidth(col, data),
                          child: Tooltip(
                            message: item[col]?.toString() ?? '',
                            child: Text(
                              item[col]?.toString() ?? '',
                              textAlign: TextAlign.left,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      );
                    }
                  }),
                  // Action cell for PO Info table
                  if (sectionKey == 'poInfo')
                    DataCell(
                      SizedBox(
                        width: 80,
                        child: Center(
                          child: _editingPoInfoIndex == index
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.check,
                                          size: 16, color: Colors.green),
                                      onPressed: () =>
                                          _updatePoInfoShippedQty(index),
                                      padding: EdgeInsets.zero,
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.close,
                                          size: 16, color: Colors.red),
                                      onPressed: () {
                                        setState(() {
                                          _editingPoInfoIndex = null;
                                        });
                                      },
                                      padding: EdgeInsets.zero,
                                    ),
                                  ],
                                )
                              : IconButton(
                                  icon: const Icon(Icons.edit,
                                      size: 16, color: Colors.blue),
                                  onPressed: () {
                                    setState(() {
                                      _editingPoInfoIndex = index;
                                      // Initialize controller if not exists
                                      if (!_poInfoEditingControllers
                                          .containsKey('SHIPPED_QTY_$index')) {
                                        _poInfoEditingControllers[
                                                'SHIPPED_QTY_$index'] =
                                            TextEditingController(
                                                text: item['SHIPPED_QTY']
                                                        ?.toString() ??
                                                    '');
                                      }
                                    });
                                  },
                                  padding: EdgeInsets.zero,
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
    );
  }

  // Helper function to format column names for display
  String _formatColumnName(String columnName) {
    // Convert snake_case to Title Case with spaces
    return columnName
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isNotEmpty
            ? word[0].toUpperCase() + word.substring(1).toLowerCase()
            : '')
        .join(' ');
  }

  // Helper function to determine column width based on content
  double _getColumnWidth(String columnName, List<dynamic> data) {
    // Measure the longest text in this column
    int maxLength = _formatColumnName(columnName).length;

    for (var item in data) {
      final value = item[columnName]?.toString() ?? '';
      if (value.length > maxLength) {
        maxLength = value.length;
      }
    }

    // Calculate width based on text length (approx 10 pixels per character)
    double width = (maxLength * 10 + 20).toDouble();

    // Set minimum and maximum widths
    return width.clamp(120, 300);
  }

  Widget _buildErrorWidget() {
    if (_errorMessage.isEmpty) return const SizedBox();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          const Icon(Iconsax.warning_2, color: Colors.red, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage,
              style: TextStyle(
                color: Colors.red.shade800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDataWidget() {
    if (_isLoading ||
        _errorMessage.isNotEmpty ||
        _poHeaderInfo.isNotEmpty ||
        _documents.isNotEmpty ||
        _containers.isNotEmpty ||
        _serials.isNotEmpty ||
        _poInfo.isNotEmpty) {
      return const SizedBox();
    }

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(Iconsax.search_status, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          const Text(
            'No data found',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Enter a ${_selectedFilter.toLowerCase()} and click Search to find results',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _updatePoInfoShippedQty(int index) async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final item = _poInfo[index];
      final newShippedQtyStr =
          _poInfoEditingControllers['SHIPPED_QTY_$index']?.text ?? '';

      // Validate if input is empty
      if (newShippedQtyStr.isEmpty) {
        setState(() {
          _errorMessage = 'Shipped quantity cannot be empty';
          _isLoading = false;
        });
        return;
      }

      // Parse and validate shipped quantity
      final newShippedQty = double.tryParse(newShippedQtyStr);
      if (newShippedQty == null) {
        setState(() {
          _errorMessage = 'Shipped quantity must be a valid number';
          _isLoading = false;
        });
        return;
      }

      // Get PO quantity from the item
      final poQty = double.tryParse(item['PO_QTY']?.toString() ?? '0') ?? 0;

      // Validate that shipped quantity doesn't exceed PO quantity
      if (newShippedQty > poQty) {
        setState(() {
          _errorMessage =
              'Shipped quantity ($newShippedQty) cannot exceed PO quantity ($poQty)';
          _isLoading = false;
        });
        return;
      }

      // Validate that shipped quantity is not negative
      if (newShippedQty < 0) {
        setState(() {
          _errorMessage = 'Shipped quantity cannot be negative';
          _isLoading = false;
        });
        return;
      }

      final ipAddress = await getActiveInbound_IpAddress();
      final url = Uri.parse('$ipAddress/update_shipped_qty/');

      final Map<String, dynamic> updateData = {
        'product_id': item['PRODUCT_ID'],
        'shipped_qty': newShippedQty.toString(),
        'initiator_no': saveloginname ?? '',
        'initiator_name': saveloginrole ?? '',
      };

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(updateData),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          // Update local data
          setState(() {
            _poInfo[index]['SHIPPED_QTY'] = newShippedQty.toString();
            // Also update balance quantity if returned from API
            if (data['data'] != null &&
                data['data']['new_balance_qty'] != null) {
              _poInfo[index]['BALANCE_QTY'] =
                  data['data']['new_balance_qty'].toString();
            }
            _editingPoInfoIndex = null;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                backgroundColor: Colors.green,
                content: Text('Shipped quantity updated successfully')),
          );
          _fetchData();
        } else {
          setState(() {
            _errorMessage =
                data['error'] ?? 'Failed to update shipped quantity';
          });
        }
      } else {
        setState(() {
          _errorMessage =
              'Failed to update shipped quantity: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error updating shipped quantity: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: SingleChildScrollView(
          // Make title scrollable
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.inbox_rounded, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context)
                    ? ''
                    : 'Shipment Container Details',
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
            // Allow actions to wrap/scroll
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
                              overflow:
                                  TextOverflow.ellipsis, // Handle long text
                            ),
                            Text(
                              saveloginrole ?? 'Loading...',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.grey),
                              overflow:
                                  TextOverflow.ellipsis, // Handle long text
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
      body: Column(
        children: [
          _buildSearchSection(),
          _buildErrorWidget(),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                if (_poHeaderInfo.isNotEmpty)
                  _buildDataSection(
                    'PO Header Info',
                    'poHeader',
                    [_poHeaderInfo],
                    _buildPOHeaderInfo(),
                  ),
                if (_documents.isNotEmpty)
                  _buildDataSection(
                    'Container Info Document',
                    'documents',
                    _documents,
                    _buildDocumentsList(),
                  ),
                if (_containers.isNotEmpty)
                  _buildDataSection(
                    'Container Info',
                    'containers',
                    _containers,
                    _buildDataTable(
                      _containers,
                      [
                        'CONTAINER_NO',
                        'SEAL_NO',
                        'ITEM_CODE',
                        'HS_CODE',
                        'QTY_1',
                        'MEASURE_1',
                        'QTY_2',
                        'MEASURE_2',
                        'MW',
                        'GW',
                        'KGS',
                        'INITIATOR_NO',
                        'INITIATOR_NAME',
                        'CREATION_DATE'
                      ],
                      'containers',
                    ),
                    currentPage: _currentContainerPage,
                    totalItems:
                        _totalCounts['containers'] ?? _containers.length,
                    onPageChanged: (page) {
                      setState(() {
                        _currentContainerPage = page;
                      });
                      _fetchData(containerOffset: (page - 1) * _itemsPerPage);
                    },
                  ),
                if (_serials.isNotEmpty)
                  _buildDataSection(
                    'Serial No',
                    'serials',
                    _serials,
                    _buildDataTable(
                      _serials,
                      [
                        'MODEL_NO',
                        'SERIAL_NO',
                        'INITIATOR_NO',
                        'INITIATOR_NAME',
                        'CREATION_DATE'
                      ],
                      'serials',
                    ),
                    currentPage: _currentSerialPage,
                    totalItems: _totalCounts['serials'] ?? _serials.length,
                    onPageChanged: (page) {
                      setState(() {
                        _currentSerialPage = page;
                      });
                      _fetchData(serialOffset: (page - 1) * _itemsPerPage);
                    },
                  ),
                if (_poInfo.isNotEmpty)
                  _buildDataSection(
                    'PO Information',
                    'poInfo',
                    _poInfo,
                    _buildDataTable(
                      _poInfo,
                      [
                        'PO_NUMBER',
                        'FRANCHISE',
                        'CLASS',
                        'SUBCLASS',
                        'ITEM_CODE',
                        'ITEM_DESC',
                        'PO_QTY',
                        'REC_QTY',
                        'BALANCE_QTY',
                        'SHIPPED_QTY',
                        'CONTAINER_NO',
                      ],
                      'poInfo',
                    ),
                    currentPage: _currentPoInfoPage,
                    totalItems: _totalCounts['poInfo'] ?? _poInfo.length,
                    onPageChanged: (page) {
                      setState(() {
                        _currentPoInfoPage = page;
                        _editingPoInfoIndex =
                            null; // Cancel editing when changing pages
                      });
                      _fetchData(poInfoOffset: (page - 1) * _itemsPerPage);
                    },
                  ),
                _buildNoDataWidget(),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isDateField(String fieldName) {
    final dateFields = [
      'CLEARANCE_DATE',
      'BL_DATE',
      'BAYAN_DATE',
      'ETD_DATE',
      'ETA_DATE',
      'BILL_DUE_DATE',
      'CREATION_DATE',
      'UPDATION_DATE',
      'GRN_DATE',
      'RECEIPT_DATE', // Added to show date picker
    ];
    return dateFields.contains(fieldName);
  }
}

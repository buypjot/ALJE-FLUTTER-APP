import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // Ensure foundation is imported for compute
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ContainerStatusPage extends StatefulWidget {
  final dynamic gatepassItem;
  final String containerNo;
  final Function(String containerNo, String step) updateContainerStatus;
  final List<dynamic> allItems;
  final bool isWeb; // Added isWeb

  const ContainerStatusPage({
    Key? key,
    required this.gatepassItem,
    required this.containerNo,
    required this.updateContainerStatus,
    required this.allItems,
    required this.isWeb, // Added isWeb
  }) : super(key: key);

  @override
  State<ContainerStatusPage> createState() => _ContainerStatusPageState();
}

class _ContainerStatusPageState extends State<ContainerStatusPage> {
  // State variables
  List<Map<String, dynamic>> spareItems = [];
  List<Map<String, dynamic>> productItems = [];
  bool hasSpareItems = false;
  bool hasProductItems = false;
  int selectedTabIndex = 0;
  List<Uint8List?> selectedImages = [null, null];
  List<String?> imageNames = ['Image 1', 'Image 2'];
  TextEditingController remarkController = TextEditingController();
  bool isLoading = true;
  bool isSaving = false;
  String savingStatus = ''; // New status message
  String? saveloginname;
  String? saveloginno;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadData();
  }

  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('salesname') ?? 'Unknown';
      saveloginno = prefs.getString('salesloginno') ?? '000';
    });
  }

  Future<void> _loadData() async {
    try {
      setState(() => isLoading = true);

      // USE widget.allItems instead of just widget.gatepassItem
      final items = _processItems(widget.allItems);
      final result = await _categorizeItems(items);
      final categorizedItems =
          result['categorizedItems'] as Map<String, List<Map<String, dynamic>>>;

      setState(() {
        spareItems = categorizedItems['SPARE'] ?? [];
        productItems = categorizedItems['PRODUCT'] ?? [];
        hasSpareItems = spareItems.isNotEmpty;
        hasProductItems = productItems.isNotEmpty;
        selectedTabIndex = hasSpareItems ? 0 : (hasProductItems ? 1 : 0);
        isLoading = false;
      });
    } catch (e) {
      print('Error loading data: $e');
      _showError('Failed to load item details');
      setState(() => isLoading = false);
    }
  }

  // Refactored to process a list of items and handle key casing
  List<Map<String, dynamic>> _processItems(List<dynamic> sourceItems) {
    final List<Map<String, dynamic>> items = [];

    if (sourceItems.isEmpty) {
      // Fallback if list is empty
      items.add({
        'po_number': '--',
        'PO_Qty': '0',
        'Item_Code': '--',
        'Item_Description': 'No items found',
      });
      return items;
    }

    for (var item in sourceItems) {
      if (item == sourceItems.first) {
        print('Debugging ContainerStatusPage Item Keys: ${item.keys.toList()}');
        print('Debugging ContainerStatusPage First Item: $item');
      }
      // Robust extraction checking for both snake_case and PascalCase/UPPERCASE
      String poNumber = item['PO_Number']?.toString() ??
          item['PO_NUMBER']?.toString() ??
          item['po_number']?.toString() ??
          item['INVOICE_NO1']?.toString() ??
          '--';

      String itemCode = item['Item_Code']?.toString() ??
          item['ITEM_CODE']?.toString() ??
          item['item_code']?.toString() ??
          item['MODEL_NO']?.toString() ??
          '--';

      String poQty = item['PO_Qty']?.toString() ??
          item['PO_QTY']?.toString() ??
          item['po_qty']?.toString() ??
          item['qty']?.toString() ??
          item['QTY']?.toString() ??
          item['Quantity']?.toString() ??
          item['QUANTITY']?.toString() ??
          item['VALUE1']?.toString() ??
          item['QTY_1']?.toString() ??
          item['TOTAL_QTY']?.toString() ??
          item['TOTAL_QUANTITY']?.toString() ??
          '0';

      if (poQty == '0' || poQty == '') {
        print(
            '⚠️ WARNING: Quantity is 0 for item ${item['Item_Code'] ?? item['ITEM_CODE']}. Available keys: ${item.keys.toList()}');
      }

      String description = item['Item_Description']?.toString() ??
          item['ITEM_DESCRIPTION']?.toString() ??
          item['Item_Decription']?.toString() ??
          item['DESCRIPTION']?.toString() ??
          '--';

      items.add({
        'po_number': poNumber,
        'PO_Qty': poQty,
        'Item_Code': itemCode,
        'Item_Description': description,
        // Keep original item for reference if needed
        'original_item': item
      });
    }

    return items;
  }

  // Cache for PO Types to avoid redundant API calls
  final Map<String, String> _poTypeCache = {};

  Future<Map<String, dynamic>> _categorizeItems(
      List<Map<String, dynamic>> items) async {
    final Map<String, List<Map<String, dynamic>>> categorizedItems = {
      'SPARE': [],
      'PRODUCT': [],
    };

    // 1. Identify unique PO numbers to fetch
    final Set<String> uniquePOs = {};
    for (var item in items) {
      final poNumber = item['po_number']?.toString() ?? '';
      if (poNumber.isNotEmpty && poNumber != '--') {
        uniquePOs.add(poNumber);
      }
    }

    // 2. Fetch PO types concurrently
    // We only fetch if not already in cache
    final List<Future> fetchFutures = [];
    for (var po in uniquePOs) {
      if (!_poTypeCache.containsKey(po)) {
        fetchFutures.add(_fetchAndCachePOType(po));
      }
    }

    if (fetchFutures.isNotEmpty) {
      await Future.wait(fetchFutures);
    }

    // 3. Categorize items using cached values (synchronous now)
    for (var item in items) {
      final poNumber = item['po_number']?.toString() ?? '';
      if (poNumber.isNotEmpty && poNumber != '--') {
        final poType = _poTypeCache[poNumber] ?? 'SPARE';
        categorizedItems[poType]!.add(item);
      } else {
        categorizedItems['SPARE']!.add(item);
      }
    }

    return {
      'categorizedItems': categorizedItems,
      'hasSpareItems': categorizedItems['SPARE']!.isNotEmpty,
      'hasProductItems': categorizedItems['PRODUCT']!.isNotEmpty,
    };
  }

  // Renamed to indicate it fetches into cache
  Future<void> _fetchAndCachePOType(String poNumber) async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();
      final url = '$IpAddress/get_pending_po/?po_number=$poNumber';

      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        if (data.isNotEmpty) {
          final item = data[0];
          if (item['PROD_PART'] != null) {
            final prodPart = item['PROD_PART'].toString().toUpperCase();
            if (prodPart.contains('PART') ||
                prodPart.isEmpty ||
                prodPart == 'NULL' ||
                prodPart == 'NA') {
              _poTypeCache[poNumber] = 'SPARE';
            } else {
              _poTypeCache[poNumber] = 'PRODUCT';
            }
            return;
          }
        }
      }
      _poTypeCache[poNumber] = 'SPARE';
    } catch (e) {
      print('Error checking PO type for $poNumber: $e');
      _poTypeCache[poNumber] = 'SPARE';
    }
  }

  // Helper just in case, though mainly used internally now
  Future<String> _checkPOType(String poNumber) async {
    if (_poTypeCache.containsKey(poNumber)) {
      return _poTypeCache[poNumber]!;
    }
    await _fetchAndCachePOType(poNumber);
    return _poTypeCache[poNumber] ?? 'SPARE';
  }

  Future<Map<String, dynamic>> _uploadImagesAndGetInfo() async {
    try {
      final hasImages = selectedImages.any((image) => image != null);
      if (!hasImages) {
        return {
          'success': true, // Change to true even if no images
          'image_count': 0,
          'minio_location': '',
          'urls': [],
        };
      }

      final ipAddress = await getActiveInbound_IpAddress();
      final url = '$ipAddress/upload_container_images_to_minio/';

      List<Map<String, dynamic>> imagesData = [];
      for (var i = 0; i < selectedImages.length; i++) {
        if (selectedImages[i] != null) {
          imagesData.add({
            'image_index': i + 1,
            'image_data': base64Encode(selectedImages[i]!),
            'image_name': imageNames[i] ?? 'Container_Image_${i + 1}',
            'image_type': 'container_qc',
          });
        }
      }

      final payload = {
        'gatepass_no': widget.gatepassItem['GatePass_No']?.toString() ?? '',
        'container_no': widget.containerNo,
        'doc_no': widget.gatepassItem['Doc_No']?.toString() ?? '',
        'images': imagesData,
      };

      final response = await http
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: await compute(
                jsonEncode, payload), // Use compute for background encoding
          )
          .timeout(
              const Duration(seconds: 120)); // Increased timeout for images

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);

        // DEBUG: Print the response to see what's returned
        print('MinIO Upload Response: $responseData');

        // Use the minio_location from API response, not generate our own
        String minioLocation = responseData['minio_location'] ?? '';
        int imageCount = responseData['image_count'] ?? 0;

        return {
          'success': true,
          'image_count': imageCount,
          'minio_location': minioLocation, // Use from API response
          'urls': responseData['urls'] ?? [],
          'message': responseData['message'] ?? 'Images uploaded successfully',
        };
      } else {
        print('MinIO Upload Failed: ${response.statusCode}');
        print('Response body: ${response.body}');
        return {
          'success': false,
          'image_count': 0,
          'minio_location': '',
          'error': 'Failed to upload images: ${response.statusCode}',
        };
      }
    } catch (e) {
      print('MinIO Upload Exception: $e');
      return {
        'success': false,
        'image_count': 0,
        'minio_location': '',
        'error': 'Upload failed: $e',
      };
    }
  }

  Future<void> _saveContainerStatus() async {
    try {
      setState(() {
        isSaving = true;
        savingStatus = 'Validating...';
      });

      // Check if at least one image is selected
      final hasImages = selectedImages.any((image) => image != null);
      if (!hasImages) {
        _showError(
            'Please select at least one image as evidence before saving.');
        if (mounted) setState(() => isSaving = false);
        return;
      }

      // First upload images to MinIO and get URLs
      if (mounted) setState(() => savingStatus = 'Uploading images...');

      final uploadResult = await _uploadImagesAndGetInfo();

      if (!mounted) return;

      final imageCount = uploadResult['image_count'] ?? 0;
      final minioImageLocation = uploadResult['minio_location'] ?? '';

      // Debug print to check values
      print('Image Count: $imageCount');
      print('MinIO Location: $minioImageLocation');

      // If image upload failed, show error
      if (!uploadResult['success']) {
        _showError('Failed to upload images: ${uploadResult['error']}');
        if (mounted) setState(() => isSaving = false);
        return;
      }

      final IpAddress = await getActiveInbound_IpAddress();
      final url = '$IpAddress/inbound_container_qc_insert/';

      if (mounted) setState(() => savingStatus = 'Saving details...');

      final currentItems = selectedTabIndex == 0 ? spareItems : productItems;

      if (currentItems.isEmpty) {
        _showError('No items to save. Please check item details.');
        if (mounted) setState(() => isSaving = false);
        return;
      }

      // Prepare item details
      List<Map<String, dynamic>> itemDetails = [];

      for (var item in currentItems) {
        itemDetails.add({
          'po_number': item['po_number'],
          'Item_Code': item['Item_Code'],
          'Item_Desc': item['Item_Description'],
          'PO_QTY': int.tryParse(
                  item['PO_Qty']?.toString().replaceAll(',', '') ?? '0') ??
              0,
          'Prod_Part': selectedTabIndex == 0 ? 'PART' : 'PRODUCT',
        });
      }

      // Prepare payload with Image_Count and MinioImage_Location
      final Map<String, dynamic> payload = {
        'DocNo': widget.gatepassItem['Doc_No']?.toString() ?? '',
        'Date': DateTime.now().toIso8601String().split('T')[0],
        'Container_No': widget.containerNo,
        'GatePass_No': widget.gatepassItem['GatePass_No']?.toString() ?? '',
        'Bayan_No': widget.gatepassItem['Bayan_No']?.toString() ?? '',
        'Supplier_Name': widget.gatepassItem['Supplier_Name']?.toString() ?? '',
        'Supplier_No': widget.gatepassItem['Supplier_No']?.toString() ?? '',
        'Status': containerStatus,
        'Inbound_Initiater_Name':
            widget.gatepassItem['Inbound_Iniater_Name']?.toString() ?? '',
        'Inbound_Initiator_No':
            widget.gatepassItem['Inound_Iniater_No']?.toString() ?? '',
        'Inbound_Reciver_No':
            widget.gatepassItem['Inound_Reciverd_No']?.toString() ?? '',
        'Inound_Reciver_Name':
            widget.gatepassItem['Inound_Reciverd_Name']?.toString() ?? '',
        'GatePassGeneratedBy_No': saveloginno ?? '',
        'GatePassGeneartedBy_Name': saveloginname ?? '',
        'Remarks': remarkController.text.isNotEmpty
            ? remarkController.text
            : 'Container status submitted via mobile app',
        'Creation_by': saveloginname ?? '',
        'Image_Count': imageCount,
        'MinioImage_Location': minioImageLocation,
        'ItemDetails': itemDetails,
      };

      // Debug print the payload
      print('QC Insert Payload: $payload');

      final response = await http
          .post(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: await compute(jsonEncode, payload),
          )
          .timeout(const Duration(seconds: 30));

      print('QC Insert Response Status: ${response.statusCode}');
      print('QC Insert Response Body: ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        final responseData = json.decode(response.body);
        if (responseData['status'] == 'success') {
          if (!mounted) return;

          // Clear any existing snackbars to ensure the success message is seen
          ScaffoldMessenger.of(context).clearSnackBars();

          // Show success message
          _showSuccess('Container QC data saved successfully!\n'
              '${responseData['rows_inserted'] ?? 0} items inserted\n');

          // Call the update callback
          try {
            widget.updateContainerStatus(widget.containerNo, 'containerStatus');
          } catch (e) {
            print('Error in updateContainerStatus callback: $e');
          }

          // Delay navigation to allow success message to show
          await Future.delayed(const Duration(seconds: 2));

          if (mounted) {
            setState(() => isSaving = false);
            Navigator.pop(context);
          }
        } else {
          throw Exception(responseData['message'] ?? 'Save failed');
        }
      } else if (response.statusCode == 400) {
        final responseData = json.decode(response.body);
        throw Exception('Bad Request: ${responseData['message']}');
      } else if (response.statusCode == 500) {
        throw Exception('Server Error: Please contact administrator');
      } else {
        throw Exception(
            'Unexpected error: ${response.statusCode}\n${response.body}');
      }
    } catch (e) {
      print('Error saving container status: $e');
      if (mounted) {
        // Ensure state is reset BEFORE attempting to show error
        setState(() => isSaving = false);
        _showError('Failed to save container QC data: ${e.toString()}');
      }
    }
  }

  void _addImageSlot() {
    setState(() {
      selectedImages.add(null);
      imageNames.add('Image ${imageNames.length + 1}');
    });
  }

  void _removeImageSlot(int index) {
    if (selectedImages.length > 2) {
      setState(() {
        selectedImages.removeAt(index);
        imageNames.removeAt(index);
      });
    } else {
      setState(() {
        selectedImages[index] = null;
      });
    }
  }

  Future<void> _takePhotoWithCamera(int index) async {
    try {
      if (!kIsWeb) {
        var cameraStatus = await Permission.camera.status;
        if (cameraStatus.isDenied) {
          cameraStatus = await Permission.camera.request();
          if (!cameraStatus.isGranted) {
            _showError('Camera permission denied');
            return;
          }
        }
      }

      final ImagePicker picker = ImagePicker();
      final XFile? capturedImage = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 800, // Reduced from 1024
        maxHeight: 800, // Reduced from 1024
        imageQuality: 30, // Reduced from 50
      );

      if (capturedImage != null) {
        final bytes = await capturedImage.readAsBytes();
        setState(() {
          selectedImages[index] = bytes;
        });
        _showSuccess('Photo captured successfully!');
      }
    } catch (e) {
      _showError('Failed to open camera: $e');
    }
  }

  Future<void> _chooseFromGallery(int index) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800, // Reduced from 1024
        maxHeight: 800, // Reduced from 1024
        imageQuality: 30, // Reduced from 50
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          selectedImages[index] = bytes;
        });
        _showSuccess('Image selected successfully!');
      }
    } catch (e) {
      _showError('Failed to select image: $e');
    }
  }

  void _showImagePickerOptions(int index) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.only(top: 100),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 4,
                width: 40,
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload Evidence',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Capture or select image as proof',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _buildImageOption(
                      icon: Icons.camera_alt_rounded,
                      label: 'Take Photo',
                      subLabel: 'Capture using camera',
                      color: const Color(0xFF3B82F6),
                      onTap: () {
                        Navigator.pop(context);
                        _takePhotoWithCamera(index);
                      },
                    ),
                    const SizedBox(height: 12),
                    _buildImageOption(
                      icon: Icons.photo_library_rounded,
                      label: 'Choose from Gallery',
                      subLabel: 'Select existing photo',
                      color: const Color(0xFF10B981),
                      onTap: () {
                        Navigator.pop(context);
                        _chooseFromGallery(index);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      side: BorderSide(color: Colors.grey[300]!),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImageOption({
    required IconData icon,
    required String label,
    required String subLabel,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.grey[400],
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _viewFullScreenImage(int index) {
    if (selectedImages[index] == null) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 32,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Container Evidence',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFFEF4444).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'Required',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFEF4444),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            imageNames[index]!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.red[700],
                          size: 20,
                        ),
                      ),
                      onPressed: () {
                        // Confirm deletion
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Delete Image?'),
                            content: const Text(
                                'Are you sure you want to delete this image?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(
                                      context); // Close confirm dialog
                                  Navigator.pop(context); // Close view dialog
                                  _removeImageSlot(index);
                                  _showSuccess('Image deleted successfully');
                                },
                                style: TextButton.styleFrom(
                                    foregroundColor: Colors.red),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.grey[600],
                          size: 20,
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Container(
                height: 300,
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(12),
                ),
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.5,
                  maxScale: 3,
                  child: Image.memory(
                    selectedImages[index]!,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Close'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showImagePickerOptions(index);
                      },
                      icon: const Icon(Icons.add_photo_alternate_rounded,
                          size: 16),
                      label: const Text('Add More'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B82F6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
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

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildCompactTabBar() {
    return Container(
      height: 55,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: hasSpareItems
                  ? () => setState(() => selectedTabIndex = 0)
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  color: selectedTabIndex == 0
                      ? const Color(0xFF1E40AF)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'SPARE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selectedTabIndex == 0
                            ? Colors.white
                            : (hasSpareItems
                                ? const Color(0xFF4B5563)
                                : Colors.grey[400]),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: selectedTabIndex == 0
                            ? Colors.white.withOpacity(0.2)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${spareItems.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: selectedTabIndex == 0
                              ? Colors.white
                              : const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 28,
            color: const Color(0xFFE5E7EB),
          ),
          Expanded(
            child: GestureDetector(
              onTap: hasProductItems
                  ? () => setState(() => selectedTabIndex = 1)
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  color: selectedTabIndex == 1
                      ? const Color(0xFF047857)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'PRODUCT',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selectedTabIndex == 1
                            ? Colors.white
                            : (hasProductItems
                                ? const Color(0xFF4B5563)
                                : Colors.grey[400]),
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: selectedTabIndex == 1
                            ? Colors.white.withOpacity(0.2)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${productItems.length}',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: selectedTabIndex == 1
                              ? Colors.white
                              : const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemTable() {
    final currentItems = selectedTabIndex == 0 ? spareItems : productItems;
    final currentColor = selectedTabIndex == 0
        ? const Color(0xFF1E40AF)
        : const Color(0xFF047857);

    if (currentItems.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 48,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 16),
            Text(
              'No ${selectedTabIndex == 0 ? 'spare parts' : 'products'} found',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'No items available for this category',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF9CA3AF),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        // constraints: BoxConstraints(
        //   minWidth: MediaQuery.of(context).size.width,
        // ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            // Table Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                border: Border(
                  bottom: BorderSide(color: const Color(0xFFE5E7EB)),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 50,
                    child: Text(
                      '#',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: currentColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 100,
                    child: Text(
                      'PO Number',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: currentColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150, // Increased width
                    child: Text(
                      'Item Code',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: currentColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 300, // Increased width
                    child: Text(
                      'Description',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: currentColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: Text(
                      'Qty',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: currentColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Table Body
            ...currentItems.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              final isEven = index % 2 == 0;

              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isEven ? Colors.white : const Color(0xFFF9FAFB),
                  border: index < currentItems.length - 1
                      ? Border(
                          bottom: BorderSide(color: const Color(0xFFF3F4F6)),
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 50,
                      child: Center(
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: currentColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: currentColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: Text(
                        item['po_number']?.toString() ?? '--',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1D4ED8),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(
                      width: 150, // Increased width
                      child: Text(
                        item['Item_Code']?.toString() ?? '--',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF111827),
                        ),
                        // Removed overflow to check full code
                      ),
                    ),
                    SizedBox(
                      width: 300, // Increased width
                      child: Text(
                        item['Item_Description']?.toString() ?? '--',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF4B5563),
                        ),
                        // Removed overflow and maxLines to show full description
                      ),
                    ),
                    SizedBox(
                      width: 60,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFF59E0B)),
                          ),
                          child: Text(
                            item['PO_Qty']?.toString() ?? '0',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildImageGrid() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.photo_camera,
                  size: 16,
                  color: const Color(0xFF3B82F6),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Container Evidence',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Upload photos as proof',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${selectedImages.where((img) => img != null).length}/${selectedImages.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: selectedImages.asMap().entries.map((entry) {
              final index = entry.key;
              final imageBytes = entry.value;
              final isUploaded = imageBytes != null;

              return GestureDetector(
                onTap: () {
                  if (isUploaded) {
                    _viewFullScreenImage(index);
                  } else {
                    _showImagePickerOptions(index);
                  }
                },
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: isUploaded
                        ? Colors.transparent
                        : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isUploaded
                          ? const Color(0xFF10B981)
                          : const Color(0xFFE5E7EB),
                      width: isUploaded ? 2 : 1,
                    ),
                  ),
                  child: Stack(
                    children: [
                      if (isUploaded)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: Image.memory(
                            imageBytes!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                      if (!isUploaded)
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo,
                                size: 28,
                                color: const Color(0xFF9CA3AF),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                imageNames[index]!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF4B5563),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (isUploaded)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 2,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.check_circle,
                              size: 16,
                              color: const Color(0xFF10B981),
                            ),
                          ),
                        ),
                      if (isUploaded && selectedImages.length > 2)
                        Positioned(
                          top: 6,
                          left: 6,
                          child: GestureDetector(
                            onTap: () => _removeImageSlot(index),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          if (selectedImages.length < 4)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _addImageSlot,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Image'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    side: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRemarksSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.note_alt,
                  size: 16,
                  color: const Color(0xFF8B5CF6),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Additional Remarks',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Add notes about container condition',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: remarkController,
            decoration: InputDecoration(
              hintText: 'Enter any remarks about container condition...',
              hintStyle: const TextStyle(
                fontSize: 12,
                color: Color(0xFF9CA3AF),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              contentPadding: const EdgeInsets.all(12),
            ),
            maxLines: 3,
            minLines: 2,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isWeb) {
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 900) {
            return _buildWebLayout();
          } else {
            return _buildMobileLayout();
          }
        },
      );
    }
    return _buildMobileLayout();
  }

  Widget _buildWebLayout() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildWebHeader(),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left Panel: Item List (50%)
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border(
                              right: BorderSide(color: Colors.grey[200]!),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Item Details',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildCompactTabBar(),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24),
                                  child: _buildItemTable(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Right Panel: Status & Images (50%)
                      Expanded(
                        child: Container(
                          color: const Color(0xFFF8FAFC),
                          padding: const EdgeInsets.all(24),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildStatusSelector(),
                                const SizedBox(height: 24),
                                _buildImageGrid(),
                                const SizedBox(height: 24),
                                _buildRemarksSection(),
                                const SizedBox(height: 32),
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton.icon(
                                    onPressed:
                                        isSaving ? null : _saveContainerStatus,
                                    icon: isSaving
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.save),
                                    label: Text(
                                      isSaving
                                          ? (savingStatus.isNotEmpty
                                              ? savingStatus
                                              : 'Saving...')
                                          : 'Save Container Status',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios, size: 20),
                onPressed: () => Navigator.pop(context),
                color: Colors.grey[700],
              ),
              const SizedBox(width: 16),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Container Status',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        'Container: ${widget.containerNo}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'QC Check',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.description_outlined,
                  size: 16,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.gatepassItem['GatePass_No'] ?? '--',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout() {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: isLoading
          ? const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF3B82F6),
                ),
              ),
            )
          : Column(
              children: [
                // Header
                Container(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 16,
                    bottom: 16,
                    left: 16,
                    right: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(
                        color: const Color(0xFFE5E7EB),
                        width: 1,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: Color(0xFF4B5563),
                                size: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Container Status',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF111827),
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        widget.containerNo,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1D4ED8),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    // In the header section, after the container number badge:
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'QC Check',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.local_shipping,
                              size: 20,
                              color: Color(0xFF4B5563),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFE5E7EB),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.description,
                                color: Color(0xFF3B82F6),
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Gate Pass',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF6B7280),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.gatepassItem['GatePass_No'] ?? '--',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF111827),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Tab Bar
                        _buildCompactTabBar(),
                        const SizedBox(height: 20),

                        // Items Table
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.table_chart_outlined,
                                  size: 16,
                                  color: Color(0xFF4B5563),
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Item Details',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF111827),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _buildItemTable(),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Images Section
                        _buildImageGrid(),
                        const SizedBox(height: 20),

                        // Remarks Section
                        _buildRemarksSection(),
                        const SizedBox(height: 20),
                        _buildStatusSelector(),
                        const SizedBox(height: 20),

                        // Save Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isSaving ? null : _saveContainerStatus,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 0,
                              shadowColor: Colors.transparent,
                            ),
                            child: isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.save, size: 18),
                                      SizedBox(width: 8),
                                      Text(
                                        isSaving
                                            ? (savingStatus.isNotEmpty
                                                ? savingStatus
                                                : 'SAVING...')
                                            : 'SAVE CONTAINER STATUS',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStatusSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.assessment,
                  size: 16,
                  color: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Container Condition',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111827),
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Select the overall condition of the container',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Status Selection Buttons
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => containerStatus = 'Good'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: containerStatus == 'Good'
                          ? statusColors['Good']!.withOpacity(0.1)
                          : const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: containerStatus == 'Good'
                            ? statusColors['Good']!
                            : const Color(0xFFE5E7EB),
                        width: containerStatus == 'Good' ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          statusIcons['Good'],
                          color: containerStatus == 'Good'
                              ? statusColors['Good']!
                              : const Color(0xFF9CA3AF),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Good',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: containerStatus == 'Good'
                                ? statusColors['Good']!
                                : const Color(0xFF4B5563),
                          ),
                        ),
                        if (containerStatus == 'Good') const SizedBox(width: 8),
                        if (containerStatus == 'Good')
                          Icon(
                            Icons.check_circle,
                            color: statusColors['Good']!,
                            size: 16,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => containerStatus = 'Bad'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: containerStatus == 'Bad'
                          ? statusColors['Bad']!.withOpacity(0.1)
                          : const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: containerStatus == 'Bad'
                            ? statusColors['Bad']!
                            : const Color(0xFFE5E7EB),
                        width: containerStatus == 'Bad' ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          statusIcons['Bad'],
                          color: containerStatus == 'Bad'
                              ? statusColors['Bad']!
                              : const Color(0xFF9CA3AF),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Bad',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: containerStatus == 'Bad'
                                ? statusColors['Bad']!
                                : const Color(0xFF4B5563),
                          ),
                        ),
                        if (containerStatus == 'Bad') const SizedBox(width: 8),
                        if (containerStatus == 'Bad')
                          Icon(
                            Icons.check_circle,
                            color: statusColors['Bad']!,
                            size: 16,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Status Description
          if (containerStatus == 'Bad')
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info,
                    color: statusColors['Bad']!,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'If container is damaged, missing items, or has quality issues',
                      style: TextStyle(
                        fontSize: 12,
                        color: statusColors['Bad']!,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String containerStatus = 'Good'; // 'Good' or 'Bad'

  // ADD THIS: Status colors
  final Map<String, Color> statusColors = {
    'Good': const Color(0xFF10B981),
    'Bad': const Color(0xFFEF4444),
  };

  // ADD THIS: Status icons
  final Map<String, IconData> statusIcons = {
    'Good': Icons.check_circle,
    'Bad': Icons.error,
  };
}

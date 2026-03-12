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
import 'package:image_picker/image_picker.dart';

class DamageEntry extends StatefulWidget {
  const DamageEntry({super.key});

  @override
  State<DamageEntry> createState() => _DamageEntryState();
}

class _DamageEntryState extends State<DamageEntry> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'Bayan No';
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

  // Damage Entry Form Controllers
  final TextEditingController _productNoController = TextEditingController();
  String _selectedDamageReason = '';
  final List<String> _damageReasons = [
    'Broken',
    'Scratched',
    'Damaged Packaging',
    'Missing Parts',
    'Water Damage',
    'Electrical Fault',
    'Cosmetic Damage',
    'Other'
  ];

  // Attached files list - storing as bytes for binary storage
  final List<DamageFile> _attachedFiles = [];
  final ImagePicker _imagePicker = ImagePicker();

  // Multiple product entries
  final List<DamageProduct> _damageProducts = [];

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
    _searchController.dispose();
    _productNoController.dispose();
    super.dispose();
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

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            _poHeaderInfo = data['po_header_info'] ?? {};
            _documents = data['documents'] ?? [];
            _containers = data['containers'] ?? [];
            _serials = data['serials'] ?? [];
            _poInfo = data['po_info'] ?? [];

            if (data['total_counts'] != null) {
              _totalCounts = Map<String, int>.from(data['total_counts']);
            }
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

  // Damage Entry Methods
  Future<void> _attachFile() async {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.blue),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImageFromGallery();
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.green),
                title: const Text('Take Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _takePhoto();
                },
              ),
              ListTile(
                leading: const Icon(Icons.attach_file, color: Colors.orange),
                title: const Text('Choose File'),
                onTap: () {
                  Navigator.pop(context);
                  _pickFile();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _attachedFiles.add(DamageFile(
            name: image.name,
            bytes: bytes,
            fileType: 'image',
          ));
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error picking image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        setState(() {
          _attachedFiles.add(DamageFile(
            name: 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
            bytes: bytes,
            fileType: 'image',
          ));
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error taking photo: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'doc',
          'docx',
          'xlsx',
          'xls',
          'jpg',
          'jpeg',
          'png'
        ],
      );

      if (result != null) {
        for (var file in result.files) {
          if (file.bytes != null) {
            setState(() {
              _attachedFiles.add(DamageFile(
                name: file.name,
                bytes: file.bytes!,
                fileType: file.extension == 'jpg' ||
                        file.extension == 'jpeg' ||
                        file.extension == 'png'
                    ? 'image'
                    : 'file',
              ));
            });
          }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error selecting file: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _removeFile(int index) {
    setState(() {
      _attachedFiles.removeAt(index);
    });
  }

  void _addProduct() {
    if (_productNoController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Product No'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_selectedDamageReason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select Damage Reason'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _damageProducts.add(DamageProduct(
        productNo: _productNoController.text,
        damageReason: _selectedDamageReason,
        attachedFiles: List.from(_attachedFiles),
      ));

      // Clear current form for next entry
      _productNoController.clear();
      _selectedDamageReason = '';
      _attachedFiles.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Product added successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _removeProduct(int index) {
    setState(() {
      _damageProducts.removeAt(index);
    });
  }

  void _saveAllDamageEntries() {
    if (_damageProducts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one product'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Prepare data for backend
    final damageData = {
      'po_header_info': _poHeaderInfo,
      'damage_products': _damageProducts
          .map((product) => {
                'product_no': product.productNo,
                'damage_reason': product.damageReason,
                'attached_files_count': product.attachedFiles.length,
                'attached_files': product.attachedFiles
                    .map((file) => {
                          'name': file.name,
                          'size': file.bytes.length,
                          'type': file.fileType,
                          'data': base64Encode(file.bytes),
                        })
                    .toList(),
              })
          .toList(),
    };

    print('All Damage Entries Data: $damageData');

    // TODO: Send to backend
    // await _sendToBackend(damageData);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            '${_damageProducts.length} damage entries saved successfully!'),
        backgroundColor: Colors.green,
      ),
    );

    _clearAllData();
  }

  void _clearAllData() {
    setState(() {
      _damageProducts.clear();
      _productNoController.clear();
      _selectedDamageReason = '';
      _attachedFiles.clear();
    });
  }

  // Image preview dialog
  void _showImagePreview(Uint8List imageBytes) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 600),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.image, color: Colors.blue.shade600),
                    const SizedBox(width: 8),
                    const Text(
                      'Image Preview',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              // Image
              Expanded(
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.1,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.memory(
                      imageBytes,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                color: Colors.red, size: 40),
                            SizedBox(height: 8),
                            Text('Failed to load image'),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchSection() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Filter Dropdown
              Container(
                width: 140,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedFilter,
                    isExpanded: true,
                    items: ['Doc No', 'Bayan No']
                        .map((option) => DropdownMenuItem<String>(
                              value: option,
                              child: Text(
                                option,
                                style: const TextStyle(fontSize: 13),
                              ),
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

              // Search Field
              Expanded(
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Enter $_selectedFilter',
                      hintStyle:
                          TextStyle(color: Colors.grey.shade500, fontSize: 12),
                      border: InputBorder.none,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      suffixIcon: _isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(5),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : null,
                    ),
                    onSubmitted: (_) => _fetchData(),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Search Button
              Container(
                height: 50,
                child: ElevatedButton(
                  onPressed: _fetchData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  child: const Text(
                    'Search',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPOHeaderInfo() {
    if (_poHeaderInfo.isEmpty) return const SizedBox();

    final List<MapEntry<String, dynamic>> nonEmptyEntries = _poHeaderInfo
        .entries
        .where(
            (entry) => entry.value != null && entry.value.toString().isNotEmpty)
        .toList();

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.count(
            crossAxisCount: Responsive.isMobile(context) ? 2 : 6,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: Responsive.isMobile(context) ? 4 : 3,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
            children: nonEmptyEntries
                .map((entry) => _buildInfoItem(entry.key, entry.value))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem(String label, dynamic value) {
    String formattedLabel = label
        .replaceAll('_', ' ')
        .split(' ')
        .map((word) => word.isNotEmpty
            ? word[0].toUpperCase() + word.substring(1).toLowerCase()
            : '')
        .join(' ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.grey.shade200, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            formattedLabel,
            style: TextStyle(
              fontSize: Responsive.isMobile(context) ? 10 : 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            value?.toString() ?? 'N/A',
            style: TextStyle(
              fontSize: Responsive.isMobile(context) ? 10 : 12,
              fontWeight: FontWeight.w600,
              color: Colors.black,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDamageEntrySection() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.assignment_outlined,
                  color: Colors.orange.shade800,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Damage Entry',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    Text(
                      'Add damaged products with details',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (_damageProducts.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_damageProducts.length} products',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade800,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 24),

          // Input Cards Row
          Card(
            elevation: 0,
            color: Colors.grey.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Input Fields Row
                  Row(
                    children: [
                      // Product No Card
                      Expanded(
                        child: _buildInputCard(
                          icon: Icons.inventory_2_outlined,
                          title: 'Product Number',
                          child: TextField(
                            controller: _productNoController,
                            decoration: InputDecoration(
                              hintText: 'Enter product number',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade500,
                              ),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Damage Reason Card
                      Expanded(
                        child: _buildInputCard(
                          icon: Icons.warning_amber_outlined,
                          title: 'Damage Reason',
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                              value: _selectedDamageReason.isEmpty
                                  ? null
                                  : _selectedDamageReason,
                              isExpanded: true,
                              hint: Text(
                                'Select reason',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                              items: _damageReasons
                                  .map((reason) => DropdownMenuItem<String>(
                                        value: reason,
                                        child: Text(
                                          reason,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ))
                                  .toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedDamageReason = value!;
                                });
                              },
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Action Buttons Column
                      SizedBox(
                        width: 120,
                        child: Column(
                          children: [
                            // Attach Files Button
                            _buildActionButton(
                              onPressed: _attachFile,
                              icon: Icons.attach_file,
                              label: 'Attach Files',
                              color: Colors.blue.shade600,
                            ),
                            const SizedBox(height: 8),
                            // Add Product Button
                            _buildActionButton(
                              onPressed: _addProduct,
                              icon: Icons.add_circle_outline,
                              label: 'Add Product',
                              color: Colors.green.shade600,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Current Files Preview
                  if (_attachedFiles.isNotEmpty) _buildCurrentFilesCard(),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Added Products Section
          if (_damageProducts.isNotEmpty) _buildProductsGrid(),

          const SizedBox(height: 20),

          // Save Actions Card
          Card(
            elevation: 0,
            color: Colors.grey.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ready to Save',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        Text(
                          '${_damageProducts.length} products with ${_damageProducts.fold(0, (sum, product) => sum + product.attachedFiles.length)} files',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _buildSaveButton(
                        onPressed: _clearAllData,
                        icon: Icons.clear_all,
                        label: 'Clear All',
                        color: Colors.grey.shade600,
                        isOutlined: true,
                      ),
                      const SizedBox(width: 12),
                      _buildSaveButton(
                        onPressed: _saveAllDamageEntries,
                        icon: Icons.save_alt_rounded,
                        label: 'Save All',
                        color: Colors.green.shade600,
                        isOutlined: false,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputCard({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: Colors.grey.shade600,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return SizedBox(
      height: 40,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentFilesCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.attachment, size: 14, color: Colors.blue.shade600),
              const SizedBox(width: 6),
              Text(
                'Current Files (${_attachedFiles.length})',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.blue.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(_attachedFiles.length, (index) {
              final file = _attachedFiles[index];
              return _buildFileChip(
                  file: file, onDelete: () => _removeFile(index));
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildFileChip(
      {required DamageFile file, required VoidCallback onDelete}) {
    return GestureDetector(
      onTap:
          file.fileType == 'image' ? () => _showImagePreview(file.bytes) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            file.fileType == 'image'
                ? Icon(Icons.image, size: 12, color: Colors.blue.shade600)
                : Icon(Icons.insert_drive_file,
                    size: 12, color: Colors.orange.shade600),
            const SizedBox(width: 4),
            SizedBox(
              width: 60,
              child: Text(
                file.name.length > 8
                    ? '${file.name.substring(0, 8)}...'
                    : file.name,
                style:
                    const TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onDelete,
              child: Icon(Icons.close, size: 12, color: Colors.grey.shade500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.checklist_rounded,
                size: 16, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(
              'Added Products',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const Spacer(),
            Text(
              'Total: ${_damageProducts.length}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: Responsive.isMobile(context) ? 1 : 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: Responsive.isMobile(context) ? 2.5 : 3,
          ),
          itemCount: _damageProducts.length,
          itemBuilder: (context, index) {
            return _buildProductCard(_damageProducts[index], index);
          },
        ),
      ],
    );
  }

  Widget _buildProductCard(DamageProduct product, int index) {
    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with product info and delete button
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '#${index + 1}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.blue.shade800,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.delete_outline,
                      size: 16, color: Colors.red.shade400),
                  onPressed: () => _removeProduct(index),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Product Number
            Text(
              product.productNo,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 4),

            // Damage Reason
            Text(
              product.damageReason,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 8),

            // Files
            if (product.attachedFiles.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.attachment, size: 10, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    '${product.attachedFiles.length} file(s)',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: product.attachedFiles.take(3).map((file) {
                  return GestureDetector(
                    onTap: file.fileType == 'image'
                        ? () => _showImagePreview(file.bytes)
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          file.fileType == 'image'
                              ? Icon(Icons.image,
                                  size: 8, color: Colors.blue.shade600)
                              : Icon(Icons.insert_drive_file,
                                  size: 8, color: Colors.grey.shade600),
                          const SizedBox(width: 2),
                          Text(
                            file.name.length > 6
                                ? '${file.name.substring(0, 6)}...'
                                : file.name,
                            style: const TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (product.attachedFiles.length > 3)
                Text(
                  '+${product.attachedFiles.length - 3} more',
                  style: const TextStyle(fontSize: 9, color: Colors.blue),
                ),
            ] else ...[
              Text(
                'No files attached',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade400),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required Color color,
    required bool isOutlined,
  }) {
    return isOutlined
        ? OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 16),
            label: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : ElevatedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 16),
            label: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          );
  }

  Widget _buildErrorWidget() {
    if (_errorMessage.isEmpty) return const SizedBox();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade600, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _errorMessage,
              style: TextStyle(
                color: Colors.red.shade800,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.inventory_2_outlined, color: Colors.blue[800]),
            const SizedBox(width: 12),
            const Text(
              'Damage Entry System',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 2,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.blue.shade100,
                  child: Text(
                    'U',
                    style: TextStyle(
                      color: Colors.blue.shade800,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'User Name',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    Text(
                      'Admin',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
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
          _buildSearchSection(),
          _buildErrorWidget(),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                if (_poHeaderInfo.isNotEmpty) ...[
                  // PO Header Info Card
                  Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Card(
                      elevation: 2,
                      child: ExpansionTile(
                        initiallyExpanded:
                            _sectionExpanded['poHeader'] ?? false,
                        onExpansionChanged: (expanded) {
                          setState(() {
                            _sectionExpanded['poHeader'] = expanded;
                          });
                        },
                        leading: Icon(
                          Icons.description_outlined,
                          color: Colors.blue.shade800,
                        ),
                        title: const Text(
                          'PO Header Information',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                        children: [_buildPOHeaderInfo()],
                      ),
                    ),
                  ),

                  // Damage Entry Section
                  _buildDamageEntrySection(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Data models
class DamageProduct {
  String productNo;
  String damageReason;
  List<DamageFile> attachedFiles;

  DamageProduct({
    required this.productNo,
    required this.damageReason,
    required this.attachedFiles,
  });
}

class DamageFile {
  String name;
  Uint8List bytes;
  String fileType;

  DamageFile({
    required this.name,
    required this.bytes,
    required this.fileType,
  });
}

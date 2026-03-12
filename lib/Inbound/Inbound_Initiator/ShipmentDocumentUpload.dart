import 'dart:convert';
import 'dart:math';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:iconsax/iconsax.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

// Conditional import only for web
import 'package:universal_html/html.dart' as html if (dart.library.io) 'dart:html' show window, AnchorElement, Blob, Url;

class BayanUploadPage extends StatefulWidget {
  @override
  State<BayanUploadPage> createState() => _BayanUploadPageState();
}

class _BayanUploadPageState extends State<BayanUploadPage> {
  final _bayanNoController = TextEditingController();
  final _bayanNoFocus = FocusNode();
  final _documentNameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  static const int maxFileBytes = 30 * 1024 * 1024; // 30 MB default guard

  List<PlatformFile> _selectedFiles = [];
  bool _isUploading = false;

  // Supplier information variables
  String supplierNo = '';
  String supplierName = '';
  String supplierSite = '';
  bool isFetchingSupplier = false;
  bool hasValidBayanNo = false;

  List<String> existingBayanNumbers = [];

  // ---------- SUPPLIER METHODS ----------
  Future<void> _fetchSupplierByBayanNo(String DocNo) async {
    if (DocNo.isEmpty) {
      _clearSupplierInfo();
      return;
    }

    // Check if bayan number exists in the list
    // Check if bayan number exists in the list
    // if (!existingBayanNumbers.contains(DocNo)) {
    //   _clearSupplierInfo();
    //   return;
    // }

    setState(() {
      isFetchingSupplier = true;
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/get_supplier_by_DocNo/$DocNo/'),
      );

      setState(() {
        isFetchingSupplier = false;
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final supplierData = data['data'];
          setState(() {
            supplierNo = supplierData['SUPPLIER_NO'] ?? '';
            supplierName = supplierData['SUPPLIER_NAME'] ?? '';
            supplierSite = supplierData['SUPPLIER_SITE'] ?? '';
            hasValidBayanNo = true;
          });
        } else {
          // Clear supplier info if no data found
          _clearSupplierInfo();
        }
      } else {
        // Clear supplier info on error
        _clearSupplierInfo();
      }
    } catch (e) {
      setState(() {
        isFetchingSupplier = false;
      });
      _clearSupplierInfo();
      print("Error fetching supplier: $e");
    }
  }

  void _clearSupplierInfo() {
    setState(() {
      supplierNo = '';
      supplierName = '';
      supplierSite = '';
      hasValidBayanNo = false;
    });
  }

  Future<void> _fetchExistingBayanNumbers() async {
    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/get_existing_dOC_numbers/'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          existingBayanNumbers = List<String>.from(data['data']);
        });
      }
    } catch (e) {
      // Handle error
    }
  }

  void _validateBayanNo() {
    // Validation disabled to allow server-side check
    // String bayanNo = _bayanNoController.text.trim();
    // if (bayanNo.isNotEmpty && !existingBayanNumbers.contains(bayanNo)) {
    //   _showErrorDialog('Kindly enter a correct Doc No');
    //   _bayanNoController.clear();
    //   _clearSupplierInfo();
    //   FocusScope.of(context).requestFocus(_bayanNoFocus);
    // }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.orange),
            const Text('Warning', style: TextStyle(fontSize: 13)),
          ],
        ),
        content: Text(message, style: const TextStyle(fontSize: 12)),
        actions: [
          TextButton(
            child: const Text('OK'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  // ---------- UTILITIES ----------
  String _formatFileSize(int bytes) {
    if (bytes <= 0) return "0 B";
    const units = ["B", "KB", "MB", "GB", "TB"];
    int i = (log(bytes) / log(1024)).floor();
    double size = bytes / pow(1024, i);
    return "${size.toStringAsFixed(size < 10 ? 1 : 0)} ${units[i]}";
  }

  String _fileKind(String name) {
    final ext = name.split('.').last.toLowerCase();
    if (['pdf'].contains(ext)) return 'PDF';
    if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) return 'IMG';
    if (['doc', 'docx'].contains(ext)) return 'DOC';
    if (['xls', 'xlsx', 'csv'].contains(ext)) return 'XLS';
    if (['ppt', 'pptx'].contains(ext)) return 'PPT';
    if (['zip', 'rar', '7z'].contains(ext)) return 'ZIP';
    return ext.toUpperCase();
  }

  String _mimeFromExt(String name) {
    final ext = name.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return 'application/pdf';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'ppt':
        return 'application/vnd.ms-powerpoint';
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case 'csv':
        return 'text/csv';
      case 'zip':
        return 'application/zip';
      default:
        return 'application/octet-stream';
    }
  }

  bool _isPreviewable(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    final previewable = ['pdf', 'jpg', 'jpeg', 'png', 'gif', 'txt', 'sql'];
    final nonPreviewable = ['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx'];

    if (nonPreviewable.contains(ext)) {
      return false;
    }

    return previewable.contains(ext);
  }

  // ---------- FILE PICK ----------
Future<void> _pickFiles() async {
  // Check if docNoController is empty
  if (_bayanNoController.text.trim().isEmpty) {
    // Show error message using CompactTopRightNotifications
    _showErrorDialog(
       "Kindly enter Document Number before uploading files",
    );
    
    // Optionally, focus on the docNo field
    // FocusScope.of(context).requestFocus(_docNoFocusNode);
    
    return;
  }

  final result = await FilePicker.platform.pickFiles(
    allowMultiple: true,
    type: FileType.any,
    withData: true,
  );

  if (result == null) return;

  final tooBig = <String>[];
  final accepted = <PlatformFile>[];

  for (final f in result.files) {
    final size = f.size;
    if (size > maxFileBytes) {
      tooBig.add("${f.name} (${_formatFileSize(size)})");
    } else {
      accepted.add(f);
    }
  }

  setState(() {
    _selectedFiles.addAll(accepted);
  });

  if (tooBig.isNotEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
        content: Text(
          "These files exceed ${_formatFileSize(maxFileBytes)} and were skipped:\n• ${tooBig.join("\n• ")}",
        ),
        duration: Duration(seconds: 6),
      ),
    );
  }
}
  void _removeFile(int i) => setState(() => _selectedFiles.removeAt(i));
  void _clearAll() => setState(() => _selectedFiles.clear());

  bool _isOfficeDocument(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return ['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx'].contains(ext);
  }

  String _decodeFileContent(Uint8List bytes) {
    if (bytes.length >= 2) {
      if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
        return String.fromCharCodes(bytes.buffer.asUint16List(2));
      }
      if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
        return String.fromCharCodes(
          bytes.buffer.asUint16List(2).map((e) {
            return ((e & 0xFF) << 8) | (e >> 8);
          }),
        );
      }
    }

    try {
      return utf8.decode(bytes);
    } catch (_) {}

    try {
      return latin1.decode(bytes);
    } catch (_) {}

    try {
      return String.fromCharCodes(bytes.buffer.asUint16List());
    } catch (_) {}

    return "[Unable to decode file contents]";
  }

  void _previewTextFile(PlatformFile file) {
    String content = "";

    if (file.bytes != null) {
      content = _decodeFileContent(file.bytes!);
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(file.name, style: TextStyle(fontWeight: FontWeight.bold)),
        content: Container(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              content,
              style: const TextStyle(fontSize: 13, fontFamily: "monospace"),
            ),
          ),
        ),
        actions: [
          TextButton(
            child: const Text("Close"),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  // ---------- PREVIEW ----------
  void _previewFile(PlatformFile file) {
    if (_isTxtOrSql(file.name)) {
      _previewTextFile(file);
      return;
    }

    if (kIsWeb) {
      _previewFileWeb(file);
    } else {
      _previewFileMobile(file);
    }
  }

  void _previewFileWeb(PlatformFile file) {
    if (file.bytes == null) return;
    
    try {
      final mime = _mimeFromExt(file.name);
      final blob = html.Blob([file.bytes!], mime);
      final url = html.Url.createObjectUrlFromBlob(blob);
      html.window.open(url, '_blank');
      
      Future.delayed(Duration(seconds: 1), () {
        html.Url.revokeObjectUrl(url);
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Preview failed: $e")),
      );
    }
  }

  void _previewFileMobile(PlatformFile file) {
    // For mobile, we'll show a dialog with file info since we can't preview without open_filex
    _showFileInfoDialog(file);
  }

  void _showFileInfoDialog(PlatformFile file) {
    showDialog( 
      context: context,
      builder: (_) => AlertDialog(
        title: Text("File Information", style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Name: ${file.name}", style: TextStyle(fontSize: 14)),
            SizedBox(height: 8),
            Text("Size: ${_formatFileSize(file.size)}", style: TextStyle(fontSize: 14)),
            SizedBox(height: 8),
            Text("Type: ${_fileKind(file.name)}", style: TextStyle(fontSize: 14)),
            SizedBox(height: 12),
            Text(
              "Preview not available on mobile for this file type. Use download to save the file.",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: const Text("Download"),
            onPressed: () {
              Navigator.pop(context);
              _downloadFile(file);
            },
          ),
          TextButton(
            child: const Text("Close"),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  bool _isTxtOrSql(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return ext == 'txt' || ext == 'sql';
  }

  // ---------- DOWNLOAD ----------
  void _downloadFile(PlatformFile file) {
    if (kIsWeb) {
      _downloadFileWeb(file);
    } else {
      _downloadFileMobile(file);
    }
  }

  void _downloadFileWeb(PlatformFile file) {
    if (file.bytes == null) return;
    
    try {
      final blob = html.Blob([file.bytes!], _mimeFromExt(file.name));
      final url = html.Url.createObjectUrlFromBlob(blob);
      final a = html.AnchorElement(href: url)..download = file.name;
      a.click();
      html.Url.revokeObjectUrl(url);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Download failed: $e")),
      );
    }
  }

  void _downloadFileMobile(PlatformFile file) {
    // For mobile, we'll save the file using the file_saver package or show a snackbar
    _showMobileDownloadDialog(file);
  }

  void _showMobileDownloadDialog(PlatformFile file) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("Download File", style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          "Mobile file download functionality requires additional packages like 'file_saver' or 'path_provider' + 'dio' for proper implementation.",
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            child: const Text("OK"),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  // ---------- COMPRESSION ----------
  Future<Uint8List> _compressFile(PlatformFile file) async {
    // Only compress images
    if (!['jpg', 'jpeg', 'png', 'heic'].contains(file.extension?.toLowerCase())) {
      // Return original bytes if not an image or bytes are null
      if (file.bytes != null) return file.bytes!;
      // Return empty to allow fallback to path-based upload in _upload
      return Uint8List(0);
    }

    try {
      Uint8List? result;
      if (kIsWeb) {
        // Web compression
        if (file.bytes != null) {
          result = await FlutterImageCompress.compressWithList(
            file.bytes!,
            minWidth: 1024,
            minHeight: 1024,
            quality: 70,
          );
        }
      } else {
        // Mobile compression
        if (file.path != null) {
          result = await FlutterImageCompress.compressWithFile(
            file.path!,
            minWidth: 1024,
            minHeight: 1024,
            quality: 70,
          );
        } else if (file.bytes != null) {
          result = await FlutterImageCompress.compressWithList(
            file.bytes!,
            minWidth: 1024,
            minHeight: 1024,
            quality: 70,
          );
        }
      }

      // If compression failed or returned null, allow original fallback
      if (result == null || result.isEmpty) {
        print("Compression returned empty for ${file.name}, using original.");
        if (file.bytes != null) return file.bytes!;
        return Uint8List(0);
      }

      print("Compressed ${file.name}: ${_formatFileSize(file.size)} -> ${_formatFileSize(result.length)}");
      return result;
    } catch (e) {
      print("Error compressing ${file.name}: $e. Using original.");
      if (file.bytes != null) return file.bytes!;
      return Uint8List(0);
    }
  }

  // ---------- UPLOAD ----------

  Future<void> _upload() async {
    if (!_formKey.currentState!.validate()) return;
    if (_bayanNoController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Kindly enter a Doc no")),
      );
      return;
    }
    if (_selectedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Kindly select at least one file")),
      );
      return;
    }

    // Show confirmation dialog if supplier info is available
    if (hasValidBayanNo && supplierName.isNotEmpty) {
      final confirm = await _showSaveConfirmationDialog();
      if (!confirm) return;
    }

    setState(() => _isUploading = true);
    final ipAddress = await getActiveInbound_IpAddress();

    try {
      final url = Uri.parse('$ipAddress/BayanDoc_upload/');
      final req = http.MultipartRequest('POST', url);

      req.fields['bayan_no'] = _bayanNoController.text.trim();
      req.fields['document_name'] = _documentNameController.text.trim().isEmpty
          ? "Document"
          : _documentNameController.text.trim();

      final stopwatch = Stopwatch()..start();
      print("Starting upload process for ${_selectedFiles.length} files...");

      // 1. Prepare/Compress files in parallel
      List<http.MultipartFile?> filesToAdd = await Future.wait(_selectedFiles.map((f) async {
        try {
          // Compress if image, or get original bytes
          Uint8List fileBytes = await _compressFile(f);

          if (fileBytes.isNotEmpty) {
            return http.MultipartFile.fromBytes('file', fileBytes, filename: f.name);
          } else if (!kIsWeb && f.path != null) {
             print("Using original file path for ${f.name} (no compression/bytes)");
             return await http.MultipartFile.fromPath('file', f.path!, filename: f.name);
          } else {
             print("Skipping ${f.name} (empty)");
             return null;
          }
        } catch (e) {
          print("Error preparing file ${f.name}: $e");
          return null;
        }
      }));

      // 2. Add all successful files to the SINGLE request
      req.files.addAll(filesToAdd.whereType<http.MultipartFile>());

      if (req.files.isEmpty) {
        throw Exception("No valid files to upload after preparation.");
      }

      print("Files prepared in ${stopwatch.elapsedMilliseconds}ms. Sending single batch request...");

      final streamed = await req.send();
      print("Batch request sent/upload finished in ${stopwatch.elapsedMilliseconds}ms total.");
      
      final responseBody = await streamed.stream.bytesToString();

      if (streamed.statusCode == 201) {
        _showSuccessDialog();
        setState(() {
          _selectedFiles.clear();
          _documentNameController.clear();
        });
      } else {
        throw Exception("Server ${streamed.statusCode}: $responseBody");
      }

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Upload failed: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<bool> _showSaveConfirmationDialog() async {
    final bool confirm = await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Row(
                children: [
                  Icon(
                    Iconsax.info_circle,
                    color: Colors.blue[700],
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Save Under Supplier',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.blue[800],
                    ),
                  ),
                ],
              ),
              content: Text(
                'Do you want to save these documents under supplier:\n\n'
                'Supplier: $supplierName\n'
                'Supplier No: $supplierNo\n'
                'Site: $supplierSite\n\n'
                'Doc No: ${_bayanNoController.text.trim()}',
                style: const TextStyle(fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Yes, Save',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ],
            );
          },
        ) ??
        false;

    return confirm;
  }

  Future<bool> _showSuccessDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: const [
                  Icon(Icons.check_circle, color: Colors.green, size: 26),
                  SizedBox(width: 8),
                  Text(
                    'Success',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Your documents have been uploaded successfully!',
                    style: TextStyle(fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  if (supplierName.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green[100]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saved under supplier:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.green[800],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            supplierName,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[900],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Supplier No: $supplierNo',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Site: $supplierSite',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_bayanNoController.text.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Doc No: ${_bayanNoController.text}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ],
              ),
              actionsAlignment: MainAxisAlignment.center,
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                  ),
                  onPressed: () {
                    _bayanNoController.clear();
                    _clearSupplierInfo();
                    Navigator.of(ctx).pop(true);
                  },
                  child: const Text("OK"),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  @override
  void initState() {
    super.initState();
    _fetchExistingBayanNumbers();
    
    // Listen to Bayan No changes with debouncing
    _bayanNoController.addListener(() {
      final text = _bayanNoController.text.trim();
      if (text.isNotEmpty) {
        // Use a delay to avoid too many API calls
        Future.delayed(const Duration(milliseconds: 500), () {
          if (_bayanNoController.text.trim() == text) {
            _fetchSupplierByBayanNo(text);
          }
        });
      } else {
        // Clear supplier info if bayan no is empty
        _clearSupplierInfo();
      }
    });

    _bayanNoFocus.addListener(() {
      if (!_bayanNoFocus.hasFocus) {
        _validateBayanNo();
      }
    });
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    final bool isMobile = Responsive.isMobile(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FB),
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.file_open, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                isMobile ? '' : 'Shipment Documents Upload',
                style: TextStyle(
                  fontSize: isMobile ? 13 : 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: Colors.white,
        actions:[ 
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
                              "$saveloginrole ( $saveloginno )" ?? 'Loading...',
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
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Bayan No and Supplier Info Section
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 12 : 16,
                  vertical: isMobile ? 8 : 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.blue[100],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Iconsax.document,
                            color: Colors.blue[700],
                            size: isMobile ? 16 : 18,
                          ),
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        Text(
                          'Doc No:',
                          style: TextStyle(
                            fontSize: isMobile ? 12 : 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey[700],
                          ),
                        ),
                        SizedBox(width: isMobile ? 8 : 12),
                        SizedBox(
                          height: isMobile ? 32 : 35,
                          width: isMobile ? 120 : 150,
                          child: TextFormField(
                            controller: _bayanNoController,
                            focusNode: _bayanNoFocus,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: isMobile ? 8 : 10,
                                horizontal: isMobile ? 10 : 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(isMobile ? 6 : 0),
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(isMobile ? 6 : 0),
                                borderSide:
                                    BorderSide(color: Colors.grey[400]!),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(isMobile ? 6 : 0),
                                borderSide: BorderSide(
                                  color: Colors.blue[700]!,
                                  width: 1.5,
                                ),
                              ),
                              suffixIcon: isFetchingSupplier
                                  ? Padding(
                                      padding:
                                          EdgeInsets.all(isMobile ? 8.0 : 10.0),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : _bayanNoController.text.isNotEmpty
                                      ? IconButton(
                                          icon: Icon(
                                            Iconsax.refresh,
                                            size: isMobile ? 16 : 18,
                                            color: Colors.blue[700],
                                          ),
                                          onPressed: () {
                                            _bayanNoController.clear();
                                            _clearSupplierInfo();
                                          },
                                        )
                                      : null,
                            ),
                            style: TextStyle(
                              fontSize: isMobile ? 12 : 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Supplier Information Display
                    if (hasValidBayanNo && supplierName.isNotEmpty)
                      Container(
                        margin: EdgeInsets.only(top: isMobile ? 12 : 16),
                        padding: EdgeInsets.all(isMobile ? 10 : 12),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(isMobile ? 6 : 8),
                          border: Border.all(color: Colors.blue[100]!),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Iconsax.building,
                              size: isMobile ? 14 : 16,
                              color: Colors.blue[700],
                            ),
                            SizedBox(width: isMobile ? 8 : 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    supplierName,
                                    style: TextStyle(
                                      fontSize: isMobile ? 12 : 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue[800],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  SizedBox(height: isMobile ? 2 : 4),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Supplier No: ',
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                            Text(
                                              supplierNo,
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.grey[800],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      SizedBox(width: isMobile ? 12 : 16),
                                      Flexible(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Site: ',
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                color: Colors.grey[700],
                                              ),
                                            ),
                                            Text(
                                              supplierSite,
                                              style: TextStyle(
                                                fontSize: isMobile ? 10 : 11,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.grey[800],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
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

              const SizedBox(height: 12),

              // Original form with document name and file selection
              _TopForm(
                bayanNoController: _bayanNoController,
                documentNameController: _documentNameController,
                onPick: _pickFiles,
                onClear: _selectedFiles.isEmpty ? null : _clearAll,
                selectedCount: _selectedFiles.length,
              ),

              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton.icon(
                  onPressed: _isUploading ? null : _upload,
                  icon: _isUploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Iconsax.cloud_add, size: 18),
                  label: Text(_isUploading
                      ? "Uploading..."
                      : "Save (${_selectedFiles.length})"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _selectedFiles.isEmpty
                    ? _EmptyState(onPick: _pickFiles)
                    : ListView.separated(
                        itemCount: _selectedFiles.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final f = _selectedFiles[i];
                          final kind = _fileKind(f.name);
                          final size = _formatFileSize(f.size);
                          final canInline = _isPreviewable(f.name);
                          final isOfficeDoc = _isOfficeDocument(f.name);

                          return _FileCard(
                            name: f.name,
                            kind: kind,
                            sizeText: size,
                            inlinePreview: canInline,
                            showPreviewButton: !isOfficeDoc,
                            onPreview: () => _previewFile(f),
                            onDownload: () => _downloadFile(f),
                            onRemove: () => _removeFile(i),
                            isMobile: !kIsWeb,
                          );
                        },
                      ),
              ),
              const SizedBox(height: 6),
              _LimitNotice(maxBytes: maxFileBytes),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- WIDGETS ----------
class _TopForm extends StatelessWidget {
  final TextEditingController bayanNoController;
  final TextEditingController documentNameController;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final int selectedCount;

  const _TopForm({
    required this.bayanNoController,
    required this.documentNameController,
    required this.onPick,
    required this.onClear,
    required this.selectedCount,
  });

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          labelStyle: TextStyle(fontSize: 12),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(0)),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x11000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 35,
            width: 200,
            child: TextFormField(
              controller: documentNameController,
              decoration: deco("Document Name (optional)"),
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(width: 10),
          _SoftButton(
            icon: Iconsax.document_upload,
            label: "Add Files",
            onTap: onPick,
          ),
          const SizedBox(width: 8),
          if (onClear != null)
            _SoftButton(
              icon: Iconsax.trash,
              label: "Clear ($selectedCount)",
              danger: true,
              onTap: onClear!,
            ),
        ],
      ),
    );
  }
}

class _SoftButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _SoftButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: danger ? const Color(0xFFFFF1F2) : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon,
                  size: 18,
                  color: danger
                      ? const Color(0xFFEF4444)
                      : const Color(0xFF334155)),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: danger
                      ? const Color(0xFFEF4444)
                      : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileCard extends StatelessWidget {
  final String name;
  final String kind;
  final String sizeText;
  final bool inlinePreview;
  final bool showPreviewButton;
  final VoidCallback onPreview;
  final VoidCallback onDownload;
  final VoidCallback onRemove;
  final bool isMobile;

  const _FileCard({
    required this.name,
    required this.kind,
    required this.sizeText,
    required this.inlinePreview,
    required this.showPreviewButton,
    required this.onPreview,
    required this.onDownload,
    required this.onRemove,
    this.isMobile = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: inlinePreview
                    ? [const Color(0xFF22D3EE), const Color(0xFF6366F1)]
                    : [const Color(0xFF9CA3AF), const Color(0xFF6B7280)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                kind,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 0.5),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(sizeText,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF6B7280))),
                if (isMobile)
                  Text(
                    "Mobile: Tap for info",
                    style: TextStyle(fontSize: 10, color: Colors.orange),
                  ),
              ],
            ),
          ),
          if (showPreviewButton)
            _IconPill(
              icon: Icons.remove_red_eye,
              label: "Preview",
              onTap: onPreview,
            ),
          if (showPreviewButton) const SizedBox(width: 6),
          _IconPill(
            icon: Icons.download_rounded,
            label: "Download",
            onTap: onDownload,
          ),
          const SizedBox(width: 6),
          _IconPill(
            icon: Icons.close_rounded,
            label: "Remove",
            onTap: onRemove,
            danger: true,
          ),
        ],
      ),
    );
  }
}

class _IconPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _IconPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = danger ? const Color(0xFFFFF1F2) : const Color(0xFFF1F5F9);
    final fg = danger ? const Color(0xFFEF4444) : const Color(0xFF334155);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onPick;
  const _EmptyState({required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB))),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Iconsax.folder_open,
                  size: 48, color: Color(0xFF94A3B8)),
              const SizedBox(height: 10),
              const Text("No files selected",
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155))),
              const SizedBox(height: 6),
              const Text("Click the button below to add files",
                  style: TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: onPick,
                icon: const Icon(Iconsax.document_upload, size: 18),
                label: const Text("Add Files"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0EA5E9),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LimitNotice extends StatelessWidget {
  final int maxBytes;
  const _LimitNotice({required this.maxBytes});

  String _fmt(int b) {
    const units = ["B", "KB", "MB", "GB"];
    int i = (log(b) / log(1024)).floor();
    return "${(b / pow(1024, i)).toStringAsFixed(0)} ${units[i]}";
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      "Max file size allowed (client-side): ${_fmt(maxBytes)}. To allow bigger files, increase Django/Server limits.",
      style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
      textAlign: TextAlign.center,
    );
  }
}
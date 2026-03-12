import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:iconsax/iconsax.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

import '../../components/Responsive.dart';

class BayanReportPage extends StatefulWidget {
  @override
  _BayanReportPageState createState() => _BayanReportPageState();
}

class _BayanReportPageState extends State<BayanReportPage> {
  final _bayanNoController = TextEditingController();
  Map<String, dynamic>? _bayanData;
  bool _isLoading = false;
  String? _errorMessage;

  // Supplier information variables
  String supplierNo = '';
  String supplierName = '';
  String supplierSite = '';
  bool isFetchingSupplier = false;
  bool hasValidBayanNo = false;
  List<String> existingBayanNumbers = [];

  // ---------- SUPPLIER METHODS ----------
  Future<void> _fetchSupplierByBayanNo(String bayanNo) async {
    if (bayanNo.isEmpty) {
      _clearSupplierInfo();
      return;
    }

    // Check if bayan number exists in the list
    if (!existingBayanNumbers.contains(bayanNo)) {
      _clearSupplierInfo();
      return;
    }

    setState(() {
      isFetchingSupplier = true;
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/get_supplier_by_bayan/$bayanNo/'),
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

  // File type icon mapping
  IconData _getFileIcon(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'xls':
      case 'xlsx':
        return Icons.table_chart;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
        return Icons.image;
      case 'txt':
        return Icons.notes;
      case 'zip':
      case 'rar':
        return Icons.folder_zip;
      default:
        return Icons.insert_drive_file;
    }
  }

  Color _getFileIconColor(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':
        return Color(0xFFEF4444);
      case 'doc':
      case 'docx':
        return Color(0xFF2563EB);
      case 'xls':
      case 'xlsx':
        return Color(0xFF10B981);
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
        return Color(0xFFF59E0B);
      case 'txt':
        return Color(0xFF6B7280);
      case 'zip':
      case 'rar':
        return Color(0xFF8B5CF6);
      default:
        return Color(0xFF2563EB);
    }
  }

  // Check if file type should show preview
  bool _shouldShowPreview(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    // Hide preview for Excel and Word files
    return !(ext == 'doc' || ext == 'docx' || ext == 'xls' || ext == 'xlsx');
  }

  Future<void> _fetchBayanDocuments() async {
    if (_bayanNoController.text.isEmpty) {
      setState(() => _errorMessage = "Enter DocNo number");
      return;
    }

    // Validate bayan number
    final bayanNo = _bayanNoController.text.trim();
    if (!existingBayanNumbers.contains(bayanNo)) {
      setState(() => _errorMessage = "Enter a correct DocNo");
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _bayanData = null;
    });
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      final response = await http.get(
        Uri.parse('$IpAddress/bayan-documents/${_bayanNoController.text}/'),
      );

      if (response.statusCode == 200) {
        setState(() => _bayanData = json.decode(response.body));
      } else {
        setState(() => _errorMessage = "No documents found");
      }
    } catch (e) {
      setState(() => _errorMessage = "Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteDocument(int documentId, String fileName) async {
    final IpAddress = await getActiveInbound_IpAddress();

    try {
      final response = await http.delete(
        Uri.parse("$IpAddress/bayan-document-delete/$documentId/"),
      );

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("$fileName deleted successfully"),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );

        Navigator.pop(context); // ✅ close dialog

        // ✅ Refresh whole bayanData after delete
        await _fetchBayanDocuments();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to delete $fileName"),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error deleting $fileName: $e"),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _previewDocument(
      String previewUrl, String documentName, String fileName, int documentId) {
    final ext = fileName.split('.').last.toLowerCase();

    // For Office documents, use Microsoft Office Online Viewer
    if (ext == 'doc' ||
        ext == 'docx' ||
        ext == 'xls' ||
        ext == 'xlsx' ||
        ext == 'ppt' ||
        ext == 'pptx') {
      // Properly format the URL for Office Online Viewer
      final encodedUrl = Uri.encodeFull(previewUrl);
      final officeViewerUrl =
          "https://view.officeapps.live.com/op/embed.aspx?src=$encodedUrl";

      _showPreviewDialog(officeViewerUrl, documentId, fileName);
    }
    // For SQL files, we'll use a text viewer approach
    else if (ext == 'sql') {
      // Fetch and display SQL content as text
      _previewTextFile(previewUrl, documentId, fileName);
    }
    // For text files, use text viewer
    else if (ext == 'txt') {
      _previewTextFile(previewUrl, documentId, fileName);
    }
    // For PDFs and images, show directly
    else {
      _showPreviewDialog(previewUrl, documentId, fileName);
    }
  }

  void _showPreviewDialog(String url, int documentId, String fileName) {
    // For web platform, use iframe
    if (kIsWeb) {
      _showWebPreviewDialog(url, documentId, fileName);
    } else {
      // For mobile, use url_launcher to open in browser
      _launchUrl(url);
    }
  }

  void _showWebPreviewDialog(String url, int documentId, String fileName) {
    // Web-specific implementation using dart:html
    // This will only be compiled for web platform
    if (kIsWeb) {
      // We'll use url_launcher for web as well to keep it simple
      _launchUrl(url);
    }
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not launch $url")),
      );
    }
  }

  Future<void> _previewTextFile(
      String url, int documentId, String fileName) async {
    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final content = utf8.decode(response.bodyBytes);

        showDialog(
          context: context,
          builder: (BuildContext context) {
            return Dialog(
              insetPadding: EdgeInsets.all(16),
              child: Container(
                width: 800,
                height: 600,
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            fileName,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        padding: EdgeInsets.all(8),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            content,
                            style: TextStyle(
                                fontFamily: 'Monospace', fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to load text file")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error loading text file: $e")),
      );
    }
  }

  Future<void> _downloadDocument(int documentId, String fileName) async {
    try {
      final IpAddress = await getActiveInbound_IpAddress();

      final response = await http.get(
        Uri.parse('$IpAddress/bayan-document-download/$documentId/'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final downloadUrl = data['download_url'];

        // Use url_launcher for both web and mobile
        final uri = Uri.parse(downloadUrl);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Downloading $fileName"),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          throw 'Could not launch $downloadUrl';
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Download error: $e"),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _viewDocuments(String documentName, List<dynamic> documents) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.all(16),
        child: Container(
          width: 450,
          constraints: BoxConstraints(maxHeight: 500),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 12)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Color(0xFF2563EB),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  children: [
                    Icon(Iconsax.folder, color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        documentName,
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      "${documents.length} documents",
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.close, size: 16, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),

              // Documents List
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.all(12),
                  itemCount: documents.length,
                  itemBuilder: (context, index) {
                    final doc = documents[index];
                    final fileName = doc['file_path'].split('/').last;
                    final uploadDate = DateTime.parse(doc['upload_date'])
                        .toString()
                        .split(' ')[0];
                    final fileIcon = _getFileIcon(fileName);
                    final fileColor = _getFileIconColor(fileName);
                    final showPreview = _shouldShowPreview(fileName);

                    return Container(
                      margin: EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        dense: true,
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: fileColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: fileColor.withOpacity(0.3)),
                          ),
                          child: Icon(fileIcon, color: fileColor, size: 18),
                        ),
                        title: Text(
                          fileName,
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          "Uploaded: $uploadDate • ${fileName.split('.').last.toUpperCase()}",
                          style:
                              TextStyle(fontSize: 11, color: Colors.grey[600]),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showPreview) // Only show preview icon for supported file types
                              IconButton(
                                icon: Icon(Iconsax.eye,
                                    size: 16,
                                    color: Color.fromRGBO(37, 99, 235, 1)),
                                onPressed: () async {
                                  final ipAddress =
                                      await getActiveInbound_IpAddress();

                                  final previewUrl =
                                      "$ipAddress/inbound/bayan-document-preview/${doc['id']}/";
                                  _previewDocument(
                                      previewUrl,
                                      doc['document_name'] ?? "Untitled",
                                      fileName,
                                      doc['id']);
                                },
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints(),
                                tooltip: "Preview",
                              ),
                            if (showPreview) SizedBox(width: 20),
                            IconButton(
                              icon: Icon(Icons.download,
                                  size: 16, color: Color(0xFF10B981)),
                              onPressed: () =>
                                  _downloadDocument(doc['id'], fileName),
                              padding: EdgeInsets.zero,
                              constraints: BoxConstraints(),
                              tooltip: "Download",
                            ),
                            SizedBox(width: 20),
                            StatefulBuilder(builder: (context, setState) {
                              return IconButton(
                                icon: Icon(Icons.delete,
                                    size: 16, color: Colors.red),
                                onPressed: () async {
                                  final confirm =
                                      await _showDeleteAlert(context, fileName);
                                  if (confirm == true) {
                                    _deleteDocument(doc['id'], fileName);
                                  }
                                },
                                padding: EdgeInsets.zero,
                                constraints: BoxConstraints(),
                                tooltip: "Delete",
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool?> _showDeleteAlert(BuildContext context, String fileName) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Row(
            children: [
              Icon(Icons.delete, color: Colors.red, size: 22),
              SizedBox(width: 8),
              Text(
                "Delete Document",
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
          content: Text(
            "Are you sure you want to delete?",
            style: TextStyle(fontSize: 12, color: Colors.grey[800]),
          ),
          actionsPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                "Cancel",
                style: TextStyle(color: Colors.grey[700]),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                "Delete",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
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
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = Responsive.isMobile(context);

    return Scaffold(
      backgroundColor: Color(0xFFF8FAFC),
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.document_scanner, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                isMobile ? '' : 'Shipment Documents Report',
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
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Bayan No Input Field with Supplier Info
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
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              vertical: isMobile ? 8 : 10,
                              horizontal: isMobile ? 10 : 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(isMobile ? 6 : 0),
                              borderSide: BorderSide(color: Colors.grey[400]!),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(isMobile ? 6 : 0),
                              borderSide: BorderSide(color: Colors.grey[400]!),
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
                      SizedBox(width: isMobile ? 8 : 12),
                      Container(
                        decoration: BoxDecoration(
                          color: Color(0xFF2563EB),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: IconButton(
                          icon: _isLoading
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : Icon(Iconsax.search_normal,
                                  size: 16, color: Colors.white),
                          onPressed: _fetchBayanDocuments,
                          padding: EdgeInsets.all(6),
                          constraints: BoxConstraints(),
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

            SizedBox(height: 12),

            // Error Message
            if (_errorMessage != null)
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    Icon(Iconsax.info_circle,
                        color: Color(0xFFDC2626), size: 14),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style:
                            TextStyle(color: Color(0xFFDC2626), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

            // Results
            if (_bayanData != null) ...[
              SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    "Bayan ${_bayanData!['bayan_no']}",
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF374151)),
                  ),
                  SizedBox(width: 6),
                  Text(
                    "• ${_bayanData!['documents'].length} categories",
                    style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: _bayanData!['documents'].keys.length,
                  itemBuilder: (context, index) {
                    final documentName =
                        _bayanData!['documents'].keys.elementAt(index);
                    final documents = _bayanData!['documents'][documentName];

                    return Container(
                      margin: EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(color: Color(0x0A000000), blurRadius: 4)
                        ],
                      ),
                      child: ListTile(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        dense: true,
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(0xFF2563EB).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: Color(0xFF2563EB).withOpacity(0.3)),
                          ),
                          child: Icon(Iconsax.folder,
                              color: Color(0xFF2563EB), size: 18),
                        ),
                        title: Text(
                          documentName,
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          "${documents.length} document(s)",
                          style:
                              TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                        ),
                        trailing: Icon(Iconsax.arrow_right_3,
                            size: 16, color: Color(0xFF9CA3AF)),
                        onTap: () => _viewDocuments(documentName, documents),
                      ),
                    );
                  },
                ),
              ),
            ] else if (!_isLoading) ...[
              Spacer(),
              Icon(Icons.document_scanner, size: 48, color: Color(0xFF9CA3AF)),
              SizedBox(height: 12),
              Text(
                "Search Bayan Documents",
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF374151)),
              ),
              SizedBox(height: 4),
              Text(
                "Enter Bayan number to view documents",
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                textAlign: TextAlign.center,
              ),
              Spacer(),
            ],
          ],
        ),
      ),
    );
  }
}

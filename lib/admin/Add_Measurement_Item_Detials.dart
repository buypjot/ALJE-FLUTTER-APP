import 'dart:convert';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

import '../Database/IpAddress.dart';

class AddItem_Measurement extends StatefulWidget {
  final String topbarname;
  final String selectedaddrole;

  const AddItem_Measurement(
      {Key? key, required this.topbarname, required this.selectedaddrole})
      : super(key: key);

  @override
  State<AddItem_Measurement> createState() => _AddItem_MeasurementState();
}

class _AddItem_MeasurementState extends State<AddItem_Measurement> {
  String? saveloginname = '';
  String? saveloginrole = '';

  // Controllers
  final TextEditingController _itemCodeController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _lengthController = TextEditingController();
  final TextEditingController _widthController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();

  // Focus Nodes
  final FocusNode _itemCodeFocus = FocusNode();
  final FocusNode _lengthFocus = FocusNode();
  final FocusNode _widthFocus = FocusNode();
  final FocusNode _heightFocus = FocusNode();

  // State
  bool _isLoading = false;
  bool _isUpdateMode = false;
  List<Map<String, dynamic>> _measurementList = [];

  // Pagination
  int _currentPage = 0;
  final int _rowsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _loadSalesmanName();
    _fetchMeasurementList();
  }

  @override
  void dispose() {
    _itemCodeController.dispose();
    _descriptionController.dispose();
    _lengthController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _itemCodeFocus.dispose();
    _lengthFocus.dispose();
    _widthFocus.dispose();
    _heightFocus.dispose();
    super.dispose();
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
      saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Salesman';
    });
  }

  // --- API Integrations ---

  Future<void> _fetchItemDetails() async {
    String itemCode = _itemCodeController.text.trim();
    if (itemCode.isEmpty) {
      _showCustomDialog(
          "Input Required", "Please enter an Item Code.", Colors.orange);
      return;
    }

    setState(() => _isLoading = true);
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      final response = await http.post(
        Uri.parse('$ipAddress/Get_Item_Details/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"type": "itemcode", "value": itemCode}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _descriptionController.text = data['description'] ?? '';
            FocusScope.of(context).requestFocus(_lengthFocus);
          });
        } else {
          _showCustomDialog("Not Found",
              "Item not found or error fetching details.", Colors.red);
          _descriptionController.clear();
        }
      } else {
        _showCustomDialog("Error",
            "Failed to fetch. Status: ${response.statusCode}", Colors.red);
      }
    } catch (e) {
      _showCustomDialog("Network Error", "Unable to connect: $e", Colors.red);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _addMeasurement() async {
    if (!_validateInputs()) return;
    setState(() => _isLoading = true);
    try {
      final body = [
        {
          "Item_Code": _itemCodeController.text.trim(),
          "Description": _descriptionController.text.trim(),
          "Length": double.tryParse(_lengthController.text.trim()) ?? 0.0,
          "Width": double.tryParse(_widthController.text.trim()) ?? 0.0,
          "Height": double.tryParse(_heightController.text.trim()) ?? 0.0,
          "Attributes1": "Red",
          "Attributes2": "Large"
        }
      ];
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      final response = await http.post(
        Uri.parse('$ipAddress/insert-item-measurement/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || data['status'] == 'success') {
        _showCustomDialog("Success",
            data['message'] ?? "Measurement added successfully.", Colors.green);
        _clearForm();
        _fetchMeasurementList();
      } else {
        if (data['status'] == 'error' &&
            data['message'].toString().contains("already exists")) {
          _showCustomDialog("Duplicate Entry", data['message'], Colors.orange);
        } else {
          _showCustomDialog("Error",
              data['message'] ?? "Failed to add measurement.", Colors.red);
        }
      }
    } catch (e) {
      _showCustomDialog("Network Error", "Unable to connect: $e", Colors.red);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateMeasurement() async {
    if (!_validateInputs()) return;
    setState(() => _isLoading = true);
    try {
      final body = {
        "Item_Code": _itemCodeController.text.trim(),
        "Length": double.tryParse(_lengthController.text.trim()) ?? 0.0,
        "Width": double.tryParse(_widthController.text.trim()) ?? 0.0,
        "Height": double.tryParse(_heightController.text.trim()) ?? 0.0,
        "Attributes3": "NewVal3",
        "Attributes4": "NewVal4"
      };

      final ipAddress = await getActive_Location_Mapping_IpAddress();

      final response = await http.put(
        Uri.parse('$ipAddress/update-item-measurement/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 || data['status'] == 'success') {
        _showCustomDialog("Success",
            data['message'] ?? "Item updated successfully.", Colors.green);
        _clearForm();
        _fetchMeasurementList();
      } else {
        _showCustomDialog(
            "Error", data['message'] ?? "Failed to update.", Colors.red);
      }
    } catch (e) {
      _showCustomDialog("Network Error", "Unable to connect: $e", Colors.red);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchMeasurementList() async {
    setState(() => _isLoading = true);
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      final response = await http.get(
        Uri.parse('$ipAddress/get-item-measurement/'),
      );
      print("Fetch List Response: $ipAddress/get-item-measurement/ ");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          setState(() {
            _measurementList = List<Map<String, dynamic>>.from(data['data']);
          });
        }
      } else {
        print("Failed to list: ${response.statusCode}");
      }
    } catch (e) {
      print("List error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  bool _validateInputs() {
    if (_itemCodeController.text.trim().isEmpty ||
        _descriptionController.text.trim().isEmpty ||
        _lengthController.text.trim().isEmpty ||
        _widthController.text.trim().isEmpty ||
        _heightController.text.trim().isEmpty) {
      _showCustomDialog(
          "Missing Field", "All fields are required.", Colors.orange);
      return false;
    }
    return true;
  }

  void _clearForm() {
    _itemCodeController.clear();
    _descriptionController.clear();
    _lengthController.clear();
    _widthController.clear();
    _heightController.clear();
    setState(() {
      _isUpdateMode = false;
    });
  }

  void _onEdit(Map<String, dynamic> item) {
    setState(() {
      _itemCodeController.text = item['Item_Code'] ?? '';
      _descriptionController.text = item['Description'] ?? '';
      _lengthController.text = item['Length']?.toString() ?? '';
      _widthController.text = item['Width']?.toString() ?? '';
      _heightController.text = item['Height']?.toString() ?? '';
      _isUpdateMode = true;
    });
  }

  // --- Helpers ---
  double _calculateCBM(double l, double w, double h) {
    return (l * w * h) / 1000000;
  }

  String _formatNumber(dynamic val) {
    if (val == null) return "0";
    double? d = double.tryParse(val.toString());
    return d != null ? d.toStringAsFixed(2) : val.toString();
  }

  // --- UI ---

  void _showCustomDialog(String title, String message, Color color) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Icon(
                title == "Success"
                    ? Icons.check_circle
                    : title == "Error" || title == "Network Error"
                        ? Icons.error
                        : Icons.warning_rounded,
                color: color),
            SizedBox(width: 10),
            Text(title,
                style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(message, style: TextStyle(fontSize: 14)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text("OK",
                  style: TextStyle(color: color, fontWeight: FontWeight.bold)))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = Responsive.isMobile(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: Stack(
        children: [
          Column(
            children: [
              if (!isMobile) _buildHeader(),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(isMobile ? 12.0 : 20.0),
                  child: isMobile
                      ? SingleChildScrollView(
                          child: Column(
                            children: [
                              _buildFormSection(),
                              SizedBox(height: 20),
                              // Ensure list section has constrained height on mobile to handle sticky UI effects if desired,
                              // or just default container. For pagination behavior, a fixed height is safer.
                              SizedBox(
                                  height:
                                      500, // Fixed height for mobile card to show internal scrolling
                                  child: _buildListSection(true)),
                            ],
                          ),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment
                              .stretch, // Stretch to full height
                          children: [
                            Expanded(flex: 2, child: _buildFormSection()),
                            SizedBox(width: 20),
                            Expanded(flex: 3, child: _buildListSection(false)),
                          ],
                        ),
                ),
              ),
            ],
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFormSection() {
    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: Offset(0, 4))
          ]),
      padding: const EdgeInsets.all(24.0),
      // Use SingleChildScrollView to prevent overflow on small vertical screens
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color:
                            _isUpdateMode ? Colors.orange[50] : Colors.blue[50],
                        borderRadius: BorderRadius.circular(8)),
                    child: Icon(_isUpdateMode ? Icons.edit : Icons.add_box,
                        color: _isUpdateMode
                            ? Colors.orange[700]
                            : Colors.blue[700])),
                SizedBox(width: 12),
                Text(_isUpdateMode ? "Edit Measurement" : "New Measurement",
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.blueGrey[800])),
              ],
            ),
            Divider(height: 32, color: Colors.grey[200]),
            _buildLabel("Item Code"),
            SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _itemCodeController,
                    hint: "Scan or enter code",
                    icon: Icons.qr_code_scanner,
                    readOnly: _isUpdateMode,
                    onSubmitted: (_) => _fetchItemDetails(),
                  ),
                ),
                if (!_isUpdateMode) ...[
                  SizedBox(width: 8),
                  InkWell(
                    onTap: _fetchItemDetails,
                    child: Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                          color: Colors.blue[600],
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.blue[200]!,
                                blurRadius: 4,
                                offset: Offset(0, 2))
                          ]),
                      child: Icon(Icons.search, color: Colors.white),
                    ),
                  )
                ]
              ],
            ),
            SizedBox(height: 16),
            _buildLabel("Description"),
            SizedBox(height: 6),
            _buildTextField(
                controller: _descriptionController,
                hint: "Item description",
                readOnly: true,
                maxLines: 2,
                fillColor: Colors.grey[50]),
            SizedBox(height: 16),
            _buildLabel("Dimensions (CM)"),
            SizedBox(height: 6),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[200]!),
                  borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  Expanded(
                      child: _buildDimensionInput(
                          "L", _lengthController, _lengthFocus, _widthFocus)),
                  SizedBox(width: 12),
                  Expanded(
                      child: _buildDimensionInput(
                          "W", _widthController, _widthFocus, _heightFocus)),
                  SizedBox(width: 12),
                  Expanded(
                      child: _buildDimensionInput(
                          "H", _heightController, _heightFocus, null)),
                ],
              ),
            ),
            SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _clearForm,
                    icon: Icon(Icons.refresh, size: 18),
                    label: Text("Clear"),
                    style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        side: BorderSide(color: Colors.grey[300]!),
                        foregroundColor: Colors.grey[700]),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed:
                        _isUpdateMode ? _updateMeasurement : _addMeasurement,
                    icon:
                        Icon(_isUpdateMode ? Icons.save : Icons.add, size: 18),
                    label: Text(_isUpdateMode ? "Update" : "Add"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isUpdateMode
                          ? Colors.orange[600]
                          : Colors.green[600],
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16),
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildListSection(bool isMobile) {
    if (_measurementList.isEmpty) {
      return Container(
        // Allow it to stretch to parent height
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.table_chart_outlined,
                  size: 48, color: Colors.grey[300]),
              SizedBox(height: 10),
              Text("No data available",
                  style: TextStyle(color: Colors.grey[500]))
            ],
          ),
        ),
      );
    }

    final startIndex = _currentPage * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage < _measurementList.length)
        ? startIndex + _rowsPerPage
        : _measurementList.length;
    final pagedData = _measurementList.sublist(startIndex, endIndex);

    return Container(
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: Offset(0, 4))
          ]),
      child: Column(
        children: [
          // Table Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("Measurement Data",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.blueGrey[800])),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(20)),
                  child: Text("${_measurementList.length} Records",
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue[800],
                          fontWeight: FontWeight.w600)),
                )
              ],
            ),
          ),
          Divider(height: 1, color: Colors.grey[200]),

          // Data Table
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: isMobile ? 600 : 800),
                  child: DataTable(
                    headingRowColor: MaterialStateProperty.all(Colors.grey[50]),
                    horizontalMargin: 24,
                    columnSpacing: 30,
                    columns: [
                      DataColumn(label: Text("Action", style: _headerStyle())),
                      DataColumn(
                          label: Text("Item Code", style: _headerStyle())),
                      DataColumn(
                          label: Text("Description", style: _headerStyle())),
                      DataColumn(
                          label: Text("CBM (m³)",
                              style: _headerStyle())), // Moved CBM here
                      DataColumn(label: Text("L (cm)", style: _headerStyle())),
                      DataColumn(label: Text("W (cm)", style: _headerStyle())),
                      DataColumn(label: Text("H (cm)", style: _headerStyle())),
                    ],
                    rows: pagedData.asMap().entries.map((entry) {
                      int idx = entry.key;
                      Map<String, dynamic> item = entry.value;
                      double cub =
                          double.tryParse(item['Cubic_Meter'].toString()) ?? 0;
                      double l =
                          double.tryParse(item['Length'].toString()) ?? 0;
                      double w = double.tryParse(item['Width'].toString()) ?? 0;
                      double h =
                          double.tryParse(item['Height'].toString()) ?? 0;
                      double cbm = _calculateCBM(l, w, h);

                      return DataRow(
                          color: MaterialStateProperty.resolveWith<Color?>(
                              (Set<MaterialState> states) {
                            return idx.isEven
                                ? Colors.white
                                : Colors.grey[50]!.withOpacity(0.5);
                          }),
                          cells: [
                            DataCell(InkWell(
                                onTap: () => _onEdit(item),
                                child: Icon(Icons.edit_note,
                                    color: Colors.blue[700], size: 22))),
                            DataCell(Text(item['Item_Code'] ?? '',
                                style: TextStyle(fontWeight: FontWeight.w500))),
                            DataCell(Container(
                                width: 180,
                                child: Text(item['Description'] ?? '',
                                    overflow: TextOverflow.ellipsis))),
                            DataCell(Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                    color: Colors.green[50],
                                    borderRadius: BorderRadius.circular(4)),
                                child: Text(_formatNumber(cub),
                                    style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green[800])))),
                            DataCell(Text(_formatNumber(l),
                                style: TextStyle(fontFamily: 'monospace'))),
                            DataCell(Text(_formatNumber(w),
                                style: TextStyle(fontFamily: 'monospace'))),
                            DataCell(Text(_formatNumber(h),
                                style: TextStyle(fontFamily: 'monospace'))),
                          ]);
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),

          Divider(height: 1, color: Colors.grey[200]),

          // Pagination
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                    icon: Icon(Icons.chevron_left),
                    onPressed: _currentPage > 0
                        ? () => setState(() => _currentPage--)
                        : null),
                Text(
                    "Page ${_currentPage + 1} of ${(_measurementList.length / _rowsPerPage).ceil() == 0 ? 1 : (_measurementList.length / _rowsPerPage).ceil()}"),
                IconButton(
                    icon: Icon(Icons.chevron_right),
                    onPressed: endIndex < _measurementList.length
                        ? () => setState(() => _currentPage++)
                        : null),
              ],
            ),
          )
        ],
      ),
    );
  }

  TextStyle _headerStyle() =>
      TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700]);

  Widget _buildLabel(String text) {
    return Text(text,
        style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700]));
  }

  Widget _buildDimensionInput(String label, TextEditingController ctrl,
      FocusNode fn, FocusNode? nextFn) {
    return Column(
      children: [
        Container(
            height: 24,
            alignment: Alignment.center,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[500]))),
        Container(
          height: 40,
          child: TextField(
            controller: ctrl,
            focusNode: fn,
            keyboardType: TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.bold),
            onSubmitted: (_) => nextFn != null
                ? FocusScope.of(context).requestFocus(nextFn)
                : null,
            decoration: InputDecoration(
                contentPadding: EdgeInsets.zero,
                hintText: "0",
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(4),
                    borderSide: BorderSide.none),
                filled: true,
                fillColor: Colors.grey[100]),
          ),
        )
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    IconData? icon,
    bool readOnly = false,
    bool isNumber = false,
    int maxLines = 1,
    Color? fillColor,
    Function(String)? onSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      maxLines: maxLines,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      onFieldSubmitted: onSubmitted,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
        prefixIcon:
            icon != null ? Icon(icon, color: Colors.grey[400], size: 20) : null,
        filled: true,
        fillColor: fillColor ?? (readOnly ? Colors.grey[50] : Colors.white),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[300]!)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey[300]!)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.blue[400]!, width: 1.5)),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.05),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue[700],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.straighten_rounded,
                    size: 20, color: Colors.white),
              ),
              SizedBox(width: 12),
              Text(widget.topbarname,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueGrey[900])),
            ],
          ),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(saveloginname ?? 'User',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.blueGrey[800])),
                  Text(saveloginrole ?? 'Role',
                      style:
                          TextStyle(fontSize: 11, color: Colors.blueGrey[400])),
                ],
              ),
              SizedBox(width: 12),
              CircleAvatar(
                radius: 18,
                backgroundColor: Colors.blue[50],
                backgroundImage: AssetImage("assets/images/user.png"),
                onBackgroundImageError: (e, s) {},
                child: Image.asset("assets/images/user.png",
                    errorBuilder: (c, e, s) =>
                        Icon(Icons.person, color: Colors.blue[300])),
              ),
            ],
          )
        ],
      ),
    );
  }
}

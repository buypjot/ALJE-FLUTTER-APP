import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

import '../components/Responsive.dart';

class WarehouseLocation {
  final String name;
  final String type;

  WarehouseLocation({required this.name, required this.type});
}

class LocationData {
  String? zone;
  String? bin;

  LocationData({this.zone, this.bin});
}

class Add_WarehouseLocationDetails extends StatefulWidget {
  final String topbarname;
  final String selectedaddrole;

  const Add_WarehouseLocationDetails({
    Key? key,
    required this.topbarname,
    required this.selectedaddrole,
  }) : super(key: key);

  @override
  State<Add_WarehouseLocationDetails> createState() =>
      _Add_WarehouseLocationDetailsState();
}

class _Add_WarehouseLocationDetailsState
    extends State<Add_WarehouseLocationDetails> {
  String? _selectedWarehouse;
  String? _selectedWarehouseId;
  String? _selectedWarehouseNo;
  String? _selectedZone;
  String? _selectedBin;
  String? _selectedMeasurementWarehouseNo;
  String? _warehouseMeasurement;

  bool _isLoading = false;
  bool _isLoadingMeasurement = false;
  String? _errorMessage;
  bool _initialLoad = true;

  // Store zone and bin selections for each warehouse AND warehouse number combination
  final Map<String, Map<String, LocationData>> _warehouseLocationData = {};

  List<Map<String, String>> _warehouses = [];
  List<String> _warehouseNumbers = [];
  List<String> _zones = [];
  List<String> _bins = [];

  // Store status for each item
  Map<String, bool> _warehouseNumberStatus =
      {}; // true = active, false = inactive
  Map<String, bool> _zoneStatus = {}; // true = active, false = inactive
  Map<String, bool> _binStatus = {}; // true = active, false = inactive

  // Measurement controller and focus node
  TextEditingController _measurementController = TextEditingController();
  FocusNode _measurementFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Get warehouses from API
    _loadWarehouses();
  }

  @override
  void dispose() {
    _measurementController.dispose();
    _measurementFocusNode.dispose();
    super.dispose();
  }

  // 1. Get available warehouses from API
  Future<void> _loadWarehouses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      // Get all warehouses from Get_WHR_Code API
      final response = await http.get(
        Uri.parse('$ipAddress/Get_WHR_Code/'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // API RESPONSE: Array of warehouses
        if (data is List) {
          // Convert the array to warehouse objects
          _warehouses = data.map<Map<String, String>>((warehouse) {
            return {
              'name': warehouse['Physical_WHR'] ?? 'Unknown Warehouse',
              'id': warehouse['WHR_Code'] ?? 'UNKNOWN'
            };
          }).toList();

          // Sort warehouses alphabetically by name
          _warehouses.sort((a, b) => a['name']!.compareTo(b['name']!));
        } else {
          _showError('Invalid warehouse data format');
        }
      } else {
        _showError(
            'Failed to load warehouse information (Status: ${response.statusCode})');
      }
    } catch (e) {
      _showError('Error loading warehouses: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
        _initialLoad = false;
      });
    }
  }

  // 2. Get warehouse numbers with status - FIXED for "-Deactive"
  Future<void> _loadWarehouseNumbers(String warehouseId) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/Get_WHR_ID_Status/$warehouseId/'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // API RESPONSE: {"WHR_Code": "DMM", "WHR_IDs": ["W1-Active", "W2-Active", "W3-Deactive"]}
        if (data is Map && data.containsKey('WHR_IDs')) {
          final whrIds = List<String>.from(data['WHR_IDs']);

          // Clear previous data
          _warehouseNumbers.clear();
          _warehouseNumberStatus.clear();

          for (var item in whrIds) {
            if (item.endsWith('-Active')) {
              final whNo = item.replaceAll('-Active', '');
              _warehouseNumbers.add(whNo);
              _warehouseNumberStatus[whNo] = true; // Active
            } else if (item.endsWith('-Deactive') ||
                item.endsWith('-Deactivate')) {
              // Handle both "Deactive" and "Deactivate"
              final whNo = item
                  .replaceAll('-Deactive', '')
                  .replaceAll('-Deactivate', '');
              _warehouseNumbers.add(whNo);
              _warehouseNumberStatus[whNo] = false; // Inactive
            } else {
              // If no status suffix, assume active
              _warehouseNumbers.add(item);
              _warehouseNumberStatus[item] = true; // Active
            }
          }

          // Sort warehouse numbers numerically
          _warehouseNumbers.sort((a, b) {
            int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            return numA.compareTo(numB);
          });

          if (_warehouseNumbers.isEmpty) {
            _showError('No warehouse numbers found for $warehouseId');
          }
        }
      }
    } catch (e) {
      _showError('Failed to load warehouse numbers: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 3. Get zones with status - Updated for both "-Deactive" and "-Deactivate"
  Future<void> _loadZones(String warehouseId, String warehouseNo) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse('$ipAddress/Zone_Id/$warehouseId/$warehouseNo/'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data is Map && data.containsKey('Zone_IDs')) {
          final zoneIds = List<String>.from(data['Zone_IDs']);

          // Clear previous data
          _zones.clear();
          _zoneStatus.clear();

          for (var item in zoneIds) {
            if (item.endsWith('-Active')) {
              final zone = item.replaceAll('-Active', '');
              _zones.add(zone);
              _zoneStatus[zone] = true; // Active
            } else if (item.endsWith('-Deactive') ||
                item.endsWith('-Deactivate')) {
              final zone = item
                  .replaceAll('-Deactive', '')
                  .replaceAll('-Deactivate', '');
              _zones.add(zone);
              _zoneStatus[zone] = false; // Inactive
            } else {
              _zones.add(item);
              _zoneStatus[item] = true; // Active
            }
          }

          // Sort zones numerically
          _zones.sort((a, b) {
            int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            return numA.compareTo(numB);
          });

          if (_zones.isEmpty) {
            _showError('No zones found for $warehouseId-$warehouseNo');
          }
        }
      }
    } catch (e) {
      _showError('Failed to load zones: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 4. Get bins with status - Updated for both "-Deactive" and "-Deactivate"
  Future<void> _loadBins(
      String warehouseId, String warehouseNo, String zone) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse(
            '$ipAddress/Get_Bin_ID_Status/$warehouseId/$warehouseNo/$zone/'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data is Map && data.containsKey('Bin_IDs')) {
          final binIds = List<String>.from(data['Bin_IDs']);

          // Clear previous data
          _bins.clear();
          _binStatus.clear();

          for (var item in binIds) {
            if (item.endsWith('-Active')) {
              final bin = item.replaceAll('-Active', '');
              _bins.add(bin);
              _binStatus[bin] = true; // Active
            } else if (item.endsWith('-Deactive') ||
                item.endsWith('-Deactivate')) {
              final bin = item
                  .replaceAll('-Deactive', '')
                  .replaceAll('-Deactivate', '');
              _bins.add(bin);
              _binStatus[bin] = false; // Inactive
            } else {
              _bins.add(item);
              _binStatus[item] = true; // Active
            }
          }

          // Sort bins numerically
          _bins.sort((a, b) {
            int numA = int.tryParse(a.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            int numB = int.tryParse(b.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
            return numA.compareTo(numB);
          });

          if (_bins.isEmpty) {
            _showError('No bins found for $warehouseId-$warehouseNo-$zone');
          }
        }
      }
    } catch (e) {
      _showError('Failed to load bins: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 5. POST Methods for adding new items - FIXED
  Future<bool> _postWarehouse(String warehouseName, String warehouseId) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      print('Calling Post API: Post_WHR/$warehouseName/$warehouseId/');

      final response = await http.post(
        Uri.parse('$ipAddress/Post_WHR/$warehouseName/$warehouseId/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'warehouse_name': warehouseName,
          'warehouse_id': warehouseId,
          'created_by': saveloginname,
          'created_at': DateTime.now().toIso8601String(),
        }),
      );

      print('Response Status: ${response.statusCode}');
      // print('Response Body: ${response.body}');

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Error posting warehouse: $e');
      return false;
    }
  }

  Future<bool> _postWarehouseZone(
      String warehouseName, String warehouseId, String warehouseNo) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      print(
          'Calling Post API: Post_WHR_Zone/$warehouseName/$warehouseId/$warehouseNo/');

      final response = await http.post(
        Uri.parse(
            '$ipAddress/Post_WHR_Zone/$warehouseName/$warehouseId/$warehouseNo/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'warehouse_name': warehouseName,
          'warehouse_id': warehouseId,
          'warehouse_no': warehouseNo,
          'created_by': saveloginname,
          'created_at': DateTime.now().toIso8601String(),
        }),
      );

      print('Response Status: ${response.statusCode}');
      // print('Response Body: ${response.body}');

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Error posting warehouse zone: $e');
      return false;
    }
  }

  Future<bool> _postWarehouseBin(String warehouseName, String warehouseId,
      String warehouseNo, String zone, String bin) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      print(
          'Calling Post API: Post_WHR_Bin/$warehouseName/$warehouseId/$warehouseNo/$zone/');

      final response = await http.post(
        Uri.parse(
            '$ipAddress/Post_WHR_Bin/$warehouseName/$warehouseId/$warehouseNo/$zone/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'warehouse_name': warehouseName,
          'warehouse_id': warehouseId,
          'warehouse_no': warehouseNo,
          'zone': zone,
          'bin': bin,
          'created_by': saveloginname,
          'created_at': DateTime.now().toIso8601String(),
        }),
      );

      print('Response Status: ${response.statusCode}');
      // print('Response Body: ${response.body}');

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Error posting warehouse bin: $e');
      return false;
    }
  }

  // 6. Update status (activate/deactivate) using your APIs - FIXED to use POST
  // For Warehouse Number
  Future<bool> _updateWarehouseNumberStatus(
      String warehouseId, String warehouseNo, bool activate) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      // Get the warehouse name from the _warehouses list
      final warehouse = _warehouses.firstWhere(
        (w) => w['id'] == warehouseId,
        orElse: () => {'name': '', 'id': ''},
      );
      final warehouseName = warehouse['name'] ?? warehouseId;
      final status = activate ? 'Active' : 'Deactivate';

      print(
          'Calling Update API (POST): Update_Deactivate_WHR/$warehouseName/$warehouseId/$warehouseNo/$status/');

      // CHANGED: Using http.post instead of http.put
      final response = await http.post(
        Uri.parse(
            '$ipAddress/Update_Deactivate_WHR/$warehouseName/$warehouseId/$warehouseNo/$status/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'warehouse_name': warehouseName,
          'warehouse_id': warehouseId,
          'warehouse_no': warehouseNo,
          'status': status,
          'updated_by': saveloginname,
          'updated_at': DateTime.now().toIso8601String(),
        }),
      );

      print('Response Status: ${response.statusCode}');
      // print('Response Body: ${response.body}');

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Error updating warehouse number status: $e');
      return false;
    }
  }

  // For Zone
  Future<bool> _updateZoneStatus(String warehouseId, String warehouseNo,
      String zone, bool activate) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      // Get the warehouse name from the _warehouses list
      final warehouse = _warehouses.firstWhere(
        (w) => w['id'] == warehouseId,
        orElse: () => {'name': '', 'id': ''},
      );
      final warehouseName = warehouse['name'] ?? warehouseId;
      final status = activate ? 'Active' : 'Deactivate';

      print(
          'Calling Update API (POST): Update_Deactivate_Zone/$warehouseName/$warehouseId/$warehouseNo/$zone/$status/');

      // CHANGED: Using http.post instead of http.put
      final response = await http.post(
        Uri.parse(
            '$ipAddress/Update_Deactivate_Zone/$warehouseName/$warehouseId/$warehouseNo/$zone/$status/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'warehouse_name': warehouseName,
          'warehouse_id': warehouseId,
          'warehouse_no': warehouseNo,
          'zone': zone,
          'status': status,
          'updated_by': saveloginname,
          'updated_at': DateTime.now().toIso8601String(),
        }),
      );

      print('Response Status: ${response.statusCode}');
      // print('Response Body: ${response.body}');

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Error updating zone status: $e');
      return false;
    }
  }

  // For Bin
  Future<bool> _updateBinStatus(String warehouseId, String warehouseNo,
      String zone, String bin, bool activate) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      // Get the warehouse name from the _warehouses list
      final warehouse = _warehouses.firstWhere(
        (w) => w['id'] == warehouseId,
        orElse: () => {'name': '', 'id': ''},
      );
      final warehouseName = warehouse['name'] ?? warehouseId;
      final status = activate ? 'Active' : 'Deactivate';

      print(
          'Calling Update API (POST): Update_Deactivate_Bin/$warehouseName/$warehouseId/$warehouseNo/$zone/$bin/$status/');

      // CHANGED: Using http.post instead of http.put
      final response = await http.post(
        Uri.parse(
            '$ipAddress/Update_Deactivate_Bin/$warehouseName/$warehouseId/$warehouseNo/$zone/$bin/$status/'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'warehouse_name': warehouseName,
          'warehouse_id': warehouseId,
          'warehouse_no': warehouseNo,
          'zone': zone,
          'bin': bin,
          'status': status,
          'updated_by': saveloginname,
          'updated_at': DateTime.now().toIso8601String(),
        }),
      );

      print('Response Status: ${response.statusCode}');
      // print('Response Body: ${response.body}');

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      print('Error updating bin status: $e');
      return false;
    }
  }

  // Helper method to determine next available number
  String _getNextNumber(List<String> existingItems, String prefix) {
    if (existingItems.isEmpty) return '${prefix}1';

    // Extract all numbers from existing items
    final numbers = existingItems.map((item) {
      return int.tryParse(item.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    }).toList();

    // Find the maximum number
    final maxNumber = numbers.reduce((a, b) => a > b ? a : b);

    return '$prefix${maxNumber + 1}';
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Method to toggle item status (activate/deactivate)
  Future<void> _toggleItemStatus({
    required String type, // 'warehouseNo', 'zone', or 'bin'
    required String item,
    required bool currentStatus,
  }) async {
    setState(() {
      _isLoading = true;
    });

    try {
      bool success = false;

      if (type == 'warehouseNo') {
        // Warehouse Number
        if (_selectedWarehouseId != null) {
          final activate = !currentStatus;
          success = await _updateWarehouseNumberStatus(
              _selectedWarehouseId!, item, activate);

          if (success) {
            await _loadWarehouseNumbers(_selectedWarehouseId!);
          }
        }
      } else if (type == 'zone') {
        // Zone
        if (_selectedWarehouseId != null && _selectedWarehouseNo != null) {
          final activate = !currentStatus;
          success = await _updateZoneStatus(
              _selectedWarehouseId!, _selectedWarehouseNo!, item, activate);

          if (success) {
            await _loadZones(_selectedWarehouseId!, _selectedWarehouseNo!);
          }
        }
      } else if (type == 'bin') {
        // Bin
        if (_selectedWarehouseId != null &&
            _selectedWarehouseNo != null &&
            _selectedZone != null) {
          final activate = !currentStatus;
          success = await _updateBinStatus(_selectedWarehouseId!,
              _selectedWarehouseNo!, _selectedZone!, item, activate);

          if (success) {
            await _loadBins(
                _selectedWarehouseId!, _selectedWarehouseNo!, _selectedZone!);
          }
        }
      }

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$item ${!currentStatus ? 'activated' : 'deactivated'} successfully',
            ),
            backgroundColor: !currentStatus ? Colors.green : Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );

        // Clear selection if deactivating a selected item
        if (currentStatus) {
          // Was active, now deactivated
          if (type == 'warehouseNo' && _selectedWarehouseNo == item) {
            setState(() {
              _selectedWarehouseNo = null;
              _selectedZone = null;
              _selectedBin = null;
              _selectedMeasurementWarehouseNo = null;
              _warehouseMeasurement = null;
              _measurementController.text = '';
              _zones = [];
              _bins = [];
            });
          } else if (type == 'zone' && _selectedZone == item) {
            setState(() {
              _selectedZone = null;
              _selectedBin = null;
              _bins = [];
            });
          } else if (type == 'bin' && _selectedBin == item) {
            setState(() {
              _selectedBin = null;
            });
          }
        }
      } else {
        _showError('Failed to update status for $item');
      }
    } catch (e) {
      _showError('Error updating status: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Background pattern
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.blue[50]!.withOpacity(0.1),
                  Colors.green[50]!.withOpacity(0.1),
                ],
              ),
            ),
          ),

          // Main Layout
          Column(
            children: [
              // Custom Header
              if (!Responsive.isMobile(context))
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        spreadRadius: 1,
                        blurRadius: 3,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        vertical: 12.0, horizontal: 24.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.warehouse_rounded,
                                size: 28,
                                color: Colors.blue[700],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              widget.topbarname,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[900],
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.grey[300]!),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: Colors.white,
                                    child: Image.asset(
                                      "assets/images/user.png",
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) {
                                        return Icon(Icons.person,
                                            size: 20, color: Colors.blue[700]);
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        saveloginname ?? 'Loading...',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      Text(
                                        saveloginrole ?? 'Loading...',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

              // Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Warehouse Selection
                      _buildWarehouseSection(),

                      const SizedBox(height: 16),

                      // Progress & Selection
                      Expanded(
                        child: _buildSelectionSection(),
                      ),

                      // Error Message
                      if (_errorMessage != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: Colors.red[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red[200]!),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: Colors.red[700],
                              fontSize: 12,
                            ),
                          ),
                        ),

                      // Save Button
                      if (_selectedWarehouse != null &&
                          _selectedWarehouseNo != null &&
                          _selectedZone != null &&
                          _selectedBin != null)
                        _buildSaveSection(),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Loading Overlay
          if (_isLoading || _initialLoad)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Loading...',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWarehouseSection() {
    if (_warehouses.isEmpty) {
      if (_initialLoad) {
        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey[200]!, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Colors.blue[700]!),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Loading warehouses...',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey[200]!, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warehouse_outlined,
                  size: 48,
                  color: Colors.grey[400],
                ),
                SizedBox(height: 8),
                Text(
                  'No warehouses available',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warehouse_outlined,
                  size: 20,
                  color: Colors.blue[700],
                ),
                SizedBox(width: 8),
                Text(
                  'Select Warehouse',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                Spacer(),
                if (_selectedWarehouseId != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[700]!, width: 1),
                    ),
                    child: Text(
                      _selectedWarehouseId!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[700],
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _warehouses
                  .map((warehouse) => _buildWarehouseChip(
                        name: warehouse['name']!,
                        id: warehouse['id']!,
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWarehouseChip({required String name, required String id}) {
    final isSelected = _selectedWarehouse == name;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedWarehouse = name;
          _selectedWarehouseId = id;
          _selectedWarehouseNo = null;
          _selectedZone = null;
          _selectedBin = null;
          _selectedMeasurementWarehouseNo = null;
          _warehouseMeasurement = null;
          _measurementController.text = '';
          _warehouseNumbers = [];
          _zones = [];
          _bins = [];
        });
        // Fetch warehouse numbers for selected warehouse
        _loadWarehouseNumbers(id);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.blue[700]! : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.warehouse,
              size: 16,
              color: isSelected ? Colors.blue : Colors.grey[600],
            ),
            SizedBox(width: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.blue : Colors.black87,
                  ),
                ),
                SizedBox(width: 2),
                Text(
                  '($id)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? Colors.blue : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Progress Indicator
            _buildCompactProgress(),

            SizedBox(height: 20),

            // Selection Grid
            Expanded(
              child: _buildCompactSelectionGrid(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactProgress() {
    final steps = [
      {'label': 'Warehouse', 'completed': _selectedWarehouse != null},
      {'label': 'W-No', 'completed': _selectedWarehouseNo != null},
      {'label': 'Zone', 'completed': _selectedZone != null},
      {'label': 'Bin', 'completed': _selectedBin != null},
    ];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: steps.asMap().entries.map((entry) {
            final index = entry.key;
            final step = entry.value;
            final isCompleted = step['completed'] as bool;
            final isCurrent = index == 0
                ? _selectedWarehouse != null
                : index == 1
                    ? _selectedWarehouseNo != null
                    : index == 2
                        ? _selectedZone != null
                        : _selectedBin != null;

            return Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 25,
                      height: 25,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            isCompleted ? Colors.green[100] : Colors.grey[100],
                        border: Border.all(
                          color: isCompleted
                              ? Colors.green[500]!
                              : isCurrent
                                  ? Colors.blue[500]!
                                  : Colors.grey[300]!,
                          width: 2,
                        ),
                      ),
                    ),
                    if (isCompleted)
                      Icon(
                        Icons.check,
                        size: 12,
                        color: Colors.green[700],
                      )
                    else
                      Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color:
                              isCurrent ? Colors.blue[700] : Colors.grey[500],
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 4),
                Text(
                  step['label'] as String,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: isCompleted
                        ? Colors.green[700]
                        : isCurrent
                            ? Colors.blue[700]
                            : Colors.grey[500],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
        SizedBox(height: 8),
        Container(
          height: 2,
          margin: EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.blue[700]!,
                Colors.green[700]!,
              ],
            ),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactSelectionGrid() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Warehouse Numbers
        Expanded(
          child: _buildSelectionColumn(
            title: 'Warehouse Numbers',
            icon: Icons.numbers,
            count: _warehouseNumbers.length,
            isActive: _selectedWarehouse != null,
            items: _warehouseNumbers,
            selectedItem: _selectedWarehouseNo,
            onItemSelected: (item) {
              _handleWarehouseNumberSelection(item);
            },
            onAddNew: () => _addWarehouseNo(),
            getItemStatus: (item) => _warehouseNumberStatus[item] ?? true,
            context: context,
            type: 'warehouseNo',
          ),
        ),

        Container(
          width: 1,
          height: double.infinity,
          margin: EdgeInsets.symmetric(horizontal: 8),
          color: Colors.grey[200],
        ),

        // Zones
        Expanded(
          child: _buildSelectionColumn(
            title: 'Zones',
            icon: Icons.grid_view,
            count: _zones.length,
            isActive: _selectedWarehouseNo != null,
            items: _zones,
            selectedItem: _selectedZone,
            onItemSelected: (item) {
              _handleZoneSelection(item);
            },
            onAddNew: () => _addZone(),
            getItemStatus: (item) => _zoneStatus[item] ?? true,
            context: context,
            type: 'zone',
          ),
        ),

        Container(
          width: 1,
          height: double.infinity,
          margin: EdgeInsets.symmetric(horizontal: 8),
          color: Colors.grey[200],
        ),

        // Bins
        Expanded(
          child: _buildSelectionColumn(
            title: 'Bins',
            icon: Icons.inventory_2_outlined,
            count: _bins.length,
            isActive: _selectedZone != null,
            items: _bins,
            selectedItem: _selectedBin,
            onItemSelected: (item) {
              _handleBinSelection(item);
            },
            onAddNew: () => _addBin(),
            getItemStatus: (item) => _binStatus[item] ?? true,
            context: context,
            type: 'bin',
          ),
        ),
      ],
    );
  }

  void _handleZoneSelection(String zone) {
    final isActive = _zoneStatus[zone] ?? true;

    if (!isActive) {
      _showError('Zone $zone is inactive and cannot be selected');
      return;
    }

    setState(() {
      _selectedZone = zone;
      _selectedBin = null;
      _bins = [];
    });

    // Save zone selection
    if (_selectedWarehouseId != null && _selectedWarehouseNo != null) {
      _saveLocationData(zone: zone);
    }

    // Load bins for selected zone
    if (_selectedWarehouseId != null && _selectedWarehouseNo != null) {
      _loadBins(_selectedWarehouseId!, _selectedWarehouseNo!, zone);
    }
  }

  void _handleBinSelection(String bin) {
    final isActive = _binStatus[bin] ?? true;

    if (!isActive) {
      _showError('Bin $bin is inactive and cannot be selected');
      return;
    }

    setState(() {
      _selectedBin = bin;

      // Save bin selection
      if (_selectedWarehouseId != null &&
          _selectedWarehouseNo != null &&
          _selectedZone != null) {
        _saveLocationData(bin: bin);
      }
    });
  }

  Widget _buildSelectionColumn({
    required String title,
    required IconData icon,
    required int count,
    required bool isActive,
    required List<String> items,
    required String? selectedItem,
    required Function(String) onItemSelected,
    required VoidCallback onAddNew,
    required bool Function(String) getItemStatus,
    required BuildContext context,
    required String type,
  }) {
    // Check if this is the warehouse numbers column
    final isWarehouseNumbersColumn = title == 'Warehouse Numbers';
    final showMeasurementSection = isWarehouseNumbersColumn &&
        _selectedMeasurementWarehouseNo != null &&
        _selectedWarehouseId != null;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isActive ? Colors.blue[50] : Colors.grey[50],
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(
                bottom: BorderSide(color: Colors.grey[200]!, width: 1),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: isActive ? Colors.blue[700] : Colors.grey[500],
                ),
                SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isActive ? Colors.black87 : Colors.grey[500],
                      ),
                    ),
                    Text(
                      '$count items',
                      style: TextStyle(
                        fontSize: 10,
                        color: isActive ? Colors.grey[600] : Colors.grey[400],
                      ),
                    ),
                  ],
                ),
                Spacer(),
                if (isActive)
                  IconButton(
                    icon: Container(
                      padding: EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.blue[700],
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        Icons.add,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                    onPressed: onAddNew,
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                    tooltip: 'Add new ${title.toLowerCase()}',
                  ),
              ],
            ),
          ),

          // Measurement Section (only for warehouse numbers column when a number is selected)
          if (showMeasurementSection) _buildMeasurementSection(),

          // Items Container
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
              ),
              child: items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.list,
                            size: 40,
                            color: Colors.grey[300],
                          ),
                          SizedBox(height: 8),
                          Text(
                            'No ${title.toLowerCase()}s',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: EdgeInsets.all(8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: items.map((item) {
                          final isItemActive = getItemStatus(item);
                          return _buildItemCard(
                            label: item,
                            isSelected: selectedItem == item,
                            isActive: isItemActive,
                            onSelected: () => onItemSelected(item),
                            type: type,
                            item: item,
                          );
                        }).toList(),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard({
    required String label,
    required bool isSelected,
    required bool isActive,
    required VoidCallback onSelected,
    required String type,
    required String item,
  }) {
    return GestureDetector(
        onTap: () {
          onSelected();

          // If this is a warehouse number and it's selected, load its measurement
          if (type == 'warehouseNo' && isSelected && isActive) {
            if (_selectedWarehouseId != null) {
              final warehouse = _warehouses.firstWhere(
                (w) => w['id'] == _selectedWarehouseId,
                orElse: () => {'name': '', 'id': ''},
              );
              final warehouseName = warehouse['name'] ?? _selectedWarehouseId!;

              setState(() {
                _selectedMeasurementWarehouseNo = item;
              });

              _loadWarehouseMeasurement(warehouseName, item);
            }
          }
        },
        child: Container(
          width: 60,
          height: 50,
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: isActive
                        ? [Colors.blue[500]!, Colors.blue[700]!]
                        : [Colors.purple[500]!, Colors.purple[700]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: isActive
                        ? [Colors.green[50]!, Colors.green[100]!]
                        : [Colors.grey[50]!, Colors.grey[100]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? (isActive ? Colors.blue[700]! : Colors.purple[700]!)
                  : (isActive ? Colors.green[300]! : Colors.grey[400]!)
                      .withOpacity(0.8),
              width: isSelected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: (isSelected
                        ? (isActive ? Colors.blue[200]! : Colors.purple[200]!)
                        : (isActive ? Colors.green[100]! : Colors.grey[200]!))
                    .withOpacity(0.5),
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Shine effect for selected items
              if (isSelected && isActive)
                Positioned(
                  top: -10,
                  left: -10,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.3),
                    ),
                  ),
                ),

              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isSelected ? Icons.check_circle : Icons.circle,
                    size: 16,
                    color: isSelected
                        ? (isActive ? Colors.white : Colors.white)
                        : (isActive ? Colors.green[700] : Colors.grey[600]),
                  ),
                  SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : (isActive ? Colors.green[800] : Colors.grey[700]),
                    ),
                  ),
                ],
              ),

              // Status toggle button
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () {
                    _toggleItemStatus(
                      type: type,
                      item: item,
                      currentStatus: isActive,
                    );
                  },
                  child: Container(
                    padding: EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 2,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Icon(
                      isActive
                          ? Icons.power_settings_new
                          : Icons.power_settings_new,
                      size: 10,
                      color: isActive ? Colors.red[700] : Colors.green[700],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ));
  }

  void _saveLocationData({String? zone, String? bin}) {
    if (_selectedWarehouseId == null || _selectedWarehouseNo != null) return;

    setState(() {
      if (!_warehouseLocationData.containsKey(_selectedWarehouseId!)) {
        _warehouseLocationData[_selectedWarehouseId!] = {};
      }

      final existingData = _warehouseLocationData[_selectedWarehouseId!]![
              _selectedWarehouseNo!] ??
          LocationData();

      _warehouseLocationData[_selectedWarehouseId!]![_selectedWarehouseNo!] =
          LocationData(
        zone: zone ?? existingData.zone ?? _selectedZone,
        bin: bin ?? existingData.bin ?? _selectedBin,
      );
    });
  }

  Future<void> _addWarehouseNo() async {
    if (_selectedWarehouseId == null) {
      _showError('Please select a warehouse first');
      return;
    }

    // Dynamically determine next warehouse number
    String nextNumber = _getNextNumber(_warehouseNumbers, 'W');

    // Get the actual warehouse name
    final warehouse = _warehouses.firstWhere(
      (w) => w['id'] == _selectedWarehouseId,
      orElse: () => {'name': '', 'id': ''},
    );
    final warehouseName = warehouse['name'] ?? _selectedWarehouseId!;

    setState(() {
      _isLoading = true;
    });

    try {
      // FIRST: Check if warehouse exists, if not create it
      bool warehouseExists = await _checkWarehouseExists(_selectedWarehouseId!);

      if (!warehouseExists) {
        print('Warehouse does not exist, creating it first...');
        bool warehouseCreated =
            await _postWarehouse(warehouseName, _selectedWarehouseId!);

        if (!warehouseCreated) {
          _showError('Failed to create warehouse. Please try again.');
          return;
        }
      }

      // SECOND: Now add the warehouse number (W-No)
      print('Calling Post API: Post_WHR/$warehouseName/$_selectedWarehouseId/');

      final success =
          await _postWarehouse(warehouseName, _selectedWarehouseId!);

      if (success) {
        // After adding, reload the warehouse numbers
        await _loadWarehouseNumbers(_selectedWarehouseId!);

        setState(() {
          _selectedWarehouseNo = nextNumber;
          _selectedZone = null;
          _selectedBin = null;
          _selectedMeasurementWarehouseNo = nextNumber;
          _warehouseMeasurement = null;
          _measurementController.text = '';
          _zones = [];
          _bins = [];
        });

        // Load zones for the newly added warehouse number
        if (_selectedWarehouseId != null) {
          await _loadZones(_selectedWarehouseId!, nextNumber);
        }

        // Load measurement for newly added warehouse number
        await _loadWarehouseMeasurement(warehouseName, nextNumber);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$nextNumber added successfully'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        _showError('Failed to add warehouse number');
      }
    } catch (e) {
      _showError('Error adding warehouse number: ${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Check if warehouse exists in the database
  Future<bool> _checkWarehouseExists(String warehouseId) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();

      // You might need to create an API endpoint to check warehouse existence
      // Or check in the _warehouses list which was loaded from Get_WHR_Code
      final warehouse = _warehouses.firstWhere(
        (w) => w['id'] == warehouseId,
        orElse: () => {'name': '', 'id': ''},
      );

      // If warehouse has a name in our list, it should exist
      return warehouse['name']?.isNotEmpty ?? false;
    } catch (e) {
      print('Error checking warehouse existence: $e');
      return false;
    }
  }

  Future<void> _addZone() async {
    if (_selectedWarehouseId == null || _selectedWarehouseNo == null) {
      _showError('Please select warehouse and warehouse number first');
      return;
    }

    // Dynamically determine next zone
    String nextZone = _getNextNumber(_zones, 'Z');

    // Get the actual warehouse name
    final warehouse = _warehouses.firstWhere(
      (w) => w['id'] == _selectedWarehouseId,
      orElse: () => {'name': '', 'id': ''},
    );
    final warehouseName = warehouse['name'] ?? _selectedWarehouseId!;

    // Post new zone to API
    final success = await _postWarehouseZone(
      warehouseName,
      _selectedWarehouseId!,
      _selectedWarehouseNo!,
    );

    if (success) {
      // After adding, reload the zones
      await _loadZones(_selectedWarehouseId!, _selectedWarehouseNo!);

      setState(() {
        _selectedZone = nextZone;
        _selectedBin = null;
        _bins = [];
      });

      // Load bins for the newly added zone
      if (_selectedWarehouseId != null && _selectedWarehouseNo != null) {
        await _loadBins(_selectedWarehouseId!, _selectedWarehouseNo!, nextZone);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$nextZone added successfully'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      _showError('Failed to add zone');
    }
  }

  Future<void> _addBin() async {
    if (_selectedWarehouseId == null ||
        _selectedWarehouseNo == null ||
        _selectedZone == null) {
      _showError('Please select warehouse, warehouse number, and zone first');
      return;
    }

    // Dynamically determine next bin
    String nextBin = _getNextNumber(_bins, 'B');

    // Get the actual warehouse name
    final warehouse = _warehouses.firstWhere(
      (w) => w['id'] == _selectedWarehouseId,
      orElse: () => {'name': '', 'id': ''},
    );
    final warehouseName = warehouse['name'] ?? _selectedWarehouseId!;

    // Post new bin to API
    final success = await _postWarehouseBin(warehouseName,
        _selectedWarehouseId!, _selectedWarehouseNo!, _selectedZone!, nextBin);

    if (success) {
      // After adding, reload the bins
      await _loadBins(
          _selectedWarehouseId!, _selectedWarehouseNo!, _selectedZone!);

      setState(() {
        _selectedBin = nextBin;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$nextBin added successfully'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      _showError('Failed to add bin');
    }
  }

  Widget _buildSaveSection() {
    final location =
        '$_selectedWarehouseId.$_selectedWarehouseNo.$_selectedZone.$_selectedBin';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green[50]!, Colors.green[100]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.green[200]!.withOpacity(0.3),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on,
                color: Colors.green[700],
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Complete Location',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green[500]!, Colors.green[700]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  location,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

// Replace the _loadWarehouseMeasurement method with this corrected version
  Future<void> _loadWarehouseMeasurement(
      String warehouseName, String warehouseNo) async {
    setState(() {
      _isLoadingMeasurement = true;
    });

    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final encodedWarehouseName = Uri.encodeComponent(warehouseName);

      print(
          'Fetching measurement from: $ipAddress/Get_WHR_Measurement/$encodedWarehouseName/$warehouseNo/');

      final response = await http.get(
        Uri.parse(
            '$ipAddress/Get_WHR_Measurement/$encodedWarehouseName/$warehouseNo/'),
        headers: {'Content-Type': 'application/json'},
      );

      print('Measurement API Response Status: ${response.statusCode}');
      // print('Measurement API Response Body: ${response.body}');

      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);

        // Check different possible response formats
        if (data is Map<String, dynamic>) {
          // Try to get WHR_Measurement from the response
          String? measurementValue;

          // Check for WHR_Measurement key (this is your actual response format)
          if (data.containsKey('WHR_Measurement')) {
            final whrMeasurement = data['WHR_Measurement'];
            if (whrMeasurement != null) {
              measurementValue = whrMeasurement.toString();
            }
          }
          // Also check other possible key names (for backward compatibility)
          else if (data.containsKey('warehouse_measurement')) {
            measurementValue = data['warehouse_measurement']?.toString();
          } else if (data.containsKey('measurement')) {
            measurementValue = data['measurement']?.toString();
          } else if (data.containsKey('Measurement')) {
            measurementValue = data['Measurement']?.toString();
          } else if (data.containsKey('size')) {
            measurementValue = data['size']?.toString();
          } else if (data.containsKey('value')) {
            measurementValue = data['value']?.toString();
          }

          // If we found a measurement value, update the UI
          if (measurementValue != null && measurementValue.isNotEmpty) {
            print('Found measurement: $measurementValue');
            setState(() {
              _warehouseMeasurement = measurementValue;
              _measurementController.text = measurementValue!;
            });
          } else {
            // No measurement found in response
            print('No measurement value found in response');
            setState(() {
              _warehouseMeasurement = null;
              _measurementController.text = '';
            });
          }
        } else if (data is String && data.isNotEmpty) {
          // Sometimes API returns plain string
          print('Found measurement (string): $data');
          setState(() {
            _warehouseMeasurement = data;
            _measurementController.text = data;
          });
        } else if (data is List && data.isNotEmpty) {
          // Sometimes API returns array
          final firstItem = data.first;
          if (firstItem is Map<String, dynamic>) {
            String? measurementValue;

            // Check for WHR_Measurement in array item
            if (firstItem.containsKey('WHR_Measurement')) {
              measurementValue = firstItem['WHR_Measurement']?.toString();
            } else if (firstItem.containsKey('measurement')) {
              measurementValue = firstItem['measurement']?.toString();
            }

            if (measurementValue != null && measurementValue.isNotEmpty) {
              print('Found measurement in array: $measurementValue');
              setState(() {
                _warehouseMeasurement = measurementValue;
                _measurementController.text = measurementValue!;
              });
            } else {
              setState(() {
                _warehouseMeasurement = null;
                _measurementController.text = '';
              });
            }
          } else {
            print(
                'Found measurement (array first item): ${firstItem.toString()}');
            setState(() {
              _warehouseMeasurement = firstItem.toString();
              _measurementController.text = firstItem.toString();
            });
          }
        } else {
          // If no measurement exists, show empty
          print('No measurement data found in response');
          setState(() {
            _warehouseMeasurement = null;
            _measurementController.text = '';
          });
        }
      } else if (response.statusCode == 404) {
        // No measurement found for this warehouse number
        print('No measurement found for $warehouseName - $warehouseNo (404)');
        setState(() {
          _warehouseMeasurement = null;
          _measurementController.text = '';
        });
      } else {
        // If API error, show empty
        print('Measurement API error: ${response.statusCode}');
        setState(() {
          _warehouseMeasurement = null;
          _measurementController.text = '';
        });
      }
    } catch (e) {
      print('Error loading measurement: $e');
      setState(() {
        _warehouseMeasurement = null;
        _measurementController.text = '';
      });
    } finally {
      setState(() {
        _isLoadingMeasurement = false;
      });
    }
  }

// Helper method to extract all values from dynamic data
  List<String> _extractAllValuesFromDynamic(dynamic data) {
    final values = <String>[];

    void extract(dynamic value) {
      if (value is Map<String, dynamic>) {
        value.values.forEach(extract);
      } else if (value is Map) {
        // Handle non-typed Map
        (value as Map).values.forEach(extract);
      } else if (value is List) {
        value.forEach(extract);
      } else if (value != null && value.toString().trim().isNotEmpty) {
        // Check if value looks like a measurement (contains numbers)
        final strValue = value.toString();
        if (RegExp(r'\d').hasMatch(strValue)) {
          values.add(strValue);
        }
      }
    }

    if (data is Map<String, dynamic> || data is Map) {
      extract(data);
    } else if (data is List) {
      data.forEach(extract);
    }

    return values;
  }

  Future<bool> _saveWarehouseMeasurement(
      String warehouseName, String warehouseId, String warehouseNo) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final encodedWarehouseName = Uri.encodeComponent(warehouseName);
      final measurement = _measurementController.text.trim();

      if (measurement.isEmpty) {
        _showError('Please enter a valid measurement');
        return false;
      }

      // Validate measurement format (should be numeric)
      if (!RegExp(r'^\d+$').hasMatch(measurement)) {
        _showError(
            'Please enter a valid measurement (numbers only, e.g., 600)');
        return false;
      }

      print(
          'Calling Update API: Update_LOC_Measurement/$encodedWarehouseName/$warehouseNo/$measurement/');

      final response = await http.get(
        Uri.parse(
            '$ipAddress/Update_LOC_Measurement/$encodedWarehouseName/$warehouseNo/$measurement/'),
        headers: {'Content-Type': 'application/json'},
      );

      print('Update Measurement Response Status: ${response.statusCode}');
      // print('Update Measurement Response Body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        // Parse response to check if update was successful
        try {
          final responseData = json.decode(response.body);
          if (responseData is Map<String, dynamic>) {
            if (responseData.containsKey('status') &&
                responseData['status'] == 'success') {
              return true;
            } else if (responseData.containsKey('message')) {
              _showError('Failed to save: ${responseData['message']}');
              return false;
            }
          }
          return true;
        } catch (e) {
          // If we can't parse the response but got 200, assume success
          return true;
        }
      } else {
        // Try to parse error message from response
        try {
          final errorData = json.decode(response.body);
          if (errorData is Map<String, dynamic>) {
            if (errorData.containsKey('error')) {
              _showError('Failed to save measurement: ${errorData['error']}');
            } else if (errorData.containsKey('message')) {
              _showError('Failed to save measurement: ${errorData['message']}');
            } else {
              _showError(
                  'Failed to save measurement (Status: ${response.statusCode})');
            }
          } else {
            _showError(
                'Failed to save measurement (Status: ${response.statusCode})');
          }
        } catch (e) {
          _showError(
              'Failed to save measurement (Status: ${response.statusCode})');
        }
        return false;
      }
    } catch (e) {
      print('Error saving measurement: $e');
      _showError('Network error: ${e.toString()}');
      return false;
    }
  }

// Update the measurement section widget to show appropriate format hints
  Widget _buildMeasurementSection() {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.purple[50],
        border: Border(
          bottom: BorderSide(color: Colors.purple[100]!, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(
                Icons.square_foot,
                size: 14,
                color: Colors.purple[700],
              ),
              SizedBox(width: 6),
              Text(
                'Warehouse Measurement',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.purple[700],
                ),
              ),
              SizedBox(width: 4),
              Text(
                '(${_selectedMeasurementWarehouseNo})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple[800],
                ),
              ),
              Spacer(),
              if (_warehouseMeasurement != null &&
                  _warehouseMeasurement!.isNotEmpty)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.purple[100],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 8,
                        color: Colors.purple[700],
                      ),
                      SizedBox(width: 2),
                      Text(
                        'Loaded',
                        style: TextStyle(
                          fontSize: 9,
                          color: Colors.purple[700],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          SizedBox(height: 8),

          // Measurement Input Row
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.purple[200]!, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.purple[100]!.withOpacity(0.3),
                        blurRadius: 2,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: _isLoadingMeasurement
                      ? Center(
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.purple[700]!),
                            ),
                          ),
                        )
                      : TextFormField(
                          controller: _measurementController,
                          focusNode: _measurementFocusNode,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[800],
                          ),
                          decoration: InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            border: InputBorder.none,
                            prefixIcon: Icon(
                              Icons.straighten,
                              size: 14,
                              color: Colors.purple[600],
                            ),
                            suffixIcon: _warehouseMeasurement != null &&
                                    _warehouseMeasurement!.isNotEmpty &&
                                    _measurementController.text ==
                                        _warehouseMeasurement
                                ? Icon(
                                    Icons.verified,
                                    size: 12,
                                    color: Colors.green[600],
                                  )
                                : null,
                          ),
                          keyboardType: TextInputType.text,
                          onChanged: (value) {
                            // You can add real-time validation here if needed
                          },
                        ),
                ),
              ),
              SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.purple[600]!,
                      Colors.purple[800]!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.purple[300]!.withOpacity(0.5),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  onPressed: () async {
                    // Close keyboard
                    FocusScope.of(context).unfocus();

                    if (_selectedWarehouseId == null ||
                        _selectedMeasurementWarehouseNo == null) {
                      _showError('Please select a warehouse number first');
                      return;
                    }

                    final warehouse = _warehouses.firstWhere(
                      (w) => w['id'] == _selectedWarehouseId,
                      orElse: () => {'name': '', 'id': ''},
                    );
                    final warehouseName =
                        warehouse['name'] ?? _selectedWarehouseId!;

                    setState(() {
                      _isLoading = true;
                    });

                    final success = await _saveWarehouseMeasurement(
                      warehouseName,
                      _selectedWarehouseId!,
                      _selectedMeasurementWarehouseNo!,
                    );

                    if (success) {
                      // Reload the measurement to confirm it was saved
                      await _loadWarehouseMeasurement(
                        warehouseName,
                        _selectedMeasurementWarehouseNo!,
                      );

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Measurement saved successfully'),
                          backgroundColor: Colors.green,
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      );
                    }

                    setState(() {
                      _isLoading = false;
                    });
                  },
                  icon: _isLoading
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Icon(
                          Icons.save,
                          size: 16,
                          color: Colors.white,
                        ),
                  padding: EdgeInsets.zero,
                  tooltip: 'Save Measurement',
                ),
              ),
            ],
          ),
          SizedBox(height: 4),

          // Measurement Info
          if (_warehouseMeasurement != null &&
              _warehouseMeasurement!.isNotEmpty)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 10,
                    color: Colors.green[700],
                  ),
                  SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Current: $_warehouseMeasurement',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.green[700],
                        fontWeight: FontWeight.w500,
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

// Also update the _handleWarehouseNumberSelection method to include better logging
  void _handleWarehouseNumberSelection(String whNo) {
    final isActive = _warehouseNumberStatus[whNo] ?? true;

    if (!isActive) {
      _showError('Warehouse number $whNo is inactive and cannot be selected');
      return;
    }

    setState(() {
      _selectedWarehouseNo = whNo;
      _selectedZone = null;
      _selectedBin = null;
      _zones = [];
      _bins = [];
    });

    // Load zones for selected warehouse and warehouse number
    if (_selectedWarehouseId != null) {
      _loadZones(_selectedWarehouseId!, whNo);

      // Load measurement for selected warehouse number
      final warehouse = _warehouses.firstWhere(
        (w) => w['id'] == _selectedWarehouseId,
        orElse: () => {'name': '', 'id': ''},
      );
      final warehouseName = warehouse['name'] ?? _selectedWarehouseId!;

      print('Loading measurement for: $warehouseName - $whNo');

      // Set selected warehouse number for measurement section
      _selectedMeasurementWarehouseNo = whNo;

      // Load measurement
      _loadWarehouseMeasurement(warehouseName, whNo);
    }
  }
}

class DiagonalLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey[400]!.withOpacity(0.3)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    // Draw diagonal line
    canvas.drawLine(
      Offset(0, 0),
      Offset(size.width, size.height),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

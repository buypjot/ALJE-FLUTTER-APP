import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/GatePassView/ContainerStatusPage.dart';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/GatePassView/ProductDamagePage.dart';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/GatePassView/ScanPage.dart';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/Gatepass_Print_View/Print_Html_Style.dart'; // Import for printing
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GatePassView extends StatefulWidget {
  const GatePassView({super.key});

  @override
  State<GatePassView> createState() => _GatePassViewState();
}

class _GatePassViewState extends State<GatePassView> {
  List<dynamic> inboundGatePasses = [];
  bool isLoading = true;
  String errorMessage = '';
  String searchQuery = '';
  bool isRefreshing = false;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();

  // Track completion status
  Map<String, Map<String, dynamic>> containerStatus = {};
  bool isWeb = false;
  String? saveloginno;

  // Track expanded containers for showing all items
  Map<String, bool> expandedContainers = {};

  @override
  void initState() {
    super.initState();
    _fetchGatePassData();
    _loadSalesmanName();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Check if web or mobile based on screen width
    final screenWidth = MediaQuery.of(context).size.width;
    isWeb = screenWidth > 768; // Desktop threshold
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginno = prefs.getString('salesloginno') ?? 'Unknown Salesman';
    });
  }

  Future<void> _fetchGatePassData({bool showLoading = true}) async {
    try {
      if (showLoading) {
        setState(() {
          isLoading = true;
          errorMessage = '';
        });
      }

      final IpAddress = await getActiveInbound_IpAddress();
      final url = '$IpAddress/get_all_inbound_gatepass/';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);

        // Group by GatePass_No to ensure separate rows (or Container if missing)
        Map<String, dynamic> rowMap = {};

        for (var item in data) {
          final containerNo = item['Container_No']?.toString() ?? '';
          final gatePassNo = item['GatePass_No']?.toString() ?? '';
          
          // Primary grouping key is GatePassNo, fall back to ContainerNo
          final rowKey = gatePassNo.isNotEmpty ? gatePassNo : containerNo;

          if (rowKey.isNotEmpty) {
            final apiStatus = item['Status']?.toString() ?? '';
            // Allow completed items to be part of the row (so they show up in details)
            // if (apiStatus == 'Product_Scanned_Finished') {
            //   continue;
            // }

            if (!rowMap.containsKey(rowKey)) {
              // First time seeing this row (GatePass)
              rowMap[rowKey] = {
                'rowKey': rowKey, // Store the key used for this row
                'Container_No': containerNo,
                'Doc_No': item['Doc_No']?.toString() ?? '', 
                'GatePass_No': gatePassNo, 
                'Status': item['Status']?.toString() ?? '',
                // Store all items
                'allItems': [item],
                'itemCount': 1,
                // For backward compatibility
                ...item,
              };
            } else {
              // Row already exists, add to allItems array
              rowMap[rowKey]['allItems'].add(item);
              rowMap[rowKey]['itemCount'] =
                  (rowMap[rowKey]['itemCount'] ?? 1) + 1;
              // We don't join strings anymore because we are grouping by specific GatePass
            }
          }
        }

        // Convert map to list
        final List<dynamic> uniqueRows = rowMap.values.toList();

        setState(() {
          inboundGatePasses = uniqueRows;
          // Initialize status for each row
          for (var item in uniqueRows) {
            final rowKey = item['rowKey']?.toString() ?? '';
            final containerNo = item['Container_No']?.toString() ?? '';
            final apiStatus = item['Status']?.toString() ?? '';

            if (rowKey.isNotEmpty) {
              // Determine initial button states based on API status
              bool containerStatusDone = false;
              bool productDamageDone = false;
              bool scanAvailable = false;
              bool isFullyFinished = false;

              // Check if ALL items in this row are finished
              final allItems = item['allItems'] as List<dynamic>? ?? [];

              // Check for item-level progress
              bool hasItemProgress = false;
              bool allItemsDamaged = false;

              if (allItems.isNotEmpty) {
                // strict quantity check: All items must be fully processed
                isFullyFinished = allItems.every((i) {
                  // Helper to try multiple keys with Case-Insensitive fallback
                  String? getValue(List<String> keys) {
                    // 1. Try exact matches first (fast)
                    for (var key in keys) {
                      if (i.containsKey(key) && i[key] != null)
                        return i[key].toString();
                    }
                    // 2. Try case-insensitive matches (slower but robust)
                    for (var key in keys) {
                      final lowerKey = key.toLowerCase();
                      for (var dataKey in i.keys) {
                        if (dataKey.toString().toLowerCase() == lowerKey &&
                            i[dataKey] != null) {
                          return i[dataKey].toString();
                        }
                      }
                    }
                    return null;
                  }

                  double parseDouble(String? value) {
                    if (value == null || value == 'null' || value == '')
                      return 0;
                    return double.tryParse(value) ?? 0;
                  }

                  final poQty = parseDouble(getValue([
                    'PO_Qty',
                    'Po_Qty',
                    'PO_QTY',
                    'Quantity',
                    'Qty',
                    'QTY',
                    'QUANTITY',
                    'VALUE1',
                    'QTY_1',
                    'TOTAL_QTY',
                    'TOTAL_QUANTITY',
                    'po_qty',
                    'quantity',
                    'qty'
                  ])).toInt();

                  final damageQty = parseDouble(getValue([
                    'Po_Damage_QTY',
                    'PO_Damage_Qty',
                    'Po_Damage_Qty',
                    'Damage_Qty',
                    'damage_qty',
                    'po_damage_qty',
                    'Damage_QTY',
                    'Po_Damaged_Qty'
                  ])).toInt();

                  final scannedQty = parseDouble(getValue([
                    'Po_Scanned_Qty',
                    'PO_Scanned_Qty',
                    'Po_Scanned_Qty',
                    'Scanned_Qty',
                    'scanned_qty',
                    'po_scanned_qty',
                    'received_qty'
                  ])).toInt();

                  final itemStatus =
                      i['Status']?.toString().toUpperCase() ?? '';
                  final isStatusFinished =
                      itemStatus == 'PRODUCT_SCANNED_FINISHED' ||
                          itemStatus == 'DAMAGED' ||
                          itemStatus == 'COMPLETED' ||
                          itemStatus == 'DONE' ||
                          itemStatus.contains('FINISHED'); // Broad check

                  final isQtyMet = (damageQty + scannedQty) >= poQty;

                  // Debug info attached to item for UI display (if needed)
                  i['_debug_info'] =
                      'PO:$poQty D:$damageQty S:$scannedQty St:$itemStatus Fin:${isStatusFinished || isQtyMet}';

                  // Item is finished if Status says so OR Quantity is met (and PO > 0)
                  if (poQty <= 0) {
                    return isStatusFinished;
                  }

                  return isStatusFinished || isQtyMet;
                });

                // Check if any item has been processed (Damaged or Scanned)
                hasItemProgress = allItems.any((i) {
                  final status = i['Status']?.toString() ?? '';
                  final damageQty =
                      int.tryParse(i['Po_Damage_QTY']?.toString() ?? '0') ?? 0;
                  final receivedQty =
                      int.tryParse(i['Po_Scanned_Qty']?.toString() ?? '0') ?? 0;
                  return status.isNotEmpty || damageQty > 0 || receivedQty > 0;
                });

                // Check if all items have some damage reported or represent a completion of that phase
                allItemsDamaged = allItems.every((i) {
                  final damageQty =
                      int.tryParse(i['Po_Damage_QTY']?.toString() ?? '0') ?? 0;
                  return damageQty > 0 || i['Status']?.toString() == 'Damaged';
                });
                // If no items, assume based on container status
                isFullyFinished = apiStatus == 'Product_Scanned_Finished';
              }

              // Debug: Print the actual status for each container
              print(
                  'Row: $rowKey, Container: $containerNo, API Status: "$apiStatus", All Finished: $isFullyFinished, Has Progress: $hasItemProgress');

              if (apiStatus == 'Product_Scanned_Finished') {
                // Product_Scanned_Finished means ALL steps are done
                containerStatusDone = true;
                productDamageDone = true;
                scanAvailable = true;

                // ONLY force fully finished if we don't have individual items to contradict it
                if (allItems.isEmpty) {
                  isFullyFinished = true;
                } else if (!isFullyFinished) {
                  // AMBIGUITY DETECTED: API says Finished, but Items Calc says Unfinished.
                  // Likely stale data in Main List. Trigger Deep Verification.
                  // We default to FALSE (Enabled) for now, but update asynchronously.
                  print(
                      'Ambiguity for $rowKey: API Finished vs Items Unfinished. Triggering verification.');
                  _verifyContainerQuantities(rowKey, containerNo, allItems);
                }

                print(
                    '  → Product_Scanned_Finished: ALL done (container, damage, scan)');
              } else if ((apiStatus != null && apiStatus.isNotEmpty) ||
                  hasItemProgress) {
                // For Container_QC or any other intermediate status (e.g. Damage Reported)
                // We assume container status is done, but others are pending/in-progress
                containerStatusDone = true;

                // If all items have damage recorded OR we are fully finished, mark damage as done
                productDamageDone = allItemsDamaged || isFullyFinished;

                // Scan is completed only if fully finished
                scanAvailable = isFullyFinished;

                // Trigger deep verification for intermediate stages too, as bulk API data is often stale
                if (!isFullyFinished && allItems.isNotEmpty) {
                  print(
                      '  → Triggering verification for $rowKey ($apiStatus)');
                  _verifyContainerQuantities(rowKey, containerNo, allItems);
                }

                print(
                    '  → Intermediate/QC ($apiStatus) or Progress Detected: Container done, possibly verifying others');
              } else {
                // Empty or other status means nothing is done yet
                containerStatusDone = false;
                productDamageDone = false;
                scanAvailable = false;
                print('  → Default/Empty: Nothing done yet');
              }

              containerStatus[rowKey] = {
                'apiStatus': apiStatus,
                'containerStatusDone': containerStatusDone,
                'productDamageDone': productDamageDone,
                'scanAvailable': scanAvailable,
                'isFullyFinished': isFullyFinished,
              };
              // Initialize expanded state to false
              expandedContainers[rowKey] = false;
            }
          }
          isLoading = false;
        });
      } else {
        setState(() {
          errorMessage =
              'Failed to load data. Status code: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: ${e.toString()}';
        isLoading = false;
      });
    }
  }

  // Deep Verification: Fetch fresh quantities if there's a mismatch between API status and Item Data
  Future<void> _verifyContainerQuantities(
      String uniqueKey, String containerNo, List<dynamic> items) async {
    final ipAddress = await getActiveInbound_IpAddress();
    // We assume items are structurally correct, just need fresh quantity data
    bool allTrulyFinished = true;

    for (var item in items) {
      try {
        String itemCode = item['Item_Code']?.toString() ??
            item['ITEM_CODE']?.toString() ??
            '';
        String poNumber = item['PO_Number']?.toString() ??
            item['PO_NUMBER']?.toString() ??
            '';
        String docNo = item['Doc_No']?.toString() ?? '';
        String gatePassNo = item['GatePass_No']?.toString() ?? '';

        double poQty =
            (double.tryParse(item['PO_Qty']?.toString() ?? '0') ?? 0);
        if (poQty <= 0) continue; // Skip invalid items

        // Fetch Damage
        final dmgUrl = '$ipAddress/get_damage_qty/';
        final dmgBody = {
          'Doc_No': docNo,
          'Container_No': containerNo,
          'GatePass_No': gatePassNo,
          'Item_Code': itemCode,
          'Po_Number': poNumber,
        };
        final dmgResponse = await http.post(Uri.parse(dmgUrl),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(dmgBody));
        double damageQty = 0;
        if (dmgResponse.statusCode == 200) {
          final data = json.decode(dmgResponse.body);
          if (data['status'] == 'success') {
            damageQty =
                (double.tryParse(data['damage_qty']?.toString() ?? '0') ?? 0);
            // Update the local item model so UI reflects truth
            item['Po_Damage_QTY'] = damageQty;
          }
        }

        // Fetch Scanned
        final scanUrl = '$ipAddress/get_received_qty/';
        // Reuse body (same fields usually required)
        final scanResponse = await http.post(Uri.parse(scanUrl),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(dmgBody));
        double scannedQty = 0;
        if (scanResponse.statusCode == 200) {
          final data = json.decode(scanResponse.body);
          if (data['status'] == 'success') {
            scannedQty =
                (double.tryParse(data['received_qty']?.toString() ?? '0') ?? 0);
            item['Po_Scanned_Qty'] = scannedQty;
          }
        }

        // Check status
        final status = item['Status']?.toString().toUpperCase() ?? '';
        final bool isFinished = status.contains('FINISHED') ||
            status == 'COMPLETED' ||
            status == 'DONE' ||
            (damageQty + scannedQty) >= poQty;

        if (!isFinished) {
          allTrulyFinished = false;
        }

        item['_debug_info'] =
            'Verified: PO:$poQty D:$damageQty S:$scannedQty St:$status Fin:$isFinished';
      } catch (e) {
        print('Verification error for $containerNo: $e');
        allTrulyFinished = false; // Err on side of caution
      }
    }

    if (mounted) {
      // Calculate item-level flags based on deep data
      bool allDamagedOrFinished = items.every((i) {
        final d = double.tryParse(i['Po_Damage_QTY']?.toString() ?? '0') ?? 0;
        final s = double.tryParse(i['Po_Scanned_Qty']?.toString() ?? '0') ?? 0;
        final p = double.tryParse(i['PO_Qty']?.toString() ?? '0') ?? 0;
        final status = i['Status']?.toString().toUpperCase() ?? '';
        final isFinished = status.contains('FINISHED') ||
            status == 'COMPLETED' ||
            status == 'DONE' ||
            (d + s) >= p;
        return d > 0 || status == 'DAMAGED' || isFinished;
      });

      setState(() {
        if (containerStatus.containsKey(uniqueKey)) {
          // FIX: Double-check status safeguard. If still Container_QC, force not finished.
          // if (containerStatus[uniqueKey]!['apiStatus']
          //         ?.toString()
          //         .toUpperCase() ==
          //     'CONTAINER_QC') {
          //   allTrulyFinished = false;
          // }

          containerStatus[uniqueKey]!['isFullyFinished'] = allTrulyFinished;
          containerStatus[uniqueKey]!['productDamageDone'] =
              allDamagedOrFinished || allTrulyFinished;
          containerStatus[uniqueKey]!['scanAvailable'] = allTrulyFinished;

          // If everything is truly finished, update API status locally for UI consistency
          if (allTrulyFinished) {
            containerStatus[uniqueKey]!['apiStatus'] =
                'Product_Scanned_Finished';
            containerStatus[uniqueKey]!['containerStatusDone'] = true;
          }
        }
      });
    }
  }

  void _toggleContainerExpansion(String containerNo) {
    setState(() {
      expandedContainers[containerNo] =
          !(expandedContainers[containerNo] ?? false);
    });
  }

  void _updateContainerStatus(String containerNo, String step,
      [String? newApiStatus]) {
    if (mounted) {
      setState(() {
        if (!containerStatus.containsKey(containerNo)) {
          containerStatus[containerNo] = {
            'apiStatus': '',
            'containerStatusDone': false,
            'productDamageDone': false,
            'scanAvailable': false,
            'isFullyFinished': false,
          };
        }

        if (step == 'containerStatus') {
          // When container status is done, set API status to Container_QC
          containerStatus[containerNo]!['containerStatusDone'] = true;
          containerStatus[containerNo]!['productDamageDone'] =
              false; // Damage not done yet
          containerStatus[containerNo]!['scanAvailable'] = false;
          containerStatus[containerNo]!['apiStatus'] = 'Container_QC';
        } else if (step == 'productDamage') {
          // When product damage is done, API status remains Container_QC
          // But we track damage completion locally
          containerStatus[containerNo]!['productDamageDone'] = true;
          containerStatus[containerNo]!['scanAvailable'] =
              false; // Scan not done yet
          // API status remains 'Container_QC'
        } else if (step == 'scan') {
          // When scan is done, set API status to Product_Scanned_Finished
          containerStatus[containerNo]!['containerStatusDone'] = true;
          containerStatus[containerNo]!['productDamageDone'] = true;
          containerStatus[containerNo]!['scanAvailable'] = true;
          containerStatus[containerNo]!['apiStatus'] =
              'Product_Scanned_Finished';
          containerStatus[containerNo]!['isFullyFinished'] =
              true; // Force fully finished
        }

        // If newApiStatus is provided, use it
        if (newApiStatus != null) {
          containerStatus[containerNo]!['apiStatus'] = newApiStatus;

          // Update boolean flags based on the new status
          if (newApiStatus == 'Container_QC') {
            containerStatus[containerNo]!['containerStatusDone'] = true;
            containerStatus[containerNo]!['productDamageDone'] =
                false; // Not necessarily true, but we don't know
            containerStatus[containerNo]!['scanAvailable'] = false;
          } else if (newApiStatus == 'Product_Scanned_Finished') {
            containerStatus[containerNo]!['containerStatusDone'] = true;
            containerStatus[containerNo]!['productDamageDone'] = true;
            containerStatus[containerNo]!['scanAvailable'] = true;
            containerStatus[containerNo]!['isFullyFinished'] =
                true; // Force fully finished
          } else if (newApiStatus == '') {
            containerStatus[containerNo]!['containerStatusDone'] = false;
            containerStatus[containerNo]!['productDamageDone'] = false;
            containerStatus[containerNo]!['scanAvailable'] = false;
          } else {
            // Any other non-empty status implies container status is done
            containerStatus[containerNo]!['containerStatusDone'] = true;
          }
        }
      });
    }
  }

  List<dynamic> get filteredGatePasses {
    // Helper function to check if item is finished based on calculated status
    bool isItemFinished(dynamic item) {
      final gatePassNo = item['GatePass_No']?.toString() ?? '';
      final containerNo = item['Container_No']?.toString() ?? '';
      // Use the same row key logic as in _fetchGatePassData
      final rowKey = gatePassNo.isNotEmpty ? gatePassNo : containerNo;

      if (containerStatus.containsKey(rowKey)) {
        final statusMap = containerStatus[rowKey];
        if (statusMap != null && statusMap['isFullyFinished'] == true) {
          // STRICT CHECK: Only hide if ALL steps are explicitly marked as done
          final bool containerDone =
              statusMap['containerStatusDone'] == true;
          final bool damageDone = statusMap['productDamageDone'] == true;
          final bool scanDone = statusMap['scanAvailable'] == true;

          // Also check API status as a safeguard
          final apiStatus =
              statusMap['apiStatus']?.toString().toUpperCase() ?? '';
          
          // If any step is incomplete or status is QC/Empty, KEEP VISIBLE
          if (!containerDone || !damageDone || !scanDone || 
              apiStatus == 'CONTAINER_QC' || apiStatus == '') {
            return false; 
          }
          
          return true; // Hide only if truly everything is done
        }
      }
      return false;
    }

    if (searchQuery.isEmpty) {
      return inboundGatePasses.where((item) => !isItemFinished(item)).toList();
    }

    return inboundGatePasses.where((item) {
      // 1. Check if fully finished locally (hide it)
      if (isItemFinished(item)) return false;

      final containerNo = item['Container_No']?.toString().toLowerCase() ?? '';
      final docNo = item['Doc_No']?.toString().toLowerCase() ?? '';
      final gatePassNo = item['GatePass_No']?.toString().toLowerCase() ?? '';
      final status = item['Status']?.toString() ?? '';

      // Double check filtering (redundant but safe)
      if (status == 'Product_Scanned_Finished') return false;

      final query = searchQuery.toLowerCase();
      return containerNo.contains(query) ||
          docNo.contains(query) ||
          gatePassNo.contains(query);
    }).toList();
  }

  // Navigate to Container Status Page
// In GatePassView class

// Navigate to Container Status Page
  Future<void> _navigateToContainerStatus(
      dynamic item, String rowKey) async {
    final allItems = item['allItems'] as List<dynamic>? ?? [item];
    final containerNo = item['Container_No']?.toString() ?? '';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ContainerStatusPage(
          gatepassItem: item,
          containerNo: containerNo, // Pass ACTUAL Container No for API
          updateContainerStatus: (cNo, step, [status]) => 
              _updateContainerStatus(rowKey, step, status), // Update THIS row
          allItems: allItems, // Pass all items
          isWeb: isWeb, // Pass isWeb
        ),
      ),
    );

    // _fetchGatePassData(showLoading: false);
  }

// Navigate to Product Damage Page (Directly)
  Future<void> _navigateToProductDamage(dynamic item, String rowKey) async {
    final allItems = item['allItems'] as List<dynamic>? ?? [item];
    final containerNo = item['Container_No']?.toString() ?? '';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProductDamagePage(
          gatepassItem: item, // Corrected parameter name
          containerNo: containerNo, 
          updateContainerStatus: (cNo, step) => // Corrected lambda signature
              _updateContainerStatus(rowKey, step), // Update THIS row
          allItems: allItems,
          isWeb: isWeb, 
        ),
      ),
    );

    // _fetchGatePassData(showLoading: false);
  }

// Navigate to Scan Page
  Future<void> _navigateToScan(dynamic item, String rowKey) async {
    final allItems = item['allItems'] as List<dynamic>? ?? [item];
    final containerNo = item['Container_No']?.toString() ?? '';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ItemSelectionScreen(
          gatepassItem: item, // Corrected parameter name
          containerNo: containerNo, 
          updateContainerStatus: (cNo, step) => // Corrected lambda signature
              _updateContainerStatus(rowKey, step), // Update THIS row
          allItems: allItems, // Corrected parameter name
          isWeb: isWeb, 
        ),
      ),
    );

    // _fetchGatePassData(showLoading: false);
  }

  // ===================== WEB LAYOUT =====================
  Widget _buildWebLayout() {
    return Scaffold(
      backgroundColor: const Color(0xFFf8f9fa),
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.token, color: Colors.blue[800]),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Gate Pass View',
                style: TextStyle(
                    fontSize: Responsive.isMobile(context) ? 13 : 15,
                    fontWeight: FontWeight.w700),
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
                        Image.asset("assets/images/user.png",
                            height: 30, width: 30, fit: BoxFit.cover),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('User Name',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis),
                            Text("Role ( $saveloginno )" ?? 'Loading...',
                                style: const TextStyle(
                                    fontSize: 13, color: Colors.grey),
                                overflow: TextOverflow.ellipsis),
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
          // Web Header with Search
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Bar for Web
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: const Color(0xFFe5e7eb), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      Icon(Icons.search, color: Colors.grey[500], size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          onChanged: (value) {
                            setState(() {
                              searchQuery = value;
                            });
                          },
                          decoration: InputDecoration(
                            hintText:
                                'Search by container number, document, or gate pass...',
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[500],
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      if (searchQuery.isNotEmpty)
                        IconButton(
                          icon: Icon(Icons.clear,
                              color: Colors.grey[500], size: 18),
                          onPressed: () {
                            setState(() {
                              searchQuery = '';
                            });
                          },
                        ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Workflow Progress Bar for Web
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: Colors.grey[200]!, width: 1),
              ),
            ),
            child: Row(
              children: [
                const Text(
                  'Workflow:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(width: 16),
                _buildWebWorkflowStep(
                  'Container Status',
                  Icons.checklist_outlined,
                  const Color(0xFF3b82f6),
                ),
                const SizedBox(width: 16),
                Container(
                  width: 20,
                  child: Center(
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildWebWorkflowStep(
                  'Product Damage',
                  Icons.warning_outlined,
                  const Color(0xFFf59e0b),
                ),
                const SizedBox(width: 16),
                Container(
                  width: 20,
                  child: Center(
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[400],
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildWebWorkflowStep(
                  'Scan & Complete',
                  Icons.qr_code_scanner_outlined,
                  const Color(0xFF10b981),
                ),
                const Spacer(),
                if (searchQuery.isNotEmpty)
                  Text(
                    '${filteredGatePasses.length} results found',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
              ],
            ),
          ),

          // Web Data Table
          Expanded(
            child: isLoading
                ? _buildLoadingState()
                : filteredGatePasses.isEmpty
                    ? _buildEmptyState()
                    : Padding(
                        padding: const EdgeInsets.all(20),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Scrollbar(
                              controller: _horizontalScrollController,
                              thumbVisibility: true,
                              trackVisibility: true,
                              child: SingleChildScrollView(
                                  controller: _horizontalScrollController,
                                  scrollDirection: Axis.horizontal,
                                  child: Container(
                                    width: 1400,
                                    child: Column(
                                      children: [
                                        // Table Header
                                        Container(
                                          height: 50,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 20),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFf8fafc),
                                            borderRadius:
                                                const BorderRadius.only(
                                              topLeft: Radius.circular(8),
                                              topRight: Radius.circular(8),
                                            ),
                                            border: Border(
                                              bottom: BorderSide(
                                                  color: Colors.grey[200]!,
                                                  width: 1),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 60,
                                                child: Text(
                                                  'S.No',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.grey[700],
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 200,
                                                child: Text(
                                                  'CONTAINER',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.grey[700],
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 100,
                                                child: Text(
                                                  'DOC NO',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.grey[700],
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 150,
                                                child: Text(
                                                  'GATE PASS',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.grey[700],
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 200,
                                                child: Text(
                                                  'STATUS',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.grey[700],
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 650,
                                                child: Text(
                                                  'ACTIONS',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.grey[700],
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Table Content
                                        Expanded(
                                          child: ListView.builder(
                                            itemCount:
                                                filteredGatePasses.length,
                                            itemBuilder: (context, index) {
                                              final item =
                                                  filteredGatePasses[index];
                                              final containerNo =
                                                  item['Container_No']
                                                          ?.toString() ??
                                                      '';
                                              final rowKey = item['rowKey']?.toString() ?? containerNo;
                                              final status = containerStatus[
                                                      rowKey] ??
                                                  {
                                                    'apiStatus': '',
                                                    'containerStatusDone':
                                                        false,
                                                    'productDamageDone': false,
                                                    'scanAvailable': false,
                                                  };
                                              final isExpanded =
                                                  expandedContainers[
                                                          rowKey] ??
                                                      false;
                                              final allItems = item['allItems']
                                                      as List<dynamic>? ??
                                                  [item];
                                              final itemCount = allItems.length;

                                              return Container(
                                                  width: 1400,
                                                  child: Column(
                                                    children: [
                                                      // Main container row
                                                      Container(
                                                        height: 70,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 20),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: index.isEven
                                                              ? Colors.white
                                                              : const Color(
                                                                  0xFFfafafa),
                                                          border: Border(
                                                            bottom: BorderSide(
                                                                color: Colors
                                                                    .grey[100]!,
                                                                width: 1),
                                                          ),
                                                        ),
                                                        child: MouseRegion(
                                                          cursor:
                                                              SystemMouseCursors
                                                                  .click,
                                                          child: Material(
                                                            color: Colors
                                                                .transparent,
                                                            child: InkWell(
                                                              onTap: () =>
                                                                  _toggleContainerExpansion(
                                                                      rowKey),
                                                              hoverColor: const Color(
                                                                      0xFFeff6ff)
                                                                  .withOpacity(
                                                                      0.5),
                                                              child: Row(
                                                                children: [
                                                                  SizedBox(
                                                                    width: 60,
                                                                    child: Row(
                                                                      children: [
                                                                        Container(
                                                                          width:
                                                                              28,
                                                                          height:
                                                                              28,
                                                                          decoration:
                                                                              BoxDecoration(
                                                                            color:
                                                                                const Color(0xFFf1f5f9),
                                                                            borderRadius:
                                                                                BorderRadius.circular(6),
                                                                            border:
                                                                                Border.all(color: Colors.grey[300]!),
                                                                          ),
                                                                          child:
                                                                              Center(
                                                                            child:
                                                                                Text(
                                                                              '${index + 1}',
                                                                              style: const TextStyle(
                                                                                fontSize: 12,
                                                                                fontWeight: FontWeight.w600,
                                                                                color: Color(0xFF475569),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        if (itemCount >
                                                                            1)
                                                                          IconButton(
                                                                            icon:
                                                                                Icon(
                                                                              isExpanded ? Icons.expand_less : Icons.expand_more,
                                                                              size: 16,
                                                                              color: Colors.grey[600],
                                                                            ),
                                                                            onPressed: () =>
                                                                                _toggleContainerExpansion(
                                                                                    item['rowKey'] ?? containerNo),
                                                                            padding:
                                                                                EdgeInsets.zero,
                                                                            constraints:
                                                                                const BoxConstraints(),
                                                                          ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                  SizedBox(
                                                                    width: 200,
                                                                    child:
                                                                        Column(
                                                                      mainAxisAlignment:
                                                                          MainAxisAlignment
                                                                              .center,
                                                                      crossAxisAlignment:
                                                                          CrossAxisAlignment
                                                                              .start,
                                                                      children: [
                                                                        Text(
                                                                          containerNo,
                                                                          style:
                                                                              const TextStyle(
                                                                            fontSize:
                                                                                14,
                                                                            fontWeight:
                                                                                FontWeight.w600,
                                                                            color:
                                                                                Color(0xFF1e293b),
                                                                          ),
                                                                          overflow:
                                                                              TextOverflow.ellipsis,
                                                                        ),
                                                                        if (itemCount >
                                                                            1)
                                                                          Text(
                                                                            '$itemCount items',
                                                                            style:
                                                                                TextStyle(
                                                                              fontSize: 11,
                                                                              color: Colors.grey[600],
                                                                            ),
                                                                          ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                  SizedBox(
                                                                    width: 100,
                                                                    child:
                                                                        Container(
                                                                      padding:
                                                                          const EdgeInsets
                                                                              .symmetric(
                                                                        horizontal:
                                                                            10,
                                                                        vertical:
                                                                            6,
                                                                      ),
                                                                      decoration:
                                                                          BoxDecoration(
                                                                        color: const Color(
                                                                            0xFFdbeafe),
                                                                        borderRadius:
                                                                            BorderRadius.circular(6),
                                                                      ),
                                                                      child:
                                                                          Text(
                                                                        item['Doc_No']?.toString() ??
                                                                            '--',
                                                                        style:
                                                                            const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          fontWeight:
                                                                              FontWeight.w600,
                                                                          color:
                                                                              Color(0xFF1d4ed8),
                                                                        ),
                                                                        textAlign:
                                                                            TextAlign.center,
                                                                        overflow:
                                                                            TextOverflow.ellipsis,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                  SizedBox(
                                                                    width: 150,
                                                                    child: Text(
                                                                      item['GatePass_No']
                                                                              ?.toString() ??
                                                                          '--',
                                                                      style:
                                                                          TextStyle(
                                                                        fontSize:
                                                                            13,
                                                                        fontWeight:
                                                                            FontWeight.w500,
                                                                        color: Colors
                                                                            .grey[700],
                                                                      ),
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                    ),
                                                                  ),
                                                                  SizedBox(
                                                                    width: 200,
                                                                    child: _buildStatusIndicator(
                                                                        status),
                                                                  ),
                                                                  SizedBox(
                                                                    width: 650,
                                                                    child: Row(
                                                                      mainAxisAlignment:
                                                                          MainAxisAlignment
                                                                              .end,
                                                                      children: [
                                                                        _buildWebActionButton(
                                                                          'Container Status',
                                                                          Icons
                                                                              .checklist_outlined,
                                                                          const Color(
                                                                              0xFF3b82f6),
                                                                          status['apiStatus'] ==
                                                                              '',
                                                                          status['containerStatusDone'] ==
                                                                              true,
                                                                          () => _navigateToContainerStatus(
                                                                              item,
                                                                              item['rowKey'] ?? containerNo),
                                                                        ),
                                                                        const SizedBox(
                                                                            width:
                                                                                8),
                                                                        _buildWebActionButton(
                                                                          'Product Damage',
                                                                          Icons
                                                                              .warning_outlined,
                                                                          const Color(
                                                                              0xFFf59e0b),
                                                                          status['containerStatusDone'] == true &&
                                                                              status['isFullyFinished'] != true,
                                                                          status['productDamageDone'] ==
                                                                              true,
                                                                          () => _navigateToProductDamage(
                                                                              item,
                                                                              item['rowKey'] ?? containerNo),
                                                                        ),
                                                                        const SizedBox(
                                                                            width:
                                                                                8),
                                                                        _buildWebActionButton(
                                                                          'Scan',
                                                                          Icons
                                                                              .qr_code_scanner_outlined,
                                                                          const Color(
                                                                              0xFF10b981),
                                                                          status['containerStatusDone'] == true &&
                                                                              status['isFullyFinished'] != true,
                                                                          status['scanAvailable'] ==
                                                                              true,
                                                                          () => _navigateToScan(
                                                                              item,
                                                                              item['rowKey'] ?? containerNo),
                                                                        ),
                                                                        const SizedBox(
                                                                            width:
                                                                                8),
                                                                        // Reprint Button for Web
                                                                        Container(
                                                                          width:
                                                                              40,
                                                                          height:
                                                                              36,
                                                                          child:
                                                                              ElevatedButton(
                                                                            onPressed: () =>
                                                                                _reprintGatePass(item),
                                                                            style:
                                                                                ElevatedButton.styleFrom(
                                                                              backgroundColor: Colors.white,
                                                                              foregroundColor: Colors.grey[700],
                                                                              padding: EdgeInsets.zero,
                                                                              shape: RoundedRectangleBorder(
                                                                                borderRadius: BorderRadius.circular(6),
                                                                                side: BorderSide(color: Colors.grey[300]!),
                                                                              ),
                                                                              elevation: 0,
                                                                            ),
                                                                            child:
                                                                                const Icon(Icons.print, size: 18),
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
                                                      ),

                                                      // Expanded section showing all items
                                                      if (isExpanded &&
                                                          itemCount > 1)
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      20,
                                                                  vertical: 12),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                                0xFFf8fafc),
                                                            border: Border(
                                                              top: BorderSide(
                                                                  color: Colors
                                                                          .grey[
                                                                      200]!,
                                                                  width: 1),
                                                              bottom: BorderSide(
                                                                  color: Colors
                                                                          .grey[
                                                                      200]!,
                                                                  width: 1),
                                                            ),
                                                          ),
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              const Text(
                                                                'Item Details:',
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Color(
                                                                      0xFF475569),
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  height: 8),
                                                              ...allItems
                                                                  .asMap()
                                                                  .entries
                                                                  .map((entry) {
                                                                final itemIndex =
                                                                    entry.key;
                                                                final itemData =
                                                                    entry.value;
                                                                return Container(
                                                                  margin:
                                                                      const EdgeInsets
                                                                          .only(
                                                                          bottom:
                                                                              8),
                                                                  padding:
                                                                      const EdgeInsets
                                                                          .all(
                                                                          12),
                                                                  decoration:
                                                                      BoxDecoration(
                                                                    color: Colors
                                                                        .white,
                                                                    borderRadius:
                                                                        BorderRadius
                                                                            .circular(6),
                                                                    border: Border.all(
                                                                        color: Colors
                                                                            .grey[300]!),
                                                                  ),
                                                                  child: Row(
                                                                    children: [
                                                                      Container(
                                                                        width:
                                                                            28,
                                                                        height:
                                                                            28,
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color:
                                                                              const Color(0xFFf1f5f9),
                                                                          borderRadius:
                                                                              BorderRadius.circular(6),
                                                                        ),
                                                                        child:
                                                                            Center(
                                                                          child:
                                                                              Text(
                                                                            '${itemIndex + 1}',
                                                                            style:
                                                                                const TextStyle(
                                                                              fontSize: 11,
                                                                              fontWeight: FontWeight.w600,
                                                                              color: Color(0xFF475569),
                                                                            ),
                                                                          ),
                                                                        ),
                                                                      ),
                                                                      const SizedBox(
                                                                          width:
                                                                              12),
                                                                      Expanded(
                                                                        child:
                                                                            Column(
                                                                          crossAxisAlignment:
                                                                              CrossAxisAlignment.start,
                                                                          children: [
                                                                            Text(
                                                                              'Item Code: ${itemData['Item_Code']?.toString() ?? '--'}',
                                                                              style: const TextStyle(
                                                                                fontSize: 12,
                                                                                fontWeight: FontWeight.w600,
                                                                                color: Color(0xFF1e293b),
                                                                              ),
                                                                            ),
                                                                            const SizedBox(height: 4),
                                                                            Text(
                                                                              'Description: ${itemData['Item_Description']?.toString() ?? itemData['Item_Decription']?.toString() ?? '--'}',
                                                                              style: TextStyle(
                                                                                fontSize: 11,
                                                                                color: Colors.grey[700],
                                                                              ),
                                                                            ),
                                                                            const SizedBox(height: 4),
                                                                            Text(
                                                                              'PO Qty: ${itemData['PO_Qty']?.toString() ?? '0'}',
                                                                              style: TextStyle(
                                                                                fontSize: 11,
                                                                                color: Colors.grey[700],
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                );
                                                              }).toList(),
                                                            ],
                                                          ),
                                                        ),
                                                    ],
                                                  ));
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ))),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebWorkflowStep(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIndicator(Map<String, dynamic> status) {
    // Cast boolean values
    final containerStatusDone = status['containerStatusDone'] as bool;
    final productDamageDone = status['productDamageDone'] as bool;
    final scanAvailable = status['scanAvailable'] as bool;

    final completedSteps = [
      containerStatusDone,
      productDamageDone,
      scanAvailable
    ].where((v) => v).length;
    final totalSteps = 3;

    Color getStepColor(int stepIndex) {
      if (stepIndex == 0) {
        return containerStatusDone
            ? const Color(0xFF3b82f6)
            : Colors.grey[300]!;
      } else if (stepIndex == 1) {
        return productDamageDone ? const Color(0xFFf59e0b) : Colors.grey[300]!;
      } else {
        return scanAvailable ? const Color(0xFF10b981) : Colors.grey[300]!;
      }
    }

    return Row(
      children: [
        // Step 1: Container Status
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: getStepColor(0),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: containerStatusDone
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : const Text(
                    '1',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        Container(
          width: 40,
          height: 2,
          color:
              containerStatusDone ? const Color(0xFF3b82f6) : Colors.grey[300]!,
        ),

        // Step 2: Product Damage
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: getStepColor(1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: productDamageDone
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : const Text(
                    '2',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        Container(
          width: 40,
          height: 2,
          color:
              productDamageDone ? const Color(0xFFf59e0b) : Colors.grey[300]!,
        ),

        // Step 3: Scan
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: getStepColor(2),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: scanAvailable
                ? const Icon(Icons.check, size: 14, color: Colors.white)
                : const Text(
                    '3',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildWebActionButton(
    String label,
    IconData icon,
    Color color,
    bool isEnabled,
    bool isCompleted,
    VoidCallback onPressed,
  ) {
    return Container(
      width: 150,
      height: 36,
      child: ElevatedButton(
        onPressed: isEnabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled ? color : Colors.grey[300]!,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          elevation: isEnabled ? 1 : 0,
          shadowColor: isEnabled ? color.withOpacity(0.3) : Colors.transparent,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isCompleted ? Icons.check_circle : icon,
              size: 14,
              color: Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================== MOBILE LAYOUT =====================
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Gate Pass view',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => isRefreshing = true);
              _fetchGatePassData().then((_) {
                setState(() => isRefreshing = false);
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Mobile Search Bar
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Column(
                children: [
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Icon(Icons.search, color: Colors.grey[500]),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            onChanged: (value) {
                              setState(() {
                                searchQuery = value;
                              });
                            },
                            decoration: const InputDecoration(
                              hintText: 'Search containers...',
                              border: InputBorder.none,
                              hintStyle: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                        if (searchQuery.isNotEmpty)
                          IconButton(
                            icon: Icon(Icons.close, size: 20),
                            onPressed: () {
                              setState(() {
                                searchQuery = '';
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Mobile Content
            Expanded(
              child: isLoading
                  ? _buildLoadingState()
                  : filteredGatePasses.isEmpty
                      ? _buildEmptyState()
                      : RefreshIndicator(
                          onRefresh: _fetchGatePassData,
                          child: ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredGatePasses.length,
                            itemBuilder: (context, index) {
                              return _buildContainerCard(
                                filteredGatePasses[index],
                                index,
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContainerCard(dynamic item, int index) {
    final containerNo = item['Container_No']?.toString() ?? '';
    final rowKey = item['rowKey']?.toString() ?? containerNo;
    
    final status = containerStatus[rowKey] ??
        {
          'apiStatus': '',
          'containerStatusDone': false,
          'productDamageDone': false,
          'scanAvailable': false,
        };
    final isExpanded = expandedContainers[rowKey] ?? false;
    final allItems = item['allItems'] as List<dynamic>? ?? [item];
    final itemCount = allItems.length;

    return GestureDetector(
      onLongPress: () => _showContainerDebugInfo(item),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Main container info
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Row
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: const Color(0xFFf1f5f9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.grey[300]!),
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ),
                            if (itemCount > 1)
                              IconButton(
                                icon: Icon(
                                  isExpanded
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 20,
                                  color: Colors.blue[700],
                                ),
                                onPressed: () =>
                                    _toggleContainerExpansion(rowKey),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    containerNo,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF111827),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (itemCount > 1)
                                    Text(
                                      '$itemCount items',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item['Doc_No']?.toString() ?? '--',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Gate Pass Info
                  // Gate Pass Info
                  Text(
                    'Gate Pass: ${item['GatePass_No']?.toString() ?? '--'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6B7280),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // // Simple Status Indicators
                  // Row(
                  //   children: [
                  //     _buildStatusDot('Container', const Color(0xFF3B82F6),
                  //         status['containerStatusDone'] as bool),
                  //     const SizedBox(width: 4),
                  //     _buildStatusDot('Damage', const Color(0xFFF59E0B),
                  //         status['productDamageDone'] as bool),
                  //     const SizedBox(width: 4),
                  //     _buildStatusDot('Scan', const Color(0xFF10B981),
                  //         status['scanAvailable'] as bool),
                  //     const Spacer(),
                  //     Text(
                  //       _getStatusText(status),
                  //       style: TextStyle(
                  //         fontSize: 11,
                  //         fontWeight: FontWeight.w600,
                  //         color: _getStatusColor(status),
                  //       ),
                  //     ),
                  //   ],
                  // ),

                  const SizedBox(height: 12),

                  // Simple Action Buttons Row for mobile
                  Row(
                    children: [
                      Expanded(
                        child: _buildSimpleButton(
                          'Container Status',
                          Icons.checklist_outlined,
                          const Color(0xFF3b82f6),
                          // ENABLED when API Status is empty
                          status['apiStatus'] == '',
                          status['containerStatusDone'] as bool,
                          () => _navigateToContainerStatus(item, rowKey),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildSimpleButton(
                          'Product Damage',
                          Icons.warning_outlined,
                          const Color(0xFFf59e0b),
                          // ENABLED when Container Status is done AND not fully finished
                          status['containerStatusDone'] == true &&
                              status['isFullyFinished'] != true,
                          status['productDamageDone'] as bool,
                          () => _navigateToProductDamage(item, rowKey),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildSimpleButton(
                          'Scan',
                          Icons.qr_code_scanner_outlined,
                          const Color(0xFF10b981),
                          // ENABLED when Container Status is done AND not fully finished
                          status['containerStatusDone'] == true &&
                              status['isFullyFinished'] != true,
                          status['scanAvailable'] as bool,
                          () => _navigateToScan(item, rowKey),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Expanded section showing all items
            if (isExpanded && itemCount > 1)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFf8fafc),
                  border: Border(
                    top: BorderSide(color: Colors.grey[200]!, width: 1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Item Details:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...allItems.asMap().entries.map((entry) {
                      final itemIndex = entry.key;
                      final itemData = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFf1f5f9),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${itemIndex + 1}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Item Code: ${itemData['Item_Code']?.toString() ?? '--'}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1e293b),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Description: ${itemData['Item_Description']?.toString() ?? itemData['Item_Decription']?.toString() ?? '--'}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'PO Qty: ${itemData['PO_Qty']?.toString() ?? '0'}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // DEBUG VIEW: Show logic values
                            if (itemData.containsKey('_debug_info'))
                              Padding(
                                padding:
                                    const EdgeInsets.only(top: 4.0, left: 40.0),
                                child: Text(
                                  '${itemData['_debug_info']}',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusDot(String label, Color color, bool isCompleted) {
    return Tooltip(
      message: '$label ${isCompleted ? 'Completed' : 'Pending'}',
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: isCompleted ? color : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(
            color: isCompleted ? color : const Color(0xFFD1D5DB),
            width: 1.5,
          ),
        ),
      ),
    );
  }

  String _getStatusText(Map<String, dynamic> status) {
    final containerStatusDone = status['containerStatusDone'] as bool;
    final productDamageDone = status['productDamageDone'] as bool;
    final scanAvailable = status['scanAvailable'] as bool;

    if (!containerStatusDone) return 'Container Status';
    if (!productDamageDone) return 'Continue';
    if (!scanAvailable) return 'Scan';
    return 'Completed';
  }

  Color _getStatusColor(Map<String, dynamic> status) {
    final containerStatusDone = status['containerStatusDone'] as bool;
    final productDamageDone = status['productDamageDone'] as bool;
    final scanAvailable = status['scanAvailable'] as bool;

    if (!containerStatusDone) return const Color(0xFF3B82F6);
    if (!productDamageDone) return const Color(0xFFF59E0B);
    if (!scanAvailable) return const Color(0xFF10B981);
    return const Color(0xFF059669);
  }

  Widget _buildSimpleButton(
    String label,
    IconData icon,
    Color color,
    bool isEnabled,
    bool isCompleted,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      height: 38,
      child: ElevatedButton(
        onPressed: isEnabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled ? color : Colors.grey[200],
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          elevation: isEnabled ? 1 : 0,
          shadowColor: isEnabled ? color.withOpacity(0.3) : Colors.transparent,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isCompleted ? Icons.check_circle : icon,
              size: 13,
              color: Colors.white,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: -0.2,
                ),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.blue[700]!),
          ),
          const SizedBox(height: 20),
          Text(
            'Loading gate pass data...',
            style: TextStyle(
              fontSize: isWeb ? 16 : 15,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: isWeb ? 100 : 70,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            searchQuery.isEmpty
                ? 'No gate pass records found'
                : 'No results found',
            style: TextStyle(
              fontSize: isWeb ? 20 : 16,
              color: Colors.grey[600],
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            searchQuery.isEmpty
                ? 'Pull down to refresh'
                : 'Try a different search term',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: isWeb ? 14 : 13,
            ),
            textAlign: TextAlign.center,
          ),
          if (searchQuery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    searchQuery = '';
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[700],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: isWeb ? 32 : 24,
                    vertical: isWeb ? 16 : 12,
                  ),
                ),
                child: Text(
                  'Clear Search',
                  style: TextStyle(fontSize: isWeb ? 15 : 14),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showContainerDebugInfo(dynamic item) {
    final containerNo = item['Container_No']?.toString() ?? '';
    final allItems = item['allItems'] as List<dynamic>? ?? [item];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Debug: $containerNo'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: allItems.map((i) {
              String getValue(List<String> keys) {
                for (var key in keys) {
                  if (i.containsKey(key) && i[key] != null)
                    return i[key].toString();
                }
                for (var key in keys) {
                  final lowerKey = key.toLowerCase();
                  for (var dataKey in i.keys) {
                    if (dataKey.toString().toLowerCase() == lowerKey &&
                        i[dataKey] != null) {
                      return i[dataKey].toString();
                    }
                  }
                }
                return '0';
              }

              final itemCode = i['Item_Code']?.toString() ?? 'N/A';
              final poQty = getValue([
                'PO_Qty',
                'Po_Qty',
                'PO_QTY',
                'Quantity',
                'Qty',
                'QTY',
                'QUANTITY',
                'VALUE1',
                'QTY_1',
                'TOTAL_QTY',
                'TOTAL_QUANTITY',
                'po_qty',
                'quantity',
                'qty'
              ]);
              final scannedQty = getValue([
                'Po_Scanned_Qty',
                'PO_Scanned_Qty',
                'Po_Scanned_Qty',
                'Scanned_Qty',
                'scanned_qty',
                'po_scanned_qty',
                'received_qty'
              ]);
              final damageQty = getValue([
                'Po_Damage_QTY',
                'PO_Damage_Qty',
                'Po_Damage_Qty',
                'Damage_Qty',
                'damage_qty',
                'po_damage_qty',
                'Damage_QTY',
                'Po_Damaged_Qty'
              ]);
              final status = i['Status']?.toString() ?? 'N/A';

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                color: Colors.grey[100],
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Item: $itemCode',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('PO Qty: $poQty'),
                    Text('Scanned: $scannedQty'),
                    Text('Damage: $damageQty'),
                    Text('Status: $status'),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // Implementation of Reprint Functionality
  void _reprintGatePass(dynamic item) {
    try {
      final allItems = item['allItems'] as List<dynamic>? ?? [item];
      double totalQty = 0;

      // Prepare items for printing
      List<Map<String, dynamic>> printableItems = allItems.map((i) {
        final poQty = double.tryParse(i['PO_Qty']?.toString() ??
                i['Po_Qty']?.toString() ??
                i['QTY']?.toString() ??
                '0') ??
            0;
        totalQty += poQty;

        return {
          "item_code": i['Item_Code']?.toString() ?? "",
          "item_details": i['Item_Description']?.toString() ??
              i['Item_Decription']?.toString() ??
              "",
          "qty": poQty.toString(), // Convert to string
          "po_number": i['PO_Number']?.toString() ?? "",
        };
      }).toList();

      // Construct the data map expected by printReport
      Map<String, dynamic> printData = {
        "gatepass_id": item['GatePass_No']?.toString() ?? "",
        "date": item['Date']?.toString() ??
            DateFormat('yyyy-MM-dd').format(DateTime.now()),
        "inbound_recevior_name": item['Inound_Reciverd_Name']?.toString() ?? "",
        "remarks": item['Remarks']?.toString() ?? "",
        "container_no": item['Container_No']?.toString() ?? "-",
        "supplier_No": item['Supplier_No']?.toString() ?? "-",
        "supplier_Name": item['Supplier_Name']?.toString() ?? "-",
        "truck_no": item['Truck_No']?.toString() ?? "-",
        "driver_name": item['Driver_Name']?.toString() ?? "-",
        "driver_no": item['Driver_MobileNo']?.toString() ?? "-",
        "arrival_datetime": item['Arivale_DriverTime']?.toString() ?? '-',
        "expected_exit_datetiem":
            item['ExceptedExit_dateTime']?.toString() ?? '-',
        "itemtotalqty": totalQty.toStringAsFixed(0),
        "items": printableItems,
      };

      print('🖨️ Reprinting Gate Pass data: ${json.encode(printData)}');
      printReport(printData);
    } catch (e) {
      print('❌ Error reprinting gate pass: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to reprint: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return isWeb ? _buildWebLayout() : _buildMobileLayout();
  }
}

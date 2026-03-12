import 'dart:convert';
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class DocnoHistoryReport extends StatefulWidget {
  const DocnoHistoryReport({super.key});

  @override
  State<DocnoHistoryReport> createState() => _DocnoHistoryReportState();
}

class _DocnoHistoryReportState extends State<DocnoHistoryReport> {
  final TextEditingController _docNoController = TextEditingController();
  bool isLoading = false;
  bool hasSearched = false;

  Map<String, dynamic>? shipmentHeader;
  List<Map<String, dynamic>> containersData = [];
  String? searchError;

  int totalContainers = 0;
  int completedContainers = 0;
  int scanningContainers = 0;
  int pendingGatePass = 0;

  Future<void> _fetchHistory() async {
    final docNo = _docNoController.text.trim();
    if (docNo.isEmpty) {
      _showSnackBar('Please enter a Document Number', Colors.orange);
      return;
    }

    setState(() {
      isLoading = true;
      hasSearched = true;
      searchError = null;
      shipmentHeader = null;
      containersData = [];
      _resetStats();
    });

    try {
      final ipAddress = await getActiveInbound_IpAddress();
      if (ipAddress == null) throw Exception("Server IP not configured");

      // 1. Fetch Shipment Details
      final detailsUrl =
          "$ipAddress/get_shipment-details-by-docno/?doc_no=$docNo";
      print("Fetching details from: $detailsUrl");
      final detailsResponse = await http.get(Uri.parse(detailsUrl));

      if (detailsResponse.statusCode != 200) {
        throw Exception("Server Error: ${detailsResponse.statusCode}");
      }

      final detailsJson = jsonDecode(detailsResponse.body);
      // Determine if success (some APIs return list directly or wrapper)
      if (detailsJson is Map &&
          detailsJson.containsKey('success') &&
          detailsJson['success'] != true) {
        throw Exception("Document details not found.");
      }

      // 2. Fetch Header Info
      await _fetchHeaderInfo(ipAddress, docNo);

      // 3. Fetch Gate Passes
      final gpUrl = '$ipAddress/get_all_inbound_gatepass/';
      final gpResponse = await http.get(Uri.parse(gpUrl));
      final List<dynamic> allGatePasses =
          gpResponse.statusCode == 200 ? jsonDecode(gpResponse.body) : [];

      final docGatePasses = allGatePasses
          .where((gp) => gp['Doc_No']?.toString().trim() == docNo)
          .toList();

      // EXTRA STEP: Verify Quantities for accurate reporting
      // The summary API often has stale quantities. We must fetch fresh data.
      await _verifyQuantitiesForReport(ipAddress, docGatePasses);

      // 4. Process Data
      _processData(detailsJson, docGatePasses);

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      print("Error in _fetchHistory: $e");
      setState(() {
        isLoading = false;
        searchError = e.toString();
      });
    }
  }

  Future<void> _fetchHeaderInfo(String ipAddress, String docNo) async {
    try {
      final headerUrl = "$ipAddress/get_inbound-shipments/";
      final headerResponse = await http.get(Uri.parse(headerUrl));
      if (headerResponse.statusCode == 200) {
        final headerData = jsonDecode(headerResponse.body);
        final List<dynamic> shipments = headerData['data'] ?? [];
        final matchingShipment = shipments.firstWhere(
            (s) =>
                s['DOC_NO']?.toString().trim() == docNo ||
                s['Doc.No']?.toString().trim() == docNo,
            orElse: () => null);
        shipmentHeader = matchingShipment;
      }
    } catch (e) {
      print("Header fetch error: $e");
    }
  }

  void _processData(dynamic detailsJson, List<dynamic> docGatePasses) {
    Map<String, Map<String, dynamic>> containerMap = {};

    List<dynamic> bayans = [];
    if (detailsJson is Map && detailsJson['bayans'] is List) {
      bayans = detailsJson['bayans'];
    }

    // First Pass: Collect all containers
    for (var bayan in bayans) {
      if (bayan['containers'] != null) {
        for (var cont in bayan['containers']) {
          String contNo = cont['container_no']?.toString() ?? '';
          if (contNo.isNotEmpty) {
            containerMap[contNo] = {
              'container_no': contNo,
              'size': cont['size'] ?? 'N/A',
              'items': [],
              'bayan_no': bayan['bayan_no'] ?? 'N/A'
            };
          }
        }
      }
    }

    // Second Pass: Distribute Items to Containers
    for (var bayan in bayans) {
      if (bayan['items'] != null) {
        for (var item in bayan['items']) {
          // Normalize item keys
          item = _normalizeItemKeys(item);

          String itemContNo = item['container_no']?.toString() ?? '';

          if (itemContNo.isNotEmpty && containerMap.containsKey(itemContNo)) {
            containerMap[itemContNo]!['items'].add(item);
          } else if (itemContNo.isNotEmpty) {
            containerMap[itemContNo] = {
              'container_no': itemContNo,
              'size': 'N/A',
              'items': [item],
              'bayan_no': bayan['bayan_no'] ?? 'N/A'
            };
          } else {
            if (containerMap.length == 1) {
              containerMap.values.first['items'].add(item);
            }
          }
        }
      }
    }

    List<Map<String, dynamic>> processedList = [];

    for (var contNo in containerMap.keys) {
      var contData = containerMap[contNo]!;
      // Use exact match for container number
      // Find ALL Gate Pass rows for this container (aggregated)
      var relatedGpRows = docGatePasses.where((element) {
        return element['Container_No']?.toString().trim().toLowerCase() == 
               contNo.trim().toLowerCase();
      }).toList();

      Map<String, dynamic>? gp = relatedGpRows.isNotEmpty ? relatedGpRows.first : null;
      bool gatePassCreated = gp != null;
      String gpStatus = gp?['Status']?.toString() ?? '';

      // Consolidate Items for Checking (Expand ItemDetails if available)
      List<dynamic> itemsToCheck = [];
      for (var row in relatedGpRows) {
          if (row['ItemDetails'] is List && (row['ItemDetails'] as List).isNotEmpty) {
             itemsToCheck.addAll(row['ItemDetails']);
          } else {
             itemsToCheck.add(row);
          }
      }
      
      String friendlyStatus = 'Pending';
      Color statusColor = Colors.grey;
      int currentStep = 0; 
      String containerCondition = 'N/A';

      if (!gatePassCreated) {
        friendlyStatus = 'Gate Pass Pending';
        statusColor = Colors.orange;
        currentStep = 0;
        pendingGatePass++;
      } else {
        // Helper to safely get double values from multiple keys
        double getDouble(Map<String, dynamic> data, List<String> keys) {
             for (var key in keys) {
                 if (data.containsKey(key) && data[key] != null) {
                     return double.tryParse(data[key].toString()) ?? 0;
                 }
                 // Case insensitive match
                 for (var k in data.keys) {
                     if (k.toLowerCase() == key.toLowerCase() && data[k] != null) {
                         return double.tryParse(data[k].toString()) ?? 0;
                     }
                 }
             }
             return 0;
        }

        // Global Finished Check
        bool isFinished = gpStatus.toLowerCase().contains('finish') || 
                          gpStatus.toLowerCase().contains('complete') || 
                          gpStatus == 'Product_Scanned_Finished';

        // Step 2: Container QC/Status
        bool hasQC = false;
        String rawCondition = gp?['Container_Status']?.toString() ?? 
                              gp?['Condition']?.toString() ?? 
                              gp?['condition']?.toString() ?? 
                              '';

        if (rawCondition.isNotEmpty || gpStatus.isNotEmpty) {
           hasQC = true;
           containerCondition = rawCondition.isNotEmpty ? rawCondition : gpStatus;
        }
        
        // Also check images from ANY row
        if (!hasQC) {
             bool hasImg = relatedGpRows.any((row) {
                 var img = row['MinioImage_Location'] ?? row['Image_Location'];
                 var count = row['Image_Count'];
                 return (img != null && img.toString().isNotEmpty && img.toString() != 'null') ||
                        (count != null && count.toString() != '0' && count.toString() != 'null');
             });
             if (hasImg) {
                 hasQC = true;
                 if (containerCondition == 'N/A' || containerCondition.isEmpty) containerCondition = 'Checked';
             }
        }


        // Step 3: Scanning Logic (Using aggregated rows)
        bool allItemsScanned = false;

        if (itemsToCheck.isNotEmpty) {
            allItemsScanned = itemsToCheck.every((d) {
               // 1. Check Status String
               String s = d['Status']?.toString().toLowerCase() ?? 
                          d['STATUS']?.toString().toLowerCase() ?? 
                          d['item_status']?.toString().toLowerCase() ?? '';
               bool statusOk = s.contains('finish') || s.contains('complete') || s.contains('done') || 
                               s == 'scanned' || s.contains('damaged') || s == 'product_scanned_finished';

               // 2. Check Quantities
               if (!statusOk) {
                   double poQty = getDouble(d as Map<String, dynamic>, [
                       'PO_Qty', 'Po_Qty', 'PO_QTY', 'Quantity', 'Qty', 'QTY', 'QUANTITY', 
                       'VALUE1', 'TOTAL_QTY', 'po_qty', 'qty'
                   ]);
                   
                   double damageQty = getDouble(d, [
                       'Po_Damage_QTY', 'PO_Damage_Qty', 'Damage_Qty', 'damage_qty', 'Damage_QTY'
                   ]);

                   double scannedQty = getDouble(d, [
                       'Po_Scanned_Qty', 'PO_Scanned_Qty', 'Scanned_Qty', 'scanned_qty', 'received_qty'
                   ]);
                   
                   // Careful: itemsToCheck are GP rows. If PO_Qty is 0, we skip? 
                   // If PO_Qty > 0, we check.
                   if (poQty > 0) {
                      if ((scannedQty + damageQty) >= poQty) statusOk = true;
                   } else {
                      // No PO Qty usually means no requirement, assume OK or rely on status
                      statusOk = true; 
                   }
               }
               return statusOk;
            });
        } else {
             // If no items in GP rows, but GP exists... tricky. 
             // Try check manifest items only as fallback? No, manifest doesn't have status. 
             // If itemsToCheck is empty, maybe we assume not scanned?
             // Or if GP status says finished, we assume scanned.
        }
        
        // Secondary checks for Finish
        if (!isFinished) {
            // Check ANY row for finish date
            bool hasDate = relatedGpRows.any((row) => row['Finished_Date'] != null || row['End_Date'] != null);
            if (hasDate) isFinished = true;
        }
        
        // Cascade completion
        if (isFinished) {
            allItemsScanned = true;
            hasQC = true;
            if (containerCondition == 'N/A' || containerCondition.isEmpty) containerCondition = 'Finished';
        } else if (allItemsScanned && hasQC) {
             isFinished = true; 
        }

        // Calculate Final Steps
        if (isFinished) {
            currentStep = 4;
            friendlyStatus = 'Finished';
            statusColor = Colors.green;
            completedContainers++;
        } else if (allItemsScanned) {
            currentStep = 3;
            friendlyStatus = 'Scanning Done';
            statusColor = Colors.deepPurple;
            scanningContainers++;
        } else if (hasQC) {
            currentStep = 2;
            friendlyStatus = 'Scanning';
            statusColor = Colors.purple;
            scanningContainers++;
        } else {
            currentStep = 1;
            friendlyStatus = 'Processing';
            statusColor = Colors.blue;
            scanningContainers++;
        }
      }

      // Collect unique POs
      Set<String> poSet = {};
      for (var item in contData['items']) {
        String p =
            item['PO_NUMBER']?.toString() ?? item['PO_NO']?.toString() ?? '';
        if (p.isNotEmpty && p != 'null') poSet.add(p);
      }
      String poDisplay = poSet.isEmpty ? 'N/A' : poSet.join(', ');

      // Try multiple keys for Gate Pass No
      String gpNo = gp?['GatePass_Id']?.toString() ??
          gp?['GatePass_No']?.toString() ??
          gp?['gate_pass_id']?.toString() ??
          gp?['id']?.toString() ??
          '-';

      // Try multiple keys for Gate Pass Date and Format
      String rawDate = gp?['Entry_Date']?.toString() ??
          gp?['entry_date']?.toString() ??
          gp?['DATE']?.toString() ??
          gp?['date']?.toString() ??
          gp?['Created_Date']?.toString() ??
          gp?['created_date']?.toString() ??
          '';

      String formattedDate = 'N/A';
      if (rawDate.isNotEmpty && rawDate != 'null') {
        try {
          DateTime dt = DateTime.parse(rawDate);
          formattedDate = DateFormat('dd-MMM-yyyy').format(dt);
        } catch (e) {
          formattedDate = rawDate; // Fallback to raw string if parse fails
        }
      }

      // Fallback to Shipment/Header Date if GP Date is missing
      String headerDate = shipmentHeader?['DATE']?.toString() ??
          shipmentHeader?['Date']?.toString() ??
          'N/A';

      String finalDisplayDate =
          (formattedDate != 'N/A' && formattedDate.isNotEmpty)
              ? formattedDate
              : headerDate;

      contData.addAll({
        'gate_pass_created': gatePassCreated,
        'gate_pass_no': gpNo,
        'gate_pass_status_raw': gpStatus,
        'container_condition': containerCondition,
        'gate_pass_date': formattedDate,
        'display_date': finalDisplayDate,
        'status_display': friendlyStatus,
        'status_color': statusColor,
        'current_step': currentStep,
        'po_list': poDisplay,
      });

      processedList.add(contData);
    }

    // Sort: Pending first, then active/process, then completed
    processedList.sort((a, b) {
      int stepA = a['current_step'] ?? 0;
      int stepB = b['current_step'] ?? 0;
      return stepA.compareTo(stepB);
    });

    totalContainers = processedList.length;
    containersData = processedList;
  }

  // Helper to normalize item keys to upper case for consistency
  Map<String, dynamic> _normalizeItemKeys(Map<String, dynamic> item) {
    Map<String, dynamic> newItem = {};
    item.forEach((key, value) {
      newItem[key] = value; // Keep original
      newItem[key.toUpperCase()] = value; // Add upper case version
      // Specific mappings if needed
      if (key == 'Item_Code') newItem['ITEM_CODE'] = value;
      if (key == 'Item_Desc' || key == 'Item_Name')
        newItem['ITEM_DESC'] = value;
      if (key == 'qty') newItem['QTY'] = value;
      if (key == 'Container_No') newItem['container_no'] = value;
    });
    return newItem;
  }

  void _resetStats() {
    totalContainers = 0;
    completedContainers = 0;
    scanningContainers = 0;
    pendingGatePass = 0;
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _verifyQuantitiesForReport(String ipAddress, List<dynamic> gatePasses) async {
    for (var gp in gatePasses) {
      if (gp is! Map) continue;
      
      // Expand items if nested
      List<dynamic> itemsToVerify = [];
      if (gp['ItemDetails'] is List) {
          itemsToVerify = gp['ItemDetails'];
      } else {
          itemsToVerify = [gp];
      }
      
      for (var item in itemsToVerify) {
          if (item is! Map) continue;

          String status = item['Status']?.toString().toUpperCase() ?? '';
          if (status.contains('FINISHED') || status.contains('COMPLETE') || status == 'DONE') continue;
          
          try {
            final body = {
              'Doc_No': item['Doc_No'] ?? gp['Doc_No'],
              'Container_No': item['Container_No'] ?? gp['Container_No'],
              'GatePass_No': item['GatePass_No'] ?? gp['GatePass_No'],
              'Item_Code': item['Item_Code'] ?? item['ITEM_CODE'],
              'Po_Number': item['PO_Number'] ?? item['PO_NUMBER']
            };
            
            // Fetch Scanned Qty
            final scanRes = await http.post(
              Uri.parse('$ipAddress/get_received_qty/'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body)
            );
            
            if (scanRes.statusCode == 200) {
              final data = jsonDecode(scanRes.body);
              if (data['status'] == 'success') {
                  item['Po_Scanned_Qty'] = data['received_qty'];
                  item['Scanned_Qty'] = data['received_qty'];
                  item['received_qty'] = data['received_qty'];
              }
            }
            
            // Fetch Damage Qty
            final dmgRes = await http.post(
              Uri.parse('$ipAddress/get_damage_qty/'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body)
            );
            
            if (dmgRes.statusCode == 200) {
              final data = jsonDecode(dmgRes.body);
              if (data['status'] == 'success') {
                  item['Po_Damage_QTY'] = data['damage_qty'];
                  item['Damage_Qty'] = data['damage_qty'];
              }
            }
          } catch (e) {
            print("Verification error for report item: $e");
          }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // Modern light grey
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          'Document History Tracker',
          style: TextStyle(
              color: Color(0xFF1E293B),
              fontWeight: FontWeight.bold,
              fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(
            child: isLoading
                ? _buildLoading()
                : searchError != null
                    ? _buildError()
                    : !hasSearched
                        ? _buildEmptyState()
                        : _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              offset: const Offset(0, 4),
              blurRadius: 10)
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _docNoController,
                decoration: const InputDecoration(
                  hintText: 'Enter Document No',
                  border: InputBorder.none,
                  prefixIcon: Icon(Icons.search, color: Colors.grey),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onSubmitted: (_) => _fetchHistory(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            onPressed: isLoading ? null : _fetchHistory,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1A237E),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            ),
            child: const Text('Search', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (containersData.isEmpty && shipmentHeader == null)
            const Center(child: Text("No records found for this Document.")),
          if (shipmentHeader != null || containersData.isNotEmpty) ...[
            _buildShipmentOverview(),
            const SizedBox(height: 20),
            _buildStatisticsGrid(),
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Icons.inventory_2_outlined,
                    color: Colors.blue[800], size: 20),
                const SizedBox(width: 8),
                Text(
                  'Container History ($totalContainers)',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF334155)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (containersData.isNotEmpty)
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: containersData.length,
                separatorBuilder: (c, i) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return _buildContainerCard(containersData[index]);
                },
              )
            else
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Center(
                    child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8)),
                  child: const Text("No Containers found for this Document.",
                      style: TextStyle(color: Colors.orange)),
                )),
              )
          ]
        ],
      ),
    );
  }

  Widget _buildShipmentOverview() {
    // Fallback values
    String supplier = shipmentHeader?['SUPPLIER_NAME'] ??
        shipmentHeader?['Supplier'] ??
        'Unknown Supplier';
    String date = shipmentHeader?['DATE'] ?? shipmentHeader?['Date'] ?? '-';
    String bayan = shipmentHeader?['BAYAN_NO'] ?? '-';
    String docNo = _docNoController.text.toUpperCase();

    // Attempt to get PO from header
    String poNo = shipmentHeader?['PO_NO'] ??
        shipmentHeader?['PO_NUMBER'] ??
        shipmentHeader?['Po_No'] ??
        '';

    // If not in header, check items (take the first one found)
    if (poNo.isEmpty && containersData.isNotEmpty) {
      for (var cont in containersData) {
        if (cont['items'] != null && (cont['items'] as List).isNotEmpty) {
          var item = (cont['items'] as List).first;
          poNo = item['PO_NO'] ?? item['PO_NUMBER'] ?? '';
          if (poNo.isNotEmpty) break;
        }
      }
    }
    if (poNo.isEmpty) poNo = '-';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)
          ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8)),
                child:
                    Icon(Icons.article, color: Colors.blue.shade800, size: 24),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(docNo,
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B))),
                  const Text('Document Number',
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2F1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: const Color(0xFF00695C).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shopping_bag_outlined,
                        size: 16, color: Color(0xFF00695C)),
                    const SizedBox(width: 6),
                    Text(
                      'PO: $poNo',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF00695C),
                          fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 30),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildDetailItem('Supplier', supplier)),
              Expanded(child: _buildDetailItem('Date', date)),
              Expanded(child: _buildDetailItem('Bayan No', bayan)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500,
                letterSpacing: 0.5)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155))),
      ],
    );
  }

  Widget _buildStatisticsGrid() {
    return Row(
      children: [
        _buildStatCard('Total Containers', totalContainers.toString(),
            Colors.blueGrey, Icons.grid_view),
        const SizedBox(width: 10),
        _buildStatCard('Finished', completedContainers.toString(), Colors.green,
            Icons.check_circle),
        const SizedBox(width: 10),
        _buildStatCard('In Progress', scanningContainers.toString(),
            Colors.blue, Icons.sync),
        const SizedBox(width: 10),
        _buildStatCard('Pending', pendingGatePass.toString(), Colors.orange,
            Icons.pending_actions),
      ],
    );
  }

  Widget _buildStatCard(
      String title, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: color.withOpacity(0.8))),
          ],
        ),
      ),
    );
  }

  Widget _buildContainerCard(Map<String, dynamic> data) {
    final statusColor = data['status_color'] as Color;
    final int currentStep = data['current_step'] ?? 0;

    bool hasGatePass = data['gate_pass_created'];
    String gpNo = data['gate_pass_no']?.toString() ?? '-';
    // Use the final display date which includes fallback
    String displayDate = data['display_date']?.toString() ?? '-';
    String condition = data['container_condition']?.toString() ?? '-';
    String poList = data['po_list'] ?? 'N/A';
    List items = data['items'] ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          childrenPadding:
              const EdgeInsets.only(bottom: 20, left: 20, right: 20),
          // Leading Icon
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child:
                Icon(Icons.inventory_2_outlined, color: statusColor, size: 24),
          ),
          // Title Section
          title: Text(
            '${data['container_no']}',
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFF1E293B)),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                'PO: $poList',
                style: const TextStyle(
                    fontSize: 12,
                    color: Colors.blueGrey,
                    fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              // Process Stepper
              Row(
                children: [
                   _buildStepDot(currentStep >= 1, hasGatePass ? "Gate Pass" : "Pending", Colors.blue),
                   _buildStepConnector(currentStep >= 2),
                   _buildStepDot(currentStep >= 2, "Cont. Status", Colors.orange), // Step 2: Container Status
                   _buildStepConnector(currentStep >= 3),
                   _buildStepDot(currentStep >= 3, "Scanning", Colors.purple), // Step 3: Scanning
                   _buildStepConnector(currentStep >= 4),
                   _buildStepDot(currentStep >= 4, "Finished", Colors.green), // Step 4: Finished
                ],
              )
            ],
          ),
          children: [
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Info Grid
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _buildInfoBlock(
                        "Gate Pass No",
                        hasGatePass ? gpNo : "Not Generated",
                        hasGatePass
                            ? Icons.receipt_long
                            : Icons.cancel_outlined,
                        hasGatePass ? Colors.black87 : Colors.orange)),
                Expanded(
                    child: _buildInfoBlock("Condition", condition,
                        Icons.assessment_outlined, Colors.black87)),
                Expanded(
                    child: _buildInfoBlock("Date", displayDate,
                        Icons.calendar_today, Colors.black87)),
                Expanded(
                    child: _buildInfoBlock("Total Items", "${items.length}",
                        Icons.list_alt, Colors.black87)),
              ],
            ),

            const SizedBox(height: 20),

            // Items Table
            _buildItemsTable(items),
          ],
        ),
      ),
    );
  }

  Widget _buildStepDot(bool isActive, String label, Color color) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? color : Colors.grey.shade300,
          ),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                color: isActive ? color : Colors.grey.shade400))
      ],
    );
  }

  Widget _buildStepConnector(bool isActive) {
    return Expanded(
      child: isActive
          ? const AnimatedLine(color: Colors.green)
          : Container(
              height: 2,
              color: Colors.grey.shade200,
              margin: const EdgeInsets.symmetric(horizontal: 4),
            ),
    );
  }

  Widget _buildInfoBlock(
      String label, String value, IconData icon, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: Colors.grey.shade500),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                    fontWeight: FontWeight.w500)),
          ],
        ),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.bold, color: valueColor)),
      ],
    );
  }

  // Placeholder for _buildGatePassSection to satisfy any lingering references, though we absorbed it into the card logic
  // If the previous code calls it, we should remove the call or keep this empty/deprecated.
  // Ideally, I removed the call in _buildContainerCard above.

  Widget _buildItemsTable(List items) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        width: double.infinity,
        decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red.shade100)),
        child: Center(
          child: Text(
            "No Product Details Available",
            style: TextStyle(color: Colors.red.shade400, fontSize: 12),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Product Details",
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Color(0xFF475569))),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              // Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(8)),
                ),
                child: const Row(
                  children: [
                    Expanded(
                        flex: 2,
                        child: Text("Item Code",
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold))),
                    Expanded(
                        flex: 3,
                        child: Text("Description",
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold))),
                    Expanded(
                        flex: 2,
                        child: Text("PO No",
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold))),
                    Expanded(
                        flex: 1,
                        child: Text("Qty",
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold),
                            textAlign: TextAlign.right)),
                  ],
                ),
              ),
              // Body
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length > 5 ? 5 : items.length, // Limit preview
                separatorBuilder: (c, i) =>
                    Divider(height: 1, color: Colors.grey.shade100),
                itemBuilder: (context, i) {
                  final item = items[i];
                  // Use standardized keys
                  String code = item['ITEM_CODE']?.toString() ?? '-';
                  String desc = item['ITEM_DESC']?.toString() ?? '-';
                  String qty = item['PO_QTY']?.toString() ?? '-';
                  String po = item['PO_NUMBER']?.toString() ??
                      item['PO_NO']?.toString() ??
                      '-';

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                            flex: 2,
                            child: Text(code,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500))),
                        Expanded(
                            flex: 3,
                            child: Text(desc,
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.grey),
                                overflow: TextOverflow.ellipsis)),
                        Expanded(
                            flex: 2,
                            child: Text(po,
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.blueGrey),
                                overflow: TextOverflow.ellipsis)),
                        Expanded(
                            flex: 1,
                            child: Text(qty,
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                                textAlign: TextAlign.right)),
                      ],
                    ),
                  );
                },
              ),
              if (items.length > 5)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      border:
                          Border(top: BorderSide(color: Colors.grey.shade100))),
                  child: Center(
                    child: Text(
                      "+ ${items.length - 5} more items",
                      style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue.shade700,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                )
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoading() => const Center(
      child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation(Color(0xFF1A237E))));

  Widget _buildEmptyState() => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_edu, size: 80, color: Colors.grey.shade200),
            const SizedBox(height: 16),
            Text("Enter a Document Number to view history",
                style: TextStyle(color: Colors.grey.shade400)),
          ],
        ),
      );

  Widget _buildError() => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline,
                  size: 48, color: Colors.redAccent),
              const SizedBox(height: 16),
              Text(searchError ?? 'Unknown Error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent)),
            ],
          ),
        ),
      );
}

class AnimatedLine extends StatefulWidget {
  final Color color;
  const AnimatedLine({super.key, required this.color});

  @override
  State<AnimatedLine> createState() => _AnimatedLineState();
}

class _AnimatedLineState extends State<AnimatedLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
        vsync: this, duration: const Duration(seconds: 1))
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1.0 + (_controller.value * 2), 0.0),
              end: Alignment(0.0 + (_controller.value * 2), 0.0),
              colors: [
                widget.color.withOpacity(0.2),
                widget.color,
                widget.color.withOpacity(0.2)
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

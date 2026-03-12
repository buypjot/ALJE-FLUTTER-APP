import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/mainsidebar/mainSidebar.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InboundReports extends StatefulWidget {
  const InboundReports({super.key});

  @override
  State<InboundReports> createState() => _InboundReportsState();
}

class _InboundReportsState extends State<InboundReports> {
  List<String> accessControl = [];
  Future<List<String>> fetchAccessControl() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? lableRoleIDList = prefs.getString('departmentid');
    String? salesloginnoStr = prefs.getString('salesloginno');

    final IpAddress = await getActiveIpAddress();

    final String url =
        "$IpAddress/New_Updated_get_submenu_list/$lableRoleIDList/$salesloginnoStr/";
    print("Fetching submenu list from: $url");

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        if (data.containsKey('submenu')) {
          // Update accessControl with fetched submenu list
          accessControl = List<String>.from(data['submenu']);
        }

        print("Fetched accessControl: $accessControl"); // Debugging output
      } else {
        print("Error: ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching submenu list: $e");
    }

    return accessControl; // ✅ Added return statement
  }

  void _navigateToPage(int pageIndex) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => MainSidebar(
          enabledItems: accessControl,
          initialPageIndex: pageIndex,
        ),
      ),
    );
  }



  @override
  void initState() {
    super.initState();
    fetchAccessControl();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Icon(Icons.analytics, color: Colors.blue[800], size: 22),
              const SizedBox(width: 8),
              Text(
                Responsive.isMobile(context) ? '' : 'Reports',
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
        toolbarHeight: 48,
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
      backgroundColor: Colors.grey[50],
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// ---------------- Row 1 ----------------
            Row(
              children: [
                // // Inbound Report
                // _buildReportCard(
                //   icon: Icons.inventory_2_outlined,
                //   label: 'Inbound Report',
                //   color: Colors.blue,
                //   pageIndex: 1011,
                // ),
                // Expense Report
                _buildReportCard(
                  icon: Icons.attach_money_outlined,
                  label: 'Expense Report',
                  color: Colors.green,
                  pageIndex: 1012,
                ),
                const SizedBox(width: 8),
                // Shipment Documents Report
                _buildReportCard(
                  icon: Icons.upload_file_outlined,
                  label: 'Shipment Documents Report',
                  color: Colors.orange,
                  pageIndex: 1015,
                ),
                const SizedBox(width: 8),
                _buildReportCard(
                  icon: Icons.local_shipping_outlined,
                  label: 'Shipment Container Details',
                  color: Colors.purple,
                  pageIndex: 1017, // ✅ set correct page index
                ),
              ],
            ),
            const SizedBox(height: 8),
            /// ---------------- Row 2 ----------------
            Row(
              children: [
                _buildReportCard(
                  icon: Icons.history_edu, // Use an appropriate icon
                  label: 'DocNo History Report',
                  color: Colors.teal,
                  pageIndex: 1027,
                ),
                // Add spacers for empty slots to maintain alignment if using Expanded
                const SizedBox(width: 8),
                const Spacer(),
                const SizedBox(width: 8),
                const Spacer(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Reusable card widget
  Widget _buildReportCard({
    required IconData icon,
    required String label,
    required Color color,
    required int pageIndex,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () => _navigateToPage(pageIndex),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Colors.white],
            ),
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.1),
                spreadRadius: 0.5,
                blurRadius: 3,
                offset: const Offset(0, 1.5),
              ),
            ],
            border: Border.all(
              color: color.withOpacity(0.2),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.2),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

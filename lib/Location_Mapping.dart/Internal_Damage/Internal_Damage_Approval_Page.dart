import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import '../../components/Responsive.dart';
import '../../components/ProfessionalLoadingDialog.dart';
import 'controllers/internal_damage_approval_controller.dart';

class InternalDamageApprovalPage extends StatelessWidget {
  const InternalDamageApprovalPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InternalDamageApprovalController(),
      child: Consumer<InternalDamageApprovalController>(
        builder: (context, controller, child) {
          return Scaffold(
            backgroundColor: Colors.grey[50],
            body: controller.isLoading
                ? _buildLoadingState()
                : controller.errorMessage.isNotEmpty
                    ? _buildErrorState(context, controller)
                    : controller.damageList.isEmpty
                        ? _buildEmptyState()
                        : Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Responsive.isDesktop(context)
                                ? _buildDesktopTable(context, controller)
                                : _buildMobileListView(context, controller),
                          ),
          );
        },
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Colors.blue.shade700),
          const SizedBox(height: 16),
          const Text("Loading approval requests...",
              style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildErrorState(
      BuildContext context, InternalDamageApprovalController controller) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
          const SizedBox(height: 16),
          Text(controller.errorMessage,
              style: const TextStyle(color: Colors.redAccent, fontSize: 16),
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: controller.fetchDamageDetails,
            icon: const Icon(Icons.refresh),
            label: const Text("Retry"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
          )
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline,
              size: 64, color: Colors.green.withOpacity(0.5)),
          const SizedBox(height: 16),
          const Text("No pending specific approvals found.",
              style: TextStyle(fontSize: 18, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildDesktopTable(
      BuildContext context, InternalDamageApprovalController controller) {
    return Container(
      width: double.infinity,
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minWidth: constraints.maxWidth),
                        child: DataTable(
                          headingRowColor:
                              MaterialStateProperty.all(Colors.grey.shade50),
                          headingTextStyle: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade800,
                              fontSize: 14),
                          dataRowHeight: 60,
                          dataRowColor:
                              MaterialStateProperty.resolveWith<Color?>(
                                  (Set<MaterialState> states) {
                            if (states.contains(MaterialState.selected))
                              return Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.08);
                            return null;
                          }),
                          columnSpacing: 20,
                          horizontalMargin: 12,
                          columns: const [
                            DataColumn(label: Text('Request ID')),
                            DataColumn(label: Text('Warehouse')),
                            DataColumn(label: Text('Requester')),
                            DataColumn(label: Text('Date')),
                            DataColumn(label: Text('Items')),
                            DataColumn(label: Text('Actions')),
                          ],
                          rows: controller.currentItems.map((item) {
                            return DataRow(cells: [
                              DataCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border:
                                        Border.all(color: Colors.blue.shade100),
                                  ),
                                  child: Text(
                                    item['Uniq_Id'] ?? 'N/A',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Colors.blue.shade700,
                                        fontSize: 13),
                                  ),
                                ),
                              ),
                              DataCell(Text(item['Warhouse_Name'] ?? '-',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500))),
                              DataCell(Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(item['Created_By'] ?? 'Unknown',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  if (item['WHR_Superuser_No'] != null &&
                                      item['WHR_Superuser_No']
                                          .toString()
                                          .isNotEmpty)
                                    Text(item['WHR_Superuser_No'],
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade500)),
                                ],
                              )),
                              DataCell(Text(formatDate(item['Created_date']),
                                  style:
                                      TextStyle(color: Colors.grey.shade700))),
                              DataCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.purple.shade50,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: Colors.purple.shade100),
                                  ),
                                  child: Text(
                                    "${item['item_count']} Items",
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.purple.shade700,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              DataCell(
                                Container(
                                  decoration: BoxDecoration(
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.blue.withOpacity(0.2),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2))
                                    ],
                                  ),
                                  child: ElevatedButton.icon(
                                    onPressed: () => _showApproveDialog(
                                        context, controller, item),
                                    icon: const Icon(Icons.visibility_outlined,
                                        size: 16),
                                    label: const Text("View Details"),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1976D2),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 12),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                  ),
                                ),
                              ),
                            ]);
                          }).toList(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(12)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Showing ${(controller.currentPage - 1) * controller.rowsPerPage + 1} to ${((controller.currentPage - 1) * controller.rowsPerPage) + controller.currentItems.length} of ${controller.damageList.length} entries",
                  style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 13,
                      fontWeight: FontWeight.w500),
                ),
                Row(
                  children: [
                    _buildPaginationButton(
                      icon: Icons.chevron_left,
                      onPressed: controller.currentPage > 1
                          ? () =>
                              controller.setPage(controller.currentPage - 1)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.blue.shade100)),
                      child: Text(
                        "Page ${controller.currentPage}",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade800),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _buildPaginationButton(
                      icon: Icons.chevron_right,
                      onPressed: controller.currentPage < controller.totalPages
                          ? () =>
                              controller.setPage(controller.currentPage + 1)
                          : null,
                    ),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPaginationButton(
      {required IconData icon, required VoidCallback? onPressed}) {
    bool isDisabled = onPressed == null;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isDisabled ? Colors.grey.shade100 : Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: isDisabled ? Colors.grey.shade200 : Colors.grey.shade300),
        ),
        child: Icon(
          icon,
          color: isDisabled ? Colors.grey.shade400 : Colors.grey.shade700,
          size: 20,
        ),
      ),
    );
  }

  Widget _buildMobileListView(
      BuildContext context, InternalDamageApprovalController controller) {
    return ListView.builder(
      itemCount: controller.damageList.length,
      itemBuilder: (context, index) {
        final item = controller.damageList[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2)),
            ],
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(12)),
                  border:
                      Border(bottom: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Text(
                        item['Uniq_Id'] ?? 'N/A',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Colors.blue.shade800),
                      ),
                    ),
                    Text(
                      formatDate(item['Created_date']),
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow(
                        Icons.store_mall_directory,
                        item['Warhouse_Name'] ?? 'Unknown Warehouse',
                        Colors.black87),
                    const SizedBox(height: 8),
                    _buildInfoRow(Icons.person, item['Created_By'] ?? 'Unknown',
                        Colors.black87),
                    const SizedBox(height: 12),
                    Divider(color: Colors.grey.shade100),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "${item['item_count']} Items",
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.purple.shade700),
                        ),
                        ElevatedButton(
                          onPressed: () =>
                              _showApproveDialog(context, controller, item),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 0),
                            minimumSize: const Size(80, 32),
                          ),
                          child: const Text("View Details"),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade400),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w500, color: color),
          ),
        ),
      ],
    );
  }

  String formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return "-";
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd MMM yyyy').format(date).toUpperCase();
    } catch (e) {
      return dateStr;
    }
  }

  void _showApproveDialog(BuildContext context,
      InternalDamageApprovalController controller, Map<String, dynamic> requestItem) {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            List<dynamic> allDetails = [];
            var rawDetails = requestItem['item_details'];

            if (rawDetails != null) {
              if (rawDetails is List) {
                allDetails = rawDetails;
              } else if (rawDetails is String) {
                try {
                  var decoded = json.decode(rawDetails);
                  if (decoded is List) {
                    allDetails = decoded;
                  }
                } catch (e) {
                  allDetails = [];
                }
              }
            }

            List<dynamic> pendingList = allDetails.where((item) {
              var status = item['Damage_Status'];
              return status == null || status.toString().isEmpty;
            }).toList();

            List<dynamic> approvalList = allDetails
                .where((item) =>
                    item['Damage_Status'] == 'Availabel' ||
                    item['Damage_Status'] == 'Approved')
                .toList();

            List<dynamic> damageList = allDetails
                .where((item) =>
                    item['Damage_Status'] == 'Damage' ||
                    item['Damage_Status'] == 'Reject')
                .toList();

            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: Responsive.isDesktop(context)
                    ? 900
                    : MediaQuery.of(context).size.width * 0.95,
                height: MediaQuery.of(context).size.height * 0.85,
                padding: const EdgeInsets.all(0),
                child: DefaultTabController(
                  length: 3,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16)),
                          border: Border(
                              bottom: BorderSide(color: Colors.grey.shade200)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Request Details",
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey.shade800)),
                                const SizedBox(height: 4),
                                Text("ID: ${requestItem['Uniq_Id']}",
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.blue.shade800)),
                              ],
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                              splashRadius: 20,
                            )
                          ],
                        ),
                      ),
                      Container(
                        color: Colors.white,
                        child: TabBar(
                          labelColor: Colors.blue.shade800,
                          unselectedLabelColor: Colors.grey.shade600,
                          indicatorColor: Colors.blue.shade800,
                          tabs: [
                            Tab(child: Text("Need To Approval (${pendingList.length})")),
                            Tab(child: Text("Approval (${approvalList.length})")),
                            Tab(child: Text("Damage (${damageList.length})")),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _buildDetailsList(context, controller, pendingList, setStateDialog),
                            _buildDetailsList(context, controller, approvalList, setStateDialog),
                            _buildDetailsList(context, controller, damageList, setStateDialog),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border(
                              top: BorderSide(color: Colors.grey.shade200)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text("Close"),
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDetailsList(BuildContext context,
      InternalDamageApprovalController controller, List<dynamic> details, StateSetter setStateDialog) {
    if (details.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text("No items in this category",
                style: TextStyle(color: Colors.grey.shade500)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: details.length,
      separatorBuilder: (ctx, i) => const Divider(height: 30),
      itemBuilder: (context, index) {
        final item = details[index];
        var rawImages = item['image_download_urls'];
        List<String> images = [];

        try {
          if (rawImages != null) {
            if (rawImages is List) {
              images = rawImages.map((e) => e.toString()).toList();
            } else if (rawImages is String) {
              String trimmed = rawImages.trim();
              if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
                var decoded = json.decode(trimmed);
                if (decoded is List) {
                  images = decoded.map((e) => e.toString()).toList();
                }
              } else if (trimmed.isNotEmpty) {
                images = [trimmed];
              }
            }
          }
        } catch (e) {
          print("Error parsing images: $e");
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: Colors.blue.shade50, shape: BoxShape.circle),
                  child: Text("${index + 1}",
                      style: TextStyle(
                          color: Colors.blue.shade800,
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['Item_Ddescription'] ?? 'No Description',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          _buildDetailTag("Item Code", item['Item_Code']),
                          _buildDetailTag("Product Code", item['Product_Code']),
                          _buildDetailTag("Serial", item['Serail_No'],
                              isHighlight: true),
                          _buildDetailTag("Location", item['Location_Code']),
                        ],
                      ),
                    ],
                  ),
                )
              ],
            ),
            const SizedBox(height: 16),
            if (images.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  itemBuilder: (context, imgIndex) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        onTap: () => _showFullImage(context, images[imgIndex]),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 100,
                            height: 100,
                            color: Colors.grey.shade100,
                            child: Image.network(
                              images[imgIndex],
                              fit: BoxFit.cover,
                              errorBuilder: (c, o, s) => const Icon(
                                  Icons.broken_image,
                                  color: Colors.grey),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              )
            else
              const Text(
                "No images attached.",
                style:
                    TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
              ),
            const SizedBox(height: 16),
            _buildActionSection(context, controller, item, setStateDialog),
          ],
        );
      },
    );
  }

  Widget _buildDetailTag(String label, String? value,
      {bool isHighlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isHighlight ? Colors.orange.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
            color: isHighlight ? Colors.orange.shade200 : Colors.grey.shade300),
      ),
      child: RichText(
        text: TextSpan(children: [
          TextSpan(
              text: "$label: ",
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11)),
          TextSpan(
              text: value ?? '-',
              style: TextStyle(
                  color: isHighlight
                      ? Colors.orange.shade900
                      : Colors.grey.shade800,
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _buildActionSection(BuildContext context,
      InternalDamageApprovalController controller,
      Map<String, dynamic> item, StateSetter setStateDialog) {
    String? status = item['Damage_Status'];

    if (status == null || status.isEmpty) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton.icon(
            onPressed: () => _confirmAndUpdateStatus(
                context, controller, item, "Approved", setStateDialog),
            icon: const Icon(Icons.check_circle_outline, color: Colors.green),
            label: const Text("Approve", style: TextStyle(color: Colors.green)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.green),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: () => _confirmAndUpdateStatus(
                context, controller, item, "Reject", setStateDialog),
            icon: const Icon(Icons.cancel_outlined, size: 18),
            label: const Text("Reject"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      );
    } else {
      bool isDamage = status == "Damage" || status == "Reject";
      bool isAvailable = status == "Availabel" || status == "Approved";

      Color statusColor = Colors.grey;
      IconData statusIcon = Icons.info;

      if (isDamage) {
        statusColor = Colors.red;
        statusIcon = Icons.error_outline;
      } else if (isAvailable) {
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
      }

      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: statusColor.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              statusIcon,
              color: statusColor,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              "Damage Status: $status",
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _confirmAndUpdateStatus(BuildContext context,
      InternalDamageApprovalController controller,
      Map<String, dynamic> item, String status,
      StateSetter setStateDialog) async {
    bool isDamage = status == "Damage" || status == "Reject";

    Color color = isDamage ? Colors.red : Colors.green.shade700;
    Color bgColor = isDamage ? Colors.red.shade50 : Colors.green.shade50;
    IconData icon =
        isDamage ? Icons.report_problem_rounded : Icons.check_circle_rounded;
    String actionLabel = isDamage ? "Reject Item" : "Approve Item";
    String actionVerb = isDamage ? "reject" : "approve";
    String targetStatus = isDamage ? "Damaged Rejected" : "Damaged Approved";

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          width: 350,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.rectangle,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10.0,
                offset: Offset(0.0, 10.0),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 40, color: color),
              ),
              const SizedBox(height: 20),
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Are you sure you want to $actionVerb this item Damage?\nIt will be marked as '$targetStatus'.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        "Cancel",
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        "Confirm",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirm == true) {
      ProfessionalLoadingDialog.show(context, message: "Updating status...");
      
      bool success = await controller.updateItemStatus(item, status);
      
      Navigator.pop(context); // Close loading

      if (success) {
          setStateDialog(() {}); // Rebuild dialog
          
          showDialog(
          context: context,
          builder: (ctx) => Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, color: Colors.green, size: 60),
                  const SizedBox(height: 16),
                  const Text(
                    "Success!",
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Item successfully marked as $status.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text("OK"),
                  )
                ],
              ),
            ),
          ),
        );
      } else {
         showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text("Error"),
              content: const Text("Failed to update status"),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx), child: const Text("OK"))
              ],
            ),
          );
      }
    }
  }

  void _showFullImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(
                imageUrl,
                loadingBuilder: (BuildContext context, Widget child,
                    ImageChunkEvent? loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                          : null,
                      color: Colors.white,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.broken_image,
                          color: Colors.white, size: 50),
                      const SizedBox(height: 8),
                      const Text("Failed to load image",
                          style: TextStyle(color: Colors.white)),
                    ],
                  );
                },
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}

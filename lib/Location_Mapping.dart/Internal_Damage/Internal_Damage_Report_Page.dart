import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import '../../components/Responsive.dart';
import '../../components/Style.dart';
import 'services/internal_damage_print_service.dart';
import 'controllers/internal_damage_report_controller.dart';

class InternalDamageReportPage extends StatelessWidget {
  const InternalDamageReportPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InternalDamageReportController(),
      child: Consumer<InternalDamageReportController>(
        builder: (context, controller, child) {
          return Scaffold(
            backgroundColor: Colors.grey[50],
            body: Column(
              children: [
                _buildFilterSection(context, controller),
                Expanded(
                  child: controller.isLoading
                      ? _buildLoadingState()
                      : controller.errorMessage.isNotEmpty
                          ? _buildErrorState(controller)
                          : controller.damageList.isEmpty
                              ? (controller.allDamageList.isNotEmpty
                                  ? _buildNoResultsFound()
                                  : _buildEmptyState())
                              : Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Responsive.isDesktop(context)
                                      ? _buildDesktopTable(context, controller)
                                      : _buildMobileListView(
                                          context, controller),
                                ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterSection(
      BuildContext context, InternalDamageReportController controller) {
    return LayoutBuilder(builder: (context, constraints) {
      bool isDesktop = Responsive.isDesktop(context);
      double width = constraints.maxWidth;

      double gap = 12.0;
      double padding = 16.0;
      double availableWidth = width - (padding * 2);

      double itemWidth;
      if (width < 600) {
        itemWidth = (availableWidth - gap) / 2;
      } else if (width < 900) {
        itemWidth = (availableWidth - (gap * 2)) / 3;
      } else {
        itemWidth = 180;
      }

      double itemHeight = 45.0;

      return Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: const Offset(0, 2))
          ],
        ),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Date Range
            _buildDateField(context, controller, controller.fromDateController,
                "From Date", true,
                width: itemWidth, height: itemHeight),
            _buildDateField(context, controller, controller.toDateController,
                "To Date", false,
                width: itemWidth, height: itemHeight),

            // Search by ID
            SizedBox(
              width: itemWidth,
              height: itemHeight,
              child: TextField(
                controller: controller.searchIdController,
                onChanged: (value) => controller.filterData(),
                decoration: _inputDecoration("Request ID", Icons.search),
                style: const TextStyle(fontSize: 13),
              ),
            ),

            // Search by Item Code
            SizedBox(
              width: itemWidth,
              height: itemHeight,
              child: TextField(
                controller: controller.searchItemCodeController,
                onChanged: (value) => controller.filterData(),
                decoration: _inputDecoration("Item Code", Icons.qr_code),
                style: const TextStyle(fontSize: 13),
              ),
            ),

            // Search Button
            SizedBox(
              width: itemWidth,
              height: itemHeight,
              child: ElevatedButton.icon(
                onPressed: controller.filterData,
                icon: const Icon(Icons.search, size: 18),
                label: const Text("Search"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: buttonColor,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),

            // Clear Button
            SizedBox(
              width: 45,
              height: itemHeight,
              child: Tooltip(
                message: "Clear Filters",
                child: OutlinedButton(
                  onPressed: controller.clearFilters,
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: Colors.red[700],
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Icon(Icons.clear, size: 20),
                ),
              ),
            ),

            // Export Button
            Container(
              width: itemWidth,
              height: itemHeight,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                      color: Colors.green.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2))
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () => controller.exportToExcel(context),
                icon: const Icon(Icons.download, size: 18),
                label: const Text("Export"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shadowColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.grey[600], fontSize: 13),
      hintText: "Search...",
      hintStyle: TextStyle(color: Colors.grey[400], fontSize: 13),
      prefixIcon: Icon(icon, size: 18, color: Colors.grey[500]),
      filled: true,
      fillColor: Colors.grey[50],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.blue.shade400, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
    );
  }

  Widget _buildDateField(
      BuildContext context,
      InternalDamageReportController controller,
      TextEditingController textController,
      String label,
      bool isFromDate,
      {required double width,
      required double height}) {
    return SizedBox(
      width: width,
      height: height,
      child: TextField(
        controller: textController,
        readOnly: true,
        onTap: () => controller.selectDate(context, isFromDate),
        decoration: _inputDecoration(label, Icons.calendar_today).copyWith(
          suffixIcon: Icon(Icons.arrow_drop_down, color: Colors.grey[600]),
          prefixIcon:
              Icon(Icons.calendar_today, size: 16, color: Colors.blue[700]),
        ),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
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
          const Text("Loading report details...",
              style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildErrorState(InternalDamageReportController controller) {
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

  Widget _buildNoResultsFound() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text("No results found matching your filters",
              style: TextStyle(color: Colors.grey.shade500, fontSize: 16)),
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
          const Text("No damage reports found.",
              style: TextStyle(fontSize: 18, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildDesktopTable(
      BuildContext context, InternalDamageReportController controller) {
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
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        boxShadow: [
                                          BoxShadow(
                                              color:
                                                  Colors.blue.withOpacity(0.2),
                                              blurRadius: 4,
                                              offset: const Offset(0, 2))
                                        ],
                                      ),
                                      child: ElevatedButton.icon(
                                        onPressed: () =>
                                            _showApproveDialog(context, item),
                                        icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 16),
                                        label: const Text("View Details"),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFF1976D2),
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
                                    const SizedBox(width: 8),
                                    Container(
                                      decoration: BoxDecoration(
                                        boxShadow: [
                                          BoxShadow(
                                              color: Colors.orange
                                                  .withOpacity(0.2),
                                              blurRadius: 4,
                                              offset: const Offset(0, 2))
                                        ],
                                      ),
                                      child: ElevatedButton.icon(
                                        onPressed: () =>
                                            _handleReprint(context, item),
                                        icon: const Icon(Icons.print, size: 16),
                                        label: const Text("Reprint"),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.orange,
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
                                  ],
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
                          ? () => controller.setPage(controller.currentPage - 1)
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
                          ? () => controller.setPage(controller.currentPage + 1)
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
      BuildContext context, InternalDamageReportController controller) {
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
                          onPressed: () => _showApproveDialog(context, item),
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
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _handleReprint(context, item),
                        icon: const Icon(Icons.print, size: 16),
                        label: const Text("Reprint Report"),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orange,
                          side: const BorderSide(color: Colors.orange),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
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

  void _showApproveDialog(
      BuildContext context, Map<String, dynamic> requestItem) {
    showDialog(
      context: context,
      builder: (context) {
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

        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: Responsive.isDesktop(context)
                ? 900
                : MediaQuery.of(context).size.width * 0.95,
            height: MediaQuery.of(context).size.height * 0.85,
            padding: const EdgeInsets.all(0),
            child: Column(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(16)),
                    border:
                        Border(bottom: BorderSide(color: Colors.grey.shade200)),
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
                                  fontSize: 12, color: Colors.blue.shade800)),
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
                Expanded(
                  child: _buildDetailsList(context, allDetails),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border:
                        Border(top: BorderSide(color: Colors.grey.shade200)),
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
        );
      },
    );
  }

  Widget _buildDetailsList(BuildContext context, List<dynamic> details) {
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
            _buildActionSection(item),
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

  Widget _buildActionSection(Map<String, dynamic> item) {
    String? status = item['Damage_Status'];

    if (status == null || status.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.hourglass_empty,
              color: Colors.orange,
              size: 20,
            ),
            const SizedBox(width: 8),
            const Text(
              "Status: Need to Approval",
              style: TextStyle(
                color: Colors.orange,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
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

  void _handleReprint(BuildContext context, Map<String, dynamic> report) async {
    try {
      // 1. Parse Item Details
      List<dynamic> items = [];
      var rawDetails = report['item_details'];
      if (rawDetails != null) {
        if (rawDetails is List) {
          items = rawDetails;
        } else if (rawDetails is String) {
          try {
            items = json.decode(rawDetails);
          } catch (e) {
            print("Error parsing item details for reprint: $e");
          }
        }
      }

      // 2. Map items to Print Service structure
      List<Map<String, dynamic>> printItems = items.map((item) {
        // Extract images
        List<dynamic> images = [];
        var rawImages = item['image_download_urls'];
        try {
          if (rawImages != null) {
            if (rawImages is List) {
              images = rawImages;
            } else if (rawImages is String) {
              String trimmed = rawImages.trim();
              if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
                var decoded = json.decode(trimmed);
                if (decoded is List) images = decoded;
              } else if (trimmed.isNotEmpty) {
                images = [trimmed];
              }
            }
          }
        } catch (e) {
          print("Error parsing images for reprint item: $e");
        }

        return {
          "location_code": item['Location_Code'],
          "product_code": item['Product_Code'],
          "item_code": item['Item_Code'],
          "description": item['Item_Ddescription'],
          "serial_no": item['Serail_No'],
          "images": images, // Pass List of Strings (URLs)
        };
      }).toList();

      // 3. Call Print Service
      await InternalDamagePrintService().printDamageReport(
        items: printItems,
        username: report['Created_By'] ?? 'Unknown',
        userRole: 'Reprint', // Or fetch actual role if available
        userNo:
            report['User_No'] ?? '', // Assuming User_No is available or empty
        requestId: report['Uniq_Id'] ?? 'N/A',
        createdDate: formatDate(report['Created_date']),
      );
    } catch (e) {
      print("Error initiating reprint: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Error generating reprint: $e"),
            backgroundColor: Colors.red),
      );
    }
  }
}

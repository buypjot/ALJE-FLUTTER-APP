import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../Database/IpAddress.dart';
import 'services/internal_damage_print_service.dart';

import '../../components/ProfessionalLoadingDialog.dart';
import '../../components/Responsive.dart';
import 'Internal_Damage_Approval_Page.dart';
import 'Internal_Damage_Report_Page.dart';
import 'controllers/internal_damage_main_controller.dart';

class Inter_Damage_Main_page extends StatefulWidget {
  final String topbarname;
  const Inter_Damage_Main_page({super.key, required this.topbarname});

  @override
  State<Inter_Damage_Main_page> createState() => _Inter_Damage_Main_pageState();
}

class _Inter_Damage_Main_pageState extends State<Inter_Damage_Main_page> {
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => InternalDamageMainController(),
      child: Consumer<InternalDamageMainController>(
        builder: (context, controller, child) {
          return _buildPageContent(context, controller);
        },
      ),
    );
  }

  Widget _buildPageContent(
      BuildContext context, InternalDamageMainController controller) {
    return Container(
      color: Colors.grey[50],
      child: Column(
        children: [
          if (Responsive.isDesktop(context))
            Padding(
              padding: const EdgeInsets.all(5),
              child: Container(
                decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2))
                    ]),
                padding:
                    const EdgeInsets.only(top: 5, bottom: 5, left: 5, right: 5),
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(children: [
                        Container(
                            decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.all(8),
                            child: const Icon(Icons.broken_image_outlined,
                                size: 28, color: Colors.blue)),
                        const SizedBox(width: 16),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.topbarname,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold))
                            ]),
                      ]),
                      Row(children: [
                        Image.asset("assets/images/user.png",
                            height: 40, width: 40, fit: BoxFit.cover),
                        const SizedBox(width: 12),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(controller.loginusername,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black)),
                              const SizedBox(height: 2),
                              Text(
                                  "${controller.loginuserroel} (${controller.Loginuserno})",
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                            ]),
                        const SizedBox(width: 10),
                      ]),
                    ]),
              ),
            ),
          Expanded(
            child: DefaultTabController(
              length: saveloginrole == "WHR SuperUser" ? 3 : 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      height: 45,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade100),
                      ),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.center,
                        indicator: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        labelColor: Colors.blue.shade900,
                        unselectedLabelColor: Colors.grey.shade600,
                        indicatorSize: TabBarIndicatorSize.tab,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13),
                        tabs: [
                          const Tab(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.broken_image_outlined, size: 20),
                                  SizedBox(width: 8),
                                  Text("Internal Damage"),
                                ],
                              ),
                            ),
                          ),
                          if (saveloginrole == "WHR SuperUser") ...[
                            const Tab(
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.sync_alt, size: 20),
                                    SizedBox(width: 8),
                                    Text("Internal Damage Approval"),
                                  ],
                                ),
                              ),
                            ),
                            const Tab(
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.assignment, size: 20),
                                    SizedBox(width: 8),
                                    Text("Inter damage Report view"),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: TabBarView(
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          _buildInternalDamageTab(context, controller),
                          if (saveloginrole == "WHR SuperUser") ...[
                            const InternalDamageApprovalPage(),
                            const InternalDamageReportPage(),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInternalDamageTab(
      BuildContext context, InternalDamageMainController controller) {
    if (Responsive.isDesktop(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                _buildModernModeSelector(controller),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (controller.searchMode == 'Product Code') ...[
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: controller.productCodeController,
                      label: "Product Code",
                      onScanTap: () =>
                          _openScanner(context, controller, "Product Code"),
                      onSubmitted: (val) async {
                        final barcode = val.trim();

                        if (barcode.isEmpty) return;

                        try {
                          final data = await controller.fetchItemDetails(
                            type: 'barcode',
                            value: barcode,
                          );

                          debugPrint("API Response: $data");

                          if (data == null) {
                            debugPrint("No data received");
                            return;
                          }

                          final serialStatus =
                              data['serial_status']?.toString();

                          debugPrint("Serial Status => $serialStatus");

                          if (serialStatus == 'Y') {
                            // 🔹 Serial item → move focus to serial number field
                            FocusScope.of(context)
                                .requestFocus(controller.serialNoFocusNode);
                          } else {
                            // 🔹 Non-serial item → add directly
                            controller.serialNoController.text = "null";
                            _handleManualAdd(context, controller);
                          }
                        } catch (e, stack) {
                          debugPrint("Error in onSubmitted: $e");
                          debugPrint("StackTrace: $stack");
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: controller.serialNoController,
                      focusNode: controller.serialNoFocusNode,
                      label: "Serial No",
                      onScanTap: () =>
                          _openScanner(context, controller, "Serial No"),
                      onSubmitted: (val) {
                        if (val.isNotEmpty) {
                          _handleManualAdd(context, controller);
                        }
                      },
                    ),
                  ),
                ] else ...[
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: controller.manualItemCodeController,
                      label: "Item Code",
                      onScanTap: () {},
                      isScannerVisible: false,
                      customSuffixIcon: IconButton(
                        icon: const Icon(Icons.search, color: Colors.blue),
                        onPressed: () {
                          if (controller
                              .manualItemCodeController.text.isNotEmpty) {
                            controller
                                .fetchItemDetails(
                              type: 'itemcode',
                              value: controller.manualItemCodeController.text,
                            )
                                .then((data) {
                              if (data != null) {
                                // ✅ PRINT SERIAL STATUS
                                print(
                                    "Serial Status: ${data['serial_status']}");

                                if (data['serial_status'] == 'Y') {
                                  FocusScope.of(context).requestFocus(
                                      controller.serialNoFocusNode);
                                } else {
                                  controller.serialNoController.text = "null";
                                  _handleManualAdd(context, controller);
                                }
                              } else {
                                print("No data received");
                              }
                            });
                          } else {
                            print("Item code is empty");
                          }
                        },
                      ),
                      onSubmitted: (val) {
                        if (val.isNotEmpty) {
                          controller
                              .fetchItemDetails(
                            type: 'itemcode',
                            value: controller.manualItemCodeController.text,
                          )
                              .then((data) {
                            if (data != null) {
                              // ✅ PRINT SERIAL STATUS
                              print("Serial Status: ${data['serial_status']}");

                              if (data['serial_status'] == 'Y') {
                                FocusScope.of(context)
                                    .requestFocus(controller.serialNoFocusNode);
                              } else {
                                controller.serialNoController.text = "null";
                                _handleManualAdd(context, controller);
                              }
                            } else {
                              print("No data received");
                            }
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 2,
                    child: IgnorePointer(
                      ignoring: true,
                      child: _buildTextFieldWithScan(
                        controller: controller.productCodeController,
                        label: "Product Code",
                        onScanTap: () {},
                        isScannerVisible: false,
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    flex: 2,
                    child: _buildTextFieldWithScan(
                      controller: controller.serialNoController,
                      focusNode: controller.serialNoFocusNode,
                      label: "Serial No",
                      onScanTap: () =>
                          _openScanner(context, controller, "Serial No"),
                      onSubmitted: (val) {
                        if (val.isNotEmpty) {
                          _handleManualAdd(context, controller);
                        }
                      },
                    ),
                  ),
                ],
                const SizedBox(width: 15),
                Container(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () => _handleManualAdd(context, controller),
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text("Add Item"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.withOpacity(0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        border: Border(
                            bottom: BorderSide(color: Colors.grey.shade200)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.list_alt,
                              color: Colors.blue.shade700, size: 22),
                          const SizedBox(width: 10),
                          const Text(
                            "Scanned Details",
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Theme(
                            data: Theme.of(context)
                                .copyWith(dividerColor: Colors.grey.shade200),
                            child: DataTable(
                              headingRowColor: MaterialStateProperty.all(
                                  const Color(0xFFF8FAFC)),
                              headingTextStyle: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF475569),
                                  fontSize: 13),
                              dataRowColor:
                                  MaterialStateProperty.all(Colors.white),
                              headingRowHeight: 48,
                              dataRowHeight: 60,
                              columnSpacing: 28,
                              dividerThickness: 1,
                              border: TableBorder(
                                horizontalInside: BorderSide(
                                    color: Colors.grey.shade100, width: 1),
                              ),
                              columns: const [
                                DataColumn(label: Text("Location Code")),
                                DataColumn(label: Text("Product Code")),
                                DataColumn(label: Text("Item Code")),
                                DataColumn(label: Text("Description")),
                                DataColumn(label: Text("Serial No")),
                                DataColumn(label: Text("Franchise")),
                                DataColumn(label: Text("Item Class")),
                                DataColumn(label: Text("SubClass")),
                                DataColumn(label: Text("Part")),
                                DataColumn(label: Text("CBM")),
                                DataColumn(label: Text("Evidence")),
                              ],
                              rows: controller.addedItems.map((item) {
                                return DataRow(cells: [
                                  DataCell(Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(4)),
                                    child: Text(item['location_code'] ?? '',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.blue.shade800,
                                            fontSize: 12)),
                                  )),
                                  DataCell(Text(item['product_code'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['item_code'] ?? '',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13))),
                                  DataCell(Container(
                                    width: 180,
                                    child: Text(item['description'] ?? '',
                                        style: const TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis),
                                  )),
                                  DataCell(Text(item['serial_no'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['franchise'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['item_class'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['subclass'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['part'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(Text(item['cbm'] ?? '',
                                      style: const TextStyle(fontSize: 13))),
                                  DataCell(
                                    InkWell(
                                      onTap: () => _showImageViewer(
                                          context,
                                          item,
                                          () => controller
                                              .notifyListeners()), // Force update
                                      borderRadius: BorderRadius.circular(4),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: Colors.purple.shade50,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                              color: Colors.purple.shade100),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.visibility_outlined,
                                                size: 16,
                                                color: Colors.purple.shade700),
                                            const SizedBox(width: 6),
                                            Text(
                                              ((item['images'] as List?)
                                                          ?.isEmpty ??
                                                      true)
                                                  ? "Add Photos"
                                                  : "View (${(item['images'] as List).length})",
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      Colors.purple.shade800),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ]);
                              }).toList(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (controller.addedItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(40.0),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.assignment_outlined,
                                  size: 48, color: Colors.grey[300]),
                              const SizedBox(height: 10),
                              Text("No items scanned yet.",
                                  style:
                                      TextStyle(color: Colors.grey.shade400)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),
          Align(
            alignment: Alignment.centerRight,
            child: SizedBox(
              width: 200,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: controller.addedItems.isEmpty
                    ? null
                    : () => _submitInternalDamageDetails(context, controller),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text("Submit / Save"),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
              ),
            ),
          )
        ],
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildModernModeSelector(controller),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                    color: Colors.grey.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  controller.searchMode == 'Product Code'
                      ? "Scan Items (Product Code)"
                      : "Enter Item Code",
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 15),
                if (controller.searchMode == 'Product Code')
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextFieldWithScan(
                          controller: controller.productCodeController,
                          label: "Product Code",
                          onScanTap: () =>
                              _openScanner(context, controller, "Product Code"),
                          onSubmitted: (val) {
                            if (val.isNotEmpty) {
                              controller
                                  .fetchItemDetails(type: 'barcode', value: val)
                                  .then((data) {
                                if (data != null) {
                                  print(
                                      "Product Code ${data['serial_status']}");

                                  if (data['serial_status'] == 'Y') {
                                    FocusScope.of(context).requestFocus(
                                        controller.serialNoFocusNode);
                                  } else {
                                    controller.serialNoController.text = "null";
                                    _handleManualAdd(context, controller);
                                  }
                                }
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: _buildTextFieldWithScan(
                          controller: controller.serialNoController,
                          focusNode: controller.serialNoFocusNode,
                          label: "Serial No",
                          onScanTap: () =>
                              _openScanner(context, controller, "Serial No"),
                          onSubmitted: (val) {
                            if (val.isNotEmpty) {
                              _handleManualAdd(context, controller);
                            }
                          },
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextFieldWithScan(
                              controller: controller.manualItemCodeController,
                              label: "Item Code",
                              onScanTap: () {},
                              isScannerVisible: false,
                              customSuffixIcon: IconButton(
                                icon: const Icon(Icons.search,
                                    color: Colors.blue),
                                onPressed: () {
                                  if (controller.manualItemCodeController.text
                                      .isNotEmpty) {
                                    controller
                                        .fetchItemDetails(
                                      type: 'itemcode',
                                      value: controller
                                          .manualItemCodeController.text,
                                    )
                                        .then((data) {
                                      if (data != null) {
                                        // ✅ PRINT SERIAL STATUS
                                        print(
                                            "Serial Status: ${data['serial_status']}");

                                        if (data['serial_status'] == 'Y') {
                                          FocusScope.of(context).requestFocus(
                                              controller.serialNoFocusNode);
                                        } else {
                                          controller.serialNoController.text =
                                              "null";
                                          _handleManualAdd(context, controller);
                                        }
                                      } else {
                                        print("No data received");
                                      }
                                    });
                                  } else {
                                    print("Item code is empty");
                                  }
                                },
                              ),
                              onSubmitted: (val) {
                                if (val.isNotEmpty) {
                                  controller
                                      .fetchItemDetails(
                                    type: 'itemcode',
                                    value: controller
                                        .manualItemCodeController.text,
                                  )
                                      .then((data) {
                                    if (data != null) {
                                      // ✅ PRINT SERIAL STATUS
                                      print(
                                          "Serial Status: ${data['serial_status']}");

                                      if (data['serial_status'] == 'Y') {
                                        FocusScope.of(context).requestFocus(
                                            controller.serialNoFocusNode);
                                      } else {
                                        controller.serialNoController.text =
                                            "null";
                                        _handleManualAdd(context, controller);
                                      }
                                    } else {
                                      print("No data received");
                                    }
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          Expanded(
                            child: IgnorePointer(
                              ignoring: true,
                              child: _buildTextFieldWithScan(
                                controller: controller.productCodeController,
                                label: "Product Codee",
                                onScanTap: () {},
                                isScannerVisible: false,
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: _buildTextFieldWithScan(
                              controller: controller.serialNoController,
                              focusNode: controller.serialNoFocusNode,
                              label: "Serial No",
                              onScanTap: () => _openScanner(
                                  context, controller, "Serial No"),
                              onSubmitted: (val) {
                                if (val.isNotEmpty) {
                                  _handleManualAdd(context, controller);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                const SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _handleManualAdd(context, controller),
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text("Add Item"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          Container(
            decoration: BoxDecoration(
              color: Colors.grey[50],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  "Scanned Details",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                controller.addedItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined,
                                size: 48, color: Colors.grey[300]),
                            const SizedBox(height: 10),
                            Text("No items scanned yet.",
                                style: TextStyle(color: Colors.grey[500])),
                          ],
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: controller.addedItems.length,
                        itemBuilder: (context, index) {
                          return _buildMobileItemCard(context, controller,
                              controller.addedItems[index]);
                        },
                      ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: (controller.addedItems.isEmpty ||
                        controller.isProcessing)
                    ? null
                    : () => _submitInternalDamageDetails(context, controller),
                icon: const Icon(Icons.check_circle_outline),
                label: Text(controller.isProcessing
                    ? "Processing...."
                    : "Submit / Save"),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    disabledForegroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
              ),
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildTextFieldWithScan({
    required TextEditingController controller,
    required String label,
    required VoidCallback onScanTap,
    FocusNode? focusNode,
    Function(String)? onSubmitted,
    bool isScannerVisible = true,
    Widget? customSuffixIcon,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        hintText: isScannerVisible ? "Enter/Scan $label" : "Enter $label",
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        suffixIcon: customSuffixIcon ??
            (isScannerVisible
                ? IconButton(
                    icon: const Icon(Icons.qr_code_scanner, color: Colors.blue),
                    onPressed: onScanTap,
                  )
                : null),
      ),
    );
  }

  Widget _buildModernModeSelector(InternalDamageMainController controller) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeSegment(controller, "Product Code"),
          _buildModeSegment(controller, "Item Code"),
        ],
      ),
    );
  }

  Widget _buildModeSegment(
      InternalDamageMainController controller, String mode) {
    final bool isSelected = controller.searchMode == mode;
    return GestureDetector(
      onTap: () {
        controller.setSearchMode(mode);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        child: Text(
          mode,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.blue.shade800 : Colors.grey.shade600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Future<void> _handleManualAdd(
    BuildContext context,
    InternalDamageMainController controller,
  ) async {
    final String productCode = controller.productCodeController.text.trim();

    final String serialNo = controller.serialNoController.text.trim().isEmpty ||
            controller.serialNoController.text == 'No Serial No'
        ? "null"
        : controller.serialNoController.text.trim();

    // 🔴 Product Code Validation
    if (productCode.isEmpty) {
      _showSnackBar(context, "Please enter Product Code", Colors.red);
      return;
    }

    // 🔍 Fetch item details if missing
    if (controller.itemCodeController.text.isEmpty) {
      await controller.fetchItemDetails(type: 'barcode', value: productCode);
    }

    // ❌ Invalid Item
    if (controller.itemCodeController.text.isEmpty) {
      _showSnackBar(context, "Invalid Item / Product Code", Colors.red);
      return;
    }

    // ⚠️ Serial required check
    if (controller.SerialNoStatusController.text == 'Y' && serialNo == "null") {
      _showSnackBar(
        context,
        "Serial No is required for this item (Serialized)",
        Colors.orange,
      );
      return;
    }

    // 📦 Item Data
    final Map<String, dynamic> itemData = {
      "product_barcode": productCode,
      "item_code": controller.itemCodeController.text,
      "description": controller.itemDetailsController.text,
      "franchise": controller.FranchiseController.text,
      "item_class": controller.ItemClassController.text,
      "subclass": controller.SubClassController.text,
      "product_parts": controller.Product_PartsController.text,
      "Cubic_Meter": controller.ItemMeasurementController.text,
    };

    // ⏳ Check location
    ProfessionalLoadingDialog.show(
      context,
      message: "Checking Location...",
    );

    List<dynamic>? locations =
        await controller.checkItemLocation(itemData, serialNo);

    Navigator.pop(context); // close loader

    // ✅ Always open dialog
    final List<Map<String, dynamic>> safeLocations =
        (locations ?? []).cast<Map<String, dynamic>>();

    _showLocationSelectionDialog(
      context,
      controller,
      itemData,
      serialNo,
      safeLocations,
    );
  }

  void _showLocationSelectionDialog(
      BuildContext context,
      InternalDamageMainController controller,
      Map<String, dynamic> itemData,
      String serialNo,
      List<dynamic> locations) {
    Map<String, dynamic>? initialSelection;
    bool hasTrueStatus = false;

    for (var loc in locations) {
      if (loc['status'] == true) {
        initialSelection = loc;
        hasTrueStatus = true;
        break;
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        Map<String, dynamic>? selectedLocation = initialSelection;
        List<PlatformFile> selectedImages = [];
        TextEditingController remarksController = TextEditingController();

        return StatefulBuilder(builder: (context, setDialogState) {
          bool canConfirm =
              selectedLocation != null && selectedImages.isNotEmpty;

          bool isUnknownSelected =
              selectedLocation?['location_code'] == 'Unknown';

          // Responsive width calculation
          double screenWidth = MediaQuery.of(context).size.width;
          double dialogWidth = screenWidth > 550 ? 500 : screenWidth * 0.9;

          return Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Container(
              width: dialogWidth,
              padding:
                  const EdgeInsets.all(20), // Reduced buffer for small screens
              // Constrain max height to avoid full screen on tablets if content is short
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Header (Fixed) ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "Select Item Location",
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // --- Scrollable Content ---
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Unknown Location Section
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 15),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isUnknownSelected
                                  ? Colors.red.shade50
                                  : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isUnknownSelected
                                    ? Colors.red.shade300
                                    : Colors.amber.shade200,
                                width: isUnknownSelected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      isUnknownSelected
                                          ? Icons.warning_amber_rounded
                                          : Icons.info_outline,
                                      size: 20,
                                      color: isUnknownSelected
                                          ? Colors.red.shade800
                                          : Colors.amber.shade900,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      isUnknownSelected
                                          ? "Unknown Location Selected"
                                          : "Location not Unknown?",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isUnknownSelected
                                              ? Colors.red.shade900
                                              : Colors.amber.shade900),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed: () {
                                      setDialogState(() {
                                        selectedLocation = {
                                          'location_code': 'Unknown',
                                          'status': false
                                        };
                                      });
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: isUnknownSelected
                                          ? Colors.white
                                          : Colors.transparent,
                                      foregroundColor: isUnknownSelected
                                          ? Colors.red.shade800
                                          : Colors.grey[800],
                                      side: BorderSide(
                                          color: isUnknownSelected
                                              ? Colors.red.shade300
                                              : Colors.amber.shade300,
                                          width: 1),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(6)),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (isUnknownSelected)
                                          const Icon(Icons.check_circle,
                                              size: 18, color: Colors.red),
                                        if (isUnknownSelected)
                                          const SizedBox(width: 6),
                                        Text(
                                            isUnknownSelected
                                                ? "Selected: Unknown"
                                                : "Select 'Unknown Location'",
                                            style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: isUnknownSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.normal)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Text(
                            "Item: ${itemData['item_code']}",
                            style: TextStyle(
                                color: Colors.grey[800],
                                fontWeight: FontWeight.w600),
                          ),
                          Text(
                            "Serial: $serialNo",
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 13),
                          ),
                          const SizedBox(height: 15),
                          // Remarks Section
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            child: TextField(
                              controller: remarksController,
                              maxLines: 2,
                              minLines: 1,
                              style: const TextStyle(fontSize: 14),
                              decoration: InputDecoration(
                                hintText: "Add remarks (optional)...",
                                hintStyle: TextStyle(color: Colors.grey[500]),
                                border: InputBorder.none,
                                icon: Icon(Icons.note_alt_outlined,
                                    size: 20, color: Colors.grey[500]),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Location Cards
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: locations.map((loc) {
                                bool isTrue = loc['status'] == true;
                                bool isSelected = selectedLocation == loc;
                                String locationCode =
                                    loc['location_code'] ?? "Unknown";
                                bool isDisabled = hasTrueStatus && !isTrue;

                                return InkWell(
                                  onTap: isDisabled
                                      ? null
                                      : () {
                                          setDialogState(() {
                                            selectedLocation = loc;
                                          });
                                        },
                                  borderRadius: BorderRadius.circular(8),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: (dialogWidth - 60) / 2 -
                                        5, // 2 columns approx
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12, horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.blue.withOpacity(0.08)
                                          : (isDisabled
                                              ? Colors.grey[100]
                                              : Colors.white),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.blue
                                            : (isTrue
                                                ? Colors.green
                                                : Colors.grey.shade300),
                                        width: isSelected || isTrue ? 2 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          isTrue
                                              ? Icons.check_circle
                                              : (isSelected
                                                  ? Icons.radio_button_checked
                                                  : Icons.location_on_outlined),
                                          color: isTrue
                                              ? Colors.green
                                              : (isSelected
                                                  ? Colors.blue
                                                  : Colors.grey),
                                          size: 24,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          locationCode,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isDisabled
                                                ? Colors.grey
                                                : Colors.black87,
                                          ),
                                        ),
                                        if (isTrue)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              "Recommended",
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.green.shade700,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          )
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 15),

                          // Image Upload Section
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(11),
                                        topRight: Radius.circular(11)),
                                    border: Border(
                                        bottom: BorderSide(
                                            color: Colors.grey.shade200)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.camera_alt_outlined,
                                              size: 18,
                                              color: Colors.grey[700]),
                                          const SizedBox(width: 8),
                                          Text("Damage Evidence",
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.grey[800])),
                                        ],
                                      ),
                                      if (selectedImages.isNotEmpty)
                                        Text(
                                          "${selectedImages.length} images",
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.blue.shade700,
                                              fontWeight: FontWeight.bold),
                                        )
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (selectedImages.isEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 12),
                                          child: Text(
                                            "Note: You must upload at least one image of the damage to proceed.",
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.red.shade700,
                                                fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                      GridView.builder(
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3,
                                          crossAxisSpacing: 10,
                                          mainAxisSpacing: 10,
                                          childAspectRatio: 1,
                                        ),
                                        itemCount: selectedImages.length + 1,
                                        itemBuilder: (context, index) {
                                          if (index == selectedImages.length) {
                                            // Add Button
                                            return InkWell(
                                              onTap: () {
                                                showModalBottomSheet(
                                                    context: context,
                                                    shape:
                                                        const RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.vertical(
                                                              top: Radius
                                                                  .circular(
                                                                      20)),
                                                    ),
                                                    builder: (BuildContext bc) {
                                                      return SafeArea(
                                                        child: Wrap(
                                                          children: <Widget>[
                                                            ListTile(
                                                                leading: const Icon(
                                                                    Icons
                                                                        .photo_library,
                                                                    color: Colors
                                                                        .blue),
                                                                title: const Text(
                                                                    'Photo Library'),
                                                                onTap:
                                                                    () async {
                                                                  Navigator.of(
                                                                          context)
                                                                      .pop();
                                                                  try {
                                                                    FilePickerResult?
                                                                        result =
                                                                        await FilePicker
                                                                            .platform
                                                                            .pickFiles(
                                                                      type: FileType
                                                                          .image,
                                                                      allowMultiple:
                                                                          true,
                                                                    );
                                                                    if (result !=
                                                                        null) {
                                                                      setDialogState(
                                                                          () {
                                                                        selectedImages
                                                                            .addAll(result.files);
                                                                      });
                                                                    }
                                                                  } catch (e) {
                                                                    print(
                                                                        "Error picking files: $e");
                                                                  }
                                                                }),
                                                            ListTile(
                                                              leading: const Icon(
                                                                  Icons
                                                                      .photo_camera,
                                                                  color: Colors
                                                                      .blue),
                                                              title: const Text(
                                                                  'Camera'),
                                                              onTap: () async {
                                                                Navigator.of(
                                                                        context)
                                                                    .pop();
                                                                try {
                                                                  final ImagePicker
                                                                      picker =
                                                                      ImagePicker();
                                                                  final XFile?
                                                                      photo =
                                                                      await picker.pickImage(
                                                                          source:
                                                                              ImageSource.camera);
                                                                  if (photo !=
                                                                      null) {
                                                                    int size = await File(
                                                                            photo.path)
                                                                        .length();
                                                                    setDialogState(
                                                                        () {
                                                                      selectedImages
                                                                          .add(
                                                                              PlatformFile(
                                                                        name: photo
                                                                            .name,
                                                                        path: photo
                                                                            .path,
                                                                        size:
                                                                            size,
                                                                      ));
                                                                    });
                                                                  }
                                                                } catch (e) {
                                                                  print(
                                                                      "Error taking photo: $e");
                                                                }
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    });
                                              },
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.blue.shade50,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: Colors.blue.shade200,
                                                  ),
                                                ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Icon(
                                                        Icons
                                                            .add_a_photo_outlined,
                                                        color: Colors
                                                            .blue.shade700),
                                                    const SizedBox(height: 4),
                                                    Text("Add",
                                                        style: TextStyle(
                                                            color: Colors
                                                                .blue.shade700,
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight
                                                                    .bold)),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }

                                          final file = selectedImages[index];
                                          return Stack(
                                            children: [
                                              Container(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                      color:
                                                          Colors.grey.shade300),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: SizedBox(
                                                    width: double.infinity,
                                                    height: double.infinity,
                                                    child: (file.bytes != null)
                                                        ? Image.memory(
                                                            file.bytes!,
                                                            fit: BoxFit.cover)
                                                        : (file.path != null
                                                            ? Image.file(
                                                                File(
                                                                    file.path!),
                                                                fit: BoxFit
                                                                    .cover)
                                                            : const Center(
                                                                child: Icon(Icons
                                                                    .image_not_supported))),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                right: 4,
                                                top: 4,
                                                child: InkWell(
                                                  onTap: () {
                                                    setDialogState(() {
                                                      selectedImages
                                                          .removeAt(index);
                                                    });
                                                  },
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(4),
                                                    decoration:
                                                        const BoxDecoration(
                                                      color: Colors.red,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: const Icon(
                                                        Icons.close,
                                                        size: 14,
                                                        color: Colors.white),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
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
                  ),
                  const SizedBox(height: 16),

                  // --- Footer (Fixed) ---
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: !canConfirm
                          ? null
                          : () {
                              String finalLocation =
                                  selectedLocation!['location_code'] ??
                                      "Unknown";
                              Navigator.pop(context);
                              controller.addItem(
                                  itemData: itemData,
                                  serialNo: serialNo,
                                  locationCode: finalLocation,
                                  images: selectedImages,
                                  remarks: remarksController.text);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            canConfirm ? Colors.blue : Colors.grey.shade200,
                        foregroundColor:
                            canConfirm ? Colors.white : Colors.grey.shade500,
                        elevation: canConfirm ? 4 : 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(
                        canConfirm
                            ? "Confirm Import"
                            : "Select Location & Upload Image",
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  )
                ],
              ),
            ),
          );
        });
      },
    );
  }

  void _showImageViewer(
      BuildContext context, Map<String, dynamic> item, VoidCallback onUpdate) {
    List<dynamic> images = item['images'] ?? [];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(builder: (context, setDialogState) {
          int currentIndex = 0;
          PageController pageController = PageController();

          // Helper to add images
          Future<void> _addImage() async {
            showModalBottomSheet(
                context: context,
                builder: (BuildContext bc) {
                  return Container(
                    child: Wrap(
                      children: <Widget>[
                        ListTile(
                            leading: const Icon(Icons.photo_library),
                            title: const Text('Photo Library'),
                            onTap: () async {
                              Navigator.pop(context);
                              FilePickerResult? result =
                                  await FilePicker.platform.pickFiles(
                                      type: FileType.image,
                                      allowMultiple: true);
                              if (result != null) {
                                setDialogState(() {
                                  images.addAll(result.files);
                                });
                                onUpdate();
                              }
                            }),
                        ListTile(
                          leading: const Icon(Icons.camera_alt),
                          title: const Text('Camera'),
                          onTap: () async {
                            Navigator.pop(context);
                            final ImagePicker picker = ImagePicker();
                            final XFile? photo = await picker.pickImage(
                                source: ImageSource.camera);
                            if (photo != null) {
                              int size = await File(photo.path).length();
                              setDialogState(() {
                                images.add(PlatformFile(
                                    name: photo.name,
                                    path: photo.path,
                                    size: size));
                              });
                              onUpdate();
                            }
                          },
                        ),
                      ],
                    ),
                  );
                });
          }

          void _deleteImage(int index) {
            if (images.isEmpty) return;
            setDialogState(() {
              images.removeAt(index);
              if (currentIndex >= images.length && currentIndex > 0) {
                currentIndex--;
              }
            });
            onUpdate();
          }

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.all(10),
            child: Container(
              width: double.infinity,
              height: Responsive.isDesktop(context)
                  ? 600
                  : MediaQuery.of(context).size.height * 0.8,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white24),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          images.isEmpty
                              ? "Evidence (0/0)"
                              : "Evidence (${currentIndex + 1}/${images.length})",
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.add_a_photo,
                                  color: Colors.blueAccent),
                              onPressed: _addImage,
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: Icon(Icons.delete_outline,
                                  color: images.length <= 1
                                      ? Colors.grey
                                      : Colors.redAccent),
                              onPressed: images.length <= 1
                                  ? null
                                  : () => _deleteImage(currentIndex),
                            ),
                            const SizedBox(width: 16),
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withOpacity(0.2)),
                                child: const Icon(Icons.close,
                                    color: Colors.white, size: 20),
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  Expanded(
                    child: images.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.image_not_supported_outlined,
                                    size: 60, color: Colors.white54),
                                const SizedBox(height: 16),
                                const Text(
                                  "No images available",
                                  style: TextStyle(color: Colors.white54),
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton.icon(
                                  onPressed: _addImage,
                                  icon: const Icon(Icons.add_a_photo,
                                      color: Colors.blueAccent),
                                  label: const Text("Add Image"),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.blueAccent,
                                    side: const BorderSide(
                                        color: Colors.blueAccent),
                                  ),
                                )
                              ],
                            ),
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              PageView.builder(
                                controller: pageController,
                                itemCount: images.length,
                                onPageChanged: (idx) {
                                  setDialogState(() {
                                    currentIndex = idx;
                                  });
                                },
                                itemBuilder: (context, index) {
                                  final file = images[index];
                                  return InteractiveViewer(
                                    minScale: 0.5,
                                    maxScale: 4.0,
                                    child: Container(
                                      alignment: Alignment.center,
                                      child: (file.bytes != null)
                                          ? Image.memory(file.bytes!,
                                              fit: BoxFit.contain)
                                          : (file.path != null
                                              ? Image.file(File(file.path!),
                                                  fit: BoxFit.contain)
                                              : const Icon(Icons.broken_image,
                                                  size: 60,
                                                  color: Colors.white)),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                  ),
                  if (images.isNotEmpty)
                    Container(
                      height: 70,
                      color: Colors.black45,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final file = images[index];
                          final bool isActive = index == currentIndex;

                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                currentIndex = index;
                              });
                              pageController.animateToPage(
                                index,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOut,
                              );
                            },
                            child: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                border: isActive
                                    ? Border.all(
                                        color: Colors.blueAccent, width: 2)
                                    : null,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: (file.bytes != null)
                                    ? Image.memory(file.bytes!,
                                        fit: BoxFit.cover)
                                    : (file.path != null
                                        ? Image.file(File(file.path!),
                                            fit: BoxFit.cover)
                                        : const Icon(Icons.image,
                                            size: 20, color: Colors.white)),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  void _openScanner(BuildContext context,
      InternalDamageMainController controller, String type) {
    showDialog(
        context: context,
        builder: (context) {
          return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Container(
                  width: 400,
                  height: 500,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("Scan $type",
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 18)),
                            IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(context))
                          ]),
                      const SizedBox(height: 10),
                      Expanded(
                        child: MobileScanner(
                          onDetect: (capture) {
                            final List<Barcode> barcodes = capture.barcodes;
                            if (barcodes.isNotEmpty) {
                              final String? code = barcodes.first.rawValue;
                              if (code != null) {
                                Navigator.pop(context);
                                if (type == 'Product Code') {
                                  controller.productCodeController.text = code;
                                  controller
                                      .fetchItemDetails(
                                          type: 'barcode', value: code)
                                      .then((data) {
                                    if (data != null) {
                                      if (data['serial_status'] == 'Y') {
                                        Future.delayed(
                                            const Duration(milliseconds: 600),
                                            () {
                                          _openScanner(
                                              context, controller, 'Serial No');
                                        });
                                      } else {
                                        controller.serialNoController.clear();
                                        _handleManualAdd(context, controller);
                                      }
                                    }
                                  });
                                } else if (type == 'Serial No') {
                                  controller.serialNoController.text = code;
                                  _handleManualAdd(context, controller);
                                }
                              }
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text("Align QR/Barcode within the frame"),
                    ],
                  )));
        });
  }

  void _showSnackBar(BuildContext context, String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }

  Future<void> _submitInternalDamageDetails(
      BuildContext context, InternalDamageMainController controller) async {
    ProfessionalLoadingDialog.show(context,
        message: "Getting confirm datas...");

    final result = await controller.submitDamageReport();

    Navigator.pop(context);

    if (result['success']) {
      // Print Preview
      try {
        final data = result['data'];
        String requestId = "N/A";

        if (data != null) {
          try {
            final Map<String, dynamic> jsonResponse = json.decode(data);
            // Check common keys for Request ID, adjust based on actual API response structure
            requestId = jsonResponse['Uniq_Id']?.toString() ??
                jsonResponse['id']?.toString() ??
                jsonResponse['req_id']?.toString() ??
                "N/A";
          } catch (e) {
            print("Error parsing response data for Request ID: $e");
          }
        }

        await InternalDamagePrintService().printDamageReport(
          items: controller.addedItems,
          username: controller.loginusername,
          userRole: controller.loginuserroel,
          userNo: controller.Loginuserno,
          requestId: requestId,
          createdDate: DateTime.now().toIso8601String(),
        );
      } catch (e) {
        print("Error printing report: $e");
        _showSnackBar(context, "Error preparing print preview", Colors.amber);
      }

      _showSuccessDialog(context, controller, result['message']);
    } else {
      _showSnackBar(context, result['message'], Colors.red);
    }
  }

  void _showSuccessDialog(BuildContext context,
      InternalDamageMainController controller, String message) {
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
                width: 300,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                          color: Colors.green.shade50, shape: BoxShape.circle),
                      child: const Center(
                          child: Icon(Icons.check,
                              color: Colors.green, size: 35))),
                  const SizedBox(height: 20),
                  const Text("Submit Successfully",
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                          color: Colors.black87)),
                  const SizedBox(height: 10),
                  Text(message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14, color: Colors.grey, height: 1.5)),
                  const SizedBox(height: 25),
                  SizedBox(
                    width: double.infinity,
                    height: 35,
                    child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          controller.clearAllItems();
                        },
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10))),
                        child: const Text("OK",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold))),
                  )
                ]))));
  }

  Widget _buildMobileItemCard(BuildContext context,
      InternalDamageMainController controller, Map<String, dynamic> item) {
    return Container(
        margin: const EdgeInsets.only(bottom: 12),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.05),
                borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(12),
                    topRight: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(Icons.location_on,
                            size: 18, color: Colors.blue.shade700),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            item['location_code'] ?? 'Unknown',
                            style: TextStyle(
                                color: Colors.blue.shade900,
                                fontWeight: FontWeight.bold,
                                fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => _showImageViewer(context, item,
                              () => controller.notifyListeners()),
                          borderRadius: BorderRadius.circular(4),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                                color:
                                    ((item['images'] as List?)?.isEmpty ?? true)
                                        ? Colors.grey.shade100
                                        : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                    color:
                                        ((item['images'] as List?)?.isEmpty ??
                                                true)
                                            ? Colors.grey.shade300
                                            : Colors.orange.shade200)),
                            child: Row(
                              children: [
                                Icon(Icons.image,
                                    size: 12,
                                    color:
                                        ((item['images'] as List?)?.isEmpty ??
                                                true)
                                            ? Colors.grey.shade600
                                            : Colors.orange.shade800),
                                const SizedBox(width: 4),
                                Text(
                                  ((item['images'] as List?)?.isEmpty ?? true)
                                      ? "+"
                                      : (item['images'] as List)
                                          .length
                                          .toString(),
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          ((item['images'] as List?)?.isEmpty ??
                                                  true)
                                              ? Colors.grey.shade700
                                              : Colors.orange.shade900),
                                ),
                              ],
                            ),
                          ),
                        )
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Text(
                      item['item_code'] ?? '',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.blue.shade800),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['description'] ?? 'No Description',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Product Code",
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade500)),
                            const SizedBox(height: 2),
                            Text(item['product_code'] ?? '-',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500, fontSize: 13)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("Serial No",
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade500)),
                            const SizedBox(height: 2),
                            Text(item['serial_no'] ?? '-',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500, fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(color: Colors.grey.shade100),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildInfoTag("Class", item['item_class']),
                      _buildInfoTag("Franchise", item['franchise']),
                      _buildInfoTag("CBM", item['cbm']),
                    ],
                  )
                ],
              ),
            ),
          ],
        ));
  }

  Widget _buildInfoTag(String label, String? value) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[400])),
        Text(value ?? '-',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey[800])),
      ],
    );
  }
}

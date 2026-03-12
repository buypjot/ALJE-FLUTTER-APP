import 'package:aljeflutterapp/components/Responsive.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import 'Outbound_Fullfilled_dispatch_controller.dart';

class Outbound_FullfilledDispatchFilters extends StatelessWidget {
  const Outbound_FullfilledDispatchFilters({super.key});

  @override
  Widget build(BuildContext context) {
    final controller =
        Provider.of<Outbound_FullfilledDispatchController>(context);

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // Date Filters
          Wrap(
            alignment: WrapAlignment.start,
            children: [
              const SizedBox(width: 20),
              // Warehouse Dropdown
              Padding(
                padding:
                    EdgeInsets.only(top: Responsive.isMobile(context) ? 10 : 0),
                child: Container(
                  width: 180,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: controller.selectedWarehouse,
                      hint: const Text(
                        'Select Warehouse',
                        style: TextStyle(fontSize: 13),
                      ),
                      icon: const Icon(Icons.arrow_drop_down, size: 20),
                      isExpanded: true,
                      style: const TextStyle(color: Colors.black, fontSize: 13),
                      items: controller.warehouseList.map((String value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(
                            value,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (newValue) {
                        controller.setSelectedWarehouse(newValue);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              _buildDateField(
                context,
                controller.fromDateController,
                '',
                (date) =>
                    _selectDate(context, date, controller.fromDateController),
              ),
              const SizedBox(width: 10),
              _buildDateField(
                context,
                controller.endDateController,
                '',
                (date) =>
                    _selectDate(context, date, controller.endDateController),
              ),
              const SizedBox(width: 20),
              Padding(
                padding: EdgeInsets.only(
                    left: Responsive.isMobile(context) ? 20 : 0,
                    top: Responsive.isMobile(context) ? 10 : 0),
                child: Container(
                  width: 130,
                  height: 32,
                  decoration: BoxDecoration(color: buttonColor),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      minimumSize: const Size(45.0, 20.0),
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                    ),
                    label: Text(
                      'Search',
                      style: TextStyle(color: Colors.white),
                    ),
                    onPressed: () {
                      if (controller.fromDateController.text.isEmpty ||
                          controller.endDateController.text.isEmpty) {
                        _showValidationDialog(
                            context, 'Please select both dates');
                      } else {
                        controller.filterData();
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding:
                    EdgeInsets.only(top: Responsive.isMobile(context) ? 10 : 0),
                child: Container(
                  height: 32,
                  width: 130,
                  decoration: BoxDecoration(color: buttonColor),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      minimumSize: const Size(45.0, 20.0),
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                    ),
                    onPressed: () {
                      controller.fetchDispatchData();
                      controller.clearFilters();
                    },
                    child: Text(
                      'Clear',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding:
                    EdgeInsets.only(top: Responsive.isMobile(context) ? 10 : 0),
                child: Tooltip(
                  message: 'Export the Request No details',
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  textStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  child: Container(
                    height: 35,
                    width: 150,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF1B5E20),
                          Color(0xFF2E7D32)
                        ], // Professional Green gradient
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          spreadRadius: 1,
                          blurRadius: 3,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () async {
                        await controller.Createexcel_Outbound_FUllfilled(
                            context);
                      },
                      icon: const Icon(Icons.download_rounded,
                          size: 18, color: Colors.white),
                      label: const Text(
                        'Export Req',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding:
                    EdgeInsets.only(top: Responsive.isMobile(context) ? 10 : 0),
                child: Tooltip(
                  message: 'Export the invoice wise details',
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  textStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  child: Container(
                    height: 35,
                    width: 160,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF00695C),
                          Color(0xFF00897B)
                        ], // Professional Teal gradient
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          spreadRadius: 1,
                          blurRadius: 3,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: () async {
                        await controller.Createexcel_Outbound_Fulfilled_Details(
                            context);
                      },
                      icon: const Icon(Icons.receipt_long_rounded,
                          size: 18, color: Colors.white),
                      label: const Text(
                        'Export Invoice',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Search Filters
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: Responsive.isDesktop(context) ? 180 : 130,
                    height: 33,
                    child: TextField(
                      controller: controller.searchReqNoController,
                      decoration: const InputDecoration(
                        hintText: 'Enter Request No',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onChanged: (value) => controller.searchreqno(),
                      style: textBoxstyle,
                    ),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: Responsive.isDesktop(context) ? 180 : 130,
                    height: 33,
                    child: TextField(
                      controller: controller.searchInvoicenooController,
                      decoration: const InputDecoration(
                        hintText: 'Enter Invoice No',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onChanged: (value) => controller.searchInvoiceno(),
                      style: textBoxstyle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: Responsive.isDesktop(context) ? 180 : 130,
                    height: 33,
                    child: TextField(
                      controller: controller.salesmanIdController,
                      decoration: const InputDecoration(
                        hintText: 'Enter Salesman No',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10),
                      ),
                      style: textBoxstyle,
                      onChanged: (value) => controller.search(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: Responsive.isDesktop(context) ? 180 : 130,
                    height: 33,
                    child: TextField(
                      controller: controller.customerNoController,
                      decoration: const InputDecoration(
                        hintText: 'Enter Customer No',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10),
                      ),
                      style: textBoxstyle,
                      onChanged: (value) => controller.search(),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (Responsive.isDesktop(context))
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius:
                                                3, // Adjust the size of the bullet
                                            backgroundColor: Color.fromARGB(255,
                                                23, 122, 5), // Bullet color
                                          ),
                                          SizedBox(
                                              width:
                                                  8), // Space between bullet and text
                                          Text(
                                            'Dispatch Request',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color.fromARGB(
                                                  255, 23, 122, 5),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          CircleAvatar(
                                              radius:
                                                  3, // Adjust the size of the bullet
                                              backgroundColor: Color.fromARGB(
                                                  255, 200, 10, 10)),
                                          SizedBox(
                                              width:
                                                  8), // Space between bullet and text
                                          Text(
                                            'Dispatch Assigned',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Color.fromARGB(
                                                    255, 200, 10, 10)),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          CircleAvatar(
                                              radius:
                                                  3, // Adjust the size of the bullet
                                              backgroundColor: Color.fromARGB(
                                                  255, 176, 9, 179)),
                                          SizedBox(
                                              width:
                                                  8), // Space between bullet and text
                                          Text(
                                            'Dispatch Picked',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color.fromARGB(
                                                  255, 176, 9, 179),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius:
                                                3, // Adjust the size of the bullet
                                            backgroundColor: Color.fromARGB(
                                                255, 45, 13, 163),
                                          ),
                                          SizedBox(
                                              width:
                                                  8), // Space between bullet and text
                                          Text(
                                            'Stage Completed',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color.fromARGB(
                                                  255, 45, 13, 163),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          CircleAvatar(
                                              radius:
                                                  3, // Adjust the size of the bullet

                                              backgroundColor: Color.fromARGB(
                                                  255, 184, 128, 7)),
                                          SizedBox(
                                              width:
                                                  8), // Space between bullet and text
                                          Text(
                                            'Return Qty',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color.fromARGB(
                                                  255, 184, 128, 7),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              )
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateField(
    BuildContext context,
    TextEditingController controller,
    String label,
    Function(DateTime) onDateSelected,
  ) {
    return SizedBox(
      width: Responsive.isDesktop(context) ? 180 : 130,
      height: 30,
      child: TextFormField(
        controller: controller,
        readOnly: true,
        style: const TextStyle(fontSize: 13), // Smaller font size to fit height
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontSize: 13), // Smaller label
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(
              vertical: 5, horizontal: 10), // Reduced padding
          isDense: true, // Reduces the overall height
          prefixIcon: const Padding(
            padding: EdgeInsets.only(right: 8), // Icon padding
            child: Icon(Icons.calendar_today, size: 18), // Smaller icon
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 30, // Reduced icon container width
            minHeight: 30, // Matches the field height
          ),
        ),
        onTap: () async {
          final DateTime? picked = await showDatePicker(
            context: context,
            initialDate: DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (picked != null) {
            final formattedDate = DateFormat('dd-MMM-yyyy').format(picked);
            controller.text = formattedDate;
            onDateSelected(picked);
          }
        },
      ),
    );
  }

  Future<void> _selectDate(
    BuildContext context,
    DateTime date,
    TextEditingController controller,
  ) async {
    controller.text = DateFormat('dd-MMM-yyyy').format(date);
    final otherController = controller ==
            Provider.of<Outbound_FullfilledDispatchController>(context)
                .fromDateController
        ? Provider.of<Outbound_FullfilledDispatchController>(context)
            .endDateController
        : Provider.of<Outbound_FullfilledDispatchController>(context)
            .fromDateController;

    if (otherController.text.isNotEmpty) {
      DateTime fromDate = DateFormat('dd-MMM-yyyy').parse(
          Provider.of<Outbound_FullfilledDispatchController>(context)
              .fromDateController
              .text);
      DateTime toDate = DateFormat('dd-MMM-yyyy').parse(
          Provider.of<Outbound_FullfilledDispatchController>(context)
              .endDateController
              .text);

      if (toDate.isBefore(fromDate)) {
        _showValidationDialog(context, 'End date cannot be before start date');
        otherController.text = DateFormat('dd-MMM-yyyy').format(date);
      }
    }
  }

  void _showValidationDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Validation Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

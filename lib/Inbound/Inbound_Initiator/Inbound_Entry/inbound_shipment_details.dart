import 'package:aljeflutterapp/Inbound/Models/Message_Box.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class InboundShipmentDetails extends StatelessWidget {
  final bool isMobile;
  final String shipmentType;
  final bool isInternational;
  final String bayanLabel;
  final String bayanDateLabel;
  final Function(String?) onShipmentTypeChange;
  final VoidCallback? onSupplierSearchTap;
  final bool isSupplierReadOnly; // Added parameter

  // Controllers
  final TextEditingController suppliersiteController;
  final TextEditingController houseBLController;
  final TextEditingController containerCountController;
  final TextEditingController clearanceDtController;
  final TextEditingController supplierNameController;
  final TextEditingController supplierNoController;
  final TextEditingController BayanController;
  final TextEditingController BLDateController;
  final TextEditingController POLController;
  final TextEditingController LCNoController1;
  final TextEditingController LCNoController2;
  final TextEditingController LCNoController3;
  final TextEditingController InvoiceNo1Controller;
  final TextEditingController InvoiceNo1ValueController;
  final TextEditingController TermPaymentController;
  final TextEditingController BayanDateController;
  final TextEditingController ETDDateController;
  final TextEditingController PODController;
  final TextEditingController BillNoController;
  final TextEditingController InvoiceNo2Controller;
  final TextEditingController InvoiceNo2ValueController;
  final TextEditingController TermPayment2Controller;
  final TextEditingController MasterBLController;
  final TextEditingController ETAController;
  final TextEditingController LineNameController;
  final TextEditingController BillDueDateController;
  final TextEditingController InvoiceNo3Controller;
  final TextEditingController InvoiceNo3ValueController;
  final TextEditingController TermPayment3Controller;

  final List<String> existingBayanNumbers;
  final Function(String) onSupplierSubmit;

  // Focus Nodes
  final FocusNode supplierFocus;
  final FocusNode houseBLFocus;
  final FocusNode containerCountFocus;
  final FocusNode clearanceDtFocus;
  final FocusNode supplierNameFocus;
  final FocusNode suppliersiteFocus;
  final FocusNode supplierNoFocus;
  final FocusNode BayanFocus;
  final FocusNode BLDateFocus;
  final FocusNode POLFocus;
  final FocusNode LCNoFocus;
  final FocusNode LCNo2Focus;
  final FocusNode LCNo3Focus;
  final FocusNode InvoiceNo1Focus;
  final FocusNode InvoiceNo1ValueFocus;
  final FocusNode TermPaymentFocus;
  final FocusNode BayanDateFocus;
  final FocusNode ETDDateFocus;
  final FocusNode PODFocus;
  final FocusNode BillNoFocus;
  final FocusNode InvoiceNo2Focus;
  final FocusNode InvoiceNo2ValueFocus;
  final FocusNode TermPayment2Focus;
  final FocusNode MasterBLFocus;
  final FocusNode ETAFocus;
  final FocusNode LineNameFocus;
  final FocusNode BillDueDateFocus;
  final FocusNode InvoiceNo3Focus;
  final FocusNode InvoiceNo3ValueFocus;
  final FocusNode TermPayment3Focus;
  final FocusNode IncoTermsFocus;
  final FocusNode IncoTerms2Focus;
  final FocusNode IncoTerms3Focus;

  // INCOTERMS
  final String? INCOTermsValue1;
  final String? INCOTermsValue2;
  final String? INCOTermsValue3;
  final Function(String?) onIncoTerms1Changed;
  final Function(String?) onIncoTerms2Changed;
  final Function(String?) onIncoTerms3Changed;
  final List<String> INCOTerms;

  const InboundShipmentDetails({
    super.key,
    required this.isMobile,
    required this.shipmentType,
    required this.isInternational,
    required this.bayanLabel,
    required this.bayanDateLabel,
    required this.onShipmentTypeChange,
    this.isSupplierReadOnly = false, // Added parameter with default value
    required this.suppliersiteController,
    required this.houseBLController,
    required this.containerCountController,
    required this.clearanceDtController,
    required this.supplierNameController,
    required this.supplierNoController,
    required this.BayanController,
    required this.BLDateController,
    required this.POLController,
    required this.LCNoController1,
    required this.LCNoController2,
    required this.LCNoController3,
    required this.InvoiceNo1Controller,
    required this.InvoiceNo1ValueController,
    required this.TermPaymentController,
    required this.BayanDateController,
    required this.ETDDateController,
    required this.PODController,
    required this.BillNoController,
    required this.InvoiceNo2Controller,
    required this.InvoiceNo2ValueController,
    required this.TermPayment2Controller,
    required this.MasterBLController,
    required this.ETAController,
    required this.LineNameController,
    required this.BillDueDateController,
    required this.InvoiceNo3Controller,
    required this.InvoiceNo3ValueController,
    required this.TermPayment3Controller,
    required this.existingBayanNumbers,
    required this.onSupplierSubmit,
    required this.supplierFocus,
    required this.houseBLFocus,
    required this.containerCountFocus,
    required this.clearanceDtFocus,
    required this.supplierNameFocus,
    required this.suppliersiteFocus,
    required this.supplierNoFocus,
    required this.BayanFocus,
    required this.BLDateFocus,
    required this.POLFocus,
    required this.LCNoFocus,
    required this.LCNo2Focus,
    required this.LCNo3Focus,
    required this.InvoiceNo1Focus,
    required this.InvoiceNo1ValueFocus,
    required this.TermPaymentFocus,
    required this.BayanDateFocus,
    required this.ETDDateFocus,
    required this.PODFocus,
    required this.BillNoFocus,
    required this.InvoiceNo2Focus,
    required this.InvoiceNo2ValueFocus,
    required this.TermPayment2Focus,
    required this.MasterBLFocus,
    required this.ETAFocus,
    required this.LineNameFocus,
    required this.BillDueDateFocus,
    required this.InvoiceNo3Focus,
    required this.InvoiceNo3ValueFocus,
    required this.TermPayment3Focus,
    required this.IncoTermsFocus,
    required this.IncoTerms2Focus,
    required this.IncoTerms3Focus,
    required this.INCOTermsValue1,
    required this.INCOTermsValue2,
    required this.INCOTermsValue3,
    required this.onIncoTerms1Changed,
    required this.onIncoTerms2Changed,
    required this.onIncoTerms3Changed,
    required this.INCOTerms,
    this.onSupplierSearchTap, // Optional parameter
  });

  @override
  Widget build(BuildContext context) {
    final cardDecoration = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 6,
          offset: Offset(0, 2),
        )
      ],
      border: Border.all(color: Colors.grey.shade200, width: 1),
    );
    final headerStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Colors.blue.shade800,
      letterSpacing: 0.3,
    );
    final fieldSpacing = isMobile ? 12.0 : 16.0;

    return Padding(
      padding: EdgeInsets.all(isMobile ? 10.0 : 16.0),
      child: Column(
        children: [
          if (isMobile) ...[
            _buildBayanCard(
                context, isMobile, cardDecoration, headerStyle, fieldSpacing),
            SizedBox(height: fieldSpacing),
            _buildSupplierCard(
                isMobile, cardDecoration, headerStyle, fieldSpacing),
            SizedBox(height: fieldSpacing),
            _buildInvoiceCard(
                isMobile, cardDecoration, headerStyle, fieldSpacing),
          ] else ...[
            Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildBayanCard(
                          context, isMobile, cardDecoration, headerStyle, fieldSpacing),
                    ),
                    SizedBox(width: fieldSpacing),
                    Expanded(
                      child: _buildSupplierCard(
                          isMobile, cardDecoration, headerStyle, fieldSpacing),
                    ),
                  ],
                ),
                SizedBox(height: fieldSpacing),
                _buildInvoiceCard(
                    isMobile, cardDecoration, headerStyle, fieldSpacing),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBayanCard(
    BuildContext context,
    bool isMobile,
    BoxDecoration decoration,
    TextStyle headerStyle,
    double spacing,
  ) {
    return Container(
      decoration: decoration,
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.description, size: 18, color: Colors.blue.shade800),
              SizedBox(width: 8),
              Text('Shipment Information', style: headerStyle),
            ],
          ),
          Divider(height: 24, thickness: 1, color: Colors.grey.shade200),
          Row(
            children: [
              Expanded(
                child: _buildCompactTextField(
                  'Master BL',
                  MasterBLController,
                  'Enter master BL',
                  isMobile,
                  focusNode: MasterBLFocus,
                  nextFocus: houseBLFocus,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'House BL',
                  houseBLController,
                  'Enter house BL',
                  isMobile,
                  focusNode: houseBLFocus,
                  nextFocus: BillNoFocus,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'Bill No',
                  BillNoController,
                  'Enter bill number',
                  isMobile,
                  focusNode: BillNoFocus,
                  nextFocus: BillDueDateFocus,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing),
          Row(
            children: [
              Expanded(
                child: _buildCompactTextField(
                  'Bill Due Date',
                  BillDueDateController,
                  'Select date',
                  isMobile,
                  icon: Icons.calendar_today,
                  focusNode: BillDueDateFocus,
                  nextFocus: BayanFocus,
                  onTap: () => _selectDate(context, BillDueDateController),
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  bayanLabel,
                  BayanController,
                  'Enter ${bayanLabel.toLowerCase()}',
                  isMobile,
                  focusNode: BayanFocus,
                  nextFocus: BayanDateFocus,
                  isMandatory: !isInternational,
                  existingBayanNumbers: existingBayanNumbers,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  bayanDateLabel,
                  BayanDateController,
                  'Select date',
                  isMobile,
                  icon: Icons.calendar_today,
                  focusNode: BayanDateFocus,
                  nextFocus: BLDateFocus,
                  onTap: () => _selectDate(context, BayanDateController),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing),
          Row(
            children: [
              Expanded(
                child: _buildCompactTextField(
                  'BL Date',
                  BLDateController,
                  'Select date',
                  isMobile,
                  icon: Icons.calendar_today,
                  focusNode: BLDateFocus,
                  nextFocus: ETDDateFocus,
                  onTap: () => _selectDate(context, BLDateController),
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'ETD Date',
                  ETDDateController,
                  'Select date',
                  isMobile,
                  icon: Icons.calendar_today,
                  focusNode: ETDDateFocus,
                  nextFocus: ETAFocus,
                  onTap: () => _selectDate(context, ETDDateController),
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'ETA Date',
                  ETAController,
                  'Select date',
                  isMobile,
                  icon: Icons.calendar_today,
                  focusNode: ETAFocus,
                  nextFocus: containerCountFocus,
                  onTap: () => _selectDate(context, ETAController),
                ),
              ),
            ],
          ),
          SizedBox(height: spacing),
          Row(
            children: [
              Expanded(
                child: _buildCompactTextField(
                  'Container Count',
                  containerCountController,
                  'Enter count',
                  isMobile,
                  focusNode: containerCountFocus,
                  nextFocus: clearanceDtFocus,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'Clearance Date',
                  clearanceDtController,
                  'Select date',
                  isMobile,
                  icon: Icons.calendar_today,
                  focusNode: clearanceDtFocus,
                  nextFocus: supplierNoFocus,
                  onTap: () => _selectDate(context, clearanceDtController),
                  autoSetCurrentDate: false, // THIS IS THE KEY!
                  preventPastDates: false,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(child: Container()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSupplierCard(
    bool isMobile,
    BoxDecoration decoration,
    TextStyle headerStyle,
    double spacing,
  ) {
    return Container(
      decoration: decoration,
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.business, size: 18, color: Colors.blue.shade800),
              SizedBox(width: 8),
              Text('Supplier Information', style: headerStyle),
            ],
          ),
          Divider(height: 24, thickness: 1, color: Colors.grey.shade200),
          Row(
            children: [
              // In _buildSupplierCard method, update the supplier number field:
              Expanded(
                child: _buildCompactTextField(
                  'Supplier No',
                  supplierNoController,
                  'Enter number or search',
                  isMobile,
                  focusNode: supplierNoFocus,
                  nextFocus: supplierNameFocus,
                  onSubmit: onSupplierSubmit,
                  validateSupplierNumber: true,
                  isMandatory: true, // Make mandatory
                  readOnly: isSupplierReadOnly, // Apply read-only state
                  numbersOnly: true, // ADD THIS: Only allow numbers
                  onChanged: (value) {
                    // Clear related fields when supplier number is cleared or invalid
                    if (value.isEmpty || !RegExp(r'^\d*$').hasMatch(value)) {
                      // Clear related fields
                      if (supplierNameController.text.isNotEmpty) {
                        supplierNameController.clear();
                      }
                      if (suppliersiteController.text.isNotEmpty) {
                        suppliersiteController.clear();
                      }
                    }
                  },
                  customSuffixIcon: IconButton(
                    icon: Icon(Icons.search, size: 16),
                    onPressed: isSupplierReadOnly ? null : onSupplierSearchTap, // Disable search if read-only
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                  ),
                  onSuffixIconTap: isSupplierReadOnly ? null : onSupplierSearchTap, // Disable tap if read-only
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'Supplier Name',
                  supplierNameController,
                  'Enter name',
                  isMobile,
                  readOnly: true,
                  focusNode: supplierNameFocus,
                  nextFocus: suppliersiteFocus,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing),
          Row(
            children: [
              Expanded(
                child: _buildCompactTextField(
                  'Supplier Site',
                  suppliersiteController,
                  'Enter site code',
                  isMobile,
                  readOnly: true,
                  focusNode: suppliersiteFocus,
                  nextFocus: POLFocus,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'POL',
                  POLController,
                  'Enter port of loading',
                  isMobile,
                  focusNode: POLFocus,
                  nextFocus: PODFocus,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing),
          Row(
            children: [
              Expanded(
                child: _buildCompactTextField(
                  'POD',
                  PODController,
                  'Enter port of discharge',
                  isMobile,
                  focusNode: PODFocus,
                  nextFocus: LineNameFocus,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildCompactTextField(
                  'Line Name',
                  LineNameController,
                  'Enter shipping line',
                  isMobile,
                  focusNode: LineNameFocus,
                  nextFocus: LCNoFocus,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceCard(
    bool isMobile,
    BoxDecoration decoration,
    TextStyle headerStyle,
    double spacing,
  ) {
    return Container(
      decoration: decoration,
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.receipt, size: 18, color: Colors.blue.shade800),
              SizedBox(width: 8),
              Text('Invoice & Payment', style: headerStyle),
            ],
          ),
          Divider(height: 24, thickness: 1, color: Colors.grey.shade200),
          Text(
            'Invoice 1',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade700,
            ),
          ),
          SizedBox(height: 8),
          if (isMobile) ...[
            _buildCompactTextField(
              'Invoice No',
              InvoiceNo1Controller,
              'Enter number',
              isMobile,
              focusNode: InvoiceNo1Focus,
              nextFocus: LCNoFocus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'LC No',
              LCNoController1,
              'Enter LC number',
              isMobile,
              focusNode: LCNoFocus,
              nextFocus: InvoiceNo1ValueFocus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'Value',
              InvoiceNo1ValueController,
              'Enter amount',
              isMobile,
              focusNode: InvoiceNo1ValueFocus,
              nextFocus: TermPaymentFocus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'Payment Term',
              TermPaymentController,
              'Enter terms',
              isMobile,
              focusNode: TermPaymentFocus,
              nextFocus: IncoTermsFocus,
            ),
            SizedBox(height: spacing),
            _buildCompactDropdown(
              'INCOTERMS',
              INCOTermsValue1,
              isMobile,
              focusNode: IncoTermsFocus,
              nextFocus: InvoiceNo2Focus,
              onChanged: onIncoTerms1Changed,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _buildCompactTextField(
                    'Invoice No',
                    InvoiceNo1Controller,
                    'Enter number',
                    isMobile,
                    focusNode: InvoiceNo1Focus,
                    nextFocus: LCNoFocus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'LC No',
                    LCNoController1,
                    'Enter LC number',
                    isMobile,
                    focusNode: LCNoFocus,
                    nextFocus: InvoiceNo1ValueFocus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'Value',
                    InvoiceNo1ValueController,
                    'Enter amount',
                    isMobile,
                    focusNode: InvoiceNo1ValueFocus,
                    nextFocus: TermPaymentFocus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'Payment Term',
                    TermPaymentController,
                    'Enter terms',
                    isMobile,
                    focusNode: TermPaymentFocus,
                    nextFocus: IncoTermsFocus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactDropdown(
                    'INCOTERMS',
                    INCOTermsValue1,
                    isMobile,
                    focusNode: IncoTermsFocus,
                    nextFocus: InvoiceNo2Focus,
                    onChanged: onIncoTerms1Changed,
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 10),
          Text(
            'Invoice 2',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade700,
            ),
          ),
          SizedBox(height: 8),
          if (isMobile) ...[
            _buildCompactTextField(
              'Invoice No',
              InvoiceNo2Controller,
              'Enter number',
              isMobile,
              focusNode: InvoiceNo2Focus,
              nextFocus: LCNo2Focus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'LC No',
              LCNoController2,
              'Enter LC number',
              isMobile,
              focusNode: LCNo2Focus,
              nextFocus: InvoiceNo2ValueFocus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'Value',
              InvoiceNo2ValueController,
              'Enter amount',
              isMobile,
              focusNode: InvoiceNo2ValueFocus,
              nextFocus: TermPayment2Focus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'Payment Term',
              TermPayment2Controller,
              'Enter terms',
              isMobile,
              focusNode: TermPayment2Focus,
              nextFocus: IncoTerms2Focus,
            ),
            SizedBox(height: spacing),
            _buildCompactDropdown(
              'INCOTERMS',
              INCOTermsValue2,
              isMobile,
              focusNode: IncoTerms2Focus,
              nextFocus: InvoiceNo3Focus,
              onChanged: onIncoTerms2Changed,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _buildCompactTextField(
                    'Invoice No',
                    InvoiceNo2Controller,
                    'Enter number',
                    isMobile,
                    focusNode: InvoiceNo2Focus,
                    nextFocus: LCNo2Focus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'LC No',
                    LCNoController2,
                    'Enter LC number',
                    isMobile,
                    focusNode: LCNo2Focus,
                    nextFocus: InvoiceNo2ValueFocus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'Value',
                    InvoiceNo2ValueController,
                    'Enter amount',
                    isMobile,
                    focusNode: InvoiceNo2ValueFocus,
                    nextFocus: TermPayment2Focus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'Payment Term',
                    TermPayment2Controller,
                    'Enter terms',
                    isMobile,
                    focusNode: TermPayment2Focus,
                    nextFocus: IncoTerms2Focus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactDropdown(
                    'INCOTERMS',
                    INCOTermsValue2,
                    isMobile,
                    focusNode: IncoTerms2Focus,
                    nextFocus: InvoiceNo3Focus,
                    onChanged: onIncoTerms2Changed,
                  ),
                ),
              ],
            ),
          ],
          SizedBox(height: 10),
          Text(
            'Invoice 3',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade700,
            ),
          ),
          SizedBox(height: 8),
          if (isMobile) ...[
            _buildCompactTextField(
              'Invoice No',
              InvoiceNo3Controller,
              'Enter number',
              isMobile,
              focusNode: InvoiceNo3Focus,
              nextFocus: LCNo3Focus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'LC No',
              LCNoController3,
              'Enter LC number',
              isMobile,
              focusNode: LCNo3Focus,
              nextFocus: InvoiceNo3ValueFocus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'Value',
              InvoiceNo3ValueController,
              'Enter amount',
              isMobile,
              focusNode: InvoiceNo3ValueFocus,
              nextFocus: TermPayment3Focus,
            ),
            SizedBox(height: spacing),
            _buildCompactTextField(
              'Payment Term',
              TermPayment3Controller,
              'Enter terms',
              isMobile,
              focusNode: TermPayment3Focus,
              nextFocus: IncoTerms3Focus,
            ),
            SizedBox(height: spacing),
            _buildCompactDropdown(
              'INCOTERMS',
              INCOTermsValue3,
              isMobile,
              focusNode: IncoTerms3Focus,
              nextFocus: null,
              onChanged: onIncoTerms3Changed,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _buildCompactTextField(
                    'Invoice No',
                    InvoiceNo3Controller,
                    'Enter number',
                    isMobile,
                    focusNode: InvoiceNo3Focus,
                    nextFocus: LCNo3Focus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'LC No',
                    LCNoController3,
                    'Enter LC number',
                    isMobile,
                    focusNode: LCNo3Focus,
                    nextFocus: InvoiceNo3ValueFocus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'Value',
                    InvoiceNo3ValueController,
                    'Enter amount',
                    isMobile,
                    focusNode: InvoiceNo3ValueFocus,
                    nextFocus: TermPayment3Focus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactTextField(
                    'Payment Term',
                    TermPayment3Controller,
                    'Enter terms',
                    isMobile,
                    focusNode: TermPayment3Focus,
                    nextFocus: IncoTerms3Focus,
                  ),
                ),
                SizedBox(width: spacing),
                Expanded(
                  child: _buildCompactDropdown(
                    'INCOTERMS',
                    INCOTermsValue3,
                    isMobile,
                    focusNode: IncoTerms3Focus,
                    nextFocus: null,
                    onChanged: onIncoTerms3Changed,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // In InboundShipmentDetails.dart, update the _buildCompactTextField for supplier number:
  Widget _buildCompactTextField(
    String label,
    TextEditingController controller,
    String hint,
    bool isMobile, {
    IconData? icon,
    required FocusNode focusNode,
    FocusNode? nextFocus,
    bool isMandatory = false,
    bool numbersOnly = false, // ADD THIS PARAMETER
    bool readOnly = false,
    bool preventPastDates = false,
    bool autoSetCurrentDate = true,
    List<String> existingBayanNumbers = const [],
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmit,
    Widget? customSuffixIcon,
    VoidCallback? onSuffixIconTap,
    bool validateSupplierNumber = false,
    VoidCallback? onTap,
  }) {
    return SizedBox(
      height: 30,
      child: Builder(
        builder: (context) {
          String lastValidValue = '';

          return TextFormField(
            controller: controller,
            focusNode: focusNode,
            onTap: onTap,
            // SET KEYBOARD TYPE BASED ON numbersOnly PARAMETER
            keyboardType: numbersOnly
                ? TextInputType.numberWithOptions(decimal: false)
                : TextInputType.text,
            // ADD INPUT FORMATTERS TO RESTRICT TO NUMBERS ONLY
            inputFormatters: numbersOnly
                ? [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9]')),
                    // Prevent spaces
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ]
                : [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'[a-zA-Z0-9]'),
                    ),
                  ],
            validator: validateSupplierNumber
                ? (value) {
                    if (value == null || value.isEmpty) {
                      return 'Supplier No is required';
                    }
                    // Check if it contains only numbers
                    if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
                      return 'Supplier No should contain only numbers';
                    }
                    return null;
                  }
                : null,
            decoration: InputDecoration(
              isDense: true,
              label: isMandatory
                  ? RichText(
                      text: TextSpan(
                        text: label,
                        style: TextStyle(
                          fontSize: isMobile ? 11 : 12,
                          color: Colors.black,
                        ),
                        children: const [
                          TextSpan(
                            text: ' *',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    )
                  : Text(label),
              hintText: hint,
              hintStyle: TextStyle(fontSize: isMobile ? 11 : 12),
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              border: const OutlineInputBorder(),
              errorStyle: TextStyle(fontSize: 9),
              suffixIcon: customSuffixIcon != null
                  ? Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: customSuffixIcon,
                    )
                  : icon != null
                      ? Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Icon(icon, size: isMobile ? 16 : 18),
                        )
                      : null,
              labelStyle: TextStyle(fontSize: isMobile ? 11 : 12),
            ),
            style: const TextStyle(fontSize: 12),
            readOnly: readOnly ||
                (icon != null && customSuffixIcon == null) ||
                onTap != null,
            onChanged: (value) {
              // Only allow valid numeric input
              if (numbersOnly) {
                // If empty, allow it
                if (value.isEmpty) {
                  lastValidValue = '';
                  if (onChanged != null) onChanged(value);
                  return;
                }

                // Check if the new value is valid (only numbers)
                if (RegExp(r'^[0-9]*$').hasMatch(value)) {
                  lastValidValue = value;
                  if (onChanged != null) onChanged(value);
                } else {
                  // Revert to last valid value if invalid character entered
                  controller.text = lastValidValue;
                  controller.selection = TextSelection.collapsed(
                    offset: lastValidValue.length,
                  );
                }
              } else {
                lastValidValue = value;
                if (onChanged != null) onChanged(value);
              }
            },
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (value) async {
              if (value.isEmpty) {
                if (nextFocus != null) {
                  FocusScope.of(context).requestFocus(nextFocus);
                }
                return;
              }

              if (validateSupplierNumber) {
                // Validate supplier number format before submitting
                if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
                  CompactTopRightNotifications.showWarning(
                    context: context,
                    message: "Kindly enter a valid Supplier No (numbers only)",
                  );
                  focusNode.requestFocus();
                  return;
                }
              }

              // Trigger submission/validation
              if (onSubmit != null) {
                onSubmit(value);
              }

              // Handle Bayan duplicate check
              if (existingBayanNumbers.isNotEmpty &&
                  existingBayanNumbers.contains(value)) {
                await _showDuplicateBayanDialog(context, focusNode);
                controller.clear();
                if (onChanged != null) onChanged('');
              } else {
                // Move to next focus if not a duplicate
                if (nextFocus != null) {
                  FocusScope.of(context).requestFocus(nextFocus);
                }
              }
            },
          );
        },
      ),
    );
  }

  Future<void> _showDuplicateBayanDialog(
    BuildContext context,
    FocusNode focusNode,
  ) async {
    CompactTopRightNotifications.showWarning(
      context: context,
      message: "This Bayan no already exists!!",
      onDismiss: () {},
    );
    WidgetsBinding.instance
        .addPostFrameCallback((_) => focusNode.requestFocus());
  }

  Widget _buildCompactDropdown(
    String label,
    String? selectedValue,
    bool isMobile, {
    required FocusNode focusNode,
    FocusNode? nextFocus,
    required ValueChanged<String?> onChanged,
  }) {
    return SizedBox(
      height: 30,
      child: Builder(
        builder: (context) {
          return DropdownButtonFormField<String>(
            value: selectedValue,
            focusNode: focusNode,
            items: INCOTerms.map((term) => DropdownMenuItem<String>(
                  value: term,
                  child: Text(term, style: const TextStyle(fontSize: 12)),
                )).toList(),
            onChanged: (val) {
              onChanged(val);
              _fieldFocusChange(context, focusNode, nextFocus);
            },
            decoration: InputDecoration(
              isDense: true,
              labelText: label,
              labelStyle: TextStyle(fontSize: isMobile ? 11 : 12),
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              border: const OutlineInputBorder(),
            ),
            style: const TextStyle(fontSize: 12),
          );
        },
      ),
    );
  }

  void _fieldFocusChange(
    BuildContext context,
    FocusNode currentFocus,
    FocusNode? nextFocus,
  ) {
    currentFocus.unfocus();
    if (nextFocus != null) {
      FocusScope.of(context).requestFocus(nextFocus);
    }
  }

  Future<void> _selectDate(
      BuildContext context, TextEditingController controller) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.blue.shade800,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: Colors.blue.shade800,
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.text = DateFormat('dd MMM yyyy').format(picked);
    }
  }
}

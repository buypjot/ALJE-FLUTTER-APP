import 'package:aljeflutterapp/components/Style.dart';
import 'package:flutter/material.dart';

class InboundProductInfo extends StatefulWidget {
  final bool isMobile;
  final List<Map<String, dynamic>> poList;
  final Map<int, TextEditingController> shippedQtyControllers;
  final Map<int, TextEditingController> containerNoControllers;
  final bool isInternational;
  final TextEditingController poNoController;
  final Function() onAddProduct;
  final Function(bool?) onFillShippedChanged;
  final bool fillShippedWithBalance;

  const InboundProductInfo({
    super.key,
    required this.isMobile,
    required this.poList,
    required this.shippedQtyControllers,
    required this.containerNoControllers,
    required this.isInternational,
    required this.poNoController,
    required this.onAddProduct,
    required this.onFillShippedChanged,
    required this.fillShippedWithBalance,
  });

  @override
  State<InboundProductInfo> createState() => _InboundProductInfoState();
}

class _InboundProductInfoState extends State<InboundProductInfo> {
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _headerHorizontalController = ScrollController();
  final ScrollController _bodyHorizontalController = ScrollController();

  final List<Color> _poColorPalette = [
    Colors.blue.shade50,
    Colors.green.shade50,
    Colors.amber.shade50,
    Colors.purple.shade50,
    Colors.pink.shade50,
    Colors.teal.shade50,
    Colors.indigo.shade50,
    Colors.orange.shade50,
    Colors.cyan.shade50,
    Colors.lime.shade50,
    Colors.brown.shade50,
    Colors.red.shade50,
    Colors.deepOrange.shade50,
    Colors.deepPurple.shade50,
    Colors.lightBlue.shade50,
    Colors.lightGreen.shade50,
  ];

  @override
  void initState() {
    super.initState();

    // Link horizontal scroll controllers for synchronized scrolling
    _headerHorizontalController.addListener(() {
      if (_bodyHorizontalController.hasClients &&
          _headerHorizontalController.offset !=
              _bodyHorizontalController.offset) {
        _bodyHorizontalController.jumpTo(_headerHorizontalController.offset);
      }
    });

    _bodyHorizontalController.addListener(() {
      if (_headerHorizontalController.hasClients &&
          _bodyHorizontalController.offset !=
              _headerHorizontalController.offset) {
        _headerHorizontalController.jumpTo(_bodyHorizontalController.offset);
      }
    });
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _headerHorizontalController.dispose();
    _bodyHorizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(widget.isMobile ? 8.0 : 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "PO Information",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.blue[800],
            ),
          ),
          SizedBox(height: 10),
          if (!widget.isInternational)
            Row(
              children: [
                Container(
                  width: 180,
                  child: _buildCompactTextField(
                    'Enter PO Number',
                    widget.poNoController,
                    'PO number',
                    widget.isMobile,
                  ),
                ),
                IconButton(
                  focusNode: null,
                  icon: const Icon(Icons.add, color: Colors.green),
                  onPressed: widget.onAddProduct,
                ),
              ],
            ),
          const SizedBox(height: 8),
          Container(
            height: MediaQuery.of(context).size.height * 0.5,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey.shade400, width: 1.5),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: widget.poList.isEmpty
                ? Center(
                    child: Column(
                      children: [
                        SizedBox(height: 50),
                        Image.asset(
                          'assets/images/empty-box.png',
                          width: 100,
                          height: 100,
                        ),
                        Text(
                          "No data available",
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : _buildTableWithFixedHeader(),
          ),
        ],
      ),
    );
  }

  Widget _buildTableWithFixedHeader() {
    return Column(
      children: [
        // Fixed Header
        Container(
          height: 40,
          decoration: BoxDecoration(
            color: buttonColor,
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade400, width: 1.5),
            ),
          ),
          child: SingleChildScrollView(
            controller: _headerHorizontalController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Container(
              width: _calculateTotalTableWidth(),
              child: _buildTableHeader(),
            ),
          ),
        ),

        // Table Body
        Expanded(
          child: Scrollbar(
            controller: _verticalScrollController,
            thumbVisibility: true,
            trackVisibility: true,
            child: SingleChildScrollView(
              controller: _verticalScrollController,
              scrollDirection: Axis.vertical,
              physics: const BouncingScrollPhysics(),
              child: Scrollbar(
                controller: _bodyHorizontalController,
                thumbVisibility: true,
                trackVisibility: true,
                thickness: 8,
                radius: const Radius.circular(4),
                scrollbarOrientation: ScrollbarOrientation.bottom,
                child: SingleChildScrollView(
                  controller: _bodyHorizontalController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Container(
                    width: _calculateTotalTableWidth(),
                    child: _buildProductTableBody(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTableHeader() {
    return Container(
      height: 40,
      child: Row(
        children: [
          Container(
            width: 60,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Center(
              child: Text(
                'S.No',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Container(
            width: 80,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Text(
              'PO No.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            width: 150,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Text(
              'Container',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            width: 150,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Text(
              'Franchise',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            width: 150,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Text(
              'Class',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            width: 150,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Text(
              'SubClass',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            width: 200,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Text(
              'Item Code',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Container(
            width: 80,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Center(
              child: Text(
                'PO Qty',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Container(
            width: 80,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Center(
              child: Text(
                'Rec Qty',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Container(
            width: 80,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Colors.grey.shade400, width: 1),
              ),
            ),
            child: Center(
              child: Text(
                'Balance',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          Container(
            width: 150,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Shipped Qty',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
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

  Widget _buildProductTableBody() {
    return Column(
      children: List<Widget>.generate(widget.poList.length, (index) {
        final item = widget.poList[index];
        final isExcelItem = item['FROM_EXCEL'] == true;
        final poNo = isExcelItem ? item['EXCEL_PO_NO'] : item['PO_NUMBER'];
        final containerNo =
            isExcelItem ? item['EXCEL_CONTAINER_NO'] : item['CONTAINER_NO'];
        final itemCode =
            isExcelItem ? item['EXCEL_MODEL_NO'] : item['ITEM_CODE'] ?? '-';
        final itemDesc = item['ITEM_DESC'] ?? '-';
        final franchise = item['FRANCHISE'] ?? '-';
        final classiTEM = item['CLASS'] ?? '-';
        final subClass = item['SUBCLASS'] ?? '-';
        final poQty =
            isExcelItem ? item['EXCEL_QTY'] : item['PO_QUANTITY'] ?? 0;
        final recQty = item['REC_QTY'] ?? 0;
        final balanceQty =
            isExcelItem ? poQty : (item['PO_QUANTITY'] ?? 0) - recQty;
        final shippedQty = item['SHIPPED_QTY'] ?? 0;
        final poNumberStr = poNo?.toString() ?? '';
        Color rowColor = isExcelItem
            ? _poColorPalette[_getPoColorIndex(poNumberStr)]
            : Colors.white;

        widget.shippedQtyControllers.putIfAbsent(
          index,
          () => TextEditingController(text: shippedQty.toString()),
        );
        widget.containerNoControllers.putIfAbsent(
          index,
          () => TextEditingController(text: containerNo.toString()),
        );

        return Container(
          height: 40,
          decoration: BoxDecoration(
            color: rowColor,
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade300, width: 1),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isExcelItem ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
              Container(
                width: 80,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: isExcelItem
                        ? _getPoColorForBadge(poNumberStr)
                        : Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: isExcelItem
                          ? _getPoBorderColor(poNumberStr)
                          : Colors.blue.shade300,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    '$poNo',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isExcelItem
                          ? _getPoTextColor(poNumberStr)
                          : Colors.blue.shade900,
                    ),
                  ),
                ),
              ),
              Container(
                width: 150,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Text(
                  '$containerNo',
                  style: TextStyle(
                    fontSize: 12,
                    color: isExcelItem ? Colors.green.shade800 : Colors.black,
                  ),
                ),
              ),
              Container(
                width: 150,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Text(
                  '$franchise',
                  style: TextStyle(
                    fontSize: 12,
                    color: isExcelItem ? Colors.green.shade800 : Colors.black,
                  ),
                ),
              ),
              Container(
                width: 150,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Text(
                  '$classiTEM',
                  style: TextStyle(
                    fontSize: 12,
                    color: isExcelItem ? Colors.green.shade800 : Colors.black,
                  ),
                ),
              ),
              Container(
                width: 150,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Text(
                  '$subClass',
                  style: TextStyle(
                    fontSize: 12,
                    color: isExcelItem ? Colors.green.shade800 : Colors.black,
                  ),
                ),
              ),
              Container(
                width: 200,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Text(
                  '$itemCode',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        isExcelItem ? FontWeight.bold : FontWeight.normal,
                    color: isExcelItem ? Colors.green.shade800 : Colors.black,
                  ),
                ),
              ),
              Container(
                width: 80,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$poQty',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isExcelItem ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
              Container(
                width: 80,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$recQty',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              Container(
                width: 80,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$balanceQty',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isExcelItem ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
              Container(
                width: 150,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.grey.shade300, width: 1),
                  ),
                ),
                child: Center(
                  child: TextFormField(
                    controller: widget.shippedQtyControllers[index],
                    onChanged: (value) {
                      widget.poList[index]['SHIPPED_QTY'] = value;
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      border: InputBorder.none,
                      hintText: "0",
                      hintStyle: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isExcelItem ? FontWeight.bold : FontWeight.normal,
                    ),
                    textAlign: TextAlign.center,
                    keyboardType:
                        TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  double _calculateTotalTableWidth() {
    final columnWidths = [60, 80, 150, 150, 150, 150, 200, 80, 80, 80, 150];
    return columnWidths.reduce((a, b) => a + b).toDouble();
  }

  Widget _buildCompactTextField(
    String label,
    TextEditingController controller,
    String hint,
    bool isMobile,
  ) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: TextStyle(fontSize: 11),
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        border: const OutlineInputBorder(),
      ),
      style: const TextStyle(fontSize: 12),
    );
  }

  int _getPoColorIndex(String poNumber) {
    int hash = poNumber.hashCode.abs();
    return hash % _poColorPalette.length;
  }

  Color _getPoColorForBadge(String poNumber) {
    int index = _getPoColorIndex(poNumber);
    switch (index) {
      case 0:
        return Colors.blue.shade200;
      case 1:
        return Colors.green.shade200;
      case 2:
        return Colors.amber.shade200;
      case 3:
        return Colors.purple.shade200;
      case 4:
        return Colors.pink.shade200;
      case 5:
        return Colors.teal.shade200;
      case 6:
        return Colors.indigo.shade200;
      case 7:
        return Colors.orange.shade200;
      case 8:
        return Colors.cyan.shade200;
      case 9:
        return Colors.lime.shade200;
      default:
        return Colors.blue.shade200;
    }
  }

  Color _getPoBorderColor(String poNumber) {
    int index = _getPoColorIndex(poNumber);
    switch (index) {
      case 0:
        return Colors.blue.shade400;
      case 1:
        return Colors.green.shade400;
      case 2:
        return Colors.amber.shade400;
      case 3:
        return Colors.purple.shade400;
      case 4:
        return Colors.pink.shade400;
      case 5:
        return Colors.teal.shade400;
      case 6:
        return Colors.indigo.shade400;
      case 7:
        return Colors.orange.shade400;
      case 8:
        return Colors.cyan.shade400;
      case 9:
        return Colors.lime.shade400;
      default:
        return Colors.blue.shade400;
    }
  }

  Color _getPoTextColor(String poNumber) {
    int index = _getPoColorIndex(poNumber);
    switch (index) {
      case 0:
        return Colors.blue.shade900;
      case 1:
        return Colors.green.shade900;
      case 2:
        return Colors.amber.shade900;
      case 3:
        return Colors.purple.shade900;
      case 4:
        return Colors.pink.shade900;
      case 5:
        return Colors.teal.shade900;
      case 6:
        return Colors.indigo.shade900;
      case 7:
        return Colors.orange.shade900;
      case 8:
        return Colors.cyan.shade900;
      case 9:
        return Colors.lime.shade900;
      default:
        return Colors.blue.shade900;
    }
  }
}

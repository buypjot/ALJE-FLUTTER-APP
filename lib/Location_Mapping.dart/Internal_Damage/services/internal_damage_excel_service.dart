import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart' hide Column, Row, Border, Stack;
import 'package:open_file/open_file.dart';
import 'package:universal_html/html.dart' show AnchorElement;

class InternalDamageExcelService {
  Future<void> exportToExcel(
      List<dynamic> damageList, String fromDate, String toDate) async {
    // Create a local copy to avoid concurrent modification issues
    final List<dynamic> exportData = List.from(damageList);

    final Workbook workbook = Workbook();
    final Worksheet sheet = workbook.worksheets[0];

    // Helper map to track column widths
    final Map<int, double> columnWidths = {};

    void updateColumnWidth(int colIndex, String text) {
      double currentWidth = columnWidths[colIndex] ?? 0;
      if (text.length + 4 > currentWidth) {
        columnWidths[colIndex] = text.length + 4.0;
      }
    }

    try {
      // Main Title Style
      final Style titleStyle = workbook.styles.add('TitleStyle');
      titleStyle.bold = true;
      titleStyle.fontSize = 16;
      titleStyle.hAlign = HAlignType.center;
      titleStyle.vAlign = VAlignType.center;
      titleStyle.backColor = '#B2DFDB'; // Slightly darker teal for title
      titleStyle.borders.all.lineStyle = LineStyle.thin;

      // Header Style (Request Headers) - Distinct Color
      final Style reqHeaderStyle = workbook.styles.add('ReqHeaderStyle');
      reqHeaderStyle.bold = true;
      reqHeaderStyle.fontSize = 12;
      reqHeaderStyle.hAlign = HAlignType.center;
      reqHeaderStyle.vAlign = VAlignType.center;
      reqHeaderStyle.backColor = '#BBDEFB'; // Blue 100
      reqHeaderStyle.borders.all.lineStyle = LineStyle.thin;

      // Header Style (Item Details) - Distinct Color
      final Style itemHeaderStyle = workbook.styles.add('ItemHeaderStyle');
      itemHeaderStyle.bold = true;
      itemHeaderStyle.fontSize = 12;
      itemHeaderStyle.hAlign = HAlignType.center;
      itemHeaderStyle.vAlign = VAlignType.center;
      itemHeaderStyle.backColor = '#FFF9C4'; // Yellow 100
      itemHeaderStyle.borders.all.lineStyle = LineStyle.thin;

      // Data Style (Request Info)
      final Style reqDataStyle = workbook.styles.add('ReqDataStyle');
      reqDataStyle.backColor = '#E3F2FD'; // Light Blue 50
      reqDataStyle.borders.all.lineStyle = LineStyle.thin;
      reqDataStyle.vAlign = VAlignType.center;
      reqDataStyle.hAlign = HAlignType.center; // Center align merged data
      
      // Data Style (Item Details)
      final Style itemDataStyle = workbook.styles.add('ItemDataStyle');
      itemDataStyle.backColor = '#FFFFFF'; // White
      itemDataStyle.borders.all.lineStyle = LineStyle.thin;
      itemDataStyle.vAlign = VAlignType.center;
      
      // Main Title (Merge A1 to N1)
      sheet.getRangeByName('A1:N1').merge();
      sheet.getRangeByName('A1').setText('Internal Damage Detailed Report');
      sheet.getRangeByName('A1').cellStyle = titleStyle;

      // Subtitle with Date Range (Merge A2 to N2)
      sheet.getRangeByName('A2:N2').merge();
      String dateRangeText =
          "Starting Date: $fromDate   Ending Date: $toDate";
      sheet.getRangeByName('A2').setText(dateRangeText);
      sheet.getRangeByName('A2').cellStyle = titleStyle;

      // Headers (Row 3) - Detailed Columns
      List<String> headers = [
        'Uniq ID', // 1
        'Warehouse', // 2
        'Created By', // 3
        'Date', // 4
        'Item Count', // 5
        'Item Code', // 6
        'Product Code', // 7
        'Serial No', // 8
        'Franchise', // 9
        'Item Class', // 10
        'Location', // 11
        'Item Description', // 12
        'Damage Status', // 13
        'Remarks' // 14
      ];

      for (int i = 0; i < headers.length; i++) {
        final Range cell = sheet.getRangeByIndex(3, i + 1);
        cell.setText(headers[i]);
        updateColumnWidth(i + 1, headers[i]);

        if (i < 5) {
          cell.cellStyle = reqHeaderStyle;
        } else {
          cell.cellStyle = itemHeaderStyle;
        }
      }

      int rowIndex = 4; // Start data from Row 4

      for (var report in exportData) {
        // Robust parsing for item_details
        var rawDetails = report['item_details'];
        List<dynamic> details = [];

        try {
          if (rawDetails != null) {
            if (rawDetails is List) {
              details = List.from(rawDetails);
            } else if (rawDetails is String) {
              if (rawDetails.trim().isNotEmpty && rawDetails != "null") {
                var decoded = json.decode(rawDetails);
                if (decoded is List) {
                  details = List.from(decoded);
                } else if (decoded is String) {
                  var doubleDecoded = json.decode(decoded);
                  if (doubleDecoded is List) details = List.from(doubleDecoded);
                }
              }
            }
          }
        } catch (e) {
          print("Error parsing details for export: $e");
          details = [];
        }

        int itemsCount = details.isEmpty ? 1 : details.length;
        int endRowIndex = rowIndex + itemsCount - 1;

        // --- Write / Merge Request Header Columns (1-5) ---
        if (itemsCount > 1) {
          sheet.getRangeByIndex(rowIndex, 1, endRowIndex, 1).merge();
          sheet.getRangeByIndex(rowIndex, 2, endRowIndex, 2).merge();
          sheet.getRangeByIndex(rowIndex, 3, endRowIndex, 3).merge();
          sheet.getRangeByIndex(rowIndex, 4, endRowIndex, 4).merge();
          sheet.getRangeByIndex(rowIndex, 5, endRowIndex, 5).merge();
        }

        // Set Values
        String uniqId = report['Uniq_Id']?.toString() ?? '';
        String warehouse = report['Warhouse_Name']?.toString() ?? '';
        String createdBy = report['Created_By']?.toString() ?? '';
        String date = _formatDate(report['Created_date']?.toString());
        String count = report['item_count']?.toString() ?? '0';

        sheet.getRangeByIndex(rowIndex, 1).setText(uniqId);
        sheet.getRangeByIndex(rowIndex, 2).setText(warehouse);
        sheet.getRangeByIndex(rowIndex, 3).setText(createdBy);
        sheet.getRangeByIndex(rowIndex, 4).setText(date);
        sheet
            .getRangeByIndex(rowIndex, 5)
            .setNumber(double.tryParse(count) ?? 0);

        // Update widths for Request columns
        updateColumnWidth(1, uniqId);
        updateColumnWidth(2, warehouse);
        updateColumnWidth(3, createdBy);
        updateColumnWidth(4, date);
        updateColumnWidth(5, count);

        // Apply Request Style
        for (int r = rowIndex; r <= endRowIndex; r++) {
          for (int c = 1; c <= 5; c++) {
            sheet.getRangeByIndex(r, c).cellStyle = reqDataStyle;
          }
        }

        // --- Write Item Detail Columns (6-14) ---
        if (details.isEmpty) {
          for (int c = 6; c <= 14; c++) {
            final cell = sheet.getRangeByIndex(rowIndex, c);
            cell.setText('-');
            cell.cellStyle = itemDataStyle;
            updateColumnWidth(c, '-');
          }
        } else {
          for (int i = 0; i < details.length; i++) {
            var item = details[i];
            int currentRow = rowIndex + i;

            String itemCode = item['Item_Code']?.toString() ?? '';
            String productCode = item['Product_Code']?.toString() ?? '';
            String serialNo = item['Serail_No']?.toString() ?? '';
            String franchise = item['Franchse']?.toString() ?? '';
            String itemClass = item['Item_Class']?.toString() ?? '';
            String location = item['Location_Code']?.toString() ?? '';
            String description = item['Item_Ddescription']?.toString() ?? '';
            String status = item['Damage_Status']?.toString() ?? '';
            if (status.isEmpty || status == 'null') {
              status = 'Need to Approval';
            }
            String remarks = item['Remarks']?.toString() ?? '';

            sheet.getRangeByIndex(currentRow, 6).setText(itemCode);
            sheet.getRangeByIndex(currentRow, 7).setText(productCode);
            sheet.getRangeByIndex(currentRow, 8).setText(serialNo);
            sheet.getRangeByIndex(currentRow, 9).setText(franchise);
            sheet.getRangeByIndex(currentRow, 10).setText(itemClass);
            sheet.getRangeByIndex(currentRow, 11).setText(location);
            sheet.getRangeByIndex(currentRow, 12).setText(description);
            sheet.getRangeByIndex(currentRow, 13).setText(status);
            sheet.getRangeByIndex(currentRow, 14).setText(remarks);

            // Update widths
            updateColumnWidth(6, itemCode);
            updateColumnWidth(7, productCode);
            updateColumnWidth(8, serialNo);
            updateColumnWidth(9, franchise);
            updateColumnWidth(10, itemClass);
            updateColumnWidth(11, location);
            updateColumnWidth(12, description);
            updateColumnWidth(13, status);
            updateColumnWidth(14, remarks);

            // Apply Item Style
            for (int c = 6; c <= 14; c++) {
              sheet.getRangeByIndex(currentRow, c).cellStyle = itemDataStyle;
            }
          }
        }

        // Move to next group
        rowIndex += itemsCount;
      }

      // Apply Calculated Column Widths
      for (int i = 1; i <= headers.length; i++) {
        double width = columnWidths[i] ?? 10.0;
        // Cap width
        if (width > 50) width = 50;
        sheet.getRangeByIndex(1, i).columnWidth = width;
      }

      final List<int> bytes = workbook.saveAsStream();
      workbook.dispose();

      final String now = DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now());
      final String filename = 'Internal_Damage_Detailed_Report_$now.xlsx';

      if (kIsWeb) {
        AnchorElement(
            href:
                'data:application/octet-stream;charset=utf-16le;base64,${base64.encode(bytes)}')
          ..setAttribute('download', filename)
          ..click();
      } else {
        final String path = (await getApplicationSupportDirectory()).path;
        final String filePath = '$path/$filename';
        final File file = File(filePath);
        await file.writeAsBytes(bytes, flush: true);
        await OpenFile.open(filePath);
      }
    } catch (e) {
      print("Error exporting Excel: $e");
      // Clean up if needed
      try {
        workbook.dispose();
      } catch (_) {}
      throw e;
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return "-";
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd MMM yyyy').format(date).toUpperCase();
    } catch (e) {
      return dateStr;
    }
  }
}

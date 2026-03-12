import 'print_html.dart'; // <-- YOU MUST ADD THIS

import 'dart:convert';

import 'package:flutter/services.dart';

// Add this function to convert asset to base64
Future<String> getLogoBase64() async {
  try {
    // Load the logo image from assets
    final byteData = await rootBundle.load('assets/images/logo.jpg');
    final buffer = byteData.buffer;
    final base64String = base64Encode(
        buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));
    return base64String;
  } catch (e) {
    print('Error loading logo: $e');
    return '';
  }
}

// Modify your printReport function

Future<void> printReport(Map<String, dynamic> data) async {
  try {
    // Get the logo as base64
    final logoBase64 = await getLogoBase64();

    // Build the HTML with logo
    final htmlContent = buildFullShipmentHtml(data, logoBase64: logoBase64);

    // Platform-safe print function (Web/Mobile/Windows)
    await openPrintHtml(htmlContent);
  } catch (e) {
    print('Error generating print: $e');

    // Build HTML without logo
    final htmlContent = buildFullShipmentHtml(data);

    // Still works cross-platform
    await openPrintHtml(htmlContent);
  }
}

String imageToBase64(Uint8List imageBytes) {
  return base64Encode(imageBytes);
}

String _buildItemRows(dynamic items) {
  if (items == null || items is! List) return "";

  // Group by Container
  Map<String, List<dynamic>> grouped = {};
  for (var item in items) {
    String container = item['container_no']?.toString() ?? 'Unknown';
    if (!grouped.containsKey(container)) grouped[container] = [];
    grouped[container]!.add(item);
  }

  int groupingIndex = 0;
  return grouped.entries.map((entry) {
    groupingIndex++;
    String containerNo = entry.key;
    List<dynamic> groupItems = entry.value;

    // Calculate metrics
    int productCount = groupItems.length;
    int poCount = groupItems.map((e) => e['po_number']).toSet().length;
    double totalQty = groupItems.fold(0.0, (sum, e) => sum + (double.tryParse(e['qty'].toString()) ?? 0.0));
    String displayQty = totalQty == totalQty.toInt() ? totalQty.toInt().toString() : totalQty.toStringAsFixed(2);

    return """
<tr>  
  <td>$groupingIndex</td>
  <td>$containerNo</td>
  <td>$poCount</td>
  <td>$productCount</td>
  <td class="text-right">$displayQty</td>
</tr>
""";
  }).join();
}

String buildFullShipmentHtml(Map<String, dynamic> data, {String? logoBase64}) {
  final itemRows = _buildItemRows(data['items']);

  // Use provided base64 or fallback to an empty string
  final logoImgSrc =
      logoBase64 != null ? 'data:image/jpeg;base64,$logoBase64' : '';
  // NEW: Handle reprint text
  final reprintText =
      (data['reprint'] != null && data['reprint'].toString().trim().isNotEmpty)
          ? data['reprint'].toString()
          : "";
  return """
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>Print Document</title>
<style>

@page { size: A4; margin: 0; }

body {
  font-family: Arial, sans-serif;
  margin: 0;
  padding: 0;
}

.container {
  width: 210mm;
  margin: 0 auto;
  padding: 20mm;
  background: white;
  page-break-inside: avoid;
  box-shadow: 0 0 10px rgba(0,0,0,0.1);
}

.header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  flex-direction: row-reverse;
  margin-bottom: 20px;
}

.header-text { 
  text-align: left; 
  flex: 1; 
}

.image-container {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 200px;
  height: 100px;
}

.image-container img {
  max-height: 100px;
  max-width: 200px;
  width: auto;
  height: auto;
  object-fit: contain;
}

.section { margin-bottom: 20px; }

.section h2 {
  font-size: 16px;
  border-bottom: 1px solid #ccc;
  padding-bottom: 5px;
}

.details-table, .items-table {
  width: 100%;
  border-collapse: collapse;
}

.details-table td,
.items-table th,
.items-table td {
  border: 1px solid #ccc;
  padding: 10px 8px;
  font-size: 14px;
}

.items-table th {
  background-color: #f2f2f2;
}

.text-right { text-align: right; }

.total-row td {
  font-weight: bold;
  border: none !important;
  border-top: 1px solid #ccc !important;
  padding-top: 10px;
}

.footerposition {
  margin-top: 40px;
  padding-bottom: 60px;
}

.footer-row {
  display: flex;
  justify-content: space-between;
  margin-top: 40px;
  font-size: 14px;
}

.divider { border-top: 1px solid #ccc; margin: 20px 0; }

.footer {
  position: fixed;
  bottom: 0; left: 0; right: 0;
  height: 30px;
  border-top: 1px solid #ccc;
}

#dateTime {
  position: absolute;
  right: 20px;
  bottom: 8px;
  font-size: 12px;
  font-weight: 500;
}

@media print {
  body { margin: 0; padding: 0; }
  .container { box-shadow: none; border: none; }
  .footer { position: fixed; }
}

</style>
</head>

<body onload="printAndClose()">

<div class="container">

  <div class="header">
    <div class="image-container">
      ${logoImgSrc.isNotEmpty ? '<img src="$logoImgSrc" alt="Company Logo">' : ''}
    </div>

  <div class="header-text">
      <h1>Gatepass Receipt</h1>
${reprintText.isNotEmpty ? '<h4 style="margin:0; padding:0 0 10px 0; color:#444;">$reprintText</h4>' : ''}

  </div>
  </div>

  <div class="section">
    <h2>Details</h2>
    <table class="details-table">
      <tr>
        <td><strong>Gate Pass Id:</strong> ${data['gatepass_id']}</td>
        <td><strong>Date:</strong> ${data['date']}</td>
      </tr>
 
      <tr>
        <td><strong>Inbound Receiver Name:</strong> ${data['inbound_recevior_name']}</td>
        <td><strong>Supplier Name:</strong> ${data['supplier_name']}</td>
      </tr>
          <tr>
        <td><strong>Supplier No:</strong> ${data['supplier_No']}</td>
        <td><strong>Truck No:</strong> ${data['truck_no']}</td>
      </tr>

      <tr>     
      <td><strong>Driver Name:</strong> ${data['driver_name']}</td>

        <td><strong>Driver Mobile No:</strong> ${data['driver_no']}</td>
      </tr>
          <tr>
        <td><strong>Arrival Datetime:</strong> ${data['arrival_datetime']}</td>
        <td><strong>Expected Exit Datetime:</strong> ${data['expected_exit_datetiem']}</td>
      </tr>
    
      <tr>
        <td colspan="2"><strong>Remarks:</strong> ${data['remarks']}</td>
      </tr>
    </table>
  </div>

  <div class="section">
    <h2>Items</h2>
    <table class="items-table">
      <thead>
        <tr>
        <th style="text-align: left;">S.No</th>
        <th style="text-align: left;">Container No</th>
        <th style="text-align: left;">No. Of Po</th>
        <th style="text-align: left;">No. Of Products</th>
        <th class="text-right">Total Qty</th>
        </tr>
      </thead>
      <tbody>
        $itemRows
        <tr class="total-row">
          <td colspan="4" class="text-right"><strong>Total Qty : </strong></td>
          <td class="text-right">${data['itemtotalqty']}</td>
        </tr>
      </tbody>
    </table>
  </div>

</div>

<div class="footerposition">
  <div class="divider"></div>
  <div class="footer-row">
    <span><strong>Authorized Signature:</strong> ________________</span>
    <span><strong>Receiver Signature:</strong> ________________</span>
  </div>
  <div class="divider"></div>
</div>

<div class="footer">
  <span id="dateTime"></span>
</div>

<script>
function printAndClose() {
  const d = new Date();
  document.getElementById('dateTime').innerHTML =
    d.getDate().toString().padStart(2, '0') + '-' +
    d.toLocaleString('en-US', { month: 'short' }).toUpperCase() + '-' +
    d.getFullYear() + ' ' +
    d.getHours().toString().padStart(2, '0') + ':' +
    d.getMinutes().toString().padStart(2, '0') + ':' +
    d.getSeconds().toString().padStart(2, '0');

  window.print();
  setTimeout(() => window.close(), 800);
}
</script>

</body>
</html>
""";
}



// import 'dart:html' as html;

// import 'dart:convert';
// import 'dart:typed_data';

// import 'package:flutter/services.dart';

// // Add this function to convert asset to base64
// Future<String> getLogoBase64() async {
//   try {
//     // Load the logo image from assets
//     final byteData = await rootBundle.load('assets/images/logo.jpg');
//     final buffer = byteData.buffer;
//     final base64String = base64Encode(
//         buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes));
//     return base64String;
//   } catch (e) {
//     print('Error loading logo: $e');
//     return '';
//   }
// }

// // Modify your printReport function
// Future<void> printReport(Map<String, dynamic> data) async {
//   try {
//     // Get the logo as base64
//     final logoBase64 = await getLogoBase64();

//     // Pass it to the HTML builder
//     final htmlContent = buildFullShipmentHtml(data, logoBase64: logoBase64);
//     openPrintHtml(htmlContent);
//   } catch (e) {
//     print('Error generating print: $e');
//     // Fallback - print without logo
//     final htmlContent = buildFullShipmentHtml(data);
//     openPrintHtml(htmlContent);
//   }
// }

// String imageToBase64(Uint8List imageBytes) {
//   return base64Encode(imageBytes);
// }

// String _buildItemRows(dynamic items) {
//   if (items == null || items is! List) return "";

//   return items.asMap().entries.map((entry) {
//     final i = entry.key + 1;
//     final item = entry.value ?? {};

//     return """
// <tr>
//   <td>$i</td>
//   <td>${item['item_code'] ?? ''}</td>
//   <td>${item['item_details'] ?? ''}</td>
//   <td class="text-right">${item['qty'] ?? ''}</td>
// </tr>
// """;
//   }).join();
// }

// String buildFullShipmentHtml(Map<String, dynamic> data, {String? logoBase64}) {
//   final itemRows = _buildItemRows(data['items']);

//   // Use provided base64 or fallback to an empty string
//   final logoImgSrc =
//       logoBase64 != null ? 'data:image/jpeg;base64,$logoBase64' : '';
//   // NEW: Handle reprint text
//   final reprintText =
//       (data['reprint'] != null && data['reprint'].toString().trim().isNotEmpty)
//           ? data['reprint'].toString()
//           : "";
//   return """
// <!DOCTYPE html>
// <html lang="en">
// <head>
// <meta charset="UTF-8">
// <title>Print Document</title>
// <style>

// @page { size: A4; margin: 0; }

// body {
//   font-family: Arial, sans-serif;
//   margin: 0;
//   padding: 0;
// }

// .container {
//   width: 210mm;
//   margin: 0 auto;
//   padding: 20mm;
//   background: white;
//   page-break-inside: avoid;
//   box-shadow: 0 0 10px rgba(0,0,0,0.1);
// }

// .header {
//   display: flex;
//   justify-content: space-between;
//   align-items: center;
//   flex-direction: row-reverse;
//   margin-bottom: 20px;
// }

// .header-text { 
//   text-align: left; 
//   flex: 1; 
// }

// .image-container {
//   display: flex;
//   align-items: center;
//   justify-content: center;
//   width: 200px;
//   height: 100px;
// }

// .image-container img {
//   max-height: 100px;
//   max-width: 200px;
//   width: auto;
//   height: auto;
//   object-fit: contain;
// }

// .section { margin-bottom: 20px; }

// .section h2 {
//   font-size: 16px;
//   border-bottom: 1px solid #ccc;
//   padding-bottom: 5px;
// }

// .details-table, .items-table {
//   width: 100%;
//   border-collapse: collapse;
// }

// .details-table td,
// .items-table th,
// .items-table td {
//   border: 1px solid #ccc;
//   padding: 10px 8px;
//   font-size: 14px;
// }

// .items-table th {
//   background-color: #f2f2f2;
// }

// .text-right { text-align: right; }

// .total-row { font-weight: bold; text-align: right; }

// .footerposition {
//   margin-top: 40px;
//   padding-bottom: 60px;
// }

// .footer-row {
//   display: flex;
//   justify-content: space-between;
//   margin-top: 40px;
//   font-size: 14px;
// }

// .divider { border-top: 1px solid #ccc; margin: 20px 0; }

// .footer {
//   position: fixed;
//   bottom: 0; left: 0; right: 0;
//   height: 30px;
//   border-top: 1px solid #ccc;
// }

// #dateTime {
//   position: absolute;
//   right: 20px;
//   bottom: 8px;
//   font-size: 12px;
//   font-weight: 500;
// }

// @media print {
//   body { margin: 0; padding: 0; }
//   .container { box-shadow: none; border: none; }
//   .footer { position: fixed; }
// }

// </style>
// </head>

// <body onload="printAndClose()">

// <div class="container">

//   <div class="header">
//     <div class="image-container">
//       ${logoImgSrc.isNotEmpty ? '<img src="$logoImgSrc" alt="Company Logo">' : ''}
//     </div>

//   <div class="header-text">
//       <h1>Old Stock Management Receipt</h1>
// ${reprintText.isNotEmpty ? '<h4 style="margin:0; padding:0 0 10px 0; color:#444;">$reprintText</h4>' : ''}

//   </div>
//   </div>

//   <div class="section">
//     <h2>Details</h2>
//     <table class="details-table">
//       <tr>
//         <td><strong>Stock Mng Id:</strong> ${data['stock_Mng_id']}</td>
//         <td><strong>Date:</strong> ${data['date']}</td>
//       </tr>
//       <tr>
//         <td><strong>Location Code:</strong> ${data['locationcode']}</td>
//         <td><strong>Location Barcode:</strong> ${data['locationbarcode']}</td>
//       </tr>
//       <tr>
//         <td><strong>WHR Super Name:</strong> ${data['whr_superuse_name']}</td>
//         <td><strong>Phy Warehosue:</strong> ${data['warehousename']}</td>
//       </tr>
    
//       <tr>
//         <td colspan="2"><strong>Remarks:</strong> ${data['remarks']}</td>
//       </tr>
//     </table>
//   </div>

//   <div class="section">
//     <h2>Items</h2>
//     <table class="items-table">
//       <thead>
//         <tr>
//         <th style="text-align: left;">S.No</th>
//         <th style="text-align: left;">I.Code</th>
//         <th style="text-align: left;">I.Details</th>
//         <th class="text-right">Qty</th>
//         </tr>
//       </thead>
//       <tbody>
//         $itemRows
//         <tr class="total-row">
//           <td colspan="3" class="text-right"><strong>Total Qty = </strong></td>
//           <td class="text-right">${data['itemtotalqty']}</td>
//         </tr>
//       </tbody>
//     </table>
//   </div>

// </div>

// <div class="footerposition">
//   <div class="divider"></div>
//   <p><strong>"Bulk goods have been dispatched and received in good condition..."</strong></p>
//   <div class="footer-row">
//     <span><strong>Authorized Signature:</strong> ________________</span>
//     <span><strong>Receiver Signature:</strong> ________________</span>
//   </div>
//   <div class="divider"></div>
// </div>

// <div class="footer">
//   <span id="dateTime"></span>
// </div>

// <script>
// function printAndClose() {
//   const d = new Date();
//   document.getElementById('dateTime').innerHTML =
//     d.getDate().toString().padStart(2, '0') + '-' +
//     d.toLocaleString('en-US', { month: 'short' }).toUpperCase() + '-' +
//     d.getFullYear() + ' ' +
//     d.getHours().toString().padStart(2, '0') + ':' +
//     d.getMinutes().toString().padStart(2, '0') + ':' +
//     d.getSeconds().toString().padStart(2, '0');

//   window.print();
//   setTimeout(() => window.close(), 800);
// }
// </script>

// </body>
// </html>
// """;
// }

// void openPrintHtml(String htmlContent) {
//   final blob = html.Blob([htmlContent], 'text/html');
//   final url = html.Url.createObjectUrlFromBlob(blob);

//   html.window.open(url, "_blank");

//   Future.delayed(Duration(seconds: 5), () {
//     html.Url.revokeObjectUrl(url);
//   });
// }

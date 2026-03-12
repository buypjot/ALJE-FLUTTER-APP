import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../../Database/IpAddress.dart';

class InternalDamageApiService {
  static Future<Map<String, dynamic>> fetchItemDetails(
      {required String type, required String value}) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final response = await http.post(
        Uri.parse("$IpAddress/Get_Item_Details/"),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"type": type, "value": value}),
      );
      print("API URL: $IpAddress/Get_Item_Details/");
      // print("API Response: ${response.body}");
      return json.decode(response.body);
    } catch (e) {
      print("Error in fetchItemDetails: $e");
      throw e;
    }
  }

  static Future<List<dynamic>?> checkItemLocation(
      {required String itemCode,
      required String productBarcode,
      required String serialNo}) async {
    try {
      final ipAddress = await getActive_Location_Mapping_IpAddress();
      final url = "$ipAddress/check-item-location-query/";

      print("Location Check URL: $url");

      final response = await http.post(
        Uri.parse(url),
        body: json.encode({
          "item_code": itemCode,
          "product_code": productBarcode,
          "serial_no": serialNo
        }),
        headers: {"Content-Type": "application/json"},
      );
      print("body: ${json.encode({
            "item_code": itemCode,
            "product_code": productBarcode,
            "serial_no": serialNo
          })}");

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List) return data;
        if (data['status'] == 'success' && data['data'] is List)
          return data['data'];
        return [];
      }
      return null;
    } catch (e) {
      print("Error checking location: $e");
      return null;
    }
  }

  static Future<Map<String, dynamic>> getInternalDamageDetails(
      {String? status, String? startDate, String? endDate}) async {
    final ipAddress = await getActive_Location_Mapping_IpAddress();
    String query = "";
    if (status != null) query += "status=$status&";
    if (startDate != null) query += "start_date=$startDate&";
    if (endDate != null) query += "end_date=$endDate&";

    final url = "$ipAddress/get_internal_damage_details/?$query";
    print("Fetching Internal Damage Details: $url");

    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception("Failed to load damage details: ${response.statusCode}");
    }
  }

  static Future<Map<String, dynamic>> updateInternalDamageStatus(
      {required String id, required String status}) async {
    final ipAddress = await getActive_Location_Mapping_IpAddress();
    final url = "$ipAddress/update_internal_damage_details/";

    print("Updating Status URL: $url");

    final response = await http.post(
      Uri.parse(url),
      headers: {"Content-Type": "application/json"},
      body: json.encode({"id": id, "status": status}),
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception("Failed to update status: ${response.statusCode}");
    }
  }
}

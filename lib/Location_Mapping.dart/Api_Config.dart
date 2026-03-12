import 'dart:convert';
import 'package:http/http.dart' as http;

import '../Database/IpAddress.dart';

class ApiService {
  // Base URL

  // 1. Fetch Warehouse List
  static Future<List<Map<String, String>>> fetchWarehouseList() async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();
    try {
      final response = await http.get(Uri.parse("$IpAddress/Get_WHR_Code/"));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        return data.map<Map<String, String>>((item) {
          return {
            'id': item['WHR_Code']?.toString() ?? '',
            'name': item['Physical_WHR']?.toString() ?? '',
          };
        }).toList();
      }
      throw Exception("Failed to load warehouses");
    } catch (e) {
      print("Error in fetchWarehouseList: $e");
      throw e;
    }
  }

  // 2. Fetch Warehouse Numbers
  // 2. Fetch Warehouse Numbers
  static Future<List<String>> fetchWarehouseNumbers(String warehouseId) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final response = await http.get(
        Uri.parse("$IpAddress/Get_WHR_ID/$warehouseId/"),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);

        // Debug print to see actual response structure
        print("Warehouse numbers response: $data");

        // Handle the response based on your provided format
        if (data['WHR_IDs'] != null) {
          // If WHR_IDs is a List
          if (data['WHR_IDs'] is List) {
            List<dynamic> ids = data['WHR_IDs'];
            return ids.map((id) => id.toString()).toList();
          }
          // If WHR_IDs is a String that might contain a list
          else if (data['WHR_IDs'] is String) {
            String idsString = data['WHR_IDs'];
            // Parse string like "["W1", "W2"]" to list
            try {
              List<dynamic> parsed = json.decode(idsString);
              return parsed.map((id) => id.toString()).toList();
            } catch (e) {
              // If not valid JSON, split by comma
              return idsString.split(',').map((id) => id.trim()).toList();
            }
          }
        }

        print("No WHR_IDs found in response");
        return [];
      } else if (response.statusCode == 404) {
        print("Warehouse not found: $warehouseId");
        return [];
      } else {
        throw Exception(
            "Failed to load warehouse numbers. Status: ${response.statusCode}");
      }
    } catch (e) {
      print("Error in fetchWarehouseNumbers: $e");
      throw e;
    }
  }

  // 3. Fetch Zone List
  static Future<List<String>> fetchZoneList(
      String warehouseId, String warehouseNo) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final response = await http.get(
        Uri.parse("$IpAddress/Zone_Id/$warehouseId/$warehouseNo/"),
      );

      if (response.statusCode == 200) {
        // Parse the JSON response - it's a Map, not a List
        final Map<String, dynamic> jsonResponse = json.decode(response.body);

        // Your format: {"WHR_Code": "JED", "WHR_ID": "W2", "Zone_IDs": ["Z1", "Z2", "Z3", "Z4"]}
        // Extract Zone_IDs from the Map
        final List<dynamic> zoneIds = jsonResponse['Zone_IDs'] as List<dynamic>;

        // Convert to List<String>
        return zoneIds.map((zoneId) => zoneId.toString()).toList();
      } else {
        throw Exception("Failed to load zones. Status: ${response.statusCode}");
      }
    } catch (e) {
      print("Error in fetchZoneList: $e");
      // Rethrow the exception to handle it in the UI
      rethrow;
    }
  }

  // 4. Fetch Bin List
  static Future<List<String>> fetchBinList(
      String warehouseId, String warehouseNo, String zoneId) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final url = "$IpAddress/Get_Bin_ID/$warehouseId/$warehouseNo/$zoneId/";
      print("Fetching bins from: $url");

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        // Parse the JSON response as a Map
        final Map<String, dynamic> data = json.decode(response.body);

        print("Bin List Response: $data");

        // Extract Bin_IDs from the response
        if (data.containsKey('Bin_IDs') && data['Bin_IDs'] is List) {
          final List<dynamic> binIds = data['Bin_IDs'];

          // Convert to List<String>
          return binIds.map<String>((item) => item.toString()).toList();
        } else {
          print("Warning: 'Bin_IDs' not found or not a list in response");
          return []; // Return empty list if structure is unexpected
        }
      } else if (response.statusCode == 404) {
        print("No bins found for $warehouseId/$warehouseNo/$zoneId");
        return [];
      } else {
        throw Exception("Failed to load bins. Status: ${response.statusCode}");
      }
    } catch (e) {
      print("Error in fetchBinList: $e");
      throw e;
    }
  }

  // 5. Fetch Location Measurement
  static Future<Map<String, dynamic>> fetchLocationMeasurement({
    required String WhrCode,
    required String whrId,
    required String zoneId,
    required String binId,
  }) async {
    try {
      final IpAddress = await getActive_Location_Mapping_IpAddress();

      final url = Uri.parse(
        "$IpAddress/Get-Location-Measurement/"
        "?wr_code=$WhrCode&whr_id=$whrId&zone_id=$zoneId&bin_id=$binId",
      );
      print("Fetching location measurement from: $url");

      final response = await http.get(url);

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      throw Exception("Failed to load location measurement");
    } catch (e) {
      print("Error in fetchLocationMeasurement: $e");
      throw e;
    }
  }

  // 6. Fetch Location by Barcode
  static Future<Map<String, dynamic>> fetchLocationByBarcode(
      String warehouseName, String barcode) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final encodedWarehouse = Uri.encodeComponent(warehouseName);
      final url =
          "$IpAddress/Get_Location_By_Barcode/$encodedWarehouse/$barcode/";

      final response = await http.get(Uri.parse(url));
      return json.decode(response.body);
    } catch (e) {
      print("Error in fetchLocationByBarcode: $e");
      throw e;
    }
  }

  // 7. Fetch Item Details
  static Future<Map<String, dynamic>> fetchItemDetails(
      {required String type, required String value}) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final response = await http.post(
        Uri.parse("$IpAddress/Get_Item_Details/"),
        headers: {"Content-Type": "application/json"},
        body: json.encode({"type": type, "value": value}),
      );

      return json.decode(response.body);
    } catch (e) {
      print("Error in fetchItemDetails: $e");
      throw e;
    }
  }

  // 8. Save Location (Example method - customize based on your backend)
  static Future<Map<String, dynamic>> saveLocationData(
      Map<String, dynamic> data) async {
    final IpAddress = await getActive_Location_Mapping_IpAddress();

    try {
      final response = await http.post(
        Uri.parse("$IpAddress/save-location/"),
        headers: {"Content-Type": "application/json"},
        body: json.encode(data),
      );

      return json.decode(response.body);
    } catch (e) {
      print("Error in saveLocationData: $e");
      throw e;
    }
  }

  // 9. Insert WHR Stock
  static Future<Map<String, dynamic>> insertWhrStock(
      Map<String, dynamic> body) async {
    final ipAddress = await getActive_Location_Mapping_IpAddress();
    final url = Uri.parse("$ipAddress/Inbound_wise_insert_whr_stock_serial/");

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        throw Exception(
            "Server error: ${response.statusCode} - ${response.reasonPhrase}");
      }
    } catch (e) {
      print("Error in insertWhrStock: $e");
      throw e;
    }
  }
}


// import 'dart:convert';
// import 'package:http/http.dart' as http;

// Future<List<Map<String, String>>> fetchWarehouseList() async {
//   final url = Uri.parse("http://192.168.10.162:9018/Get_WHR_Code/");

//   final response = await http.get(url);

//   if (response.statusCode == 200) {
//     final List data = jsonDecode(response.body);

//     return data.map<Map<String, String>>((item) {
//       return {
//         'name': item['Physical_WHR'].toString(),
//         'id': item['WHR_Code'].toString(),
//       };
//     }).toList();
//   } else {
//     throw Exception("Failed to load warehouse list");
//   }
// }

// Future<List<String>> fetchWarehouseNumbers(String code) async {
//   final url = Uri.parse('http://192.168.10.162:9018/Get_WHR_ID/$code/');

//   final response = await http.get(url);

//   if (response.statusCode == 200) {
//     final data = jsonDecode(response.body);

//     // Extracting only WHR_IDs list
//     return List<String>.from(data['WHR_IDs']);
//   } else {
//     throw Exception("Failed to load warehouse numbers");
//   }
// }

// Future<List<String>> fetchZoneList(String whrCode, String whrId) async {
//   final url = Uri.parse("http://192.168.10.162:9018/Zone_Id/$whrCode/$whrId/");

//   final response = await http.get(url);

//   if (response.statusCode == 200) {
//     final data = jsonDecode(response.body);

//     return List<String>.from(data['Zone_IDs']);
//   } else {
//     throw Exception("Failed to load Zones");
//   }
// }

// Future<List<String>> fetchBinList(
//     String whrCode, String whrId, String zoneId) async {
//   final url = Uri.parse(
//       "http://192.168.10.162:9018/Get_Bin_ID/$whrCode/$whrId/$zoneId/");

//   final response = await http.get(url);

//   if (response.statusCode == 200) {
//     final data = jsonDecode(response.body);

//     // Return the list of Bin_IDs
//     return List<String>.from(data['Bin_IDs']);
//   } else {
//     throw Exception("Failed to load Bins");
//   }
// }

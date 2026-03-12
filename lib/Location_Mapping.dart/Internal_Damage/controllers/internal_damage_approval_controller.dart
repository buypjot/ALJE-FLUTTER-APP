import 'package:flutter/material.dart';
import '../services/internal_damage_api_service.dart';

class InternalDamageApprovalController extends ChangeNotifier {
  List<dynamic> damageList = [];
  bool isLoading = true;
  String errorMessage = '';

  // Pagination
  int rowsPerPage = 10;
  int currentPage = 1;

  InternalDamageApprovalController() {
    fetchDamageDetails();
  }

  Future<void> fetchDamageDetails() async {
    isLoading = true;
    errorMessage = '';
    notifyListeners();

    try {
      final data = await InternalDamageApiService.getInternalDamageDetails(
          status: "Need_To_Approval");
      if (data['status'] == 'success') {
        damageList = data['data'] ?? [];
        // Ensure currentPage is valid
        if ((currentPage - 1) * rowsPerPage >= damageList.length) {
          currentPage = 1;
        }
      } else {
        errorMessage = data['message'] ?? 'Failed to load data';
        damageList = [];
      }
    } catch (e) {
      errorMessage = 'Error: $e';
      damageList = [];
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateItemStatus(
      Map<String, dynamic> item, String status) async {
    try {
      await InternalDamageApiService.updateInternalDamageStatus(
          id: item['Id'].toString(), status: status);

      item['Damage_Status'] = status;
      notifyListeners();
      return true;
    } catch (e) {
      print("Error updating status: $e");
      return false;
    }
  }

  void setPage(int page) {
    currentPage = page;
    notifyListeners();
  }

  int get totalPages {
    if (damageList.isEmpty) return 1;
    return (damageList.length / rowsPerPage).ceil();
  }

  List<dynamic> get currentItems {
    if (damageList.isEmpty) return [];
    int startIndex = (currentPage - 1) * rowsPerPage;
    int endIndex = startIndex + rowsPerPage;
    if (endIndex > damageList.length) endIndex = damageList.length;
    if (startIndex >= damageList.length) return [];
    return damageList.sublist(startIndex, endIndex);
  }
}

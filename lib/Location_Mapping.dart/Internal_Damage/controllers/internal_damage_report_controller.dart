import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import '../services/internal_damage_api_service.dart';
import '../services/internal_damage_excel_service.dart';
import '../../../components/Responsive.dart';
import '../../../components/ProfessionalLoadingDialog.dart';

class InternalDamageReportController extends ChangeNotifier {
  List<dynamic> damageList = [];
  List<dynamic> allDamageList = [];
  bool isLoading = true;
  String errorMessage = '';

  // Filter Controllers
  final TextEditingController fromDateController = TextEditingController();
  final TextEditingController toDateController = TextEditingController();
  final TextEditingController searchIdController = TextEditingController();
  final TextEditingController searchItemCodeController =
      TextEditingController();

  // Pagination
  int rowsPerPage = 10;
  int currentPage = 1;

  final InternalDamageExcelService _excelService = InternalDamageExcelService();

  InternalDamageReportController() {
    fetchDamageDetails();
  }

  @override
  void dispose() {
    fromDateController.dispose();
    toDateController.dispose();
    searchIdController.dispose();
    searchItemCodeController.dispose();
    super.dispose();
  }

  Future<void> fetchDamageDetails() async {
    isLoading = true;
    errorMessage = '';
    notifyListeners();

    try {
      // Using generic fetch without filters initially to get all data as per original logic
      final data = await InternalDamageApiService.getInternalDamageDetails();

      if (data['status'] == 'success') {
        allDamageList = data['data'] ?? [];
        damageList = List.from(allDamageList);
      } else {
        errorMessage = data['message'] ?? 'Failed to load data';
        allDamageList = [];
        damageList = [];
      }
    } catch (e) {
      errorMessage = 'Connection Error: $e';
      allDamageList = [];
      damageList = [];
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void filterData() {
    damageList = allDamageList.where((item) {
      bool matchDate = true;
      bool matchId = true;
      bool matchItemCode = true;

      // Date Filter
      if (fromDateController.text.isNotEmpty &&
          toDateController.text.isNotEmpty) {
        try {
          DateTime itemDate = DateTime.parse(item['Created_date']);
          DateTime fromDate = DateTime.parse(fromDateController.text);
          DateTime toDate = DateTime.parse(toDateController.text)
              .add(const Duration(days: 1)); // Include end date
          matchDate =
              itemDate.isAfter(fromDate.subtract(const Duration(seconds: 1))) &&
                  itemDate.isBefore(toDate);
        } catch (e) {
          print("Date parsing error: $e");
        }
      }

      // ID Filter
      if (searchIdController.text.isNotEmpty) {
        matchId = item['Uniq_Id']
            .toString()
            .toLowerCase()
            .contains(searchIdController.text.toLowerCase());
      }

      // Item Code Filter
      if (searchItemCodeController.text.isNotEmpty) {
        String searchCode = searchItemCodeController.text.toLowerCase();
        var rawDetails = item['item_details'];
        List<dynamic> details = [];

        if (rawDetails is List) {
          details = rawDetails;
        } else if (rawDetails is String) {
          try {
            var decoded = json.decode(rawDetails);
            if (decoded is List) details = decoded;
          } catch (_) {}
        }

        // Check if any item in the details list has a matching item code
        matchItemCode = details.any((detail) =>
            detail['Item_Code'].toString().toLowerCase().contains(searchCode));
      }

      return matchDate && matchId && matchItemCode;
    }).toList();

    currentPage = 1; // Reset to first page
    notifyListeners();
  }

  void clearFilters() {
    fromDateController.clear();
    toDateController.clear();
    searchIdController.clear();
    searchItemCodeController.clear();
    damageList = List.from(allDamageList);
    currentPage = 1;
    notifyListeners();
  }

  Future<void> selectDate(BuildContext context, bool isFromDate) async {
    DateTime initialDate = DateTime.now();
    DateTime firstDate = DateTime(2000);
    DateTime lastDate = DateTime(2101);

    TextEditingController controller =
        isFromDate ? fromDateController : toDateController;

    if (controller.text.isNotEmpty) {
      try {
        initialDate = DateFormat('yyyy-MM-dd').parse(controller.text);
      } catch (_) {}
    }

    if (!isFromDate) {
      if (fromDateController.text.isNotEmpty) {
        try {
          DateTime fromDate =
              DateFormat('yyyy-MM-dd').parse(fromDateController.text);
          firstDate = fromDate;
          if (initialDate.isBefore(fromDate)) {
            initialDate = fromDate;
          }
        } catch (_) {}
      }
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null) {
      controller.text = DateFormat('yyyy-MM-dd').format(picked);

      // Date Validation Logic
      if (isFromDate) {
        if (toDateController.text.isNotEmpty) {
          try {
            DateTime toDate =
                DateFormat('yyyy-MM-dd').parse(toDateController.text);
            if (toDate.isBefore(picked)) {
              toDateController.clear();
            }
          } catch (_) {}
        }
      }

      filterData();
    }
  }

  Future<void> exportToExcel(BuildContext context) async {
    if (damageList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("No data to export"), backgroundColor: Colors.red),
      );
      return;
    }

    ProfessionalLoadingDialog.show(context,
        message: "Generating Detailed Excel Report...");

    try {
      await _excelService.exportToExcel(
          damageList,
          fromDateController.text.isEmpty
              ? "All Time"
              : fromDateController.text,
          toDateController.text.isEmpty ? "All Time" : toDateController.text);
      Navigator.of(context).pop(); // Close loading
    } catch (e) {
      Navigator.of(context).pop(); // Close loading
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Error exporting Excel: $e"),
            backgroundColor: Colors.red),
      );
    }
  }

  // Pagination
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

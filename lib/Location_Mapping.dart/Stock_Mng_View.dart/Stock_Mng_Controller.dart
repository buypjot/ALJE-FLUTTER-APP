// Stock_Mng_View_Controller.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../Database/IpAddress.dart';

class Stock_Mng_View_Controller extends ChangeNotifier {
  // Private storage
  List<Map<String, dynamic>> _allData = [];
  List<Map<String, dynamic>> _filteredData = [];
  List<Map<String, dynamic>> _paginatedData = [];

  bool _isLoading = false;
  String _searchQuery = '';
  String _currentTabStatus = "Pending Scan"; // Default tab

  // Prevent multiple initializations from UI
  bool dataLoaded = false;

  int _currentPage = 1;
  final int _itemsPerPage = 10;

  // Track dialog state
  bool _isDialogOpen = false;

  // ----------------- Public getters -----------------
  List<Map<String, dynamic>> get allData => _allData;
  List<Map<String, dynamic>> get filteredData => _filteredData;
  List<Map<String, dynamic>> get paginatedData => _paginatedData;
  bool get isLoading => _isLoading;
  int get currentPage => _currentPage;
  int get itemsPerPage => _itemsPerPage;
  int get totalPages =>
      _filteredData.isEmpty ? 1 : (_filteredData.length / _itemsPerPage).ceil();
  String get searchQuery => _searchQuery;
  bool get isDialogOpen => _isDialogOpen;

  // User data
  String? _saveloginname;
  String? _saveloginrole;
  String? _salesloginno;
  String? _saleslogiOrgwarehousename;
  String? _commersialname;
  String? _commersialrole;
  String? _commersialno;

  // User data getters
  String? get saveloginname => _saveloginname;
  String? get saveloginrole => _saveloginrole;
  String? get salesloginno => _salesloginno;
  String? get commersialname => _commersialname;
  String? get commersialrole => _commersialrole;
  String? get commersialno => _commersialno;

  // ----------------- Initialization -----------------
  Future<void> initialize() async {
    await _loadSalesmanName();
    await updateTabStatus("Pending Scan");
    await fetchStockManagerData();
  }

  // Load user data from shared preferences
  Future<void> _loadSalesmanName() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      _saveloginname = prefs.getString('saveloginname');
      _saveloginrole = prefs.getString('salesloginrole');
      _salesloginno = prefs.getString('salesloginno');
      _commersialrole = prefs.getString('commersialrole');
      _commersialname = prefs.getString('commersialname');
      _commersialno = prefs.getString('commersialno');
      _saleslogiOrgwarehousename = prefs.getString('saleslogiOrgwarehousename');

      print(
          "Loaded user data: $_saveloginname, $_saveloginrole, $_salesloginno");
      print(
          "Commercial data: $_commersialname, $_commersialrole, $_commersialno");
    } catch (e) {
      print("Error loading salesman name: $e");
    }
  }

  // ----------------- Dialog State Management -----------------
  void markDialogOpened() {
    _isDialogOpen = true;
    notifyListeners();
  }

  void markDialogClosed() {
    _isDialogOpen = false;
    notifyListeners();
    // Refresh data when dialog closes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fetchStockManagerData();
    });
  }

  // ----------------- Fetch from API -----------------
  Future<void> fetchStockManagerData() async {
    try {
      _isLoading = true;
      // notifyListeners(); // Avoid notifying here to prevent build errors during build

      final IpAddress = await getActive_Location_Mapping_IpAddress();
      final response = await http.get(
        Uri.parse(
            "$IpAddress/Get_Stock_Manager/?warehouse_name=$_saleslogiOrgwarehousename"),
      );

      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);

        if (jsonResponse is Map && jsonResponse["status"] == "success") {
          final List<dynamic> raw = jsonResponse["data"] ?? [];
          // Ensure Map<String, dynamic> format
          _allData = raw.map<Map<String, dynamic>>((e) {
            if (e is Map<String, dynamic>) return e;
            return Map<String, dynamic>.from(e as Map);
          }).toList();
        } else {
          _allData = [];
        }
      } else {
        _allData = [];
        debugPrint('HTTP Error: ${response.statusCode}');
      }

      // After loading, apply filters (and pagination)
      _applyFilters();
    } catch (e, st) {
      debugPrint('Exception in fetchStockManagerData: $e\n$st');
      _allData = [];
      _filteredData = [];
      _paginatedData = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ----------------- Search / Filter -----------------
  set searchQuery(String value) {
    _searchQuery = value;
    _applyFilters();
    notifyListeners();
  }

  Future<void> updateTabStatus(String status) async {
    _currentTabStatus = status;
    _searchQuery = ''; // Clear search query
    _currentPage = 1; // Reset to first page
    await fetchStockManagerData(); // Fetch fresh data from URL as requested
  }

  void _applyFilters() {
    // 1. First apply Tab-based filtering
    var data = _allData.where((item) {
      final status = item['Scan_Status']?.toString() ?? 'Not Started';
      if (_currentTabStatus == "Finished Scan") {
        return status == "Finished Scan";
      } else {
        // Pending Scan logic: anything NOT "Finished Scan"
        return status != "Finished Scan";
      }
    }).toList();

    // 2. Then apply search filter if exists
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      data = data.where((item) {
        final uniq = (item['Uniq_Id'] ?? '').toString().toLowerCase();
        final whr = (item['Warehouse_Name'] ?? '').toString().toLowerCase();
        final loc = (item['Location_Code'] ?? '').toString().toLowerCase();
        final user =
            (item['WHR_Super_User_Name'] ?? '').toString().toLowerCase();
        final userno = (item['WHR_SuperUserNo'] ?? '').toString().toLowerCase();
        final barcode =
            (item['Location_Barcode'] ?? '').toString().toLowerCase();
        return uniq.contains(q) ||
            whr.contains(q) ||
            loc.contains(q) ||
            user.contains(q) ||
            userno.contains(q) ||
            barcode.contains(q);
      }).toList();
    }

    _filteredData = data;

    // reset to first page if current page would be out of range
    if (_currentPage > totalPages) _currentPage = 1;
    _updatePagination();
  }

  // ----------------- Pagination -----------------
  void _updatePagination() {
    final start = (_currentPage - 1) * _itemsPerPage;
    final end = start + _itemsPerPage;
    if (_filteredData.isEmpty) {
      _paginatedData = [];
    } else {
      final safeEnd = end > _filteredData.length ? _filteredData.length : end;
      _paginatedData = _filteredData.sublist(start, safeEnd);
    }
  }

  void nextPage() {
    if (_currentPage < totalPages) {
      _currentPage++;
      _updatePagination();
      notifyListeners();
    }
  }

  void previousPage() {
    if (_currentPage > 1) {
      _currentPage--;
      _updatePagination();
      notifyListeners();
    }
  }

  // ----------------- Utilities -----------------
  Future<void> refreshData() async {
    _searchQuery = ''; // Clear search state
    await fetchStockManagerData();
  }

  void clearSearch() {
    _searchQuery = '';
    _applyFilters();
    notifyListeners();
  }
}

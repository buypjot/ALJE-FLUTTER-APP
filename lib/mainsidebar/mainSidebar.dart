import 'dart:convert';
import 'dart:math';
import 'package:aljeflutterapp/Inbound/Inbound_Receiver/GatePassOnProgressView/GatePassOnProgressView.dart';
import 'package:aljeflutterapp/Inbound/Reports/DocNo_History_Report.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Internal_Damage/Internal_Damage_main_page.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Internal_Transfer/Internal_Transfer_main_page.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Old_Stock_Location_Mapping_Main_Page.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Reports/Overall_Item_Location.dart';
import 'package:aljeflutterapp/Location_Mapping.dart/Stock_Mng_View.dart/Stock_Mng_View_Main_Page.dart';
import 'package:aljeflutterapp/Reports/Inter_ORG_Report/Inter_ORG_mainpage.dart';
import 'package:aljeflutterapp/Reports/PickScanViewReport.dart';
import 'package:aljeflutterapp/Reports/RI_Report_page.dart';
import 'package:aljeflutterapp/Reports/ReturnInvoice.dart';
import 'package:aljeflutterapp/Reports/ViewDispatch.dart';
import 'package:aljeflutterapp/Reports/ViewPicking.dart';
import 'package:aljeflutterapp/Reports/ShippingViewReport.dart';
import 'package:aljeflutterapp/Reports/invoicedetailsreport.dart';
import 'package:aljeflutterapp/SerialNoTrackingView/SerialNoTrackingView.dart';
import 'package:aljeflutterapp/cacheupdate.date/services/version_service.dart';
import 'package:aljeflutterapp/components/Style.dart';
import 'package:aljeflutterapp/dispatch/Commersial_Form.dart';
import 'package:aljeflutterapp/dispatch/Completed_dispatch/Completed_dispatch_page.dart';
import 'package:aljeflutterapp/dispatch/Load_Intruck.dart/Load_Intruck_page.dart';
import 'package:aljeflutterapp/dispatch/Load_live_stage/live_staging_page.dart';
import 'package:aljeflutterapp/dispatch/Pending_Scan_upload.dart';
import 'package:aljeflutterapp/dispatch/New_PickingMan.dart';
import 'package:aljeflutterapp/dispatch/New_Truckscanpage.dart';
import 'package:aljeflutterapp/dispatch/PickScanListPage.dart';
// import 'package:aljeflutterapp/dispatch/LiveStagingPage.dart';
import 'package:aljeflutterapp/dispatch/ReturnDispatch.dart';
import 'package:aljeflutterapp/dispatch/Shipment_Truck_Page.dart';
import 'package:aljeflutterapp/dispatch/Stage_Return.dart';
import 'package:aljeflutterapp/dispatch/InterORGTransfer.dart';
import 'package:aljeflutterapp/dispatch/on_progress_dispatch/on_progress_dispatch_page.dart';
import 'package:aljeflutterapp/dispatch/Return%20Re--Dispatch/Return_Re-Dispatch_main_page.dart';
import 'package:aljeflutterapp/main.dart';
import 'package:aljeflutterapp/welcomedashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/dispatch/CreateDispatch.dart';
import 'package:aljeflutterapp/dispatch/GeneratePickman.dart';
import 'package:aljeflutterapp/dispatch/NewGenerateDispatch.dart';

import 'package:flutter/material.dart';
import '../Finance_Team/Outbound_Fulfilled_dispatch/Outbound_Fullfilled_dispatch_page.dart';
import '../Inbound/Inbound_Initiator/ShipmentExpense.dart';
import '../Inbound/Inbound_Initiator/Inbound_Entry/inboundEntry.dart';
import '../Inbound/Inbound_Initiator/ShipmentDocumentUpload.dart';
import '../Inbound/Inbound_Manager/Shipment-report.dart';
import '../Inbound/Inbound_Pickman/MobileScan.dart';
import '../Inbound/Inbound_Pickman/Pickman_view.dart';
import '../Inbound/Inbound_Product_Receiver/ScannedProductShipmentDetails.dart';
import '../Inbound/Inbound_Receiver/CompletedGatePassView/CompletedGatePassView.dart';
import '../Inbound/Inbound_Receiver/GatePassView/Gate_Pass_View.dart';
import '../Inbound/Inbound_Receiver/ScannedShipmentApproval.dart';
import '../Inbound/Inbound_Receiver/Shipment_Details.dart';
import '../Inbound/Inbound_Receiver/Shipment_View.dart';
import '../Inbound/Inbound_Spares_Receiver/ScannedSparesShipmentDetails.dart';
import '../Inbound/Reports/ExpenseReport.dart';
import '../Inbound/Reports/InboundFulfilled.dart';
import '../Inbound/Reports/InboundProgress.dart';
import '../Inbound/Reports/InboundReport.dart';
import '../Inbound/Reports/PickmanScannedReport.dart';
import '../Inbound/Reports/ReportMainPage.dart';
import '../Inbound/Reports/ShipmentContainerDetails.dart';
import '../Inbound/Reports/ShipmentDocumentReport.dart';
import '../Reports/DeliveredView.dart';
import '../Reports/Dispatch_Confirmation_Report/Dispatch_Confirmation_Report_Main_Page.dart';
import '../Reports/PickManPendingReport.dart';
import '../Reports/StagingReports.dart';
import '../components/Responsive.dart';
import 'package:aljeflutterapp/dashboard.dart';

import 'package:aljeflutterapp/mainsidebar/QuickBillAccessDialog.dart';
import '../dispatch/Dispatch_Conformation_View/Dispatch_Conformation_Main_page.dart';
import '../dispatch/Generate_Dispatch/Generate_Dispatch_Main_Page.dart';
import 'Swape_Super_Main_Page.dart';

class MainSidebar extends StatefulWidget {
  final int initialPageIndex;

  final List<String> enabledItems;
  MainSidebar({
    this.initialPageIndex = 0,
    required this.enabledItems, // Required parameter for enabledItems
  });

  @override
  _MainSidebarState createState() => _MainSidebarState();
}

// Class to hold page information
class PageInfo {
  final Widget page;
  final String title;
  final IconData icon;
  final bool isMainPage;

  PageInfo({
    required this.page,
    required this.title,
    required this.icon,
    this.isMainPage = true,
  });
}

class _MainSidebarState extends State<MainSidebar> {
  int _currentIndex = 0;
  bool _isOpen = true;
  bool _isDarkMode = false;
  List<int> _breadcrumbIndices = [];
  late List<bool> _enabledItems;

  String? saveloginrole = '';
  String? saveloginname = '';
  String? commersialrole = '';
  String shipmentIdPassed = '';

  String Save_Swape_Login_Name = '';
  String Save_Swape_Login_No = '';
  String Save_Swape_Login_Role = '';
  String Save_Swape_Login_OrgId = '';
  String Save_Swape_Login_WHSEName = '';

  String BAYAN_NO = '';
  String DOC_NO = '';

  // Map to hold all pages with their keys
  final Map<int, PageInfo> _allPages = {};

  @override
  void initState() {
    super.initState();
    _initializePages();

    // Initialize _enabledItems synchronously because it's required for build()
    _enabledItems = _getMainPages().asMap().entries.map((entry) {
      return entry.key == 0
          ? true
          : widget.enabledItems.contains(entry.value.title);
    }).toList();

    _loadSalesmanName();
    getConnectionName();
    loadAccessStatus();
    _currentIndex = widget.initialPageIndex;
    _breadcrumbIndices.add(_currentIndex);
  }

  void loadAccessStatus() async {
    await fetchSwapewhrSuperuserStatus();
    await checkQuickBillVisibility(); // Check visibility on load
    setState(() {}); // refresh UI after getting API result
  }

  bool _isQuickBillVisible = false;

  Future<void> checkQuickBillVisibility() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String username = prefs.getString('salesloginno') ?? '';

      if (username.isEmpty) {
        _isQuickBillVisible = false;
        return;
      }
      final ipAddress = await getActiveIpAddress();

      final url =
          Uri.parse("$ipAddress/quick-bill-visibility/?username=$username");

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);
        setState(() {
          _isQuickBillVisible = jsonData['quick_bill_visible'] == true;
        });
      } else {
        setState(() {
          _isQuickBillVisible = false;
        });
      }
    } catch (e) {
      print("Error fetching Quick Bill visibility: $e");
      setState(() {
        _isQuickBillVisible = false;
      });
    }
  }

  bool swapewhrsuperuser = false;
  Future<bool> fetchSwapewhrSuperuserStatus() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String superuserno = prefs.getString('salesloginno') ?? '';

      final ipAddress = await getActiveIpAddress();
      final url =
          Uri.parse("$ipAddress/Get_employee_access_type/$superuserno/");

      // print("API URL: $url");

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body);

        if (jsonData["status"] == "success") {
          final data = jsonData["data"][0];
          String enableStatus = data["enable_status"].toString().toLowerCase();

          swapewhrsuperuser = (enableStatus == "true");

          // print("swapewhrsuperuser = $swapewhrsuperuser");

          return swapewhrsuperuser;
        }
      }

      swapewhrsuperuser = false;
      return false;
    } catch (e) {
      print("Error fetching WHR Superuser: $e");
      swapewhrsuperuser = false;
      return false;
    }
  }

  Future<void> _loadSalesmanName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      saveloginname = prefs.getString('saveloginname') ?? 'Unknown Salesman';
      saveloginrole = prefs.getString('salesloginrole') ?? 'Unknown Salesman';
      commersialrole = prefs.getString('commersialrole') ?? 'Unknown Salesman';
      Save_Swape_Login_WHSEName =
          prefs.getString('Save_Swape_Login_WHSEName') ?? '';
      Save_Swape_Login_Name = prefs.getString('Save_Swape_Login_Name') ?? '';
      Save_Swape_Login_No = prefs.getString('Save_Swape_Login_No') ?? '';
      Save_Swape_Login_Role = prefs.getString('Save_Swape_Login_Role') ?? '';
      Save_Swape_Login_OrgId = prefs.getString('Save_Swape_Login_OrgId') ?? '';

      // _enabledItems is now initialized in initState
    });
  }

  int dashboardIndex = 0;
  int CreateDispatchIndex = 1;

  int OnProgressDispatchIndex = 2;
  int PendingPickIndex = 3;
  int ViewPickIndex = 4;
  int StagingViewIndex = 5;
  int LoadInTruckIndex = 6;
  int FullFilledDispatchIndex = 7;
  int ShippedViewIndex = 8;
  int PendingScanIndex = 9;
  int ReceviedIndex = 10;
  int ReDispatchIndex = 11;
  int UpdateProductCodeIndex = 12;
  int ReportIndex = 13;
  int PickScanListIndex = 14;
  int PickedViewIndex = 15;
  int StagingReturnIndex = 16;
  int LiveStageIndex = 17;
  int GeneratePickingIndex = 18;
  int ViewDispatchIndex = 19;
  int PickupManIndex = 20;
  int PickManViewIndex = 21;
  int TruckScanListIndex = 22;
  int GenerateDispatchIndex = 23;
  int DeliveredViewIndex = 24;
  int InterORGTransferIndex = 25;
  int ShipmentTruckingIndex = 26;
  int InterORGMainPageIndex = 27;
  int InvoiceReturnIndex = 28;
  int IRReportIndex = 29;

  int LocationmappingIndex = 2001;
  int StockManagementViewIndex = 2002;

  int OverallItemLocationIndex = 2003;

  int InterDamageLocationIndex = 2004;

  int InterTransferLocationIndex = 2005;

  int DispatchConformationIndex = 32;
  int DispatchCOnfirmedViewndex = 33;
  int GenerateRequestIndex = 34;
  int GatePassViewIndex = 2022;
  int BayanExpenseIndex = 1000;

  int inboundentryIndex = 1001;
  int ShipmentExpenseIndex = 1002;
  int ShipmentViewIndex = 1003;
  int ShipmentDetailsIndex = 1004;
  int mobileScanIndex = 1005;

  int PickmanViewIndex = 1006;
  int ScannedShipmentApprovalIndex = 1007;
  int ShipmentReportIndex = 1008;
  int ScannedProductShipmentDetailsIndex = 1009;
  int ScannedSparesShipmentDetailsIndex = 1010;
  int InboundReportIndex = 1011;
  int ExpenseReportIndex = 1012;
  int PickmanScannedReportIndex = 1013;
  int BayanUploadPageIndex = 1014;
  int BayanReportPageIndex = 1015;
  int InboundReportsIndex = 1016;
  int ShipmentContainerDetailsIndex = 1017;
  int DamageEntryIndex = 1018;
  int InboundProgressViewIndex = 1023;
  int InboundFulfilledIndex = 1024;

  int CompletedGatePassViewIndex = 1025;
  int GatePassOnProgressViewIndex = 1026;
  int DocnoHistoryReportIndex = 1027;
  int FinanceFullFilledDispatchIndex = 1028;
  int SerialNoTrackingViewIndex = 1029;

  int financeFulfilledDispatchIndex = 5000;

  void _initializePages() {
    // Initialize all pages with their keys
    _allPages[dashboardIndex] = PageInfo(
      page: const Dashboard(),
      title: 'Dashboard',
      icon: Icons.dashboard,
    );

    _allPages[CreateDispatchIndex] = PageInfo(
      page: const CreateDispatch(),
      title: 'Create Dispatch',
      icon: Icons.local_shipping_outlined,
    );
    // _allPages[GenerateRequestIndex] = PageInfo(
    //   page: const Generate_Request_Main_Page(),
    //   title: 'Generate Request',
    //   icon: Icons.post_add,
    // );

    _allPages[OnProgressDispatchIndex] = PageInfo(
      page: OnProgressDispatchPage(togglePageGeneratePicking,
          EdittogglePageViewDispatchReports, togglePageGeneratedispatch),
      title: 'On Progress Dispatch',
      icon: Icons.delivery_dining,
    );

    _allPages[PendingPickIndex] = PageInfo(
      page: PickManPendingReport(),
      title: 'Pending Pick',
      icon: Icons.pending,
    );

    _allPages[ViewPickIndex] = PageInfo(
      page: ViewPicking(),
      title: 'View Pick',
      icon: Icons.visibility,
    );

    _allPages[StagingViewIndex] = PageInfo(
      page: StagingReports(),
      title: 'Staging View',
      icon: Icons.view_module,
    );

    _allPages[LoadInTruckIndex] = PageInfo(
      page: LoadInTruckPage(togglePageGeneratedispatch, '', '', '', '', '', ''),
      title: 'Load Intruck',
      icon: Icons.local_shipping,
    );

    _allPages[FullFilledDispatchIndex] = PageInfo(
      page: CompletedDispatchPage(togglePageViewDispatchReports),
      title: 'Fulfilled Dispatch',
      icon: Icons.check_circle_outline,
    );

    _allPages[ShippedViewIndex] = PageInfo(
      page: ShippingVieew(),
      title: 'Shipped View',
      icon: Icons.local_shipping_outlined,
    );

    _allPages[PendingScanIndex] = PageInfo(
      page: Delivery_Status_page(),
      title: 'Pending Scan',
      icon: Icons.track_changes,
    );
    // _allPages[DispatchConformationIndex] = PageInfo(
    //   page: DispatchConfirmation_mainpage(),
    //   title: 'Dispatch Confirm',
    //   icon: Icons.assignment_turned_in_outlined,
    // );
    // _allPages[DispatchCOnfirmedViewndex] = PageInfo(
    //   page: Dispatch_Confirmation_Report_Main_Page(),
    //   title: 'Confirmed View',
    //   icon: Icons.fact_check_outlined,
    // );

    _allPages[ReceviedIndex] = PageInfo(
      page: ReturnDispatch(togglePageReturnconcepts),
      title: 'Received',
      icon: Icons.assignment_return,
    );

    _allPages[ReDispatchIndex] = PageInfo(
      page: Return_re_dispatch_page(
          togglePageGeneratePicking, EdittogglePageViewDispatchReports),
      title: 'Re-Dispatch',
      icon: Icons.replay_circle_filled,
    );

    // _allPages[UpdateProductCodeIndex] = PageInfo(
    //   page: MasterProductCodeUPdate(),
    //   title: 'Update Productcode',
    //   icon: Icons.qr_code_scanner,
    // );

    _allPages[ReportIndex] = PageInfo(
      page: invoicedetialsreports(),
      title: 'Report',
      icon: Icons.bar_chart,
    );

    _allPages[PickScanListIndex] = PageInfo(
      page: PickScanListPage(togglePagePickman),
      title: 'Pick Scan List',
      icon: Icons.qr_code_2,
    );

    _allPages[PickedViewIndex] = PageInfo(
      page: PickedView(togglePagePickmanReport),
      title: 'Picked View',
      icon: Icons.checklist,
    );

    _allPages[StagingReturnIndex] = PageInfo(
      page: Stage_returnView(''),
      title: 'Staging Return',
      icon: Icons.keyboard_return,
    );

    _allPages[LiveStageIndex] = PageInfo(
      page: Live_StagingPage(togglePageTruckscanpageh),
      title: 'Live Stage',
      icon: Icons.directions_car_filled,
    );

    // Sub pages (not shown in main sidebar)
    _allPages[GeneratePickingIndex] = PageInfo(
      page: Generatepicking(''),
      title: 'Generate Picking',
      icon: Icons.fact_check,
    );

    _allPages[ViewDispatchIndex] = PageInfo(
      page: ViewDispatch(
          '', false, false, toggledispatchrequestpagefromviewdispatch),
      title: 'View Dispatch',
      icon: Icons.article_outlined,
      // isMainPage: false,
    );

    _allPages[PickupManIndex] = PageInfo(
      page: PickingManpage(togglePagePickmaMainpage),
      title: 'Pickup Man',
      icon: Icons.people_alt,
      // isMainPage: false,
    );

    _allPages[PickManViewIndex] = PageInfo(
      page: PickManViewReport(),
      title: 'Pick Man View',
      icon: Icons.person_pin,
      // isMainPage: false,
    );

    _allPages[TruckScanListIndex] = PageInfo(
      page: TruckScanList(togglePageGeneratedispatch, '', '', '', '', '', ''),
      title: 'Truck Scan List',
      icon: Icons.qr_code,
      // isMainPage: false,
    );

    _allPages[GenerateDispatchIndex] = PageInfo(
      page: GenerateDispatch(togglePageGeneraldispatch, '', '', '', '', '', ''),
      title: 'Generate Dispatch',
      icon: Icons.auto_fix_high,
      // isMainPage: false,
    );

    _allPages[DeliveredViewIndex] = PageInfo(
      page: DeliveredView(togglePageGeneratePicking),
      title: 'Delivered View',
      icon: Icons.inventory_2,
      // isMainPage: false,
    );

    _allPages[InterORGTransferIndex] = PageInfo(
      page: Inter_ORG_Transfer(togglePageViewShipmentTrucking),
      title: 'Inter ORG Transfer',
      icon: Icons.compare_arrows,
      // isMainPage: false,
    );

    _allPages[ShipmentTruckingIndex] = PageInfo(
      page:
          Shipment_Truck_page(togglePageViewShipmentinvoice, shipmentIdPassed),
      title: 'Shipment Trucking',
      icon: Icons.fire_truck,
      // isMainPage: false,
    );

    _allPages[InterORGMainPageIndex] = PageInfo(
      page: Inter_ORG_Main_page(),
      title: 'Inter Org View',
      icon: Icons.bar_chart_rounded,
      // isMainPage: false,
    );

    _allPages[InvoiceReturnIndex] = PageInfo(
      page: Return_invoice(),
      title: 'Invoice Return',
      icon: Icons.assignment_returned,
      // isMainPage: false,
    );

    _allPages[IRReportIndex] = PageInfo(
      page: RI_Report_page(),
      title: 'IR Report',
      icon: Icons.receipt_long,
      // isMainPage: false,
    );

    _allPages[LocationmappingIndex] = PageInfo(
      page: Old_Stock_Added_Location_Maping_Main_Page(
        topbarname: 'Exist Stock Location Mapping',
      ),
      title: 'Exist Stock Location',
      icon: Icons.add_location_alt_outlined,
      // isMainPage: false,
    );

    _allPages[StockManagementViewIndex] = PageInfo(
      page: Stock_Mng_View(
        topbarname: 'Stock Management View',
      ),
      title: 'Stock Mng View',
      icon: Icons.inventory_outlined,
      // isMainPage: false,
    );
    _allPages[OverallItemLocationIndex] = PageInfo(
      page: Overall_Item_Location(
        topbarname: 'Overall Item Location',
      ),
      title: 'Overall Item Loc',
      icon: Icons.warehouse_outlined,
    );

    _allPages[InterDamageLocationIndex] = PageInfo(
      page: Inter_Damage_Main_page(
        topbarname: 'Internal Damage View',
      ),
      title: 'Internal Damage',
      icon: Icons.broken_image_outlined,
    );

    _allPages[InterTransferLocationIndex] = PageInfo(
      page: Inter_Transfer_Main_page(
        topbarname: 'Internal Transfer View',
      ),
      title: 'Internal Transfer',
      icon: Icons.swap_horiz,
    );
    // Inbound Entry Page
    _allPages[InboundProgressViewIndex] = PageInfo(
      page: InboundProgress(),
      title: 'Inbound Progress',
      icon: Icons.on_device_training,
      // isMainPage: false,
    );
    _allPages[inboundentryIndex] = PageInfo(
      page: InboundInitiatorEntryPage(),
      title: 'Inbound Entry',
      icon: Icons.inbox_rounded,
      // isMainPage: false,
    );
    _allPages[InboundReportIndex] = PageInfo(
      page: InboundReport(),
      title: 'Inbound Report',
      icon: Icons.edit_document,
      // isMainPage: false,
    );
    _allPages[InboundReportsIndex] = PageInfo(
      page: InboundReports(),
      title: 'Inbound View',
      icon: Icons.file_copy,
      // isMainPage: false,
    );

    _allPages[InboundFulfilledIndex] = PageInfo(
      page: InboundFulfilled(),
      title: 'Inbound Fulfilled',
      icon: Icons.broken_image,
      // isMainPage: false,
    );

    _allPages[BayanExpenseIndex] = PageInfo(
      page: BayanExpense(),
      title: 'Shipment Expense',
      icon: Icons.outbond,
      // isMainPage: false,
    );

    _allPages[ShipmentDetailsIndex] = PageInfo(
      page: ShipmentDetailsPage(
        bayanNo: BAYAN_NO,
        docNo: DOC_NO,
        onGatePassCreated: () {
          setState(() {
            _currentIndex = ShippedViewIndex;
            _updateBreadcrumb(_currentIndex);
          });
        },
      ),
      title: 'Shipment Details',
      icon: Icons.list_alt,
      // isMainPage: false,
    );
    _allPages[PickmanViewIndex] = PageInfo(
      page: Pickman_View(togglePageMobileScan),
      title: 'Pickman View',
      icon: Icons.assignment_ind,
      // isMainPage: false,
    );

    _allPages[mobileScanIndex] = PageInfo(
      page: MobileScan(item: _mobileScanItem),
      title: 'Mobile Scan',
      icon: Icons.document_scanner,
      // isMainPage: false,
    );

    _allPages[ScannedShipmentApprovalIndex] = PageInfo(
      page: ScannedShipmentApproval(),
      title: 'Scanned Shipment Approval',
      icon: Icons.approval,
      // isMainPage: false,
    );

    _allPages[ShipmentReportIndex] = PageInfo(
      page: ShipmentReport(),
      title: 'Shipment Report',
      icon: Icons.file_copy,
      // isMainPage: false,
    );

    _allPages[ScannedProductShipmentDetailsIndex] = PageInfo(
      page: ScannedProductShipmentDetails(),
      title: 'Scanned Product Shipment Details',
      icon: Icons.qr_code,
      // isMainPage: false,
    );

    _allPages[ScannedSparesShipmentDetailsIndex] = PageInfo(
      page: ScannedSparesShipmentDetails(),
      title: 'Scanned Spares Shipment Details',
      icon: Icons.qr_code,
      // isMainPage: false,
    );

    _allPages[ExpenseReportIndex] = PageInfo(
      page: ExpenseReport(),
      title: 'Expense Report',
      icon: Icons.file_copy,
      // isMainPage: false,
    );

    _allPages[PickmanScannedReportIndex] = PageInfo(
      page: PickmanScannedReport(),
      title: 'Pickman Scanned View',
      icon: Icons.scanner,
      // isMainPage: false,
    );
    _allPages[BayanUploadPageIndex] = PageInfo(
      page: BayanUploadPage(),
      title: 'Shipment Documents Upload',
      icon: Icons.upload,
      // isMainPage: false,
    );

    _allPages[BayanReportPageIndex] = PageInfo(
      page: BayanReportPage(),
      title: 'Shipment Documents Report',
      icon: Icons.file_present,
      // isMainPage: false,
    );

    _allPages[ShipmentContainerDetailsIndex] = PageInfo(
      page: ShipmentContainerDetails(),
      title: 'Shipment Container Details',
      icon: Icons.local_shipping_outlined,
      // isMainPage: false,
    );

    _allPages[GatePassOnProgressViewIndex] = PageInfo(
      page: GatePassOnProgressView(),
      title: 'Receiver OnProgress View',
      icon: Icons.file_copy,
      // isMainPage: false,
    );

    _allPages[ShipmentViewIndex] = PageInfo(
      page: ShipmentView(togglePageBayanDetails),
      title: 'Shipment View',
      icon: Icons.local_shipping,
      // isMainPage: false,
    );

    _allPages[GatePassViewIndex] = PageInfo(
      page: GatePassView(),
      title: 'GatePass View',
      icon: Icons.exit_to_app,
      // isMainPage: false,
    );

    _allPages[CompletedGatePassViewIndex] = PageInfo(
      page: Completedgatepassview(),
      title: 'Completed GatePass View',
      icon: Icons.task_alt,
      // isMainPage: false,
    );

    _allPages[DocnoHistoryReportIndex] = PageInfo(
      page: DocnoHistoryReport(),
      title: 'DocNo History Report',
      icon: Icons.history_edu,
      // isMainPage: false,
    );

    _allPages[SerialNoTrackingViewIndex] = PageInfo(
      page: SerialNoTrackingView(),
      title: 'SerialNo Tracking View',
      icon: Icons.check_circle_outline,
    );
    _allPages[FinanceFullFilledDispatchIndex] = PageInfo(
      page: Outbound_FulfilledDispatchPage(togglePageViewDispatchReports),
      title: 'Outbound Fullfilled Dispatch',
      icon: Icons.attach_money,
    );
  }

  // Get only main pages for the sidebar
  List<PageInfo> _getMainPages() {
    return _allPages.entries
        .where((entry) => entry.value.isMainPage)
        .map((entry) => entry.value)
        .toList();
  }

  // Get the current page widget
  Widget get _currentPage {
    return _allPages[_currentIndex]?.page ?? const SizedBox();
  }

  OverlayEntry? _overlayEntry;
  bool _isTooltipVisible = false;

  void _showTooltip(BuildContext context, Offset iconPosition) {
    if (_isTooltipVisible) return; // Prevent multiple tooltips at the same time

    _isTooltipVisible = true;

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        left: iconPosition.dx + 50, // Adjust to center the tooltip
        top: iconPosition.dy - 40, // Position above the icon
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              saveloginname ?? "Unknown User",
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context)?.insert(_overlayEntry!);

    // Auto-hide the tooltip after 10 seconds
    Future.delayed(const Duration(seconds: 10), () {
      _removeTooltip();
    });
  }

  void _removeTooltip() {
    if (!_isTooltipVisible) return;

    _overlayEntry?.remove();
    _overlayEntry = null;
    _isTooltipVisible = false;
  }

  bool _isMobile(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return size.width < 600; // Define mobile based on screen width
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = !Responsive.isMobile(context);

    return VersionDialogWrapper(
      child: Scaffold(
        appBar: !isDesktop
            ? AppBar(
                title: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _allPages[_currentIndex]?.title ?? 'Unknown Page',
                        style: const TextStyle(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 20),
                      GestureDetector(
                        onTapDown: (details) {
                          if (_isMobile(context)) {
                            _showTooltip(context, details.globalPosition);
                          }
                        },
                        onTapCancel: _removeTooltip,
                        onTapUp: (_) => _removeTooltip(),
                        child: Row(
                          children: [
                            Image.asset(
                              "assets/images/user.png",
                              height: 50,
                              width: 50,
                              fit: BoxFit.cover,
                            ),
                            const Icon(
                              Icons.arrow_drop_down_outlined,
                              size: 27,
                            ),
                            const SizedBox(width: 10),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
        drawer: !isDesktop
            ? Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Drawer(
                  width: MediaQuery.of(context).size.width * 0.51,
                  child: toggle(context, isDesktop),
                ),
              )
            : null,
        body: Row(
          children: [
            if (!Responsive.isMobile(context)) toggle(context, isDesktop),
            Expanded(
              child: Container(
                color: _isDarkMode ? Colors.grey[850] : Colors.white,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBreadcrumb(),
                    Expanded(
                      child: _allPages[_currentIndex]?.page ?? const SizedBox(),
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getCurrentPageTitle() {
    return _breadcrumbIndices
        .map((index) => _allPages[index]?.title ?? 'Unknown Page')
        .join(' > ');
  }

  Future<void> save_loinName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? saveloginname = prefs.getString('Save_Swape_Login_Name');
    await SharedPrefs.saveloginname(saveloginname!);
  }

  Future<void> save_loinNo() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? salesloginno = prefs.getString('Save_Swape_Login_No');
    await SharedPrefs.salesloginno(salesloginno!);
  }

  Future<void> save_loinRole() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? salesloginrole = prefs.getString('Save_Swape_Login_Role');
    await SharedPrefs.salesloginrole(salesloginrole!);
  }

  Future<void> save_loinOrgId() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? saleslogiOrgid = prefs.getString('Save_Swape_Login_OrgId');
    await SharedPrefs.saleslogiOrgid(saleslogiOrgid!);
  }

  Future<void> save_loinWHSEName() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? saleslogiOrgwarehousename =
        prefs.getString('Save_Swape_Login_WHSEName');
    await SharedPrefs.saleslogiOrgwarehousename(saleslogiOrgwarehousename!);
  }

  Widget _buildBreadcrumb() {
    double screenWidth = MediaQuery.of(context).size.width;
    double formWidth =
        screenWidth > 900 ? screenWidth * 0.5 : screenWidth * 0.9;

    return Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _breadcrumbIndices.asMap().entries.map((entry) {
                      int index = entry.key;
                      int pageIndex = entry.value;
                      String title = _allPages[pageIndex]?.title ?? 'Unknown';
                      Color textColor = _currentIndex == pageIndex
                          ? Colors.blue
                          : Colors.grey;

                      return Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _currentIndex = pageIndex;
                                _breadcrumbIndices =
                                    _breadcrumbIndices.sublist(0, index + 1);
                              });
                            },
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4.0),
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _isDarkMode ? Colors.white : textColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (Save_Swape_Login_Name != '' &&
                    Save_Swape_Login_Name != '' &&
                    Save_Swape_Login_Role != '' &&
                    Save_Swape_Login_OrgId != '' &&
                    Save_Swape_Login_WHSEName != '')
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return Dialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.0),
                              ),
                              child: Container(
                                width: 450,
                                padding: const EdgeInsets.all(20.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Home Login',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(height: 20),
                                    Text(
                                      'Are you sure you want to back to your login "$Save_Swape_Login_Name"?',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                    SizedBox(height: 20),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                          },
                                          child: Text("No"),
                                        ),
                                        TextButton(
                                          onPressed: () async {
                                            await save_loinName();
                                            await save_loinNo();
                                            await save_loinRole();
                                            await save_loinOrgId();
                                            await save_loinWHSEName();

                                            SharedPreferences prefs =
                                                await SharedPreferences
                                                    .getInstance();
                                            await prefs.remove(
                                                'Save_Swape_Login_Name');
                                            await prefs
                                                .remove('Save_Swape_Login_No');
                                            await prefs.remove(
                                                'Save_Swape_Login_Role');
                                            await prefs.remove(
                                                'Save_Swape_Login_OrgId');
                                            await prefs.remove(
                                                'Save_Swape_Login_WHSEName');
                                            Navigator.of(context).pop();
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    splashscreen(),
                                              ),
                                            );
                                          },
                                          child: Text("Yes"),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.logout,
                            size: 22,
                            color: _isDarkMode ? Colors.white : Colors.black,
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            Responsive.isMobile(context) ? '' : 'Home Login',
                            style: TextStyle(
                              fontSize: 14,
                              color: _isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (swapewhrsuperuser && saveloginrole == 'WHR SuperUser') ...[
                  SizedBox(width: 20),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return Dialog(
                              insetPadding: EdgeInsets.all(20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.0),
                              ),
                              child: Container(
                                width: formWidth,
                                height:
                                    MediaQuery.of(context).size.height * 0.5,
                                padding: EdgeInsets.all(10),
                                child: Swape_WHR_Superuser(),
                              ),
                            );
                          },
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.logout,
                            size: 22,
                            color: _isDarkMode ? Colors.white : Colors.black,
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            Responsive.isMobile(context)
                                ? ''
                                : 'Swap WHR SuperUser',
                            style: TextStyle(
                              fontSize: 14,
                              color: _isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                SizedBox(width: 20),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (BuildContext context) {
                          return Dialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                            child: Container(
                              width: 300,
                              padding: const EdgeInsets.all(20.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    (commersialrole == 'Sales Supervisor' ||
                                            commersialrole ==
                                                "Retail Sales Supervisor")
                                        ? 'Switch Account'
                                        : 'Logout',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  SizedBox(height: 20),
                                  Text(
                                    (commersialrole == 'Sales Supervisor' ||
                                            commersialrole ==
                                                "Retail Sales Supervisor")
                                        ? 'Are you sure you want to Switch Account?'
                                        : 'Are you sure you want to logout from this department?',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                  SizedBox(height: 20),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                        },
                                        child: Text("No"),
                                      ),
                                      TextButton(
                                        onPressed: () async {
                                          print("User logged out");
                                          Navigator.of(context).pop();
                                          if (commersialrole ==
                                                  'Sales Supervisor' ||
                                              commersialrole ==
                                                  "Retail Sales Supervisor") {
                                            await SharedPrefs.clearAll();
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (context) =>
                                                      Commersial_Form()),
                                            );
                                            postLogData("Switch", "Switch");
                                          } else {
                                            await SharedPrefs
                                                .cleardatadepartmentexchangeforother();
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (context) =>
                                                      WelcomeDashboard(
                                                        emailController:
                                                            TextEditingController(),
                                                      )),
                                            );
                                            postLogData("Logout", "Logout");
                                          }
                                        },
                                        child: Text("Yes"),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.logout,
                          size: 22,
                          color: _isDarkMode ? Colors.white : Colors.black,
                        ),
                        SizedBox(width: 8.0),
                        Text(
                          Responsive.isMobile(context)
                              ? (commersialrole == 'Sales Supervisor' ||
                                      commersialrole ==
                                          "Retail Sales Supervisor")
                                  ? ''
                                  : 'Logout'
                              : (commersialrole == 'Sales Supervisor' ||
                                      commersialrole ==
                                          "Retail Sales Supervisor")
                                  ? 'Switch Account'
                                  : 'Logout',
                          style: TextStyle(
                            fontSize: 14,
                            color: _isDarkMode ? Colors.white : Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if ((commersialrole == 'Sales Supervisor' ||
                    commersialrole == "Retail Sales Supervisor")) ...[
                  SizedBox(width: 50),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (BuildContext context) {
                            return Dialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.0),
                              ),
                              child: Container(
                                width: 300,
                                padding: const EdgeInsets.all(20.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Logout',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(height: 20),
                                    Text(
                                      'Are you sure you want to logout with this department?',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                    SizedBox(height: 20),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                          },
                                          child: Text("No"),
                                        ),
                                        TextButton(
                                          onPressed: () async {
                                            print("User logged out");
                                            Navigator.of(context).pop();
                                            await SharedPrefs
                                                .cleardatadepartmentexchange();
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (context) =>
                                                      WelcomeDashboard(
                                                        emailController:
                                                            TextEditingController(),
                                                      )),
                                            );
                                            postLogData("Logout", "Logout");
                                          },
                                          child: Text("Yes"),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.logout,
                            size: 22,
                            color: _isDarkMode ? Colors.white : Colors.black,
                          ),
                          SizedBox(width: 8.0),
                          Text(
                            'Logout',
                            style: TextStyle(
                              fontSize: 16,
                              color: _isDarkMode ? Colors.white : Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 20),
              ],
            ),
          ],
        ));
  }

  void togglePageGeneratePicking(String pagename) {
    setState(() {
      _currentIndex = GeneratePickingIndex; // Navigate to TrukLoadingScan
      _updateBreadcrumb(_currentIndex);

      // Pass the parameter to the page
      _allPages[_currentIndex] = PageInfo(
        page: Generatepicking(pagename),
        title: _allPages[_currentIndex]?.title ?? '',
        icon: _allPages[_currentIndex]?.icon ?? Icons.pages,
        isMainPage: _allPages[_currentIndex]?.isMainPage ?? false,
      );
    });
  }

  void togglePageReturnconcepts() {
    setState(() {
      _currentIndex = ReceviedIndex; // Navigate directly to Generate Picking
      _updateBreadcrumb(_currentIndex);
    });
  }

  void togglePagePickman() {
    setState(() {
      _currentIndex = PickupManIndex; // Navigate directly to Pickup Man
      _updateBreadcrumb(_currentIndex);
    });
  }

  void togglePagePickmaMainpage() {
    setState(() {
      _currentIndex = PickScanListIndex; // Navigate directly to Pickup Man
      _updateBreadcrumb(_currentIndex);
    });
  }

  void togglePageGeneratedispatch(String reqno, String pickno, String cusno,
      String cusname, String cussite, String pickedqty) {
    setState(() {
      _currentIndex = GenerateDispatchIndex; // Navigate to TrukLoadingScan
      _updateBreadcrumb(_currentIndex);

      // Pass the parameter to the page
      _allPages[_currentIndex] = PageInfo(
        page: GenerateDispatch(togglePageGeneraldispatch, reqno, pickno, cusno,
            cusname, cussite, pickedqty),
        title: _allPages[_currentIndex]?.title ?? '',
        icon: _allPages[_currentIndex]?.icon ?? Icons.pages,
        isMainPage: _allPages[_currentIndex]?.isMainPage ?? false,
      );
    });
  }

  void togglePageTruckscanpageh(String reqno, String pickno, String cusno,
      String cusname, String cussite, String pickedqty) {
    setState(() {
      _currentIndex = TruckScanListIndex; // Navigate to TrukLoadingScan
      _breadcrumbIndices.add(_currentIndex);

      // Update the page in _allPages with the new parameters
      _allPages[_currentIndex] = PageInfo(
        page: TruckScanList(togglePageGeneratedispatch, reqno, pickno, cusno,
            cusname, cussite, pickedqty),
        title: 'Truck Scan List',
        icon: Icons.qr_code,
        isMainPage: false,
      );
    });
  }

  void togglePageViewDispatchReports(String reqno, bool CheckEdit) {
    setState(() {
      _currentIndex = ViewDispatchIndex; // Navigate to ViewDispatch
      _breadcrumbIndices.add(_currentIndex);

      // Update the page in _allPages with the new parameters
      _allPages[_currentIndex] = PageInfo(
        page: ViewDispatch(
            reqno, true, CheckEdit, toggledispatchrequestpagefromviewdispatch),
        title: 'View Dispatch',
        icon: Icons.article_outlined,
        isMainPage: false,
      );
    });
  }

  void EdittogglePageViewDispatchReports(String reqno, bool CheckEdit) {
    setState(() {
      _currentIndex = ViewDispatchIndex; // Navigate to ViewDispatch
      _breadcrumbIndices.add(_currentIndex);

      // Update the page in _allPages with the new parameters
      _allPages[_currentIndex] = PageInfo(
        page: ViewDispatch(
            reqno, false, CheckEdit, toggledispatchrequestpagefromviewdispatch),
        title: 'View Dispatch',
        icon: Icons.article_outlined,
        isMainPage: false,
      );
    });
  }

  void _updateBreadcrumb(int newIndex) {
    setState(() {
      if (_breadcrumbIndices.contains(newIndex)) {
        // If already in the breadcrumb, remove all indices after it
        int currentPosition = _breadcrumbIndices.indexOf(newIndex);
        _breadcrumbIndices = _breadcrumbIndices.sublist(0, currentPosition + 1);
      } else {
        // Otherwise, add the new index
        _breadcrumbIndices.add(newIndex);
      }
    });
  }

  void togglePagePickmanReport() {
    setState(() {
      _currentIndex = PickManViewIndex; // Navigate directly to Pickup Man
      _updateBreadcrumb(_currentIndex);
    });
  }

  void togglePageGeneraldispatch() {
    setState(() {
      _currentIndex = LoadInTruckIndex; // Navigate to LoadInTruckPage
      _breadcrumbIndices.add(_currentIndex);

      // Update the page in _allPages with default parameters
      _allPages[_currentIndex] = PageInfo(
        page:
            LoadInTruckPage(togglePageGeneratedispatch, '', '', '', '', '', ''),
        title: 'Load Intruck',
        icon: Icons.local_shipping,
        isMainPage: true,
      );
    });
  }

  void toggledispatchrequestpagefromviewdispatch() {
    setState(() {
      _currentIndex = OnProgressDispatchIndex; // Navigate to OnProgressDispatch
      _breadcrumbIndices.add(_currentIndex);

      // Update the page in _allPages
      _allPages[_currentIndex] = PageInfo(
        page: OnProgressDispatchPage(togglePageGeneratePicking,
            EdittogglePageViewDispatchReports, togglePageGeneratedispatch),
        title: 'On Progress Dispatch',
        icon: Icons.delivery_dining,
        isMainPage: true,
      );
    });
  }

  void togglePageViewShipmentTrucking(String shipmentid) {
    setState(() {
      shipmentIdPassed = shipmentid;

      _currentIndex = ShipmentTruckingIndex;
      _updateBreadcrumb(_currentIndex);
    });
  }

  void togglePageViewShipmentinvoice() {
    setState(() {
      _currentIndex = InterORGTransferIndex;
      _updateBreadcrumb(_currentIndex);
    });
  }

  void togglePageBayanDetails(String bayaNo, String DocNo) {
    setState(() {
      BAYAN_NO = bayaNo;
      DOC_NO = DocNo;
      _currentIndex = inboundentryIndex;
      _updateBreadcrumb(_currentIndex);

      _allPages[_currentIndex] = PageInfo(
        page: ShipmentDetailsPage(
          bayanNo: BAYAN_NO,
          docNo: DOC_NO,
          onGatePassCreated: () {
            setState(() {
              _currentIndex = ShipmentViewIndex;
              _updateBreadcrumb(_currentIndex);
            });
          },
        ),
        title: 'Bayan Details',
        icon: Icons.list_alt,
        isMainPage: true,
      );
    });
  }

  Map<String, dynamic> _mobileScanItem = {};
  void togglePageMobileScan(Map<String, dynamic> item) {
    print("Navigating to MobileScan with item: $item"); // Debug print

    setState(() {
      _mobileScanItem = item; // Set the item to be passed
      _currentIndex =
          ShipmentViewIndex; // Update the current index for MobileScan
      _updateBreadcrumb(_currentIndex); // Update breadcrumb

      _allPages[_currentIndex] = PageInfo(
        page: MobileScan(item: _mobileScanItem),
        title: 'Mobile Scan',
        icon: Icons.document_scanner,
        isMainPage: true,
      );
    });
  }

  List<bool> accessControl = [];
  Future<void> fetchAccessControl() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? salesloginnoStr = prefs.getString('salesloginno');
    final String uniqueId = salesloginnoStr.toString();

    final IpAddress = await getActiveIpAddress();

    String apiUrl = '$IpAddress/User_member_details/';
    bool userFound = false;

    try {
      // Loop through each page until the user with uniqueId is found or no more pages are left
      while (apiUrl.isNotEmpty) {
        final response = await http.get(Uri.parse(apiUrl));

        if (response.statusCode == 200) {
          // Decode the JSON response
          final data = json.decode(response.body);

          // Find the user with the matching unique_id on the current page
          var user = (data['results'] as List<dynamic>).firstWhere(
            (u) => u['unique_id'] == uniqueId,
            orElse: () => null,
          );

          if (user != null) {
            userFound = true;

            // Check if access_control is not null and is a Map
            var accessControlMap = user['acess_control'];
            if (accessControlMap != null && accessControlMap is Map) {
              // Convert access_control Map to a list of bools
              List<bool> accessControlList = [];

              // Iterate through the values of the access control map
              for (var value in accessControlMap.values) {
                // Ensure that we only process boolean values
                accessControlList
                    .add(value is bool ? value : value.toString() == 'true');
              }

              // Set the access control list to a state variable if needed
              setState(() {
                accessControl =
                    accessControlList; // Assuming accessControl is defined as List<bool>
              });

              print('Access Control List: $accessControl');
            } else {
              print('Access control data is not available for user $uniqueId.');
            }
            return; // Exit once the user is found and processed
          }

          // Update apiUrl to the next page, or set to empty if no more pages
          apiUrl = data['next'] ?? '';
        } else {
          print('Failed to load user details: ${response.statusCode}');
          return;
        }
      }

      if (!userFound) {
        print('User with unique_id $uniqueId not found in any page.');
      }
    } catch (error) {
      print('Error: $error');
    }
  }

  String? connectionName = '';

  Future<void> getConnectionName() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString('database_connections');

    if (jsonStr != null) {
      try {
        final List<dynamic> jsonList = jsonDecode(jsonStr);
        final connections = jsonList.cast<Map<String, dynamic>>();

        for (var conn in connections) {
          if (conn['status'] == 'Active') {
            setState(() {
              connectionName = conn['name']?.toString() ?? '';
            });
            return;
          }
        }
      } catch (e) {
        print("Error parsing JSON: $e");
      }
    }

    setState(() {
      connectionName = 'No active connection';
    });
  }

  AnimatedContainer toggle(BuildContext context, bool isDesktop) {
    final mainPages = _getMainPages(); // Get only main pages for the sidebar

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _isOpen ? 250 : 100,
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.black : Colors.white,
        border: Border.all(
          color: Colors.grey[400]!,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.6),
            spreadRadius: 2,
            blurRadius: 8,
            offset: const Offset(0, 8),
          ),
        ],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.of(context).size.height,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (!Responsive.isMobile(context))
                      _isOpen
                          ? Column(
                              children: [
                                SizedBox(
                                  height: 15,
                                ),
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _isOpen = !_isOpen;
                                    });
                                  },
                                  child: Image.asset(
                                    'assets/images/logo.jpg',
                                    height: 80,
                                    width: 210,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ],
                            )
                          : Padding(
                              padding:
                                  const EdgeInsets.only(top: 20, bottom: 10),
                              child: IconButton(
                                icon: Icon(
                                  Icons.menu,
                                  size: 25,
                                  color:
                                      _isDarkMode ? Colors.white : Colors.black,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isOpen = !_isOpen;
                                  });
                                },
                              ),
                            ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$Version',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Connection Name - $connectionName',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'WHRE : $saleslogiOrgid - $saleslogiOrgwarehousename',
                          style: TextStyle(
                            fontSize: 12,
                            color: const Color.fromARGB(255, 171, 5, 5),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Divider(color: Colors.grey[500]),
                    if (_isOpen) ...[
                      for (int i = 0; i < mainPages.length; i++)
                        if (_enabledItems[i])
                          _buildMenuItem(mainPages[i].title,
                              _getPageKey(mainPages[i]), mainPages[i].icon),
                    ],
                    if (!_isOpen) ...[
                      for (int i = 0; i < mainPages.length; i++)
                        if (_enabledItems[i])
                          _buildIconItem(
                              _getPageKey(mainPages[i]), mainPages[i].icon),
                    ],
                    SizedBox(
                      height: Responsive.isDesktop(context) ? 20 : 40,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_isQuickBillVisible)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _isDarkMode ? Colors.grey[900] : Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isDarkMode
                      ? Colors.grey[800]!
                      : const Color.fromARGB(255, 211, 210, 210)!,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _isDarkMode ? Colors.blue[800] : Colors.blue[50],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.receipt_long,
                      size: 20,
                      color: _isDarkMode ? Colors.blue[100] : Colors.blue[700],
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (context) => QuickBillAccessDialog(),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Access Control",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color:
                                _isDarkMode ? Colors.white : Colors.grey[900],
                          ),
                        ),
                        Text(
                          "Enable for faster billing",
                          style: TextStyle(
                            fontSize: 12,
                            color: _isDarkMode
                                ? Colors.grey[400]
                                : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => QuickBillAccessDialog(),
                        );
                      },
                      child: Icon(
                        Icons.arrow_forward_ios,
                        size: 16,
                        color:
                            _isDarkMode ? Colors.grey[400] : Colors.grey[500],
                      )),
                ],
              ),
            )
        ],
      ),
    );
  }

  // Helper method to get the key for a PageInfo object
  int _getPageKey(PageInfo pageInfo) {
    return _allPages.entries.firstWhere((entry) => entry.value == pageInfo).key;
  }

  int _hoveredIndex = -1;

  void _onHover(int index, bool isHovering) {
    setState(() {
      _hoveredIndex = isHovering ? index : -1;
    });
  }

  Widget _buildMenuItem(String title, int index, IconData icon) {
    // Check if this is the first item in the "On Going Progress" section
    bool isFirstProgressItem = title == 'Generate Request';

    bool isFirstShippedView = title == 'Fulfilled Dispatch';

    bool isFirstReturn = title == 'Received';

    bool isFirstReturninvoice = title == 'Invoice Return';

    bool isFistPickmanscan = title == 'Pick Scan List';

    bool isFistLoadingView = title == 'Live Stage';

    bool isFirstInterORG = title == 'Inter ORG Transfer';

    bool isFirstInvoiceReport = title == 'Report';

    bool isFirstOldStockLocation = title == 'Exist Stock Location';
    bool isInboundEntry = title == 'Inbound Progress';
    bool isShipmentExpense = title == 'Shipment Expense';
    bool isGatepassview = title == 'Shipment View';
    String Subheading = '';
    if (isFirstProgressItem) {
      Subheading = "On Going Progress";
    } else if (isFirstShippedView) {
      Subheading = "Delivered View";
    } else if (isFirstReturn) {
      Subheading = "Rejected Delivery";
    } else if (isFirstReturninvoice) {
      Subheading = "Invoice Return Details";
    } else if (isFistPickmanscan) {
      Subheading = "PickMan Scaned View";
    } else if (isFistLoadingView) {
      Subheading = "Loading Details";
    } else if (isFirstInterORG) {
      Subheading = "Inter Org View";
    } else if (isFirstInvoiceReport) {
      Subheading = "Invoice Report";
    } else if (isFirstOldStockLocation) {
      Subheading = "Stock Management Location";
    } else if (isInboundEntry) {
      Subheading = "Inbound Entry Details";
    } else if (isShipmentExpense) {
      Subheading = "Shipment Expense Details";
    } else if (isGatepassview) {
      Subheading = "Gatepass View Details";
    }
    return Column(
      children: [
        if (isFirstProgressItem ||
            isFirstShippedView ||
            isFirstReturn ||
            isFirstReturninvoice ||
            isFistPickmanscan ||
            isFistLoadingView ||
            isFirstInterORG ||
            isFirstInvoiceReport ||
            isFirstOldStockLocation ||
            isInboundEntry ||
            isShipmentExpense ||
            isGatepassview) // Add heading before the first progress item
          Padding(
            padding: EdgeInsets.only(
              left: Responsive.isMobile(context) ? 3 : 8,
              top: 4,
              bottom: 3,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                Subheading,
                style: TextStyle(
                  fontSize: Responsive.isMobile(context) ? 12 : 12,
                  color: _isDarkMode ? Colors.grey[400] : Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        GestureDetector(
          onTap: () {
            setState(() {
              _currentIndex = index;
              _updateBreadcrumb(
                  _currentIndex); // Update breadcrumb on menu item tap
            });
            if (Responsive.isMobile(context)) Navigator.of(context).pop();
          },
          child: Padding(
            padding: EdgeInsets.only(
                left: Responsive.isMobile(context) ? 3 : 10,
                right: Responsive.isMobile(context) ? 3 : 10,
                top: 5),
            child: Container(
              width: !Responsive.isMobile(context)
                  ? MediaQuery.of(context).size.width * 0.3
                  : MediaQuery.of(context).size.width * 0.45,
              decoration: BoxDecoration(
                color: _currentIndex == index
                    ? (_isDarkMode
                        ? Colors.blue.withOpacity(0.5)
                        : Colors.blue.withOpacity(0.3))
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Icon(
                      icon,
                      size: !Responsive.isMobile(context)
                          ? 17
                          : MediaQuery.of(context).size.width * 0.036,
                      color: _currentIndex == index
                          ? Colors.blue
                          : (_isDarkMode ? Colors.white : Colors.black),
                    ),
                  ),
                  SizedBox(
                      width: !Responsive.isMobile(context)
                          ? 5
                          : MediaQuery.of(context).size.width * 0.01),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Container(
                          width: !Responsive.isMobile(context)
                              ? MediaQuery.of(context).size.width * 0.1
                              : MediaQuery.of(context).size.width * 0.35,
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: !Responsive.isMobile(context)
                                  ? 13
                                  : MediaQuery.of(context).size.width * 0.036,
                              color: _currentIndex == index
                                  ? Colors.blue
                                  : (_isDarkMode ? Colors.white : Colors.black),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (saveloginrole == 'Salesman')
          if (title != 'Pending Pick' &&
              title != 'View Pick' &&
              title != 'Staging View' &&
              title != 'Shipped View' &&
              // title != 'Pending Scan' &&
              title != 'Dispatch Confirm' &&
              title != 'Received' &&
              title != 'Inter ORG Transfer' &&
              title != 'Pick Scan List')
            Divider(color: const Color.fromARGB(255, 163, 163, 163)),
        if (saveloginrole != 'Salesman')
          if (title != 'On Progress Dispatch' &&
              title != 'Generate Request' &&
              title != 'Pending Pick' &&
              title != 'View Pick' &&
              title != 'Staging View' &&
              title != 'Shipped View' &&
              // title != 'Pending Scan' &&
              title != 'Dispatch Confirm' &&
              title != 'Fulfilled Dispatch' &&
              title != 'Received' &&
              title != 'Inter ORG Transfer' &&
              title != 'Pick Scan List' &&
              title != 'Invoice Return' &&
              title != 'Exist Stock Location' &&
              title != 'Stock Mng View' &&
              title != 'Overall Item Loc' &&
              title != 'Internal Damage' &&
              title != 'Inbound Entry' &&
              title != 'Inbound Report' &&
              title != 'Inbound View' &&
              title != 'Inbound Progress' &&
              title != 'Shipment Expense' &&
              title != 'Shipment View' &&
              title != 'GatePass View')
            Divider(color: const Color.fromARGB(255, 163, 163, 163)),
      ],
    );
  }

  Widget _buildIconItem(int index, IconData icon) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: IconButton(
        onPressed: () {
          setState(() {
            _currentIndex = index;
            _updateBreadcrumb(_currentIndex); // Update breadcrumb on icon tap
          });
        },
        icon: Icon(
          icon,
          color: _currentIndex == index
              ? Colors.blue
              : (_isDarkMode ? Colors.white : Colors.black),
        ),
      ),
    );
  }
}

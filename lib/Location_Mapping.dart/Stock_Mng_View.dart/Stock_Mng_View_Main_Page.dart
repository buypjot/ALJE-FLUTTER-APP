import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../components/Responsive.dart';
import '../Header.dart';
import 'Stock_Mng_Controller.dart';
import 'Stock_Mng_TableView.dart';

class Stock_Mng_View extends StatefulWidget {
  final String topbarname;

  const Stock_Mng_View({
    Key? key,
    required this.topbarname,
  }) : super(key: key);

  @override
  State<Stock_Mng_View> createState() => _Stock_Mng_ViewState();
}

class _Stock_Mng_ViewState extends State<Stock_Mng_View>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Stock_Mng_View_Controller? _controller;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleTabSelection() {
    if (_tabController.indexIsChanging) {
      if (_tabController.index == 0) {
        _controller?.updateTabStatus("Pending Scan");
      } else {
        _controller?.updateTabStatus("Finished Scan");
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => Stock_Mng_View_Controller(),
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        body: Consumer<Stock_Mng_View_Controller>(
          builder: (context, controller, child) {
            // Capture controller reference for tab listener
            if (_controller != controller) {
              _controller = controller;
              // Remove old listener if needed (not easy with anonymous function,
              // but simpler to just add listener once or handle in onTap).
              // actually, simpler approach: Use onTap in TabBar for simplicity
              // BUT use the TabController in the TabBar widget.
            }

            if (!controller.dataLoaded) {
              controller.dataLoaded = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                controller.initialize();
              });
            }

            return _buildBody(context, controller);
          },
        ),
      ),
    );
  }

  Widget _buildBody(
      BuildContext context, Stock_Mng_View_Controller controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (Responsive.isDesktop(context))
          Location_Header(
            topname: widget.topbarname,
            controller: controller,
          ),
        const Divider(height: 1),
        // TabBar Section
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.2),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: TabBar(
              controller: _tabController,
              onTap: (index) {
                if (index == 0) {
                  controller.updateTabStatus("Pending Scan");
                } else {
                  controller.updateTabStatus("Finished Scan");
                }
              },
              labelColor: const Color.fromARGB(255, 0, 69, 125),
              unselectedLabelColor: Colors.grey,
              indicatorColor: const Color.fromARGB(255, 0, 69, 125),
              indicatorWeight: 4.0,
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                letterSpacing: 0.5,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.normal,
                fontSize: 14,
              ),
              tabs: const [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.pending_actions_outlined),
                      SizedBox(width: 8),
                      Text("Pending Scan"),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_outline),
                      SizedBox(width: 8),
                      Text("Finished Scan"),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            physics:
                const NeverScrollableScrollPhysics(), // Prevent swipe for cleaner UX
            children: [
              _buildContent(context, controller),
              _buildContent(context, controller),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContent(
      BuildContext context, Stock_Mng_View_Controller controller) {
    if (controller.isLoading && controller.allData.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Loading stock management data...',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Stock_Mng_View_Table(controller: controller);
  }
}

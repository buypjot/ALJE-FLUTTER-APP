import 'package:aljeflutterapp/Database/IpAddress.dart';
import 'package:aljeflutterapp/Finance_Team/Outbound_Fulfilled_dispatch/Outbound_Fullfilled_dispatch_filters.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aljeflutterapp/dispatch/Completed_dispatch/Completed_dispatch_table.dart';
import 'package:aljeflutterapp/components/Responsive.dart';

import 'Outbound_Fullfilled_dispatch_controller.dart';
import 'Outbound_Fullfilled_dispatch_header.dart';
import 'Outbound_Fullfilled_dispatch_table.dart';

class Outbound_FulfilledDispatchPage extends StatefulWidget {
  final Function togglePage;

  const Outbound_FulfilledDispatchPage(this.togglePage, {super.key});

  @override
  State<Outbound_FulfilledDispatchPage> createState() =>
      _Outbound_FulfilledDispatchPageState();
}

class _Outbound_FulfilledDispatchPageState
    extends State<Outbound_FulfilledDispatchPage> {
  bool _isSalesman = false;

  @override
  void initState() {
    super.initState();
    _isSalesman = saveloginrole == "Salesman";
    _initData();
  }

  Future<void> _initData() async {
    postLogData("Fulfilled Dispatch", "Opened");
    // setState(() {}); // Not needed if just logging
  }

  @override
  void dispose() {
    postLogData("Fulfilled Dispatch", "Closed");
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => Outbound_FullfilledDispatchController(
        togglePage: widget.togglePage,
      ),
      child: Scaffold(
        body: DefaultTabController(
          length: 1,
          child: Container(
            width: MediaQuery.of(context).size.width,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (Responsive.isDesktop(context))
                    const Outbound_FulfilledDispatchHeader(),
                  Padding(
                    padding:
                        const EdgeInsets.only(left: 5, right: 5, bottom: 5),
                    child: Container(
                      height: MediaQuery.of(context).size.height * 0.84,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Column(
                        children: [
                          const Outbound_FullfilledDispatchFilters(),
                          Expanded(
                            child: Outbound_FulfilledDispatchTable(
                              togglePage: widget.togglePage,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

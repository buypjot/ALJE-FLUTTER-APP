import 'package:flutter/material.dart';
import 'Stock_Mng_View.dart/Stock_Mng_Controller.dart';

class Location_Header extends StatelessWidget {
  final String topname;
  final Stock_Mng_View_Controller controller;

  const Location_Header({
    super.key,
    required this.topname,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.only(top: 5, bottom: 5, left: 5, right: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Left side - Title
            _buildTitleSection(),

            // Right side - User info
            _buildUserInfo(),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleSection() {
    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            topname == 'Overall Item Location'
                ? Icons.warehouse_outlined
                : Icons.inventory_outlined,
            size: 28,
            color: Colors.black,
          ),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(topname,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
      ],
    );
  }

  Widget _buildUserInfo() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Image.asset(
          "assets/images/user.png",
          height: 50,
          width: 50,
          fit: BoxFit.cover,
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.commersialname ?? controller.saveloginname ?? 'User',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _getUserRole(controller),
              style: const TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _getUserRole(Stock_Mng_View_Controller controller) {
    final role =
        controller.commersialrole ?? controller.saveloginrole ?? 'Role';
    final no = controller.commersialno ?? controller.salesloginno ?? 'ID';
    return '$role ($no)';
  }
}

import 'package:flutter/material.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:staff_work_track/core/widgets/adaptive_app_shell.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/mywork.dart';
import 'package:staff_work_track/screen/division_head/div_dashboard.dart';
import 'package:staff_work_track/screen/division_head/div_users.dart';
import 'package:staff_work_track/screen/staff/navigation/worklog/worklog.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/utils/enum.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';

class DivisionHead extends StatefulWidget {
  const DivisionHead({super.key});

  @override
  State<DivisionHead> createState() => _DivisionHeadState();
}

class _DivisionHeadState extends State<DivisionHead> {
  int _currentIndex = 0;
  String department = "";
  int userId = 0;
  String role = "";
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        throw Exception("Token not found");
      }

      final decodedToken = JwtDecoder.decode(token);
      final id = int.parse(decodedToken['UserId'].toString());
      final userRole =
          decodedToken['role'] ?? decodedToken['Role'] ?? "";

      var dept = (JwtHelper.getDepartment(token) ?? '').trim();
      if (dept.isEmpty) {
        try {
          final details = await SuperAdminService.getAdminDetails(id);
          dept = details.department.trim();
        } catch (_) {}
      } else {
        SuperAdminService.getAdminDetails(id).then((details) {
          final next = details.department.trim();
          if (!mounted || next.isEmpty || next == department) return;
          setState(() => department = next);
        }).catchError((_) {});
      }

      if (!mounted) return;
      setState(() {
        userId = id;
        role = userRole.toString();
        department = dept;
        isLoading = false;
      });
    } catch (e) {
      debugPrint(e.toString());
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: RotatingFlower()));
    }

    final pages = [
      DivDashboard(
        department: department,
        userId: userId,
        role: role,
      ),
      DivUsers(department: department),
      const Mywork(),
      const Worklog(),
    ];

    return AdaptiveAppShell(
      currentIndex: _currentIndex,
      onTap: (i) => setState(() => _currentIndex = i),
      role: UserRole.divisionHead,
      pages: pages,
    );
  }
}

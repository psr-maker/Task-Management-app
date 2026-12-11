import 'package:flutter/material.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:staff_work_track/core/widgets/buttons.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/screen/staff/navigation/worklog/worklog.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/utils/enum.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';
import 'package:staff_work_track/screen/admin/Navigation/dashbord/dashboard.dart';
import 'package:staff_work_track/screen/admin/Navigation/employee/employee.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/mywork.dart';
import 'package:staff_work_track/core/widgets/adaptive_app_shell.dart';

class Admin extends StatefulWidget {
  const Admin({super.key});

  @override
  State<Admin> createState() => _AdminState();
}

class _AdminState extends State<Admin> {
  int _currentIndex = 0;
  String department = "";
  int adminId = 0;
  String role = "";
  bool isLoading = true;
  String? loadError;

  @override
  void initState() {
    super.initState();
    loadAdminDepartment();
  }

  Future<void> loadAdminDepartment() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        throw Exception("Token not found");
      }

      final decodedToken = JwtDecoder.decode(token);
      final id = int.parse(decodedToken['UserId'].toString());
      final userRole =
          (decodedToken['role'] ?? decodedToken['Role'] ?? '').toString();

      // Prefer JWT department so the shell can open without waiting on a
      // heavy usersdetails call. Fall back to API when claim is missing.
      var dept = (JwtHelper.getDepartment(token) ?? '').trim();

      if (dept.isEmpty) {
        final adminDetails = await SuperAdminService.getAdminDetails(id);
        dept = adminDetails.department.trim();
      } else {
        // Refresh in the background; do not block first paint.
        SuperAdminService.getAdminDetails(id).then((details) {
          final next = details.department.trim();
          if (!mounted || next.isEmpty || next == department) return;
          setState(() => department = next);
        }).catchError((_) {});
      }

      if (dept.isEmpty) {
        throw Exception("Department not found for this user");
      }

      if (!mounted) return;
      setState(() {
        adminId = id;
        role = userRole;
        department = dept;
        isLoading = false;
        loadError = null;
      });
    } catch (e) {
      debugPrint(e.toString());
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: RotatingFlower()));
    }

    if (loadError != null || department.trim().isEmpty || adminId <= 0) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  loadError ?? 'Could not load manager details.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                AppButton(
                  text: 'Retry',
                  onPressed: loadAdminDepartment,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final pages = [
      AdminDashboard(department: department, role: role, mngId: adminId),
      const Employeelist(),
      const Mywork(),
      const Worklog(),
    ];

    return AdaptiveAppShell(
      currentIndex: _currentIndex,
      onTap: (i) => setState(() => _currentIndex = i),
      role: UserRole.admin,
      pages: pages,
    );
  }
}

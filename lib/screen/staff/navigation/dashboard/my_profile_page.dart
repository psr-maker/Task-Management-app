import 'package:flutter/material.dart';
import 'package:staff_work_track/core/responsive/web_shell_controller.dart';
import 'package:staff_work_track/core/widgets/load_error.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/screen/staff/navigation/dashboard/dashboard.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';

/// "My Profile" for managers, operations heads and directors: the same
/// dashboard a normal staff member sees after login, for the logged-in user.
///
/// It can be opened from any page, because it only needs the login token.
/// Opening it again returns to the page the user came from.
class MyProfilePage extends StatefulWidget {
  const MyProfilePage({super.key});

  static _MyProfilePageState? _current;

  /// Closes any open page, then shows the profile in the shell.
  /// If the profile is already open, closes it.
  static void open() {
    if (_current != null) {
      WebShellScope.closeOpenPages();
      return;
    }
    WebShellScope.closeOpenPages();
    WebShellScope.open(const MyProfilePage());
  }

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  @override
  void initState() {
    super.initState();
    MyProfilePage._current = this;
  }

  @override
  void dispose() {
    if (MyProfilePage._current == this) {
      MyProfilePage._current = null;
    }
    super.dispose();
  }

  Future<({int id, String role})?> _identity() async {
    final token = await AuthService.getToken();
    if (token == null) return null;
    final id = int.tryParse(JwtHelper.getuid(token)?.toString() ?? '');
    final role = JwtHelper.getRole(token);
    if (id == null || role == null) return null;
    return (id: id, role: role);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<({int id, String role})?>(
      future: _identity(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: RotatingFlower()));
        }
        final who = snapshot.data;
        if (who == null) return const Scaffold(body: AppLoadError());
        return StaffDashboard(
          userid: who.id,
          role: who.role,
          replaceShellMenu: true,
          restoreMenuOnClose: true,
          ownProfile: true,
          onBackToManager: () => Navigator.of(context).maybePop(),
        );
      },
    );
  }
}

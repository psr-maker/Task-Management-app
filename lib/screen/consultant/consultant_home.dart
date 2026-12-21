import 'package:flutter/material.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/buttons.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/screen/admin/Navigation/dashbord/dashboard.dart';
import 'package:staff_work_track/screen/admin/Navigation/employee/emp_list.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/utils/enum.dart';
import 'package:staff_work_track/core/widgets/adaptive_app_shell.dart';

class ConsultantHome extends StatefulWidget {
  const ConsultantHome({super.key});

  @override
  State<ConsultantHome> createState() => _ConsultantHomeState();
}

class _ConsultantHomeState extends State<ConsultantHome> {
  int _currentIndex = 0;
  int _userId = 0;
  String _role = '';
  List<String> _departments = [];
  String _selected = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        throw Exception('Token not found');
      }
      final decoded = JwtDecoder.decode(token);
      final id = int.parse(decoded['UserId'].toString());
      final role = (decoded['role'] ?? decoded['Role'] ?? '').toString();
      final departments = await SuperAdminService.getMyConsultantDepartments();
      if (!mounted) return;
      setState(() {
        _userId = id;
        _role = role;
        _departments = departments;
        _selected = departments.isEmpty
            ? ''
            : (departments.contains(_selected) ? _selected : departments.first);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: RotatingFlower()));
    }
    if (_error != null || _departments.isEmpty || _userId <= 0) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error ?? 'No departments are assigned to this consultant.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                AppButton(text: 'Retry', onPressed: _load),
              ],
            ),
          ),
        ),
      );
    }

    final pages = [
      Column(
        children: [
          if (_departments.length > 1) _departmentSwitch(context),
          Expanded(
            child: AdminDashboard(
              key: ValueKey('consultant-dash-$_selected'),
              department: _selected,
              role: _role,
              mngId: _userId,
              viewOnly: true,
            ),
          ),
        ],
      ),
      Column(
        children: [
          if (_departments.length > 1) _departmentSwitch(context),
          Expanded(
            child: EmployeeList(
              key: ValueKey('consultant-users-$_selected'),
              department: _selected,
              searchQuery: '',
              viewOnly: true,
            ),
          ),
        ],
      ),
    ];

    return AdaptiveAppShell(
      currentIndex: _currentIndex,
      onTap: (index) => setState(() => _currentIndex = index),
      role: UserRole.consultant,
      pages: pages,
    );
  }

  Widget _departmentSwitch(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 8,
          children: [
            for (final department in _departments)
              ChoiceChip(
                label: Text(department),
                selected: department == _selected,
                selectedColor: WebTheme.brandSoftOf(context),
                onSelected: (_) {
                  if (department == _selected) return;
                  setState(() => _selected = department);
                },
              ),
          ],
        ),
      ),
    );
  }
}

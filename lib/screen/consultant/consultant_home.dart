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
      SafeArea(
        bottom: false,
        child: Column(
          children: [
            _departmentSwitch(context),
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
      ),
      SafeArea(
        bottom: false,
        child: Column(
          children: [
            _departmentSwitch(context),
            Expanded(
              child: EmployeeList(
                key: ValueKey('consultant-users-$_selected'),
                department: _selected,
                searchQuery: '',
                viewOnly: true,
                allowAssignTask: true,
              ),
            ),
          ],
        ),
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
    final canSwitch = _departments.length > 1;
    return Material(
      color: WebTheme.surfaceOf(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: WebTheme.lineOf(context)),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.apartment_rounded, color: WebTheme.brandOf(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Selected department',
                    style: TextStyle(
                      color: WebTheme.mutedOf(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (!canSwitch)
                    Text(
                      _selected,
                      style: TextStyle(
                        color: WebTheme.inkOf(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _departments.contains(_selected)
                            ? _selected
                            : _departments.first,
                        isExpanded: true,
                        style: TextStyle(
                          color: WebTheme.inkOf(context),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        items: [
                          for (final department in _departments)
                            DropdownMenuItem(
                              value: department,
                              child: Text(
                                department,
                                style: TextStyle(
                                  color: WebTheme.inkOf(context),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value == null || value == _selected) return;
                          setState(() => _selected = value);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

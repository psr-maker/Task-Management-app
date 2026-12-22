import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:staff_work_track/core/responsive/responsive_body.dart';
import 'package:staff_work_track/core/theme/theme_provider.dart';
import 'package:staff_work_track/core/widgets/app_version_card.dart';
import 'package:staff_work_track/core/widgets/buttons.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/screen/authen/login_selection.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/dashboard/settings/add_dept.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/dashboard/settings/roles/roles.dart';
import 'package:staff_work_track/core/constant/division_config.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();

  /// SECTION TITLE
  static Widget _sectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
        color: Color.fromARGB(255, 104, 103, 103),
      ),
    );
  }

  /// COMMON TILE
  static Widget _buildTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, size: 20),
        title: Text(title, style: Theme.of(context).textTheme.labelMedium),
        subtitle: Text(
          subtitle,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}

class _SettingsState extends State<Settings> {
  bool _isLoading = false;
  bool _consultant = false;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    final token = await AuthService.getToken();
    final role = token == null ? null : JwtHelper.getRole(token);
    await SuperAdminService.ensureRolesLoaded();
    if (!mounted) return;
    setState(() => _consultant = AppRoles.isConsultant(role));
  }
  Future<void> logout() async {
    setState(() => _isLoading = true);

    try {
      await AuthService.logout();

      if (!mounted) return;
      context.read<ThemeProvider>().applyRole(null);

      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginSelection()),
        (route) => false,
      );
    } catch (e) {
      showAppMessage(context, "Logout failed. Please try again.");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Settings"),
      ),
      body: ResponsiveBody(
        maxWidth: 760,
        child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Settings._sectionTitle("Appearance"),
          const SizedBox(height: 10),
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: SwitchListTile(
              value: themeProvider.isDarkMode,
              activeThumbColor: Theme.of(context).primaryColor,
              secondary: Icon(
                themeProvider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
              ),
              title: Text(
                themeProvider.isDarkMode ? "Dark Mode" : "Light Mode",
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              subtitle: Text(
                "Toggle application theme",
                style: Theme.of(context).textTheme.labelMedium,
              ),
              onChanged: (_) {
                themeProvider.toggleTheme();
              },
            ),
          ),
          if (!_consultant) ...[
          const SizedBox(height: 30),

          /// ===== ORGANIZATION =====
          Settings._sectionTitle("Organization"),
          const SizedBox(height: 10),
          Settings._buildTile(
            context,
            icon: Icons.apartment_outlined,
            title: "Manage Departments",
            subtitle: "Add or update departments",
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddDepartmentPage()),
              );
            },
          ),
          const SizedBox(height: 30),
          Settings._sectionTitle("Roles & Permissions"),
          const SizedBox(height: 10),
          Settings._buildTile(
            context,
            icon: Icons.apartment_outlined,
            title: "Manage Roles & Permissions",
            subtitle: "Add or update roles and permissions",
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RolesList()),
              );
            },
          ),
          ],
          const SizedBox(height: 30),
          Settings._sectionTitle("About"),
          const SizedBox(height: 10),
          const AppVersionCard(),
          const SizedBox(height: 40),

          Center(
            child: AppButton(
              text: "LOGOUT",
              isLoading: _isLoading,
              onPressed: _isLoading
                  ? null
                  : () async {
                      bool? confirmed = await showConfirmDialog(
                        context,
                        "Logout",
                        "this account",
                      );
                      if (confirmed == true) {
                        logout();
                      }
                    },
              color: Theme.of(context).colorScheme.secondary,
              txtcolor: Theme.of(context).colorScheme.onPrimary,
            ),
          ),

          const SizedBox(height: 20),
        ],
        ),
      ),
    );
  }
}

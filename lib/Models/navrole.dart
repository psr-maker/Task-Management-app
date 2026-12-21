import 'package:flutter/material.dart';
import 'package:staff_work_track/utils/enum.dart';

class NavItem {
  final IconData icon;
  final String label;

  NavItem(this.icon, this.label);
}

final Map<UserRole, List<NavItem>> roleNavItems = {
  UserRole.superAdmin: [
    NavItem(Icons.dashboard, "Dashboard"),
    NavItem(Icons.group, "Users"),
    NavItem(Icons.checklist, "Goals"),
    NavItem(Icons.assignment, "Reports"),
  ],

  UserRole.admin: [
    NavItem(Icons.dashboard, "Dashboard"),
    NavItem(Icons.people, "Users"),
    NavItem(Icons.work, " My Works"),
    NavItem(Icons.fact_check, "WorkLog"),
  ],

  UserRole.divisionHead: [
    NavItem(Icons.dashboard, "Dashboard"),
    NavItem(Icons.people, "Users"),
    NavItem(Icons.work, "My Works"),
    NavItem(Icons.fact_check, "WorkLogs"),
  ],

  UserRole.staff: [
    NavItem(Icons.home, "Home"),
    NavItem(Icons.assignment, "My Works"),
    NavItem(Icons.edit_note, "WorkLog"),
    NavItem(Icons.sticky_note_2, "Updates"),
  ],

  UserRole.consultant: [
    NavItem(Icons.dashboard, "Dashboard"),
    NavItem(Icons.people, "Users"),
  ],
};

import 'package:staff_work_track/Models/getusers.dart';
import 'package:staff_work_track/Models/rolesmodel.dart';
import 'package:staff_work_track/core/constant/division_config.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';

int? rolePosition(List<Role> roles, String? roleValue) {
  return AppRoles.positionOf(roleValue, roles);
}

bool skipsOvertime(List<Role> roles, String? roleValue) {
  final position = _listedPosition(roles, roleValue);
  return position != null && position >= 1 && position <= 5;
}

int? _listedPosition(List<Role> roles, String? roleValue) {
  if (roleValue == null || roleValue.trim().isEmpty) return null;
  final value = roleValue.trim();
  final roleId = int.tryParse(value);

  if (roleId != null) {
    for (final role in roles) {
      if (role.id == roleId && role.position > 0) return role.position;
    }
  }

  for (final role in roles) {
    if (role.name.toLowerCase() == value.toLowerCase() && role.position > 0) {
      return role.position;
    }
  }
  return null;
}

class OvertimeEligibility {
  final Set<int> excludedUserIds;
  final Set<String> excludedNames;

  const OvertimeEligibility(this.excludedUserIds, this.excludedNames);

  bool excludesUser(UserModel user) => excludedUserIds.contains(user.userId);

  bool excludesRecord(Map item) {
    for (final key in ['uid', 'userId', 'staffId', 'employeeId']) {
      final id = int.tryParse('${item[key] ?? ''}');
      if (id != null && id > 0) return excludedUserIds.contains(id);
    }
    final name = (item['staffName'] ?? item['name'] ?? item['userName'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return name.isNotEmpty && excludedNames.contains(name);
  }
}

Future<OvertimeEligibility> loadOvertimeEligibility() async {
  final roles = await SuperAdminService.getRoles();
  final users = await SuperAdminService.getAllUsers();
  final ids = <int>{};
  final names = <String>{};
  for (final user in users) {
    if (!skipsOvertime(roles, user.role)) continue;
    ids.add(user.userId);
    final name = user.name.trim().toLowerCase();
    if (name.isNotEmpty) names.add(name);
  }
  return OvertimeEligibility(ids, names);
}

int? _lowerIdsFor;
List<UserModel>? _lowerUsersCache;
DateTime? _lowerIdsAt;

/// People in the same department with a lower role.
/// A smaller position number is higher: positions 1, 2, and 3 can see position 4.
Future<List<UserModel>> lowerPositionUsers({
  required int userId,
  String? department,
}) async {
  final cached = _lowerUsersCache;
  final cachedAt = _lowerIdsAt;
  if (cached != null &&
      _lowerIdsFor == userId &&
      cachedAt != null &&
      DateTime.now().difference(cachedAt) < const Duration(minutes: 2)) {
    return cached;
  }
  List<Role>? roles;
  List<UserModel> users = const [];
  try {
    final loaded = await SuperAdminService.getRoles();
    if (loaded.isNotEmpty) roles = loaded;
  } catch (_) {}
  try {
    users = await SuperAdminService.getAllUsers();
  } catch (_) {
    return [];
  }

  UserModel? self;
  for (final user in users) {
    if (user.userId == userId) {
      self = user;
      break;
    }
  }
  if (self == null) return [];

  final dept = DivisionConfig.normalize(
    self.department.trim().isNotEmpty ? self.department : (department ?? ''),
  );
  if (dept.isEmpty) return [];

  final viewerPosition = AppRoles.positionOf(self.role, roles);
  if (viewerPosition == null) return [];

  final ranked = <({UserModel user, int position})>[];
  for (final user in users) {
    if (user.userId <= 0 || user.userId == userId) continue;
    if (user.status.trim().toLowerCase() == 'inactive') continue;
    if (DivisionConfig.normalize(user.department) != dept) continue;
    final position = AppRoles.positionOf(user.role, roles);
    if (position == null || position <= viewerPosition) continue;
    ranked.add((user: user, position: position));
  }
  ranked.sort((a, b) {
    final byPosition = a.position.compareTo(b.position);
    if (byPosition != 0) return byPosition;
    final aName = a.user.displayName.isEmpty ? a.user.name : a.user.displayName;
    final bName = b.user.displayName.isEmpty ? b.user.name : b.user.displayName;
    return aName.toLowerCase().compareTo(bName.toLowerCase());
  });
  final people = [for (final item in ranked) item.user];
  _lowerIdsFor = userId;
  _lowerUsersCache = people;
  _lowerIdsAt = DateTime.now();
  return people;
}

Future<Set<int>> lowerPositionUserIds({
  required int userId,
  String? department,
}) async {
  final people = await lowerPositionUsers(
    userId: userId,
    department: department,
  );
  return {for (final user in people) user.userId};
}

bool canAssignUser({
  required int? loginPosition,
  required UserModel user,
  required List<Role> roles,
  int? loginUserId,
  String? loginRole,
}) {
  if (loginUserId != null && user.userId == loginUserId) return true;
  // Division heads may assign only to department managers under them.
  if (AppRoles.isDivisionHead(loginRole, roles)) {
    return AppRoles.isManager(user.role, roles);
  }

  if (loginPosition == null) return false;
  final position = rolePosition(roles, user.role);
  if (position == null) return false;
  return position >= loginPosition;
}

/// Leadership roles a yearly goal can be assigned to.
/// Lower position number is a higher role: director, division head, manager.
bool isHierarchyLevelRole(List<Role> roles, String? roleValue) {
  final position = rolePosition(roles, roleValue);
  return position != null &&
      position >= AppRoles.directorPosition &&
      position <= AppRoles.managerPosition;
}

Future<List<UserModel>> keepAssignableUsers(List<UserModel> users) async {
  final token = await AuthService.getToken();
  final loginRole = token == null ? null : JwtHelper.getRole(token);
  final loginUserId = int.tryParse(
    (token == null ? null : JwtHelper.getuid(token))?.toString() ?? '',
  );
  List<Role> roles = [];
  try {
    roles = await SuperAdminService.getRoles();
  } catch (_) {}
  if (AppRoles.isConsultant(loginRole, roles)) {
    List<String> departments = [];
    try {
      departments = await SuperAdminService.getMyConsultantDepartments();
    } catch (_) {}
    return users
        .where(
          (user) =>
              DivisionConfig.isAllowedDepartment(user.department, departments),
        )
        .toList();
  }

  final loginPosition = rolePosition(roles, loginRole);
  return users
      .where(
        (user) => canAssignUser(
          loginPosition: loginPosition,
          user: user,
          roles: roles,
          loginUserId: loginUserId,
          loginRole: loginRole,
        ),
      )
      .toList();
}

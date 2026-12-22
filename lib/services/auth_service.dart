import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:staff_work_track/core/constant/apiurl.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  static const String baseUrl = ApiConstants.apiurl;
  static const String _tokenKey = "auth_token";
  static const _storage = FlutterSecureStorage();
  Future<int> sendOtp(String identifier) async {
    final url = Uri.parse("$baseUrl/auth/send-otp");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(identifier),
    );
    if (response.body.trim().isEmpty) {
      throw Exception(
        response.statusCode == 200
            ? "Empty response from server"
            : "Error sending OTP (HTTP ${response.statusCode})",
      );
    }
    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return data["attempts"] is int
          ? data["attempts"] as int
          : int.tryParse('${data["attempts"]}') ?? 0;
    }
    throw Exception(data["message"] ?? "Error sending OTP");
  }

  Future<Map<String, dynamic>> verifyOtp(String email, String otp) async {
    final url = Uri.parse("$baseUrl/auth/verify-otp");
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"EmailorName": email, "Otp": otp}),
    );
    final decoded = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return decoded;
    } else {
      throw Exception(decoded["message"]);
    }
  }

  Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
    required String department,
    required String role,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception("User not logged in");
    final url = Uri.parse("$baseUrl/auth/create-user");
    print("JWT token: $token");
    final response = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "name": name,
        "email": email,
        "department": department,
        "role": role,
      }),
    );
    print("Status Code: ${response.statusCode}");
    print("Response Body: '${response.body}'");
    if (response.body.isEmpty) {
      throw Exception(
        "Server returned empty response. Status code: ${response.statusCode}",
      );
    }
    final decoded = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return decoded;
    } else {
      throw Exception(decoded["message"] ?? "Failed to create user");
    }
  }

  static Future<Map<String, dynamic>> getMyProfile() async {
    final token = await getToken();

    final response = await http.get(
      Uri.parse("$baseUrl/auth/my-profile"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    if (response.statusCode == 200) {
      final decoded = response.body.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      final data = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
      return _withLoginUser(data, token);
    } else {
      throw Exception("Failed to load profile");
    }
  }

  static String _profileValue(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isNotEmpty && value != 'null' && value != '-') return value;
    }
    return '';
  }

  static Future<Map<String, dynamic>> _withLoginUser(
    Map<String, dynamic> data,
    String? token,
  ) async {
    final filled = Map<String, dynamic>.from(data);
    void put(String key, String value) {
      if (value.isEmpty) return;
      if (_profileValue(filled, [key, key[0].toUpperCase() + key.substring(1)])
          .isEmpty) {
        filled[key] = value;
      }
    }

    put('name', _profileValue(filled, const ['name', 'Name', 'userName']));
    put('email', _profileValue(filled, const ['email', 'Email']));
    put(
      'department',
      _profileValue(filled, const ['department', 'Department', 'departmentName']),
    );

    if (token != null && token.isNotEmpty) {
      final tokenName = JwtHelper.displayName(token).trim();
      if (tokenName.isNotEmpty && tokenName != 'there') {
        put('name', tokenName);
      }
      put('department', JwtHelper.getDepartment(token)?.trim() ?? '');
    }

    final missingName = _profileValue(filled, const ['name', 'Name']).isEmpty;
    final missingEmail = _profileValue(filled, const ['email', 'Email']).isEmpty;
    final missingDepartment =
        _profileValue(filled, const ['department', 'Department']).isEmpty;
    if (!missingName && !missingEmail && !missingDepartment) return filled;

    final userId = token == null ? null : JwtHelper.getuid(token);
    if (userId == null || userId.toString().trim().isEmpty) return filled;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/Director/usersdetails/$userId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );
      if (response.statusCode != 200 || response.body.trim().isEmpty) {
        return filled;
      }
      final decoded = jsonDecode(response.body);
      final admin = decoded is Map ? decoded['admin'] ?? decoded['Admin'] : null;
      if (admin is! Map) return filled;
      final user = Map<String, dynamic>.from(admin);
      put('name', _profileValue(user, const ['name', 'Name']));
      put('email', _profileValue(user, const ['email', 'Email']));
      put(
        'department',
        _profileValue(user, const ['department', 'Department']),
      );
    } catch (_) {}
    return filled;
  }

  /// ✅ UPDATE PROFILE (FULL DATA)
  static Future<void> updateProfile(
    Map<String, dynamic> data,
    XFile? image,
  ) async {
    final token = await getToken();

    var request = http.MultipartRequest(
      "POST",
      Uri.parse("$baseUrl/auth/update-profile"),
    );

    request.headers["Authorization"] = "Bearer $token";

    // 🔹 add fields
    data.forEach((key, value) {
      request.fields[key] = value?.toString() ?? "";
    });

    if (image != null) {
      if (kIsWeb) {
        request.files.add(
          http.MultipartFile.fromBytes(
            "ProfileImage",
            await image.readAsBytes(),
            filename: image.name,
          ),
        );
      } else {
        request.files.add(
          await http.MultipartFile.fromPath("ProfileImage", image.path),
        );
      }
    }
    var response = await request.send();

    if (response.statusCode != 200) {
      throw Exception("Failed to update profile");
    }
  }

  static Future<String?> checkEmailRole(String email) async {
    final response = await http.get(
      Uri.parse("$baseUrl/auth/check-email-role?email=$email"),
      headers: {"Content-Type": "application/json"},
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data["exists"] == true) {
        return data["role"];
      }
      return null;
    } else {
      throw Exception("Email check failed");
    }
  }

  static Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  static Future<void> logout() async {
    final token = await getToken();
    if (token != null) {
      await http.post(
        Uri.parse('$baseUrl/auth/logout'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    }
    await _storage.delete(key: _tokenKey);
  }

  Future<void> registerFcmToken(String fcmToken) async {
    final jwtToken = await AuthService.getToken();

    if (jwtToken == null || jwtToken.isEmpty) {
      throw Exception("JWT token not found");
    }

    final response = await http.post(
      Uri.parse('$baseUrl/auth/register-fcm-token'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $jwtToken',
      },
      body: jsonEncode({'fcmToken': fcmToken}),
    );

    print("FCM REGISTER STATUS: ${response.statusCode}");
    print("FCM REGISTER RESPONSE: ${response.body}");

    if (response.statusCode != 200) {
      throw Exception(
        'FCM registration failed: ${response.statusCode} ${response.body}',
      );
    }
  }
}

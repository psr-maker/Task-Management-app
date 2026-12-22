import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:staff_work_track/core/constant/apiurl.dart';
import 'package:staff_work_track/services/auth_service.dart';

class ServiceComplaintService {
  static const String baseUrl = ApiConstants.apiurl;

  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Future<List<String>> getItems() async {
    final response = await http.get(
      Uri.parse('$baseUrl/Manager/service-items'),
      headers: await _headers(),
    );
    if (response.statusCode != 200) {
      throw Exception('Could not load items');
    }
    final data = jsonDecode(response.body);
    if (data is! List) return [];
    return data.map((item) => item.toString()).where((item) => item.trim().isNotEmpty).toList();
  }

  static Future<String> addItem(String itemName) async {
    final response = await http.post(
      Uri.parse('$baseUrl/Manager/service-items'),
      headers: await _headers(),
      body: jsonEncode({'itemName': itemName}),
    );
    if (response.statusCode != 200) {
      throw Exception(_errorMessage(response.body, 'Could not add the item'));
    }
    final data = jsonDecode(response.body);
    if (data is Map) {
      final saved = (data['itemName'] ?? data['ItemName'] ?? itemName).toString().trim();
      if (saved.isNotEmpty) return saved;
    }
    return itemName;
  }

  static Future<void> save({
    required String itemName,
    required int year,
    required int month,
    required int complaintCount,
    required int salesCount,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/Manager/service-complaints'),
      headers: await _headers(),
      body: jsonEncode({
        'itemName': itemName,
        'year': year,
        'month': month,
        'complaintCount': complaintCount,
        'salesCount': salesCount,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Could not save complaints');
    }
  }

  static Future<Map<String, dynamic>> getReport(int year) async {
    final response = await http.get(
      Uri.parse('$baseUrl/Manager/service-report?year=$year'),
      headers: await _headers(),
    );
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception(_errorMessage(response.body, 'Could not load the warranty report'));
    }
    if (response.statusCode != 200 || response.body.trim().isEmpty) {
      throw Exception(_errorMessage(response.body, 'Could not load the warranty report'));
    }
    final data = jsonDecode(response.body);
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return _emptyReport(year);
  }

  static Map<String, dynamic> _emptyReport(int year) {
    return {
      'year': year,
      'items': <dynamic>[],
      'totals': <String, dynamic>{},
    };
  }

  static String _errorMessage(String body, String fallback) {
    try {
      final data = jsonDecode(body);
      if (data is Map) {
        final message = (data['message'] ?? data['Message'] ?? data['title'] ?? '').toString().trim();
        if (message.isNotEmpty) return message;
      }
      if (data is String && data.trim().isNotEmpty) return data.trim();
    } catch (_) {}
    final text = body.trim();
    return text.isEmpty ? fallback : text;
  }
}

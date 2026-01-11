import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class VendorApiService {
  // ==================== CONFIGURATION ====================
  // Ensure this matches your other service files
  static const String baseUrl = ApiConfig.baseUrl; 
  static const String vendorPrefix = '/api/vendor';
  static const String commonPrefix = '/api/common';
  
  static bool _debugEnabled = true;

  // ==================== DEBUG UTILITIES ====================
  static void _debugPrint(String emoji, String message, {bool isError = false}) {
    if (_debugEnabled) {
      final timestamp = DateTime.now().toIso8601String().split('T')[1].split('.')[0];
      final prefix = isError ? '❌' : emoji;
      print('[$timestamp] $prefix $message');
    }
  }

  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }



  // ==================== VENDOR DASHBOARD ====================
  static Future<Map<String, dynamic>> getDashboardStats({String? startDate, String? endDate}) async {
  const endpoint = '$vendorPrefix/dashboard/stats';
  print('🔄 Calling Vendor Dashboard API: $endpoint');
  print('📅 Parameters: startDate=$startDate, endDate=$endDate');
  
  try {
    final Map<String, String> queryParams = {};
    if (startDate != null) queryParams['start_date'] = startDate;
    if (endDate != null) queryParams['end_date'] = endDate;

    final uri = Uri.parse('$baseUrl$endpoint').replace(queryParameters: queryParams);
    print('🌐 Full URL: $uri');
    
    final headers = await _getHeaders();
    print('🔑 Headers: ${headers.containsKey('Authorization') ? 'Token present' : 'No token'}');
    
    final response = await http.get(uri, headers: headers);
    print('📥 Response Status: ${response.statusCode}');
    print('📦 Response Body: ${response.body}');
    
    return _handleResponse(response);
  } catch (e) {
    print('❌ Vendor Dashboard API Error: $e');
    print('📋 Error Type: ${e.runtimeType}');
    return {'success': false, 'error': e.toString()};
  }
}

static Future<Map<String, dynamic>> getCollections({
  String? startDate, 
  String? endDate
}) async {
  const endpoint = '$vendorPrefix/collections';
  try {
    // Create query string manually to match website format
    String queryString = '';
    if (startDate != null || endDate != null) {
      final params = [];
      if (startDate != null) params.add('start_date=$startDate');
      if (endDate != null) params.add('end_date=$endDate');
      queryString = '?${params.join('&')}';
    }
    
    // Use direct string concatenation (like website does)
    final url = '$baseUrl$endpoint$queryString';
    print('🌐 Collections URL: $url');
    
    final response = await http.get(
      Uri.parse(url),
      headers: await _getHeaders()
    );
    
    return _handleResponse(response);
  } catch (e) {
    print('❌ getCollections error: $e');
    return {'success': false, 'error': e.toString()};
  }
}



  static Future<Map<String, dynamic>> getBills({
    int page = 1, 
    int limit = 10, 
    String? startDate, 
    String? endDate
  }) async {
    const endpoint = '$vendorPrefix/bills';
    try {
      final queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
      };
      final uri = Uri.parse('$baseUrl$endpoint').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: await _getHeaders());
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> getPayments({
    int page = 1, 
    int limit = 10, 
    String? startDate, 
    String? endDate
  }) async {
    const endpoint = '$vendorPrefix/payments';
    try {
      final queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
      };
      final uri = Uri.parse('$baseUrl$endpoint').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: await _getHeaders());
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==================== VENDOR PROFILE ====================
  static Future<Map<String, dynamic>> getProfile() async {
    const endpoint = '$vendorPrefix/profile';
    try {
      final uri = Uri.parse('$baseUrl$endpoint');
      final response = await http.get(uri, headers: await _getHeaders());
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> profileData) async {
    const endpoint = '$vendorPrefix/profile';
    try {
      final uri = Uri.parse('$baseUrl$endpoint');
      final response = await http.put(
        uri, 
        headers: await _getHeaders(), 
        body: json.encode(profileData)
      );
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==================== COLLECTION REQUEST ====================
  // This matches your URLSearchParams/form-urlencoded website code
  static Future<Map<String, dynamic>> requestCollection({
    required double estimatedQuantity,
    required String preferredDate,
    String? notes,
  }) async {
    const endpoint = '$vendorPrefix/request-collection';
    try {
      final uri = Uri.parse('$baseUrl$endpoint');
      final headers = await _getHeaders();
      headers['Content-Type'] = 'application/x-www-form-urlencoded';

      final body = {
        'estimated_quantity': estimatedQuantity.toString(),
        'preferred_date': preferredDate,
        if (notes != null) 'notes': notes,
      };

      _debugPrint('🌐', 'POST $endpoint (Form-Data)');
      final response = await http.post(uri, headers: headers, body: body);
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==================== SUPPORT & SETTINGS ====================
  static Future<Map<String, dynamic>> sendSupportMessage(String subject, String message) async {
    const endpoint = '$vendorPrefix/support';
    try {
      final uri = Uri.parse('$baseUrl$endpoint');
      final response = await http.post(
        uri, 
        headers: await _getHeaders(),
        body: json.encode({'subject': subject, 'message': message})
      );
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> getSupportMessages() async {
    const endpoint = '$vendorPrefix/support';
    try {
      final uri = Uri.parse('$baseUrl$endpoint');
      final response = await http.get(uri, headers: await _getHeaders());
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> getContactSettings() async {
    const endpoint = '$commonPrefix/settings/contact';
    try {
      final uri = Uri.parse('$baseUrl$endpoint');
      final response = await http.get(uri, headers: await _getHeaders());
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==================== HELPER METHODS ====================
  static Map<String, dynamic> _handleResponse(http.Response response) {
  print('🎯 Handling response for status: ${response.statusCode}');
  
  if (response.statusCode == 200) {
    try {
      final data = json.decode(response.body);
      print('✅ API Success - Data keys: ${data.keys.toList()}');
      
      // FIX: Check if response has 'success' key
      // If not, assume success for 200 responses with data
      if (!data.containsKey('success')) {
        print('⚠️ No "success" key in response, adding it automatically');
        data['success'] = true;
      }
      
      return data;
    } catch (e) {
      print('❌ JSON Decode Error: $e');
      return {'success': false, 'error': 'Invalid JSON response'};
    }
  } else {
    print('❌ API Error ${response.statusCode}: ${response.body}');
    return {
      'success': false,
      'error': 'HTTP ${response.statusCode}: ${response.body}'
    };
  }
}

}


// lib/services/common/common_api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class CommonApiService {
  // ==================== CONFIGURATION ====================
  static const String baseUrl = ApiConfig.baseUrl;
  static const String apiPrefix = '/api/common';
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
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      
      return headers;
    } catch (e) {
      _debugPrint('❌', 'Error getting headers: $e', isError: true);
      return {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
    }
  }

  // ==================== NOTIFICATIONS ====================
  // Based on Python: @router.get("/notifications", response_model=Dict[str, Any])
  static Future<Map<String, dynamic>> getNotifications({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
  }) async {
    const endpoint = '/notifications';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'unread_only': unreadOnly.toString(),
      };

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint (Notifications)');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleNotificationResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get notifications error: $e', isError: true);
      return {
        'success': false,
        'error': 'Failed to load notifications: $e',
        'unreadCount': 0,
        'data': {
          'data': [],
          'pagination': {
            'currentPage': page,
            'totalPages': 0,
            'totalRecords': 0,
            'limit': limit
          }
        }
      };
    }
  }

  // Based on Python: @router.patch("/notifications/{notification_id}/read", response_model=Dict[str, Any])
  static Future<Map<String, dynamic>> markNotificationRead(String notificationId) async {
    final endpoint = '/notifications/$notificationId/read';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'PATCH $endpoint (Mark Notification Read)');
      final response = await http.patch(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Mark notification read error: $e', isError: true);
      return {'success': false, 'error': 'Failed to mark notification as read: $e'};
    }
  }

  // ==================== PRICING INFO ====================
  // Based on Python: @router.get("/pricing", response_model=Dict[str, Any])
  static Future<Map<String, dynamic>> getPricingInfo() async {
    const endpoint = '/pricing';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint (Pricing Info)');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get pricing info error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load pricing info: $e'};
    }
  }

  // ==================== IMAGE UPLOAD ====================
  // Based on Python: @router.post("/upload/image")
  static Future<Map<String, dynamic>> uploadImage(
    List<int> fileBytes,
    String fileName,
    String type,
  ) async {
    const endpoint = '/upload/image';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final request = http.MultipartRequest('POST', uri);
      
      // Add headers
      final headers = await _getHeaders();
      request.headers.addAll(headers);
      
      // Remove Content-Type from headers for multipart request
      request.headers.remove('Content-Type');
      
      // Add file
      final multipartFile = http.MultipartFile.fromBytes(
        'file',
        fileBytes,
        filename: fileName,
      );
      request.files.add(multipartFile);
      
      // Add form data - note: backend expects "type_" not "type"
      request.fields['type_'] = type;
      
      _debugPrint('🌐', 'POST $endpoint (Upload Image)');
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Upload image error: $e', isError: true);
      return {'success': false, 'error': 'Failed to upload image: $e'};
    }
  }

  // ==================== USERS BY ROLE ====================
  // Based on Python: @router.get("/users/by-role", response_model=Dict[str, Any])
  static Future<Map<String, dynamic>> getUsersByRole(String role) async {
    const endpoint = '/users/by-role';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(
        queryParameters: {'role': role},
      );
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint (Users by Role: $role)');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get users by role error: $e', isError: true);
      return {
        'success': false,
        'error': 'Failed to get users by role: $e',
        'data': []
      };
    }
  }

  // ==================== CONTACT SETTINGS ====================
  // Based on Python: @router.get("/settings/contact", response_model=Dict[str, Any])
  static Future<Map<String, dynamic>> getContactSettings() async {
    const endpoint = '/settings/contact';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint (Contact Settings)');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get contact settings error: $e', isError: true);
      return {
        'success': false,
        'error': 'Failed to load contact settings: $e',
        'data': {
          'email': 'support@krbcleanenergy.com',
          'phone': '+91 1800 123 4567',
          'address': 'Bangalore, Karnataka'
        }
      };
    }
  }

  // ==================== HELPER METHODS ====================
  static Map<String, dynamic> _handleNotificationResponse(http.Response response) {
    _debugPrint('📡', 'Response: ${response.statusCode} (Notifications)');
    
    try {
      final data = json.decode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // We extract the actual list of notifications and the pagination separately
        final nestedData = data['data'] ?? {};
        return {
          'success': true,
          'notifications': nestedData['data'] ?? [], // The actual list
          'pagination': nestedData['pagination'] ?? {}, // Pagination info
          'unreadCount': data['unreadCount'] ?? 0,
          'message': data['message'] ?? 'Success',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'error': data['detail'] ?? data['message'] ?? 'HTTP ${response.statusCode}',
          'unreadCount': 0,
          'statusCode': response.statusCode,
        };
      }
    } catch (e) {
      _debugPrint('❌', 'JSON parse error: $e', isError: true);
      return {
        'success': false,
        'error': 'Invalid response format',
        'unreadCount': 0,
        'statusCode': response.statusCode,
      };
    }
  }


  static Map<String, dynamic> _handleResponse(http.Response response) {
    _debugPrint('📡', 'Response: ${response.statusCode} (Common API)');
    
    try {
      final data = json.decode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'data': data.containsKey('data') ? data['data'] : data,
          'message': data['message'] ?? 'Success',
          'statusCode': response.statusCode,
        };
      } else {
        return {
          'success': false,
          'error': data['detail'] ?? data['message'] ?? 'HTTP ${response.statusCode}',
          'statusCode': response.statusCode,
        };
      }
    } catch (e) {
      _debugPrint('❌', 'JSON parse error: $e', isError: true);
      return {
        'success': false,
        'error': 'Invalid response format: ${response.body}',
        'statusCode': response.statusCode,
      };
    }
  }

  // ==================== CONNECTION TEST ====================
  static Future<Map<String, dynamic>> testConnection() async {
    return await getPricingInfo();
  }
}





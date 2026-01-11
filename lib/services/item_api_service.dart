import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class ItemApiService {
  // ==================== CONFIGURATION ====================
  static const String baseUrl = ApiConfig.baseUrl;
  
  // IMPORTANT: Your backend router is mounted at '/api/item-master' 
  // but the endpoints are '/', so we need the trailing slash
  static const String apiPrefix = '/api/item-master';

  // ==================== HEADERS ====================
  static Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    
    return headers;
  }

  // ==================== CREATE ITEM ====================
  static Future<Map<String, dynamic>> createItem({
    required String name,
    required String description,
  }) async {
    try {
      // Your backend has @router.post("/") - so it needs the trailing slash
      final uri = Uri.parse('$baseUrl$apiPrefix/');
      print('🌐 POST: $uri');
      
      final headers = await _getHeaders();
      final body = json.encode({
        'name': name,
        'description': description,
      });

      print('📦 Request Body: $body');
      final response = await http.post(
        uri, 
        headers: headers, 
        body: body,
      ).timeout(const Duration(seconds: 30));

      print('📦 Response Status: ${response.statusCode}');
      print('📦 Response Body: ${response.body}');

      return _handleResponse(response);
    } catch (e) {
      print('❌ POST Error: $e');
      return {'success': false, 'error': 'Connection error: $e'};
    }
  }

  // ==================== GET ITEMS ====================
  static Future<Map<String, dynamic>> getItems({
    int page = 1,
    int limit = 100,
    String? search,
    String? startDate,
    String? endDate,
    String? createdBy,
  }) async {
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };

      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (startDate != null) queryParams['start_date'] = startDate;
      if (endDate != null) queryParams['end_date'] = endDate;
      if (createdBy != null) queryParams['created_by'] = createdBy;

      // Your backend has @router.get("/") - so it needs the trailing slash
      final uri = Uri.parse('$baseUrl$apiPrefix/').replace(queryParameters: queryParams);
      print('🌐 GET: $uri');
      
      final headers = await _getHeaders();
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));

      print('📦 Response Status: ${response.statusCode}');
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      print('❌ GET Error: $e');
      return {'success': false, 'error': 'Connection error: $e'};
    }
  }

  // ==================== RESPONSE HANDLERS ====================
  static Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      final data = json.decode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Check your backend response - returns ItemMaster object
        return {
          'success': true, 
          'data': data,
          // Backend uses 'itemId' not 'id'
          'itemId': data['itemId'] ?? data['id']
        };
      } else {
        return {
          'success': false, 
          'error': data['detail'] ?? data['message'] ?? 'Error ${response.statusCode}',
          'statusCode': response.statusCode
        };
      }
    } catch (e) {
      print('❌ JSON Parse Error: $e');
      return {
        'success': false, 
        'error': 'Failed to parse response: ${response.statusCode}'
      };
    }
  }

  static Map<String, dynamic> _handlePaginatedResponse(http.Response response, int page, int limit) {
    try {
      final data = json.decode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Your backend returns: {data: [], pagination: {}}
        final items = data['data'] ?? [];
        final pagination = data['pagination'] ?? {
          'currentPage': page,
          'totalPages': 1,
          'totalRecords': items.length,
          'limit': limit,
          'hasNext': false,
          'hasPrevious': false
        };
        
        return {
          'success': true,
          'data': items,
          'pagination': pagination
        };
      } else {
        return {
          'success': false, 
          'error': data['detail'] ?? data['message'] ?? 'Error ${response.statusCode}',
          'statusCode': response.statusCode
        };
      }
    } catch (e) {
      print('❌ JSON Parse Error: $e');
      return {
        'success': false, 
        'error': 'Failed to parse response: ${response.statusCode}'
      };
    }
  }
}

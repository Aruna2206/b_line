import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class AdminApiService {
  // ==================== CONFIGURATION ====================
  static const String baseUrl = ApiConfig.baseUrl; // Configured in api_config.dart
  static const String adminApiPrefix = '/api/admin';
  static const String enrollmentApiPrefix = '/api/enrollment';
  static const String collectionApiPrefix = '/api/collection';
  static const String fboApiPrefix = '/api/fbo';
  static const String authApiPrefix = '/api/auth';
  static const String commonApiPrefix = '/api/common';
  static const String itemMasterApiPrefix = '/api/item-master'; // Add this line
  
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

  // ==================== DASHBOARD ====================
  static Future<Map<String, dynamic>> getDashboardStats({
    String period = 'month',
    String? startDate,
    String? endDate,
  }) async {
    const endpoint = '/dashboard/stats';
    
    try {
      final Map<String, String> queryParams = {'period': period};
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Dashboard stats error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load dashboard: $e'};
    }
  }

  // ==================== FBO MANAGEMENT ====================
  static Future<Map<String, dynamic>> getFBOs({
    int page = 1,
    int limit = 20,
    String? status,
    String? dateFrom,
    String? dateTo,
    String? search,
    String? city,
    String sortBy = 'createdAt',
    String sortOrder = 'desc',
  }) async {
    const endpoint = '/fbos';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'sort_by': sortBy,
        'sort_order': sortOrder,
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (city != null && city.isNotEmpty) queryParams['city'] = city;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get FBOs error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to load FBOs: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit)
      };
    }
  }

  static Future<Map<String, dynamic>> getFBODetails(String fboId) async {
    final endpoint = '/fbos/$fboId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get FBO details error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load FBO details: $e'};
    }
  }

  static Future<Map<String, dynamic>> createFBO(Map<String, dynamic> fboData) async {
    const endpoint = '/fbos';
    
    try {
      final uri = Uri.parse('$baseUrl$enrollmentApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(fboData);
      
      _debugPrint('🌐', 'POST $endpoint');
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Create FBO error: $e', isError: true);
      return {'success': false, 'error': 'Failed to create FBO: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateFBO(
    String fboId,
    Map<String, dynamic> updateData,
  ) async {
    final endpoint = '/fbos/$fboId';
    
    try {
      final uri = Uri.parse('$baseUrl$enrollmentApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(updateData);
      
      _debugPrint('🌐', 'PUT $endpoint');
      final response = await http.put(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update FBO error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update FBO: $e'};
    }
  }

  static Future<Map<String, dynamic>> deleteFBO(String fboId) async {
    final endpoint = '/fbos/$fboId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'DELETE $endpoint');
      final response = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Delete FBO error: $e', isError: true);
      return {'success': false, 'error': 'Failed to delete FBO: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateFBOStatus(
    String fboId, 
    String status,
  ) async {
    final endpoint = '/fbos/$fboId/status';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode({'status': status});
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update FBO status error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update FBO status: $e'};
    }
  }

  static Future<Map<String, dynamic>> uploadFBODocuments(
    String fboId,
    List<File> files,
    List<String> documentTypes,
  ) async {
    final endpoint = '/fbos/$fboId/documents';
    try {
      final uri = Uri.parse('$baseUrl$enrollmentApiPrefix$endpoint');
      final request = http.MultipartRequest('POST', uri);
      final headers = await _getHeaders();
      request.headers.addAll(headers);

      for (int i = 0; i < files.length; i++) {
        request.files.add(await http.MultipartFile.fromPath('files', files[i].path));
        request.fields['document_types'] = documentTypes[i];
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': 'Document upload failed: $e'};
    }
  }

  static Future<Map<String, dynamic>> assignCollectorsToFBO(
    String fboId, 
    List<String> collectorIds,
  ) async {
    final endpoint = '/fbos/$fboId/assign-collectors';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode({'collectorIds': collectorIds});
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Assign collectors error: $e', isError: true);
      return {'success': false, 'error': 'Failed to assign collectors: $e'};
    }
  }

  // ==================== TRIP MANAGEMENT ====================
  static Future<Map<String, dynamic>> getAllTrips({
    int page = 1,
    int limit = 20,
    String? status,
    String? collectorId,
    String? startDate,
    String? endDate,
    String sortBy = 'startTime',
  }) async {
    const endpoint = '/trips';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'sort_by': sortBy,
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (collectorId != null && collectorId.isNotEmpty) queryParams['collector_id'] = collectorId;
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get trips error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load trips: $e'};
    }
  }

  // ==================== COLLECTION MANAGEMENT ====================
  static Future<Map<String, dynamic>> getCollections({
    int page = 1,
    int limit = 20,
    String? status,
    String? collectorId,
    String? fboId,
    String? payerId,
    String? startDate,
    String? endDate,
    String sortBy = 'collectionDate',
  }) async {
    const endpoint = '/collections';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'sort_by': sortBy,
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (collectorId != null && collectorId.isNotEmpty) queryParams['collector_id'] = collectorId;
      if (fboId != null && fboId.isNotEmpty) queryParams['fbo_id'] = fboId;
      if (payerId != null && payerId.isNotEmpty) queryParams['payer_id'] = payerId;
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get collections error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load collections: $e'};
    }
  }

  static Future<Map<String, dynamic>> getCollectionDetails(String collectionId) async {
    final endpoint = '/collections/$collectionId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get collection details error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load collection details: $e'};
    }
  }

  static Future<Map<String, dynamic>> reviewCollection(
    String collectionId,
    Map<String, dynamic> reviewData,
  ) async {
    final endpoint = '/collections/$collectionId/review';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(reviewData);
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Review collection error: $e', isError: true);
      return {'success': false, 'error': 'Failed to review collection: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateCollectionDetails(
    String collectionId,
    Map<String, dynamic> updateData,
  ) async {
    final endpoint = '/collections/$collectionId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(updateData);
      
      _debugPrint('🌐', 'PUT $endpoint');
      final response = await http.put(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update collection error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update collection: $e'};
    }
  }

  static Future<Map<String, dynamic>> deleteCollection(String collectionId) async {
    final endpoint = '/collections/$collectionId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'DELETE $endpoint');
      final response = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Delete collection error: $e', isError: true);
      return {'success': false, 'error': 'Failed to delete collection: $e'};
    }
  }

  // ==================== ADMIN UPDATE COLLECTION PAYMENT ====================
  static Future<Map<String, dynamic>> adminUpdateCollectionPayment(
    String collectionId,
    String paymentMethod,
    double amountPaid, {
    String? paymentReference,
    File? paymentProof,
  }) async {
    final endpoint = '/collections/$collectionId/payment';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      
      // Create multipart request
      final request = http.MultipartRequest('PATCH', uri);
      
      // Add authorization token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      // Add form fields (note: parameter names must match backend exactly)
      request.fields['payment_method'] = paymentMethod;
      request.fields['amount_paid'] = amountPaid.toString();
      if (paymentReference != null && paymentReference.isNotEmpty) {
        request.fields['payment_reference'] = paymentReference;
      }
      
      // Add payment proof file if provided
      if (paymentProof != null && await paymentProof.exists()) {
        final proofFile = await http.MultipartFile.fromPath(
          'payment_proof',
          paymentProof.path,
          contentType: MediaType('image', 'jpeg'),
        );
        request.files.add(proofFile);
      }
      
      _debugPrint('🌐', 'PATCH $endpoint (admin update payment)');
      
      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Admin update collection payment error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update collection payment: $e'};
    }
  }

  // ==================== PERFORMANCE ANALYTICS ====================
  static Future<Map<String, dynamic>> getCollectorPerformance({
    String period = 'month',
    String? startDate,
    String? endDate,
    String? collectorId,
  }) async {
    const endpoint = '/performance/collectors';
    
    try {
      final Map<String, String> queryParams = {'period': period};
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;
      if (collectorId != null && collectorId.isNotEmpty) queryParams['collector_id'] = collectorId;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get performance error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load performance data: $e'};
    }
  }

  // ==================== PAYMENT MANAGEMENT ====================
  static Future<Map<String, dynamic>> getPayments({
    int page = 1,
    int limit = 20,
    String? status,
    String? fboId,
    String? startDate,
    String? endDate,
  }) async {
    const endpoint = '/payments';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (fboId != null && fboId.isNotEmpty) queryParams['fbo_id'] = fboId;
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get payments error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to load payments: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit)
      };
    }
  }

  static Future<Map<String, dynamic>> processPayment(Map<String, dynamic> paymentData) async {
    const endpoint = '/payments/process';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(paymentData);
      
      _debugPrint('🌐', 'POST $endpoint');
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Process payment error: $e', isError: true);
      return {'success': false, 'error': 'Failed to process payment: $e'};
    }
  }

  static Future<Map<String, dynamic>> updatePaymentStatus(
    String paymentId,
    Map<String, dynamic> updateData,
  ) async {
    final endpoint = '/payments/$paymentId/status';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(updateData);
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update payment status error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update payment status: $e'};
    }
  }

  // ==================== USER MANAGEMENT ====================
  static Future<Map<String, dynamic>> getUsers({
    int page = 1,
    int limit = 20,
    String? role,
    String? status,
    String sortBy = 'employeeId',
    String sortOrder = 'asc',
  }) async {
    const endpoint = '/users';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'sort_by': sortBy,
        'sort_order': sortOrder,
      };
      
      if (role != null && role.isNotEmpty) queryParams['role'] = role;
      if (status != null && status.isNotEmpty) queryParams['status'] = status;

      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get users error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to load users: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit)
      };
    }
  }

  static Future<Map<String, dynamic>> createUser(Map<String, dynamic> userData) async {
    const endpoint = '/users';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(userData);
      
      _debugPrint('🌐', 'POST $endpoint');
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Create user error: $e', isError: true);
      return {'success': false, 'error': 'Failed to create user: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateUser(
    String userId,
    Map<String, dynamic> updateData,
  ) async {
    final endpoint = '/users/$userId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(updateData);
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update user error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update user: $e'};
    }
  }

  static Future<Map<String, dynamic>> deleteUser(String userId) async {
    final endpoint = '/users/$userId';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'DELETE $endpoint');
      final response = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Delete user error: $e', isError: true);
      return {'success': false, 'error': 'Failed to delete user: $e'};
    }
  }

  // ==================== SETTINGS MANAGEMENT ====================
  static Future<Map<String, dynamic>> getSettings() async {
    const endpoint = '/settings';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get settings error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load settings: $e'};
    }
  }

  // ==================== ITEM MASTER MANAGEMENT ====================
  static Future<Map<String, dynamic>> getItems({
    int page = 1,
    int limit = 20,
    String? search,
  }) async {
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (search != null) queryParams['search'] = search;

      final uri = Uri.parse('$baseUrl$itemMasterApiPrefix/').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      final response = await http.get(uri, headers: headers);
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      return {'success': false, 'error': 'Failed to load items: $e'};
    }
  }

  static Future<Map<String, dynamic>> createItem(String name, String description) async {
    try {
      final uri = Uri.parse('$baseUrl$itemMasterApiPrefix/');
      final headers = await _getHeaders();
      final body = json.encode({'name': name, 'description': description});
      final response = await http.post(uri, headers: headers, body: body);
      return _handleResponse(response);
    } catch (e) {
      return {'success': false, 'error': 'Failed to create item: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateSettings(Map<String, dynamic> settings) async {
    const endpoint = '/settings';
    
    try {
      final uri = Uri.parse('$baseUrl$adminApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(settings);
      
      _debugPrint('🌐', 'PUT $endpoint');
      final response = await http.put(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update settings error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update settings: $e'};
    }
  }

  // ==================== CREATE COLLECTION (For Admin) ====================
  // Replace your existing createCollection with this
  static Future<Map<String, dynamic>> createCollection(
  Map<String, dynamic> data, {
  List<File>? images,
  List<String>? imageTypes,
  File? paymentProof, // Add this parameter
}) async {
  const endpoint = '/collections';
  try {
    final uri = Uri.parse('$baseUrl$collectionApiPrefix$endpoint');
    final request = http.MultipartRequest('POST', uri);
    
    final headers = await _getHeaders();
    request.headers.addAll(headers);

    // Add all text fields
    data.forEach((key, value) {
      if (value != null) request.fields[key] = value.toString();
    });

    // Add images if any (for collection images)
    if (images != null && imageTypes != null && images.isNotEmpty) {
      for (int i = 0; i < images.length; i++) {
        final file = await http.MultipartFile.fromPath(
          'images', 
          images[i].path,
          contentType: MediaType('image', 'jpeg'),
        );
        request.files.add(file);
      }
      // Send image_types as list (comma-separated)
      if (imageTypes.isNotEmpty) {
        request.fields['image_types'] = imageTypes.join(',');
      }
    }

    // Add payment proof file if provided (SINGLE FILE, not array)
    if (paymentProof != null) {
      final proofFile = await http.MultipartFile.fromPath(
        'payment_proof', // MUST match backend parameter name
        paymentProof.path,
        contentType: MediaType('image', 'jpeg'),
      );
      request.files.add(proofFile);
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    return _handleResponse(response);
  } catch (e) {
    return {'success': false, 'error': 'Collection error: $e'};
  }
}


  // ==================== COMMON ENDPOINTS (Admin can also use) ====================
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

      final uri = Uri.parse('$baseUrl$commonApiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get notifications error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load notifications: $e'};
    }
  }

  static Future<Map<String, dynamic>> markNotificationRead(String notificationId) async {
    final endpoint = '/notifications/$notificationId/read';
    
    try {
      final uri = Uri.parse('$baseUrl$commonApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Mark notification read error: $e', isError: true);
      return {'success': false, 'error': 'Failed to mark notification as read: $e'};
    }
  }

  static Future<Map<String, dynamic>> getUsersByRole(String role) async {
    const endpoint = '/users/by-role';
    
    try {
      final uri = Uri.parse('$baseUrl$commonApiPrefix$endpoint').replace(queryParameters: {'role': role});
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get users by role error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load users: $e'};
    }
  }



  // Replace your existing changePassword with this
  static Future<Map<String, dynamic>> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    const endpoint = '/change-password';
    
    try {
      final uri = Uri.parse('$baseUrl$authApiPrefix$endpoint');
      
      // FIX: Backend uses Form(...) not JSON. 
      // In Dart http, sending a Map to 'body' without json.encode sends it as form-urlencoded.
      final headers = await _getHeaders();
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      
      final body = {
        'current_password': currentPassword,
        'new_password': newPassword,
      };
      
      _debugPrint('🌐', 'POST $endpoint (Form-Data)');
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Change password error: $e', isError: true);
      return {'success': false, 'error': 'Failed to change password: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> profileData) async {
    const endpoint = '/profile';
    
    try {
      final uri = Uri.parse('$baseUrl$authApiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(profileData);
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update profile error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update profile: $e'};
    }
  }

  static Future<Map<String, dynamic>> getCurrentUser() async {
    const endpoint = '/me';
    
    try {
      final uri = Uri.parse('$baseUrl$authApiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get current user error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load user profile: $e'};
    }
  }

  // ==================== HELPER METHODS ====================
  static Map<String, dynamic> _handleResponse(http.Response response) {
    _debugPrint('📡', 'Response: ${response.statusCode}');
    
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
        // For 422 errors, show detailed validation errors
        if (response.statusCode == 422 && data is Map) {
          String errorMessage = 'Validation Error: ';
          if (data.containsKey('detail')) {
            if (data['detail'] is String) {
              errorMessage += data['detail'];
            } else if (data['detail'] is List) {
              errorMessage += data['detail'].join(', ');
            } else if (data['detail'] is Map) {
              errorMessage += data['detail'].entries
                  .map((e) => '${e.key}: ${e.value}')
                  .join(', ');
            }
          } else {
            errorMessage += data['message'] ?? 'Unprocessable Entity';
          }
          
          return {
            'success': false,
            'error': errorMessage,
            'statusCode': response.statusCode,
          };
        }
        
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

  static Map<String, dynamic> _handlePaginatedResponse(http.Response response, int page, int limit) {
    _debugPrint('📡', 'Response: ${response.statusCode}');
    
    try {
      final data = json.decode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Check if it's a paginated response structure
        if (data.containsKey('data') && data.containsKey('pagination')) {
          return {
            'success': true,
            'data': data['data'] ?? [],
            'pagination': _safeParsePagination(data['pagination'] ?? {}, page, limit),
            'message': 'Data fetched successfully',
            'statusCode': response.statusCode,
          };
        } else if (data.containsKey('data')) {
          // For routes that return PaginatedResponse<T>
          return {
            'success': true,
            'data': data['data'] ?? [],
            'pagination': _safeParsePagination({}, page, limit),
            'message': 'Data fetched successfully',
            'statusCode': response.statusCode,
          };
        } else {
          // For routes that return Dict with data inside
          return {
            'success': true,
            'data': data,
            'pagination': _createDefaultPagination(page, limit),
            'message': 'Data fetched successfully',
            'statusCode': response.statusCode,
          };
        }
      } else {
        return {
          'success': false,
          'error': data['detail'] ?? data['message'] ?? 'HTTP ${response.statusCode}',
          'data': [],
          'pagination': _createDefaultPagination(page, limit),
          'statusCode': response.statusCode,
        };
      }
    } catch (e) {
      _debugPrint('❌', 'JSON parse error: $e', isError: true);
      return {
        'success': false,
        'error': 'Invalid response format: ${response.body}',
        'data': [],
        'pagination': _createDefaultPagination(page, limit),
        'statusCode': response.statusCode,
      };
    }
  }

  static Map<String, dynamic> _createDefaultPagination(int page, int limit) {
    return {
      'currentPage': page,
      'totalPages': 1,
      'totalRecords': 0,
      'limit': limit,
      'hasNext': false,
      'hasPrevious': false,
    };
  }

  static Map<String, dynamic> _safeParsePagination(Map<String, dynamic> paginationData, int page, int limit) {
    try {
      return {
        'currentPage': _safeParseInt(paginationData['currentPage'], page),
        'totalPages': _safeParseInt(paginationData['totalPages'], 1),
        'totalRecords': _safeParseInt(paginationData['totalRecords'], 0),
        'limit': _safeParseInt(paginationData['limit'], limit),
        'hasNext': paginationData['hasNext'] == true || paginationData['hasNext'] == 'true',
        'hasPrevious': paginationData['hasPrevious'] == true || paginationData['hasPrevious'] == 'true',
      };
    } catch (e) {
      return _createDefaultPagination(page, limit);
    }
  }

  static int _safeParseInt(dynamic value, int defaultValue) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      try {
        return int.tryParse(value) ?? defaultValue;
      } catch (e) {
        return defaultValue;
      }
    }
    return defaultValue;
  }

  // ==================== UTILITY METHODS ====================
  static Future<Map<String, dynamic>> testConnection() async {
    return await getDashboardStats();
  }

  static Future<List<Map<String, dynamic>>> getAllCollectors() async {
    try {
      final result = await getUsers(role: 'collection_team', status: 'active');
      
      if (result['success'] == true) {
        final List<dynamic> users = result['data'];
        return users.map((user) {
          return {
            'userId': user['userId'],
            'employeeId': user['employeeId'],
            'name': user['name'],
            'email': user['email'],
            'phone': user['phone'],
            'role': user['role'],
            'status': user['status'],
            'metadata': user['metadata'] ?? {},
          };
        }).toList();
      }
      return [];
    } catch (e) {
      _debugPrint('💥', 'Get collectors error: $e', isError: true);
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getAllActiveFBOs() async {
    try {
      final result = await getFBOs(status: 'active', limit: 1000);
      
      if (result['success'] == true) {
        final List<dynamic> fbos = result['data'];
        return fbos.map((fbo) {
          return {
            'fboId': fbo['fboId'],
            'businessName': fbo['businessName'],
            'ownerName': fbo['ownerName'],
            'phone': fbo['phone'],
            'address': fbo['address'],
            'status': fbo['status'],
            'assignedCollectors': fbo['assignedCollectors'] ?? [],
          };
        }).toList();
      }
      return [];
    } catch (e) {
      _debugPrint('💥', 'Get FBOs error: $e', isError: true);
      return [];
    }
  }
}

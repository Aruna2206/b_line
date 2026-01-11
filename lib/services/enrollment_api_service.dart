import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class EnrollmentApiService {
  // ==================== CONFIGURATION ====================
  static const String baseUrl = ApiConfig.baseUrl;
  static const String apiPrefix = '/api/enrollment';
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
    String? startDate,
    String? endDate,
  }) async {
    const endpoint = '/dashboard/stats';
    
    try {
      final Map<String, String> queryParams = {};
      if (startDate != null) queryParams['start_date'] = startDate;
      if (endDate != null) queryParams['end_date'] = endDate;

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint (Enrollment Dashboard)');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Enrollment dashboard error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load enrollment dashboard: $e'};
    }
  }

  // ==================== FBO MANAGEMENT (ENROLLMENT) ====================
  static Future<Map<String, dynamic>> createFBO(Map<String, dynamic> fboData) async {
    const endpoint = '/fbos';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(fboData);
      
      _debugPrint('🌐', 'POST $endpoint (Create FBO via Enrollment)');
      _debugPrint('📤', 'Request body: ${json.encode(fboData)}');
      
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Create FBO (Enrollment) error: $e', isError: true);
      return {'success': false, 'error': 'Failed to create FBO: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateFBO(String fboId, Map<String, dynamic> updateData) async {
    final endpoint = '/fbos/$fboId';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      final body = json.encode(updateData);
      
      _debugPrint('🌐', 'PUT $endpoint (Update FBO via Enrollment)');
      _debugPrint('📤', 'Request body: ${json.encode(updateData)}');
      
      final response = await http.put(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update FBO (Enrollment) error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update FBO: $e'};
    }
  }

  // ==================== FBO DOCUMENTS UPLOAD ====================
  static Future<Map<String, dynamic>> uploadFBODocuments(
    String fboId,
    List<File> files,
    List<String> documentTypes,
  ) async {
    final endpoint = '/fbos/$fboId/documents';
    
    try {
      if (files.length != documentTypes.length) {
        return {'success': false, 'error': 'Number of files and document types must match'};
      }
      
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      
      // Create multipart request
      final request = http.MultipartRequest('POST', uri);
      
      // Add authorization token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      // Add document types as form fields - Backend expects separate fields
      for (int i = 0; i < documentTypes.length; i++) {
        request.fields['document_types'] = documentTypes[i];
      }
      
      // Add files - Backend expects 'files' field for multiple files
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        if (await file.exists()) {
          final fileStream = http.ByteStream(file.openRead());
          final length = await file.length();
          
          // Determine content type
          final extension = file.path.split('.').last.toLowerCase();
          MediaType contentType;
          
          if (extension == 'pdf') {
            contentType = MediaType('application', 'pdf');
          } else if (extension == 'jpg' || extension == 'jpeg') {
            contentType = MediaType('image', 'jpeg');
          } else if (extension == 'png') {
            contentType = MediaType('image', 'png');
          } else {
            contentType = MediaType('application', 'octet-stream');
          }
          
          final multipartFile = http.MultipartFile(
            'files', // Backend expects this field name for multiple files
            fileStream,
            length,
            filename: '${fboId}_${documentTypes[i]}_${DateTime.now().millisecondsSinceEpoch}.$extension',
            contentType: contentType,
          );
          
          request.files.add(multipartFile);
        }
      }
      
      _debugPrint('🌐', 'POST $endpoint (Upload FBO Documents)');
      _debugPrint('📤', 'Uploading ${files.length} documents for FBO: $fboId');
      
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Upload documents error: $e', isError: true);
      return {'success': false, 'error': 'Failed to upload documents: $e'};
    }
  }

  // ==================== GET ENROLLMENTS ====================
  static Future<Map<String, dynamic>> getMyEnrollments({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    const endpoint = '/list';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint (My Enrollments)');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get enrollments error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to load enrollments: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit)
      };
    }
  }

  // ==================== GET FBO DETAILS (ENROLLMENT) ====================
  static Future<Map<String, dynamic>> getFBODetails(String fboId) async {
    try {
      // Enrollment endpoint might not have this, use admin endpoint
      final adminEndpoint = '/api/admin/fbos/$fboId';
      final adminUri = Uri.parse('$baseUrl$adminEndpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $adminEndpoint (FBO Details via Admin)');
      final response = await http.get(adminUri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get FBO details error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load FBO details: $e'};
    }
  }

  // ==================== GET ALL FBOs (ENROLLMENT) ====================
  static Future<Map<String, dynamic>> getAllFBOs({
    int page = 1,
    int limit = 20,
    String? status,
    String? search,
    String? city,
    String sortBy = 'enrollmentDetails.enrolledAt',
    String sortOrder = 'desc',
  }) async {
    try {
      // Use admin endpoint for comprehensive FBO list
      final adminEndpoint = '/api/admin/fbos';
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'sort_by': sortBy,
        'sort_order': sortOrder,
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (city != null && city.isNotEmpty) queryParams['city'] = city;

      final adminUri = Uri.parse('$baseUrl$adminEndpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $adminEndpoint (All FBOs via Admin)');
      final response = await http.get(adminUri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get all FBOs error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to load FBOs: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit)
      };
    }
  }

  // ==================== UPDATE FBO STATUS ====================
  static Future<Map<String, dynamic>> updateFBOStatus(String fboId, String status) async {
    try {
      // Enrollment team uses admin endpoint for status updates
      final adminEndpoint = '/api/admin/fbos/$fboId/status';
      final adminUri = Uri.parse('$baseUrl$adminEndpoint');
      final headers = await _getHeaders();
      final body = json.encode({'status': status});
      
      _debugPrint('🌐', 'PATCH $adminEndpoint (Update FBO Status)');
      final response = await http.patch(adminUri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update FBO status error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update FBO status: $e'};
    }
  }

  // ==================== FBO DELETE ====================
  static Future<Map<String, dynamic>> deleteFBO(String fboId) async {
    try {
      // Enrollment team uses admin endpoint for delete
      final adminEndpoint = '/api/admin/fbos/$fboId';
      final adminUri = Uri.parse('$baseUrl$adminEndpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'DELETE $adminEndpoint (Delete FBO)');
      final response = await http.delete(adminUri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Delete FBO error: $e', isError: true);
      return {'success': false, 'error': 'Failed to delete FBO: $e'};
    }
  }

  // ==================== FBO SEARCH ====================
  static Future<Map<String, dynamic>> searchFBOs({
    String? search,
    String? city,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      // Use admin endpoint for search
      final adminEndpoint = '/api/admin/fbos';
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
        'sort_by': 'enrollmentDetails.enrolledAt',
        'sort_order': 'desc',
      };
      
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (city != null && city.isNotEmpty) queryParams['city'] = city;
      if (status != null && status.isNotEmpty) queryParams['status'] = status;

      final adminUri = Uri.parse('$baseUrl$adminEndpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $adminEndpoint (Search FBOs)');
      final response = await http.get(adminUri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Search FBOs error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to search FBOs: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit)
      };
    }
  }

  // ==================== GET FBO DOCUMENTS ====================
  static Future<Map<String, dynamic>> getFBODocuments(String fboId) async {
    try {
      // Get FBO details to extract documents
      final fboDetails = await getFBODetails(fboId);
      
      if (fboDetails['success'] == true && fboDetails['data'] != null) {
        final data = fboDetails['data'] as Map<String, dynamic>;
        final documents = data['documents'] ?? [];
        return {
          'success': true,
          'data': documents,
          'message': 'Documents fetched successfully',
        };
      }
      
      return {
        'success': false,
        'error': 'Failed to fetch FBO documents',
        'data': [],
      };
    } catch (e) {
      _debugPrint('💥', 'Get FBO documents error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load FBO documents: $e', 'data': []};
    }
  }

  // ==================== HELPER METHODS ====================
  static Map<String, dynamic> _handleResponse(http.Response response) {
    _debugPrint('📡', 'Response: ${response.statusCode} (Enrollment API)');
    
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
        // Handle validation errors (422)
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
    _debugPrint('📡', 'Response: ${response.statusCode} (Enrollment API)');
    
    try {
      final data = json.decode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (data.containsKey('data') && data.containsKey('pagination')) {
          return {
            'success': true,
            'data': data['data'] ?? [],
            'pagination': _safeParsePagination(data['pagination'] ?? {}, page, limit),
            'message': 'Data fetched successfully',
            'statusCode': response.statusCode,
          };
        } else if (data.containsKey('data')) {
          // For PaginatedResponse<T> format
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

  // ==================== FBO VALIDATION ====================
  static Future<bool> validateFBOName(String businessName) async {
    try {
      // Note: This endpoint doesn't exist in the backend you provided
      // Backend validates during FBO creation
      return true;
    } catch (e) {
      _debugPrint('💥', 'Validate FBO name error: $e', isError: true);
      return false;
    }
  }

  // ==================== CONNECTION TEST ====================
  static Future<Map<String, dynamic>> testConnection() async {
    return await getDashboardStats();
  }

  // ==================== UTILITY METHODS ====================
  static Future<List<Map<String, dynamic>>> getRecentEnrollments() async {
    try {
      final result = await getMyEnrollments(limit: 5);
      
      if (result['success'] == true) {
        final List<dynamic> enrollments = result['data'];
        // Replace the mapping inside getRecentEnrollments with this:
  return enrollments.map((fbo) {
    // Map backend contactPerson.name to the field the UI expects
    final contact = fbo['contactPerson'] as Map<String, dynamic>?;
    
    return {
      'fboId': fbo['fboId'],
      'businessName': fbo['businessName'],
      'ownerName': contact?['name'] ?? 'N/A', // Fix: Access nested contact name
      'phone': contact?['phone'] ?? fbo['phone'] ?? 'N/A',
      'status': fbo['status'],
      'enrolledAt': fbo['enrollmentDetails']?['enrolledAt'] ?? fbo['createdAt'],
      'enrolledBy': fbo['enrollmentDetails']?['enrolledByName'] ?? 'Unknown',
    };
  }).toList();


      }
      return [];
    } catch (e) {
      _debugPrint('💥', 'Get recent enrollments error: $e', isError: true);
      return [];
    }
  }

  static Future<Map<String, dynamic>> getEnrollmentStats() async {
    try {
      final result = await getDashboardStats();
      
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>;
        return {
          'totalEnrolled': data['totalEnrolled'] ?? 0,
          'activeClients': data['activeClients'] ?? 0,
          'pendingApprovals': data['pendingApprovals'] ?? 0,
          'achieved': data['achieved'] ?? 0,
          'monthlyTarget': data['monthlyTarget'] ?? 0,
        };
      }
      return {
        'totalEnrolled': 0,
        'activeClients': 0,
        'pendingApprovals': 0,
        'achieved': 0,
        'monthlyTarget': 0,
      };
    } catch (e) {
      _debugPrint('💥', 'Get enrollment stats error: $e', isError: true);
      return {
        'totalEnrolled': 0,
        'activeClients': 0,
        'pendingApprovals': 0,
        'achieved': 0,
        'monthlyTarget': 0,
      };
    }
  }
}






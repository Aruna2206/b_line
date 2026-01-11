import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class CollectionApiService {
  // ==================== CONFIGURATION ====================
  static const String baseUrl = ApiConfig.baseUrl;
  static const String apiPrefix = '/api/collection';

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
  static Future<Map<String, dynamic>> getDashboardStats() async {
    const endpoint = '/dashboard/stats';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Dashboard stats error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load dashboard: $e'};
    }
  }

  // ==================== PRICING SETTINGS ====================
  static Future<Map<String, dynamic>> getPricingSettings() async {
    const endpoint = '/pricing-settings';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Pricing settings error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load pricing settings: $e'};
    }
  }

  // ==================== ASSIGNED FBOS ====================
  static Future<Map<String, dynamic>> getAssignedFBOs({
    String? status,
    String? search,
    String? startDate,
    String? endDate,
  }) async {
    const endpoint = '/assigned-fbos';
    
    try {
      final Map<String, String> queryParams = {};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get assigned FBOs error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load assigned FBOs: $e'};
    }
  }

  // ==================== TRIP MANAGEMENT ====================
  // Replace your existing startTrip with this
  static Future<Map<String, dynamic>> startTrip({
    required String vehicleNumber,
    required double startOdometer,
    required List<Map<String, dynamic>> plannedFBOs, // Changed from List<String> to List<Map>
  }) async {
    const endpoint = '/trips/start';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      // plannedFBOs must now contain: fboId, fboName, address, estimatedQuantity, sequence
      final body = json.encode({
        'vehicleNumber': vehicleNumber,
        'startOdometer': startOdometer,
        'plannedFBOs': plannedFBOs,
      });
      
      _debugPrint('🌐', 'POST $endpoint');
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Start trip error: $e', isError: true);
      return {'success': false, 'error': 'Failed to start trip: $e'};
    }
  }
  // static Future<Map<String, dynamic>> startTrip({
  //   required String vehicleNumber,
  //   required double startOdometer,
  //   required List<String> plannedFBOs,
  //   String? notes,
  // }) async {
  //   const endpoint = '/trips/start';
    
  //   try {
  //     final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
  //     final headers = await _getHeaders();
      
  //     final body = json.encode({
  //       'vehicleNumber': vehicleNumber,
  //       'startOdometer': startOdometer,
  //       'plannedFBOs': plannedFBOs,
  //       'notes': notes,
  //     });
      
  //     _debugPrint('🌐', 'POST $endpoint');
  //     final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
  //     return _handleResponse(response);
  //   } catch (e) {
  //     _debugPrint('💥', 'Start trip error: $e', isError: true);
  //     return {'success': false, 'error': 'Failed to start trip: $e'};
  //   }
  // }

  static Future<Map<String, dynamic>> getActiveTrip() async {
    const endpoint = '/trips/active';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get active trip error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load active trip: $e'};
    }
  }

  static Future<Map<String, dynamic>> getTripDetails(String tripId) async {
    final endpoint = '/trips/$tripId';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get trip details error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load trip details: $e'};
    }
  }

  static Future<Map<String, dynamic>> endTrip({
    required String tripId,
    required double endOdometer,
    String? notes,
  }) async {
    final endpoint = '/trips/$tripId/end';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      final body = json.encode({
        'endOdometer': endOdometer,
        'notes': notes,
      });
      
      _debugPrint('🌐', 'PATCH $endpoint');
      final response = await http.patch(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'End trip error: $e', isError: true);
      return {'success': false, 'error': 'Failed to end trip: $e'};
    }
  }

  static Future<Map<String, dynamic>> getMyTrips({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    const endpoint = '/my-trips';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get my trips error: $e', isError: true);
      return {
        'success': false, 
        'error': 'Failed to load trips: $e',
        'data': [],
        'pagination': _createDefaultPagination(page, limit),
      };
    }
  }

  // ==================== COLLECTION MANAGEMENT ====================
  static Future<Map<String, dynamic>> addCollection({
    String? tripId,
    required String fboId,
    required double quantityCollected,
    required String qualityGrade,
    String? qualityNotes,
    String? containerType,
    int? containerCount,
    String? containerIds, // Comma-separated string
    double? latitude,
    double? longitude,
    List<File>? images,
    List<String>? imageTypes,
    double? amount,
    String? status,
    bool? isPayNow,
    String? paymentMethod,
    String? paymentReference,
    double? amountPaid,
    File? paymentProof,
  }) async {
    const endpoint = '/collections';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final request = http.MultipartRequest('POST', uri);
      
      // Add authorization token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      // Add form fields - Match backend parameter names exactly
      if (tripId != null && tripId.isNotEmpty) request.fields['trip_id'] = tripId;
      request.fields['fbo_id'] = fboId;
      request.fields['quantity_collected'] = quantityCollected.toString();
      request.fields['quality_grade'] = qualityGrade;
      
      if (qualityNotes != null && qualityNotes.isNotEmpty) request.fields['quality_notes'] = qualityNotes;
      if (containerType != null && containerType.isNotEmpty) request.fields['container_type'] = containerType;
      if (containerCount != null) request.fields['container_count'] = containerCount.toString();
      if (containerIds != null && containerIds.isNotEmpty) request.fields['container_ids'] = containerIds;
      if (latitude != null) request.fields['latitude'] = latitude.toString();
      if (longitude != null) request.fields['longitude'] = longitude.toString();
      if (amount != null) request.fields['amount'] = amount.toString();
      if (status != null && status.isNotEmpty) request.fields['status'] = status;
      if (isPayNow != null) request.fields['is_pay_now'] = isPayNow.toString();
      if (paymentMethod != null && paymentMethod.isNotEmpty) request.fields['payment_method'] = paymentMethod;
      if (paymentReference != null && paymentReference.isNotEmpty) request.fields['payment_reference'] = paymentReference;
      if (amountPaid != null) request.fields['amount_paid'] = amountPaid.toString();
      
      // Add images (multiple)
      if (images != null && images.isNotEmpty) {
        for (int i = 0; i < images.length; i++) {
          final image = images[i];
          if (await image.exists()) {
            final imageStream = http.ByteStream(image.openRead());
            final length = await image.length();
            
            final multipartFile = http.MultipartFile(
              'images', // Backend expects this field name for multiple images
              imageStream,
              length,
              filename: image.path.split('/').last,
              contentType: MediaType('image', 'jpeg'),
            );
            request.files.add(multipartFile);
          }
        }
      }
      
      // Add image_types as separate form field if provided
      // if (imageTypes != null && imageTypes.isNotEmpty) {
      //   request.fields['image_types'] = json.encode(imageTypes);
      // }
      if (imageTypes != null && imageTypes.isNotEmpty) {
        for (var type in imageTypes) {
          request.files.add(http.MultipartFile.fromString('image_types', type));
        }
      }
      
      // Add payment proof
      if (paymentProof != null && await paymentProof.exists()) {
        final proofStream = http.ByteStream(paymentProof.openRead());
        final proofLength = await paymentProof.length();
        
        final proofFile = http.MultipartFile(
          'payment_proof',
          proofStream,
          proofLength,
          filename: paymentProof.path.split('/').last,
          contentType: MediaType('image', 'jpeg'),
        );
        request.files.add(proofFile);
      }
      
      _debugPrint('🌐', 'POST $endpoint with ${images?.length ?? 0} images');
      
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Add collection error: $e', isError: true);
      return {'success': false, 'error': 'Failed to add collection: $e'};
    }
  }

  static Future<Map<String, dynamic>> updateCollectionPayment({
    required String collectionId,
    required String paymentMethod,
    required double amountPaid,
    String? paymentReference,
    File? paymentProof,
  }) async {
    final endpoint = '/collections/$collectionId/payment';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final request = http.MultipartRequest('PATCH', uri);
      
      // Add authorization token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      // Add form fields - Match backend parameter names
      request.fields['payment_method'] = paymentMethod;
      request.fields['amount_paid'] = amountPaid.toString();
      if (paymentReference != null && paymentReference.isNotEmpty) {
        request.fields['payment_reference'] = paymentReference;
      }
      
      // Add payment proof
      if (paymentProof != null && await paymentProof.exists()) {
        final proofStream = http.ByteStream(paymentProof.openRead());
        final proofLength = await paymentProof.length();
        
        final proofFile = http.MultipartFile(
          'payment_proof',
          proofStream,
          proofLength,
          filename: paymentProof.path.split('/').last,
          contentType: MediaType('image', 'jpeg'),
        );
        request.files.add(proofFile);
      }
      
      _debugPrint('🌐', 'PATCH $endpoint');
      
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update collection payment error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update payment: $e'};
    }
  }

  static Future<Map<String, dynamic>> getMyCollections({
    int page = 1,
    int limit = 20,
    String? status,
    String? startDate,
    String? endDate,
    String? fboId,
  }) async {
    const endpoint = '/my-collections';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };
      
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (startDate != null && startDate.isNotEmpty) queryParams['start_date'] = startDate;
      if (endDate != null && endDate.isNotEmpty) queryParams['end_date'] = endDate;
      if (fboId != null && fboId.isNotEmpty) queryParams['fbo_id'] = fboId;

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get my collections error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load collections: $e'};
    }
  }

  // ==================== BILL MANAGEMENT ====================
  // Replace your existing createBill with this
  static Future<Map<String, dynamic>> createBill({
    required String billNumber,
    required String fboId,
    required String fboName,
    required String dateFrom, // YYYY-MM-DD
    required String dateTo,   // YYYY-MM-DD
    required List<Map<String, dynamic>> collections, // Must match BillCollection model
    required double totalVolume,
    required double totalAmount,
    required double totalPaid,
    required double totalBalance,
    String? fboAddress,
  }) async {
    const endpoint = '/bills';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      final body = json.encode({
        'billNumber': billNumber,
        'billDate': DateTime.now().toIso8601String(),
        'fboId': fboId,
        'fboName': fboName,
        'fboAddress': fboAddress,
        'dateFrom': dateFrom,
        'dateTo': dateTo,
        'collections': collections,
        'totalVolume': totalVolume,
        'totalAmount': totalAmount,
        'totalPaid': totalPaid,
        'totalBalance': totalBalance,
      });
      
      _debugPrint('🌐', 'POST $endpoint');
      final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Create bill error: $e', isError: true);
      return {'success': false, 'error': 'Failed to create bill: $e'};
    }
  }
  // static Future<Map<String, dynamic>> createBill({
  //   required String fboId,
  //   required String billNumber,
  //   required List<Map<String, dynamic>> items,
  //   required double totalAmount,
  //   String? notes,
  //   DateTime? dueDate,
  // }) async {
  //   const endpoint = '/bills';
    
  //   try {
  //     final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
  //     final headers = await _getHeaders();
      
  //     final body = json.encode({
  //       'fboId': fboId,
  //       'billNumber': billNumber,
  //       'items': items,
  //       'totalAmount': totalAmount,
  //       'notes': notes,
  //       'dueDate': dueDate?.toIso8601String(),
  //     });
      
  //     _debugPrint('🌐', 'POST $endpoint');
  //     final response = await http.post(uri, headers: headers, body: body).timeout(const Duration(seconds: 30));
      
  //     return _handleResponse(response);
  //   } catch (e) {
  //     _debugPrint('💥', 'Create bill error: $e', isError: true);
  //     return {'success': false, 'error': 'Failed to create bill: $e'};
  //   }
  // }

  static Future<Map<String, dynamic>> getBills({
    int page = 1,
    int limit = 20,
    String? fboId,
  }) async {
    const endpoint = '/bills';
    
    try {
      final Map<String, String> queryParams = {
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (fboId != null && fboId.isNotEmpty) queryParams['fbo_id'] = fboId;

      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      // Use Paginated handler
      return _handlePaginatedResponse(response, page, limit);
    } catch (e) {
      _debugPrint('💥', 'Get bills error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load bills: $e'};
    }
  }

//   static Future<Map<String, dynamic>> getBills() async {
//   const endpoint = '/bills';
//   final url = '$baseUrl$apiPrefix$endpoint';
  
//   try {
//     final uri = Uri.parse(url);
//     final headers = await _getHeaders();
    
//     print("🌐 API REQUEST: GET $url");
//     print("headers: $headers");

//     final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
    
//     print("📥 API RESPONSE: ${response.statusCode}");
    
//     if (response.statusCode == 200) {
//       final decodedData = json.decode(response.body);
//       // Website expects the data directly or inside a 'data' key
//       return {
//         'success': true, 
//         'data': decodedData is Map && decodedData.containsKey('data') 
//             ? decodedData['data'] 
//             : decodedData
//       };
//     } else {
//       // THIS WILL TELL YOU WHY IT IS FAILING (e.g., 401 Unauthorized or 404)
//       print("❌ API ERROR BODY: ${response.body}");
//       return {
//         'success': false, 
//         'error': 'Server returned ${response.statusCode}'
//       };
//     }
//   } catch (e) {
//     print("💥 API EXCEPTION: $e");
//     return {'success': false, 'error': e.toString()};
//   }
// }

  // static Future<Map<String, dynamic>> getBills({
  //   int page = 1,
  //   int limit = 20,
  //   String? fboId,
  // }) async {
  //   const endpoint = '/bills';
    
  //   try {
  //     final Map<String, String> queryParams = {
  //       'page': page.toString(),
  //       'limit': limit.toString(),
  //     };
      
  //     if (fboId != null && fboId.isNotEmpty) queryParams['fbo_id'] = fboId;

  //     final uri = Uri.parse('$baseUrl$apiPrefix$endpoint').replace(queryParameters: queryParams);
  //     final headers = await _getHeaders();
      
  //     _debugPrint('🌐', 'GET $endpoint');
  //     final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
  //     return _handleResponse(response);
  //   } catch (e) {
  //     _debugPrint('💥', 'Get bills error: $e', isError: true);
  //     return {'success': false, 'error': 'Failed to load bills: $e'};
  //   }
  // }

  static Future<Map<String, dynamic>> updateBillPayment({
    required String billId,
    required String paymentMethod,
    required double amountPaid,
    String? paymentReference,
    File? paymentProof,
  }) async {
    final endpoint = '/bills/$billId/payment';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final request = http.MultipartRequest('PATCH', uri);
      
      // Add authorization token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      
      // Add form fields
      request.fields['payment_method'] = paymentMethod;
      request.fields['amount_paid'] = amountPaid.toString();
      if (paymentReference != null && paymentReference.isNotEmpty) {
        request.fields['payment_reference'] = paymentReference;
      }
      
      // Add payment proof
      if (paymentProof != null && await paymentProof.exists()) {
        final proofStream = http.ByteStream(paymentProof.openRead());
        final proofLength = await paymentProof.length();
        
        final proofFile = http.MultipartFile(
          'payment_proof',
          proofStream,
          proofLength,
          filename: paymentProof.path.split('/').last,
          contentType: MediaType('image', 'jpeg'),
        );
        request.files.add(proofFile);
      }
      
      _debugPrint('🌐', 'PATCH $endpoint');
      
      final streamedResponse = await request.send().timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamedResponse);
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Update bill payment error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update bill payment: $e'};
    }
  }

  // ==================== NOTIFICATIONS ====================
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
      
      _debugPrint('🌐', 'GET $endpoint');
      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
      
      return _handleResponse(response);
    } catch (e) {
      _debugPrint('💥', 'Get notifications error: $e', isError: true);
      return {'success': false, 'error': 'Failed to load notifications: $e'};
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
    _debugPrint('📡', 'Response: ${response.statusCode}');
    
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
            'pagination': _createDefaultPagination(page, limit),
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

  static Future<List<Map<String, dynamic>>> getAssignedFBOsList() async {
    try {
      final result = await getAssignedFBOs(status: 'active');
      
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        if (data != null && data.containsKey('fbos')) {
          final List<dynamic> fbos = data['fbos'];
          return fbos.map((fbo) {
            return {
              'fboId': fbo['fboId'],
              'businessName': fbo['businessName'],
              'ownerName': fbo['ownerName'],
              'phone': fbo['phone'],
              'address': fbo['address'],
              'status': fbo['status'],
            };
          }).toList();
        }
      }
      return [];
    } catch (e) {
      _debugPrint('💥', 'Get assigned FBOs list error: $e', isError: true);
      return [];
    }
  }

  static Future<Map<String, double>> getPriceSettings() async {
    try {
      final result = await getPricingSettings();
      
      if (result['success'] == true) {
        final data = result['data'] as Map<String, dynamic>?;
        if (data != null) {
          return {
            'gradeARate': double.tryParse(data['gradeARate']?.toString() ?? '0') ?? 0.0,
            'gradeBRate': double.tryParse(data['gradeBRate']?.toString() ?? '0') ?? 0.0,
            'gradeCRate': double.tryParse(data['gradeCRate']?.toString() ?? '0') ?? 0.0,
          };
        }
      }
      return {'gradeARate': 0.0, 'gradeBRate': 0.0, 'gradeCRate': 0.0};
    } catch (e) {
      _debugPrint('💥', 'Get price settings error: $e', isError: true);
      return {'gradeARate': 0.0, 'gradeBRate': 0.0, 'gradeCRate': 0.0};
    }
  }

  // Helper for creating multipart files with proper content type detection
  static Future<http.MultipartFile> createMultipartFile(
    String fieldName,
    File file, {
    String? contentType,
  }) async {
    final stream = http.ByteStream(file.openRead());
    final length = await file.length();
    
    // Detect content type from file extension
    String? detectedContentType;
    final extension = file.path.split('.').last.toLowerCase();
    
    if (contentType == null) {
      switch (extension) {
        case 'jpg':
        case 'jpeg':
          detectedContentType = 'image/jpeg';
          break;
        case 'png':
          detectedContentType = 'image/png';
          break;
        case 'pdf':
          detectedContentType = 'application/pdf';
          break;
        default:
          detectedContentType = 'application/octet-stream';
      }
    } else {
      detectedContentType = contentType;
    }
    
    final mediaType = MediaType.parse(detectedContentType!);
    
    return http.MultipartFile(
      fieldName,
      stream,
      length,
      filename: file.path.split('/').last,
      contentType: mediaType,
    );
  }
}

// lib/services/auth_api_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class AuthApiService {
  // ==================== CONFIGURATION ====================
  static const String baseUrl = ApiConfig.baseUrl;
  static const String apiPrefix = '/api/auth';
  static bool _debugEnabled = true;

  // ==================== DEBUG UTILITIES ====================
  static void _debugPrint(String emoji, String message, {bool isError = false}) {
    if (_debugEnabled) {
      final timestamp = DateTime.now().toIso8601String().split('T')[1].split('.')[0];
      final prefix = isError ? '❌' : emoji;
      print('[$timestamp] $prefix $message');
    }
  }

  static Future<Map<String, String>> _getHeaders({bool includeAuth = true}) async {
    try {
      final headers = <String, String>{
        'Accept': 'application/json',
      };
      
      if (includeAuth) {
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString('auth_token');
        if (token != null && token.isNotEmpty) {
          headers['Authorization'] = 'Bearer $token';
        }
      }
      
      return headers;
    } catch (e) {
      _debugPrint('❌', 'Error getting headers: $e', isError: true);
      return {'Accept': 'application/json'};
    }
  }

  // ==================== HELPER: FORM-ENCODE BODY ====================
  static Map<String, String> _toFormData(Map<String, dynamic> data) {
    final result = <String, String>{};
    data.forEach((key, value) {
      if (value != null) {
        result[key] = value.toString();
      }
    });
    return result;
  }

  // ==================== LOGIN ====================
  // Replace your existing login method with this fixed version
  static Future<Map<String,dynamic>> login({
    required String email,
    required String password,
    String? role,
  }) async {
    const endpoint = '/login';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      
      // FIX: Backend expects JSON body for the UserLogin model
      final bodyData = {
        'email': email,
        'password': password,
        if (role != null && role.isNotEmpty) 'role': role,
      };
      
      final headers = await _getHeaders(includeAuth: false);
      headers['Content-Type'] = 'application/json'; // Change this to application/json
      
      _debugPrint('🌐', 'POST $endpoint');
      
      final response = await http.post(
        uri,
        headers: headers,
        body: json.encode(bodyData), // Use json.encode instead of _toFormData
      ).timeout(const Duration(seconds: 30));
      
      final result = _handleResponse(response);
      
      if (result['success'] == true) {
        final data = result['data'] ?? {};
        final token = data['token'] ?? '';
        final refreshToken = data['refreshToken'] ?? '';
        final userData = data['user'] ?? {};
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);
        await prefs.setString('refresh_token', refreshToken);
        await prefs.setString('user_email', email);
        await prefs.setString('user_id', userData['userId']?.toString() ?? '');
        await prefs.setString('user_role', userData['role']?.toString() ?? '');
        await prefs.setString('user_name', userData['name']?.toString() ?? '');
        await prefs.setString('user_data', json.encode(userData));
        
        return {
          'success': true,
          'message': 'Login successful',
          'data': {
            'token': token,
            'refreshToken': refreshToken,
            'user': userData,
          },
        };
      }
      
      return result;
    } catch (e) {
      _debugPrint('💥', 'Login error: $e', isError: true);
      return {'success': false, 'error': 'Failed to login: ${e.toString()}'};
    }
  }
  // static Future<Map<String,dynamic>> login({
  //   required String email,
  //   required String password,
  //   String? role,
  // }) async {
  //   const endpoint = '/login';
    
  //   try {
  //     final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      
  //     // Prepare form data (matches Python's Form(...))
  //     final formData = {
  //       'email': email,
  //       'password': password,
  //       if (role != null && role.isNotEmpty) 'role': role,
  //     };
      
  //     final headers = await _getHeaders(includeAuth: false);
  //     headers['Content-Type'] = 'application/x-www-form-urlencoded';
      
  //     _debugPrint('🌐', 'POST $endpoint');
  //     _debugPrint('📤', 'Login data: email=$email, role=$role');
      
  //     final response = await http.post(
  //       uri,
  //       headers: headers,
  //       body: _toFormData(formData),
  //     ).timeout(const Duration(seconds: 30));
      
  //     _debugPrint('📥', 'Response status: ${response.statusCode}');
      
  //     final result = _handleResponse(response);
      
  //     if (result['success'] == true) {
  //       final data = result['data'] ?? {};
  //       final token = data['token'] ?? '';
  //       final refreshToken = data['refreshToken'] ?? '';
  //       final userData = data['user'] ?? {};
        
  //       // Save tokens and user data to shared preferences
  //       final prefs = await SharedPreferences.getInstance();
  //       await prefs.setString('auth_token', token);
  //       await prefs.setString('refresh_token', refreshToken);
  //       await prefs.setString('user_email', email);
  //       await prefs.setString('user_id', userData['userId']?.toString() ?? '');
  //       await prefs.setString('user_role', userData['role']?.toString() ?? '');
  //       await prefs.setString('user_name', userData['name']?.toString() ?? '');
        
  //       // Save full user data as JSON string
  //       await prefs.setString('user_data', json.encode(userData));
        
  //       _debugPrint('✅', 'Login successful, token saved');
        
  //       return {
  //         'success': true,
  //         'message': 'Login successful',
  //         'data': {
  //           'token': token,
  //           'refreshToken': refreshToken,
  //           'user': userData,
  //         },
  //       };
  //     }
      
  //     return result;
  //   } catch (e) {
  //     _debugPrint('💥', 'Login error: $e', isError: true);
  //     return {
  //       'success': false,
  //       'error': 'Failed to login: ${e.toString()}',
  //     };
  //   }
  // }

  // ==================== REFRESH TOKEN ====================
  static Future<Map<String, dynamic>> refreshToken() async {
    const endpoint = '/refresh';
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      
      if (refreshToken == null || refreshToken.isEmpty) {
        return {'success': false, 'error': 'No refresh token available'};
      }
      
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      
      // Python expects 'refresh_token_str' as form field name
      final formData = {'refresh_token_str': refreshToken};
      
      _debugPrint('🌐', 'POST $endpoint');
      _debugPrint('📤', 'Refresh token: ${refreshToken.substring(0, 10)}...');
      
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: _toFormData(formData),
      ).timeout(const Duration(seconds: 30));
      
      final result = _handleResponse(response);
      
      if (result['success'] == true) {
        final data = result['data'] ?? {};
        final newToken = data['token'] ?? '';
        
        // Save new token
        await prefs.setString('auth_token', newToken);
        _debugPrint('✅', 'Token refreshed successfully');
        
        return {
          'success': true,
          'message': 'Token refreshed',
          'data': data,
        };
      }
      
      return result;
    } catch (e) {
      _debugPrint('💥', 'Refresh token error: $e', isError: true);
      return {'success': false, 'error': 'Failed to refresh token: ${e.toString()}'};
    }
  }

  // ==================== LOGOUT ====================
  static Future<Map<String, dynamic>> logout() async {
    const endpoint = '/logout';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      
      _debugPrint('🌐', 'POST $endpoint');
      
      final response = await http.post(uri, headers: headers)
        .timeout(const Duration(seconds: 30));
      
      // Always clear local storage
      await _clearLocalStorage();
      
      final result = _handleResponse(response);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          'success': true,
          'message': 'Logged out successfully',
        };
      }
      
      return result;
    } catch (e) {
      _debugPrint('💥', 'Logout error: $e', isError: true);
      // Still clear local storage even on error
      await _clearLocalStorage();
      return {
        'success': true,
        'message': 'Logged out locally',
        'error': 'Server error but logged out locally: ${e.toString()}',
      };
    }
  }

  // ==================== CHANGE PASSWORD ====================
  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    const endpoint = '/change-password';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      
      // Python expects these exact field names
      final formData = {
        'current_password': currentPassword,
        'new_password': newPassword,
      };
      
      _debugPrint('🌐', 'POST $endpoint');
      _debugPrint('📤', 'Changing password...');
      
      final response = await http.post(
        uri,
        headers: headers,
        body: _toFormData(formData),
      ).timeout(const Duration(seconds: 30));
      
      final result = _handleResponse(response);
      
      if (result['success'] == true) {
        _debugPrint('✅', 'Password changed successfully');
      }
      
      return result;
    } catch (e) {
      _debugPrint('💥', 'Change password error: $e', isError: true);
      return {'success': false, 'error': 'Failed to change password: ${e.toString()}'};
    }
  }

  // ==================== GET CURRENT USER PROFILE ====================
  static Future<Map<String, dynamic>> getCurrentUserProfile() async {
    const endpoint = '/me';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      
      _debugPrint('🌐', 'GET $endpoint');
      
      final response = await http.get(uri, headers: headers)
        .timeout(const Duration(seconds: 30));
      
      final result = _handleResponse(response);
      
      if (result['success'] == true) {
        final data = result['data'] ?? {};
        final userData = data['user'] ?? {};
        
        // Update local storage with latest user data
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', json.encode(userData));
        await prefs.setString('user_name', userData['name']?.toString() ?? '');
        await prefs.setString('user_email', userData['email']?.toString() ?? '');
        await prefs.setString('user_role', userData['role']?.toString() ?? '');
        
        _debugPrint('✅', 'User profile fetched and saved locally');
        
        return {
          'success': true,
          'message': 'Profile fetched successfully',
          'data': {'user': userData},
        };
      }
      
      return result;
    } catch (e) {
      _debugPrint('💥', 'Get profile error: $e', isError: true);
      return {'success': false, 'error': 'Failed to get user profile: ${e.toString()}'};
    }
  }

  // ==================== UPDATE USER PROFILE ====================
  static Future<Map<String, dynamic>> updateUserProfile({
    required Map<String, dynamic> updateData,
  }) async {
    const endpoint = '/profile';
    
    try {
      final uri = Uri.parse('$baseUrl$apiPrefix$endpoint');
      final headers = await _getHeaders();
      headers['Content-Type'] = 'application/json';
      
      final body = json.encode(updateData);
      
      _debugPrint('🌐', 'PATCH $endpoint');
      _debugPrint('📤', 'Update data: $updateData');
      
      final response = await http.patch(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 30));
      
      final result = _handleResponse(response);
      
      if (result['success'] == true) {
        final data = result['data'] ?? {};
        final userData = data['user'] ?? {};
        
        // Update local storage with updated user data
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', json.encode(userData));
        await prefs.setString('user_name', userData['name']?.toString() ?? '');
        await prefs.setString('user_email', userData['email']?.toString() ?? '');
        
        _debugPrint('✅', 'Profile updated and saved locally');
        
        return {
          'success': true,
          'message': 'Profile updated successfully',
          'data': {'user': userData},
        };
      }
      
      return result;
    } catch (e) {
      _debugPrint('💥', 'Update profile error: $e', isError: true);
      return {'success': false, 'error': 'Failed to update profile: ${e.toString()}'};
    }
  }

  // ==================== CHECK AUTH STATUS ====================
  static Future<Map<String, dynamic>> checkAuthStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');
      final userDataStr = prefs.getString('user_data');
      
      if (token == null || token.isEmpty) {
        return {
          'success': false, 
          'isAuthenticated': false, 
          'message': 'No token found'
        };
      }
      
      Map<String, dynamic> userData = {};
      if (userDataStr != null) {
        try {
          userData = json.decode(userDataStr);
        } catch (e) {
          _debugPrint('⚠️', 'Error parsing user data: $e');
        }
      }
      
      // Validate token with server by calling /me endpoint
      try {
        final profileResult = await getCurrentUserProfile();
        if (profileResult['success'] == true) {
          return {
            'success': true,
            'isAuthenticated': true,
            'data': {
              'token': token,
              'user': userData,
            },
          };
        } else {
          // Try to refresh token if /me fails
          final refreshResult = await refreshToken();
          if (refreshResult['success'] == true) {
            return {
              'success': true,
              'isAuthenticated': true,
              'tokenRefreshed': true,
              'data': {
                'token': prefs.getString('auth_token'),
                'user': userData,
              },
            };
          }
          return {
            'success': false,
            'isAuthenticated': false,
            'message': 'Token validation failed',
          };
        }
      } catch (e) {
        _debugPrint('⚠️', 'Token validation error: $e');
        return {
          'success': false,
          'isAuthenticated': false,
          'message': 'Token validation error: ${e.toString()}',
        };
      }
    } catch (e) {
      _debugPrint('💥', 'Check auth error: $e', isError: true);
      return {
        'success': false, 
        'isAuthenticated': false, 
        'message': 'Auth check failed: ${e.toString()}'
      };
    }
  }

  // ==================== GET STORED USER DATA ====================
  static Future<Map<String, dynamic>> getStoredUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataStr = prefs.getString('user_data');
      
      if (userDataStr == null) {
        return {'success': false, 'message': 'No user data found'};
      }
      
      final userData = json.decode(userDataStr);
      return {
        'success': true,
        'data': userData,
      };
    } catch (e) {
      _debugPrint('💥', 'Get stored user data error: $e', isError: true);
      return {'success': false, 'message': 'Failed to get user data: ${e.toString()}'};
    }
  }

  // ==================== HELPER METHODS ====================
  static Future<void> _clearLocalStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('refresh_token');
      await prefs.remove('user_email');
      await prefs.remove('user_id');
      await prefs.remove('user_role');
      await prefs.remove('user_name');
      await prefs.remove('user_data');
      _debugPrint('🧹', 'Local storage cleared');
    } catch (e) {
      _debugPrint('⚠️', 'Error clearing local storage: $e');
    }
  }

  static Map<String, dynamic> _handleResponse(http.Response response) {
    _debugPrint('📡', 'Response: ${response.statusCode} ${response.reasonPhrase}');
    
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
        // Handle different error formats
        String errorMessage = 'Request failed';
        
        if (data.containsKey('detail')) {
          if (data['detail'] is String) {
            errorMessage = data['detail'];
          } else if (data['detail'] is Map) {
            errorMessage = data['detail'].entries
                .map((e) => '${e.key}: ${e.value}')
                .join(', ');
          }
        } else if (data.containsKey('message')) {
          errorMessage = data['message'];
        } else if (response.reasonPhrase != null) {
          errorMessage = response.reasonPhrase!;
        }
        
        _debugPrint('❌', 'Error: $errorMessage', isError: true);
        
        return {
          'success': false,
          'error': errorMessage,
          'statusCode': response.statusCode,
          'data': data,
        };
      }
    } catch (e) {
      _debugPrint('❌', 'JSON parse error: $e', isError: true);
      return {
        'success': false,
        'error': 'Invalid response format',
        'statusCode': response.statusCode,
        'rawBody': response.body,
      };
    }
  }
}
















// lib/screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../core/colors.dart';
import '../core/api_config.dart';
import 'dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  
  // API Configuration - CHANGE THIS TO YOUR IP
  static const String _baseUrl = ApiConfig.baseUrl; 

  
  // Add dropdown for user types
  String _selectedUserType = 'admin';
  final List<String> _userTypes = [
    'admin',
    'enrollment_team',
    'collection_team',
    'fbo'
  ];

  // Get color based on selected user type
  Color get _roleColor {
    switch (_selectedUserType) {
      case 'admin':
        return AppColors.adminPrimary;
      case 'enrollment_team':
        return AppColors.marketingPrimary;
      case 'collection_team':
        return AppColors.collectionPrimary;
      case 'fbo':
        return AppColors.fboPrimary;
      default:
        return AppColors.collectionPrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // App Logo and Title
                const SizedBox(height: 40),
                _buildAppHeader(),
                const SizedBox(height: 40),
                
                // Login Form
                _buildLoginForm(),
                const SizedBox(height: 30),
                
                // Login Button
                _buildLoginButton(),
                const SizedBox(height: 20),
                
                // Forgot Password
                _buildForgotPassword(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppHeader() {
    return Column(
      children: [
        // Logo Container with dynamic color
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _roleColor,
                Color.lerp(_roleColor, Colors.black, 0.2)!,
              ],
            ),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _roleColor.withOpacity(0.3),
                blurRadius: 20,
                spreadRadius: 3,
              )
            ],
          ),
          child: const Icon(
            Icons.recycling,
            size: 50,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 20),
        
        // Company Name
        Text(
          'UCO System',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: _roleColor,
            letterSpacing: 1.5,
          ),
        ),
        Text(
          'KRB Clean Energy',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.grey[700],
          ),
        ),
      ],
    );
  }

  Widget _buildLoginForm() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 25,
            offset: const Offset(0, 10),
          )
        ],
        border: Border.all(
          color: Colors.grey.shade200,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            'Sign In',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _roleColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Access your UCO Management System',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 25),
          
          // Form
          Form(
            key: _formKey,
            child: Column(
              children: [
                // User Type Dropdown
                _buildUserTypeDropdown(),
                const SizedBox(height: 20),
                
                // Email Field
                _buildInputField(
                  label: 'EMAIL ADDRESS',
                  hint: 'Enter your email',
                  controller: _emailController,
                  icon: Icons.email_outlined,
                  isPassword: false,
                ),
                const SizedBox(height: 20),
                
                // Password Field
                _buildInputField(
                  label: 'PASSWORD',
                  hint: 'Enter your password',
                  controller: _passwordController,
                  icon: Icons.lock_outline,
                  isPassword: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserTypeDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'USER TYPE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.grey.shade300,
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButton<String>(
              value: _selectedUserType,
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedUserType = newValue;
                  });
                }
              },
              items: _userTypes.map((String type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Row(
                    children: [
                      // Icon based on type
                      Icon(
                        _getIconForType(type),
                        color: _getColorForType(type),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        type,
                        style: TextStyle(
                          color: _getColorForType(type),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              isExpanded: true,
              underline: const SizedBox(), // Remove default underline
              icon: Icon(Icons.arrow_drop_down, color: _roleColor),
              iconSize: 28,
              dropdownColor: Colors.white,
              style: TextStyle(color: _roleColor, fontSize: 15),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    required bool isPassword,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.grey.shade300,
              width: 1.5,
            ),
          ),
          child: TextFormField(
            controller: controller,
            obscureText: isPassword && _obscurePassword,
            style: TextStyle(
              fontSize: 15,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              prefixIcon: Icon(
                icon,
                color: Colors.grey.shade600,
                size: 22,
              ),
              suffixIcon: isPassword
                  ? IconButton(
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility,
                        color: Colors.grey.shade600,
                        size: 22,
                      ),
                    )
                  : null,
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter your ${label.toLowerCase()}';
              }
              if (label.contains('EMAIL') && !value.contains('@')) {
                return 'Please enter a valid email';
              }
              return null;
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLoginButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: _roleColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shadowColor: _roleColor.withOpacity(0.3),
        ),
        child: _isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 3,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'SIGN IN',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(Icons.arrow_forward_rounded, size: 22),
                ],
              ),
      ),
    );
  }

  Widget _buildForgotPassword() {
    return TextButton(
      onPressed: () {
        _showForgotPasswordDialog();
      },
      child: Text(
        'Forgot Password?',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: _roleColor,
        ),
      ),
    );
  }



  //       print('📡 API Response Status: ${response.statusCode}');
void _handleLogin() async {
  if (_formKey.currentState!.validate()) {
    setState(() {
      _isLoading = true;
    });

    try {
      // ✅ CORRECT: Send the STRING role name, not enum
      final requestBody = {
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
        'role': _selectedUserType, // This is already "Admin Portal", "Marketing Team", etc.
      };

      print('🔐 Sending login request to API...');
      print('   Email: ${_emailController.text}');
      print('   Role String: $_selectedUserType'); // Debug print

      // Make API call
      final response = await http.post(
        Uri.parse('$_baseUrl/api/auth/login'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 100));

      print('📡 API Response Status: ${response.statusCode}');
      print('📡 API Response Body: ${response.body}'); // Add this to see error

        if (response.statusCode == 200) {
          // Parse successful response
          final data = jsonDecode(response.body);

          

          

          if (data['success'] == true) {
  // Extract user data from API response
  final userData = data['data']['user'];
  final token = data['data']['token'];
  final refreshToken = data['data']['refreshToken'];
  final userId = userData['userId'];
  
  print('✅ Login Successful!');
  print('   User: ${userData['name']}');
  print('   Role: ${userData['role']}');
  print('   Token: ${token.substring(0, 30)}...'); // Log first 30 chars
  
  // ✅ SAVE TOKEN TO SHARED PREFERENCES
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await prefs.setString('refresh_token', refreshToken);
    await prefs.setString('user_id', userId);
    await prefs.setString('user_email', _emailController.text.trim());
    await prefs.setString('user_role', _selectedUserType);
    await prefs.setBool('is_logged_in', true);
    
    print('✅ Token saved to shared preferences');
  } catch (e) {
    print('❌ Error saving token: $e');
  }
  
  // Navigate to dashboard with real user data
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(
      builder: (_) => DashboardScreen(
        userRole: _selectedUserType,
        roleColor: _roleColor,
        userName: userData['name'] ?? _emailController.text.split('@').first,
        userData: userData, // Pass real user data
        token: token, // Pass JWT token
      ),
    ),
  );
}
          
          else {
            // API returned success: false
            _showErrorDialog(data['message'] ?? 'Login failed');
          }
        } 
        
        else if (response.statusCode == 401) {
          _showErrorDialog('Invalid email or password');
        } else if (response.statusCode == 403) {
          _showErrorDialog('Account is inactive. Please contact admin.');
        } else {
           print('❌ Error Response: ${response.body}');
        _showErrorDialog('Login failed: ${response.statusCode}');
          // Try to parse error message
          // try {
          //   final errorData = jsonDecode(response.body);
          //   _showErrorDialog(errorData['detail'] ?? 'Server error: ${response.statusCode}');
          // } catch (e) {
          //   _showErrorDialog('Server error: ${response.statusCode}');
          // }
        }
      } on http.ClientException catch (e) {
        print('❌ Network error: $e');
        _showErrorDialog('Cannot connect to server. Check if Python server is running.');
      } catch (e) {
        print('❌ Unexpected error: $e');
        _showErrorDialog('An unexpected error occurred');
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Login Failed',
          style: TextStyle(
            color: Colors.red,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        content: Text(
          message,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 15,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'OK',
              style: TextStyle(
                color: _roleColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showForgotPasswordDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Reset Password',
          style: TextStyle(
            color: _roleColor,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        content: Text(
          'A password reset link will be sent to:\n${_emailController.text}',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 15,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CANCEL',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Reset link sent to ${_emailController.text}'),
                  backgroundColor: _roleColor,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _roleColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'SEND LINK',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Helper methods
  IconData _getIconForType(String type) {
    switch (type) {
      case 'Admin Portal':
        return Icons.admin_panel_settings;
      case 'enrollment_team':
        return Icons.group;
      case 'Collection Team':
        return Icons.local_shipping;
      case 'fbo / FBO':
        return Icons.store;
      default:
        return Icons.person;
    }
  }

  Color _getColorForType(String type) {
    switch (type) {
      case 'Admin Portal':
        return AppColors.adminPrimary;
      case 'enrollment_team':
        return AppColors.marketingPrimary;
      case 'Collection Team':
        return AppColors.collectionPrimary;
      case 'fbo / FBO':
        return AppColors.fboPrimary;
      default:
        return Colors.grey;
    }
  }
}

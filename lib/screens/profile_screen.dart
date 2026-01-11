// lib/screens/profile/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/auth_api_service.dart';
import '../../core/colors.dart';

// Role mapping function (same as website)
String mapApiRoleToUserRole(String apiRole) {
  final roleMap = {
    'admin': 'admin',
    'enrollment_team': 'enrollment_team',
    'collection_team': 'collection_team',
    'fbo': 'fbo',
  };
  return roleMap[apiRole] ?? 'fbo';
}

class ProfileScreenS extends StatefulWidget {
  const ProfileScreenS({Key? key}) : super(key: key);

  @override
  State<ProfileScreenS> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreenS> {
  bool _isDarkMode = false;
  // Loading state
  bool _loading = false;
  bool _initialLoading = true;
  
  // User data
  Map<String, dynamic> _userData = {};
  
  // Text controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    setState(() {
      _initialLoading = true;
    });

    try {
      // Try to get from API
      final response = await AuthApiService.getCurrentUserProfile();
      
      if (response['success'] == true && response['data'] != null) {
        final data = response['data'] as Map<String, dynamic>;
        final user = data['user'] ?? data;
        
        setState(() {
          _userData = Map<String, dynamic>.from(user);
          
          // Update controllers
          _nameController.text = user['name']?.toString() ?? '';
          _emailController.text = user['email']?.toString() ?? '';
          _phoneController.text = user['phone']?.toString() ?? '';
        });
      } else {
        // Fallback to stored data
        await _loadFromStoredData();
      }
    } catch (error) {
      print('Profile load error: $error');
      await _loadFromStoredData();
    } finally {
      setState(() {
        _initialLoading = false;
      });
    }
  }

  Future<void> _loadFromStoredData() async {
    try {
      final storedResult = await AuthApiService.getStoredUserData();
      
      if (storedResult['success'] == true) {
        final user = storedResult['data'] as Map<String, dynamic>;
        
        setState(() {
          _userData = Map<String, dynamic>.from(user);
          _nameController.text = user['name']?.toString() ?? '';
          _emailController.text = user['email']?.toString() ?? '';
          _phoneController.text = user['phone']?.toString() ?? '';
        });
      }
    } catch (error) {
      print('Stored data load error: $error');
    }
  }

  Future<void> _updateProfile() async {
    // Get values from controllers
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    
    // Validate
    if (name.isEmpty) {
      _showToast('Name is required', isError: true);
      return;
    }
    
    if (email.isEmpty) {
      _showToast('Email is required', isError: true);
      return;
    }
    
    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      _showToast('Please enter a valid email address', isError: true);
      return;
    }
    
    setState(() {
      _loading = true;
    });
    
    try {
      final updateData = {
        'name': name,
        'email': email,
        'phone': phone,
      };
      
      final response = await AuthApiService.updateUserProfile(updateData: updateData);
      
      if (response['success'] == true) {
        // Update user data from response
        final data = response['data'] as Map<String, dynamic>;
        final apiUser = data['user'] ?? data;
        
        // Create updated user object
        final updatedUser = {
          'userId': apiUser['userId'] ?? _userData['userId'],
          'name': apiUser['name'] ?? name,
          'email': apiUser['email'] ?? email,
          'role': apiUser['role'] ?? _userData['role'],
          'phone': apiUser['phone'] ?? phone,
          'employeeId': apiUser['employeeId'] ?? _userData['employeeId'],
          'profileImage': apiUser['profileImage'] ?? _userData['profileImage'],
          'status': apiUser['status'] ?? _userData['status'],
        };
        
        setState(() {
          _userData = Map<String, dynamic>.from(updatedUser);
        });
        
        _showToast('Profile updated successfully');
      } else {
        _showToast(response['error']?.toString() ?? 'Failed to update profile', isError: true);
      }
    } catch (error) {
      print('Update profile error: $error');
      _showToast('Failed to update profile: $error', isError: true);
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  void _showToast(String message, {bool isError = false}) {
    Fluttertoast.showToast(
      msg: message,
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.BOTTOM,
      timeInSecForIosWeb: 1,
      backgroundColor: isError ? Colors.red : Colors.green,
      textColor: Colors.white,
      fontSize: 14.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    // if (_initialLoading && _userData.isEmpty) {
    //   return Scaffold(
    //     appBar: AppBar(
    //       title: const Text('Profile'),
    //       backgroundColor: AppColors.adminPrimary,
    //     ),
    //     body: const Center(
    //       child: CircularProgressIndicator(),
    //     ),
    //   );
    // }
    
    final role = _userData['role']?.toString() ?? 'fbo';
    final mappedRole = mapApiRoleToUserRole(role);
    final roleColors = AppColors.getRoleColors(mappedRole);
    final primaryColor = roleColors['primary'] ?? AppColors.collectionPrimary; // FIX: Handle nullable
    
    return Scaffold(
            backgroundColor: _isDarkMode ? Colors.grey[900] : AppColors.background,

      // backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Profile',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryColor,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        // actions: [
        //   IconButton(
        //     icon: const Icon(Icons.refresh),
        //     onPressed: _loadUserProfile,
        //     tooltip: 'Refresh',
        //   ),
        // ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
           
            // Profile card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.borderColor),
              ),
              color: AppColors.cardBackground,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Card header with icon
                    Row(
                      children: [
                        Icon(Icons.person, color: primaryColor, size: 24),
                        const SizedBox(width: 8),
                        Text(
                          'Personal Information',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Form
                    Column(
                      children: [
                        // Name field
                        _buildFormField(
                          label: 'Name',
                          controller: _nameController,
                          icon: Icons.person_outline,
                          roleColor: primaryColor,
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Email field
                        _buildFormField(
                          label: 'Email',
                          controller: _emailController,
                          icon: Icons.email_outlined,
                          roleColor: primaryColor,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // Phone field
                        _buildFormField(
                          label: 'Phone',
                          controller: _phoneController,
                          icon: Icons.phone_outlined,
                          roleColor: primaryColor,
                          keyboardType: TextInputType.phone,
                        ),
                        
                        const SizedBox(height: 24),
                        
                        // Save button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _updateProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 2,
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Save Changes',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            
            // User info section
            const SizedBox(height: 20),
            _buildUserInfoCard(primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _buildFormField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required Color roleColor,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: roleColor),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: AppColors.borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: roleColor, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            filled: true,
            fillColor: AppColors.background,
          ),
        ),
      ],
    );
  }

  Widget _buildUserInfoCard(Color roleColor) {
    // Get status value
    final statusValue = _userData['status']?.toString() ?? 'active';
    
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.borderColor),
      ),
      color: AppColors.cardBackground,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Account Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            
            // Role
            _buildInfoRow('Role', _getRoleDisplayName(_userData['role']?.toString() ?? '')),
            const SizedBox(height: 8),
            
            // Employee ID
            if (_userData['employeeId'] != null && _userData['employeeId'].toString().isNotEmpty)
              Column(
                children: [
                  _buildInfoRow('Employee ID', _userData['employeeId'].toString()),
                  const SizedBox(height: 8),
                ],
              ),
            
            // User ID
            if (_userData['userId'] != null && _userData['userId'].toString().isNotEmpty)
              Column(
                children: [
                  _buildInfoRow('User ID', _userData['userId'].toString()),
                  const SizedBox(height: 8),
                ],
              ),
            
            // Status
            Row(
              children: [
                Text(
                  'Status: ',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: _getStatusColor(statusValue).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: _getStatusColor(statusValue)),
                  ),
                  child: Text(
                    _getStatusText(statusValue),
                    style: TextStyle(
                      color: _getStatusColor(statusValue),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            '$label:',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  String _getRoleDisplayName(String role) {
    final roleMap = {
      'admin': 'Administrator',
      'enrollment_team': 'Enrollment Team',
      'collection_team': 'Collection Team',
      'fbo': 'fbo/FBO',
    };
    return roleMap[role] ?? role.replaceAll('_', ' ').toTitleCase();
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'inactive':
        return Colors.grey;
      case 'suspended':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'active':
        return 'Active';
      case 'pending':
        return 'Pending';
      case 'inactive':
        return 'Inactive';
      case 'suspended':
        return 'Suspended';
      default:
        return status;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
}

// Helper extension for string capitalization
extension StringExtension on String {
  String toTitleCase() {
    return split(' ').map((word) {
      if (word.isEmpty) return '';
      return '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}';
    }).join(' ');
  }
}
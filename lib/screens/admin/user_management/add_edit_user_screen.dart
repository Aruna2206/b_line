import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';

import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';

class AddEditUserScreen extends StatefulWidget {
  final Map<String, dynamic>? user; 
  const AddEditUserScreen({super.key, this.user});

  @override
  State<AddEditUserScreen> createState() => _AddEditUserScreenState();
}

class _AddEditUserScreenState extends State<AddEditUserScreen> {
  bool _isDarkMode = false;
  final _formKey = GlobalKey<FormState>();
  bool _isSubmitting = false;

  // Controllers
  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _passwordController;
  late TextEditingController _employeeIdController;
  
  // Requirement 2: Focus Nodes for Glowing Borders
  final FocusNode _fnName = FocusNode();
  final FocusNode _fnEmail = FocusNode();
  final FocusNode _fnPhone = FocusNode();
  final FocusNode _fnEmpId = FocusNode();
  final FocusNode _fnPass = FocusNode();

  String _selectedRole = 'collection_team';
  String _selectedStatus = 'active';

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _initControllers();
    
    // Add listeners to focus nodes for Rule 2 (Glow Effect)
    for (var node in [_fnName, _fnEmail, _fnPhone, _fnEmpId, _fnPass]) {
      node.addListener(() => setState(() {}));
    }
  }

  void _initControllers() {
    _nameController = TextEditingController(text: widget.user?['name']?.toString() ?? '');
    _emailController = TextEditingController(text: widget.user?['email']?.toString() ?? '');
    _phoneController = TextEditingController(text: widget.user?['phone']?.toString() ?? '');
    _employeeIdController = TextEditingController(text: widget.user?['employeeId']?.toString() ?? '');
    _passwordController = TextEditingController();
    
    if (widget.user != null) {
      _selectedRole = _roleToFrontend(widget.user?['role']?.toString() ?? 'collection_team');
      _selectedStatus = widget.user?['status']?.toString() ?? 'active';
    }
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  String _roleToBackend(String frontendRole) => frontendRole == 'FBO' ? 'fbo' : frontendRole;
  String _roleToFrontend(String backendRole) => backendRole.toLowerCase() == 'fbo' ? 'FBO' : backendRole;

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    final userData = {
      'name': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'phone': _phoneController.text.trim(),
      'role': _roleToBackend(_selectedRole),
      'status': _selectedStatus,
      'employeeId': _employeeIdController.text.trim(),
    };

    if (widget.user == null) userData['password'] = _passwordController.text.trim();

    try {
      final result = widget.user == null
          ? await AdminApiService.createUser(userData)
          : await AdminApiService.updateUser(widget.user!['userId'].toString(), userData);

      if (result['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User Saved Successfully'), backgroundColor: Colors.green));
          Navigator.pop(context, true);
        }
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['error'] ?? 'Error'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppColors.adminPrimary;
    final lightColor = AppColors.adminLight;
    final bool isEdit = widget.user != null;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          title: Text(isEdit ? 'Update User' : 'Create User', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          backgroundColor: primaryColor,
          centerTitle: true,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),

          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Header Section (Light Role Based Color)
            _buildHeader(lightColor, primaryColor, isEdit),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: AnimationLimiter(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: AnimationConfiguration.toStaggeredList(
                        duration: const Duration(milliseconds: 400),
                        childAnimationBuilder: (widget) => FadeInAnimation(child: SlideAnimation(verticalOffset: 30, child: widget)),
                        children: [
                          // Personal Info Card
                          _buildFormCard(
                            title: 'PERSONAL INFORMATION',
                            primaryColor: primaryColor,
                            children: [
                              _buildTextField('Full Name', _nameController, Icons.person, _fnName, primaryColor),
                              const SizedBox(height: 16),
                              _buildTextField('Email Address', _emailController, Icons.email, _fnEmail, primaryColor, keyboardType: TextInputType.emailAddress),
                              const SizedBox(height: 16),
                              _buildTextField('Phone Number', _phoneController, Icons.phone, _fnPhone, primaryColor, keyboardType: TextInputType.phone),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Work Info Card
                          _buildFormCard(
                            title: 'WORK ASSIGNMENT',
                            primaryColor: primaryColor,
                            children: [
                              _buildTextField('Employee ID', _employeeIdController, Icons.badge, _fnEmpId, primaryColor),
                              const SizedBox(height: 16),
                              _buildDropdown('User Role', _selectedRole, ['admin', 'enrollment_team', 'collection_team', 'fbo'], primaryColor, (v) => setState(() => _selectedRole = v!)),
                              const SizedBox(height: 16),
                              _buildDropdown('Account Status', _selectedStatus, ['active', 'inactive', 'pending', 'suspended'], primaryColor, (v) => setState(() => _selectedStatus = v!)),
                            ],
                          ),

                          // Security Card
                          if (!isEdit) ...[
                            const SizedBox(height: 20),
                            _buildFormCard(
                              title: 'SECURITY',
                              primaryColor: primaryColor,
                              children: [
                                _buildTextField('Password', _passwordController, Icons.lock, _fnPass, primaryColor, isPassword: true),
                              ],
                            ),
                          ],

                          const SizedBox(height: 30),
                          
                          // Professional Button
                          SizedBox(
                            width: double.infinity,
                            height: 55,
                            child: ElevatedButton(
                              onPressed: _isSubmitting ? null : _handleSave,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              ),
                              child: _isSubmitting 
                                ? const CircularProgressIndicator(color: Colors.white) 
                                : Text(isEdit ? 'UPDATE USER ACCOUNT' : 'CREATE USER ACCOUNT', 
                                    style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
                            ),
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(Color bgColor, Color textColor, bool isEdit) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: textColor.withOpacity(0.1),
            child: Icon(isEdit ? Icons.edit_note : Icons.person_add_rounded, color: textColor),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Text(
              isEdit ? 'Modify user credentials and roles for the selected account.' : 'Provide the details below to register a new user in the system.',
              style: TextStyle(color: _isDarkMode ? Colors.white70 : Colors.black87, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  // Rule 5: Professional Form Cards
  Widget _buildFormCard({required String title, required List<Widget> children, required Color primaryColor}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: primaryColor, fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.2)),
          const SizedBox(height: 15),
          ...children,
        ],
      ),
    );
  }

  // Rule 2: Glowing/Highlighted Text Fields
  Widget _buildTextField(String label, TextEditingController controller, IconData icon, FocusNode fn, Color primary, {bool isPassword = false, TextInputType? keyboardType}) {
    bool hasFocus = fn.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: _isDarkMode ? Colors.black26 : Colors.grey[50],
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: hasFocus ? primary : Colors.transparent, width: 2),
            boxShadow: [if(hasFocus) BoxShadow(color: primary.withOpacity(0.1), blurRadius: 10)],
          ),
          child: TextFormField(
            controller: controller,
            focusNode: fn,
            obscureText: isPassword,
            keyboardType: keyboardType,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            validator: (val) => (val == null || val.isEmpty) ? 'Required' : null,
            decoration: InputDecoration(
              labelText: label,
              labelStyle: TextStyle(color: hasFocus ? primary : Colors.grey, fontSize: 13),
              prefixIcon: Icon(icon, size: 20, color: hasFocus ? primary : Colors.grey),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(
  String label, 
  String? value, // Make nullable to handle empty/initial state
  List<String> items, 
  Color primary, 
  Function(String?) onChanged
) {
  // Validate items for duplicates
  final hasDuplicates = items.toSet().length != items.length;
  if (hasDuplicates) {
    debugPrint('Warning: Dropdown items contain duplicates!');
  }

  // Ensure items are unique
  final uniqueItems = items.toSet().toList();

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: _isDarkMode ? Colors.black26 : Colors.grey[50],
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.transparent, width: 2),
    ),
    child: DropdownButtonFormField<String>(
      // Only set value if it exists in items list
      value: (value != null && uniqueItems.contains(value)) ? value : null,
      items: uniqueItems.map((e) => DropdownMenuItem<String>(
        value: e,
        child: Text(
          e.replaceAll('_', ' ').toUpperCase(), 
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)
        ),
      )).toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        prefixIcon: const Icon(Icons.shield, size: 20),
        border: InputBorder.none,
        hintText: 'Select $label',
      ),
      // Add hint for when no value is selected
      hint: Text(
        'Select $label',
        style: const TextStyle(color: Colors.grey, fontSize: 13),
      ),
      // Optional: Add validation
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please select $label';
        }
        return null;
      },
    ),
  );
}
}

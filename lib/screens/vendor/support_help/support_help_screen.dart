import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/common_api_service.dart';
import '../../../services/vendor_api_service.dart';
import '../../app_error_widget.dart'; // Requirement 13

class SupportHelpScreen extends StatefulWidget {
  const SupportHelpScreen({Key? key}) : super(key: key);

  @override
  State<SupportHelpScreen> createState() => _SupportHelpScreenState();
}

class _SupportHelpScreenState extends State<SupportHelpScreen> {
  // --- STATE VARIABLES ---
  bool _isDarkMode = false;
  bool _isLoading = true;
  bool _isSending = false;

  // Controllers
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  // Rule 2: Focus Nodes for Glowing Borders
  final FocusNode _subjectFocusNode = FocusNode();
  final FocusNode _messageFocusNode = FocusNode();

  Map<String, dynamic> _contactInfo = {
    'email': '',
    'phone': '',
    'address': ''
  };

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _loadSupportData();
    
    // Listen to focus changes for glowing effect
    _subjectFocusNode.addListener(() => setState(() {}));
    _messageFocusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    _subjectFocusNode.dispose();
    _messageFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _loadSupportData() async {
    setState(() => _isLoading = true);
    try {
      final response = await CommonApiService.getContactSettings();
      if (response['success'] == true && response['data'] != null) {
        setState(() {
          _contactInfo = response['data'];
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Support Data Error: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSubmit() async {
    if (_subjectController.text.trim().isEmpty || _messageController.text.trim().isEmpty) {
      _showSnackBar('Please fill in all fields', Colors.orange);
      return;
    }

    setState(() => _isSending = true);
    try {
      final response = await VendorApiService.sendSupportMessage(
        _subjectController.text.trim(),
        _messageController.text.trim(),
      );

      if (response['success'] == true) {
        _showSuccessDialog();
        _subjectController.clear();
        _messageController.clear();
      } else {
        _showSnackBar(response['error'] ?? 'Failed to send message', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error: Please check your connection.', Colors.red);
    } finally {
      setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Role based theming: Vendor = Orange
    final roleColors = AppColors.getRoleColors('fbo');
    final primaryColor = roleColors['primary'] ?? Colors.orange;
    final lightPrimary = roleColors['light'] ?? Colors.orange.shade50;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          title: const Text('Support & Help', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          backgroundColor: primaryColor,
          centerTitle: true,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),

          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: _isLoading
            ? _buildShimmerLoading()
            : RefreshIndicator(
                onRefresh: _loadSupportData,
                color: primaryColor,
                child: AnimationLimiter(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: AnimationConfiguration.toStaggeredList(
                      duration: const Duration(milliseconds: 500),
                      childAnimationBuilder: (widget) => SlideAnimation(
                        verticalOffset: 50.0,
                        child: FadeInAnimation(child: widget),
                      ),
                      children: [
                        // Rule 1: Separated Header Section
                        _buildHeader(lightPrimary, primaryColor),

                        const SizedBox(height: 20),

                        // Rule 5: Modern Professional Contact Card
                        _buildContactCard(primaryColor),

                        const SizedBox(height: 24),

                        // Send Message Form with Glowing Borders
                        _buildSupportForm(primaryColor),
                        
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  // Rule 1: Standalone Header Info Box
  Widget _buildHeader(Color bgColor, Color primary) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(Icons.help_center_rounded, color: primary)),
          const SizedBox(width: 15),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("How can we help?", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text("Our team usually responds within a few hours during business days.", style: TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Rule 5: Modern Card for Contact Info
  Widget _buildContactCard(Color primary) {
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
          const Text('OFFICIAL CONTACTS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
          const SizedBox(height: 20),
          _contactItem(Icons.mail_outline_rounded, 'Email Support', _contactInfo['email'] ?? 'N/A', Colors.blue),
          const Divider(height: 32),
          _contactItem(Icons.phone_in_talk_rounded, 'Phone Hotline', _contactInfo['phone'] ?? 'N/A', Colors.green),
          const Divider(height: 32),
          _contactItem(Icons.map_rounded, 'Main Office', _contactInfo['address'] ?? 'N/A', Colors.redAccent),
        ],
      ),
    );
  }

  Widget _contactItem(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }

  // Rule 2 & 5: Support Form with Glowing Borders
  Widget _buildSupportForm(Color primary) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('SEND A DIRECT MESSAGE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
          const SizedBox(height: 24),
          
          _buildGlowTextField(
            controller: _subjectController,
            focusNode: _subjectFocusNode,
            label: "Subject",
            hint: "What is this regarding?",
            icon: Icons.topic_rounded,
            primary: primary,
            showClear: true,
          ),
          
          const SizedBox(height: 20),
          
          _buildGlowTextField(
            controller: _messageController,
            focusNode: _messageFocusNode,
            label: "Message",
            hint: "Type your detailed query here...",
            icon: Icons.chat_bubble_rounded,
            primary: primary,
            maxLines: 5,
          ),
          
          const SizedBox(height: 30),
          
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: _isSending ? null : _handleSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              ),
              child: _isSending 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('SEND MESSAGE', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1)),
            ),
          ),
        ],
      ),
    );
  }

  // Rule 2: Glowing Field Component
  Widget _buildGlowTextField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required String hint,
    required IconData icon,
    required Color primary,
    bool showClear = false,
    int maxLines = 1,
  }) {
    bool hasFocus = focusNode.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: _isDarkMode ? Colors.black26 : Colors.grey[50],
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: hasFocus ? primary : Colors.transparent, width: 2),
            boxShadow: [if (hasFocus) BoxShadow(color: primary.withOpacity(0.15), blurRadius: 10)],
          ),
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            maxLines: maxLines,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: label,
              labelStyle: TextStyle(color: hasFocus ? primary : Colors.grey, fontSize: 13),
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal, color: Colors.grey),
              prefixIcon: Icon(icon, size: 20, color: hasFocus ? primary : Colors.grey),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              suffixIcon: showClear && controller.text.isNotEmpty
                  ? IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Colors.grey[200], shape: BoxShape.circle),
                        child: const Icon(Icons.close, size: 12, color: Colors.black),
                      ),
                      onPressed: () {
                        controller.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  // Requirement 4: Shimmer Loading
  Widget _buildShimmerLoading() {
    return Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(height: 100, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
            const SizedBox(height: 20),
            Container(height: 250, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
            const SizedBox(height: 20),
            Container(height: 300, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
          ],
        ),
      ),
    );
  }

  // Helpers
  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Message Sent', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Your message was delivered. Our support team will get back to you shortly.'),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}


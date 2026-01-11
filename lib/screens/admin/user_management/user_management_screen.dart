import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';
import '../../app_error_widget.dart'; // Requirement 13
import './add_edit_user_screen.dart';
import '../../CustomDateRangePicker.dart'; // Using your custom picker

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  // State variables
  bool _isDarkMode = false;
  List<dynamic> _users = [];
  List<dynamic> _filteredUsers = [];
  bool _isLoading = true;
  
  // Requirement 2: Search and Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  String _selectedRole = 'All';
  String _selectedStatus = 'All';
  
  // Requirement 3: Strict Date Logic (Reset on every open)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;
  
  // Pagination & Stats
  int _totalRecords = 0;
  int _activeCount = 0;
  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Always default to current month
    _fetchUsers();
    
    _searchFocusNode.addListener(() {
      setState(() {}); // Trigger rebuild for glow effect
    });
  }

  // Rule 3: Date Reset Logic
  void _resetToDefaultDates() {
    final now = DateTime.now();
    _selectedStartDate = DateTime(now.year, now.month, 1);
    _selectedEndDate = DateTime(now.year, now.month + 1, 0);
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    try {
      String? backendRole = _selectedRole == 'All' ? null : _selectedRole.toLowerCase().replaceAll(' ', '_');
      String? backendStatus = _selectedStatus == 'All' ? null : _selectedStatus.toLowerCase();

      final result = await AdminApiService.getUsers(
        page: 1, limit: 100, role: backendRole, status: backendStatus,
      );

      if (result['success'] == true) {
        _users = result['data'] ?? [];
        _applyFilters();
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredUsers = _users.where((user) {
        // Search
        final query = _searchController.text.toLowerCase();
        final matchesSearch = query.isEmpty || 
            (user['name'] ?? '').toString().toLowerCase().contains(query) ||
            (user['email'] ?? '').toString().toLowerCase().contains(query);

        // Date Filter
        bool matchesDate = true;
        final createdAt = _parseMongoDate(user['createdAt']);
        if (createdAt != null) {
          if (createdAt.isBefore(_selectedStartDate!) || createdAt.isAfter(_selectedEndDate!.add(const Duration(days: 1)))) {
            matchesDate = false;
          }
        }
        return matchesSearch && matchesDate;
      }).toList();

      // Calculate Stats based on filtered data
      _totalRecords = _filteredUsers.length;
      _activeCount = _filteredUsers.where((u) => u['status'] == 'active').length;
      _pendingCount = _filteredUsers.where((u) => u['status'] == 'pending').length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = AppColors.adminPrimary;
    final lightPrimary = AppColors.adminLight;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          backgroundColor: primaryColor,
          elevation: 0,
          title: const Text('User Management', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),

          actions: [
            IconButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditUserScreen())).then((_) => _fetchUsers()),
              icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
            )
          ],
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box (Light Role Background)
            _buildStatsHeader(lightPrimary, primaryColor),

            // Rule 2 & 3: Glow Search & Custom Calendar
            _buildSearchAndCalendar(primaryColor),

            // Rule 4: Centered Filter Chips
            _buildCenteredFilters(primaryColor),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchUsers,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredUsers.isEmpty
                    ? AppErrorWidget(type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound)
                    : _buildUserList(primaryColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Separated Stats Box
  Widget _buildStatsHeader(Color bgColor, Color primary) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem("TOTAL", _totalRecords.toDouble(), primary),
          _divider(),
          _statItem("ACTIVE", _activeCount.toDouble(), Colors.green),
          _divider(),
          _statItem("PENDING", _pendingCount.toDouble(), Colors.orange),
        ],
      ),
    );
  }

  Widget _statItem(String label, double val, Color color) => Column(
    children: [
      Countup(
        begin: 0, end: val, duration: const Duration(seconds: 1),
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
      ),
      Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
    ],
  );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2: Search with Glow & Clear + Custom Calendar
  Widget _buildSearchAndCalendar(Color primary) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: _isDarkMode ? Colors.white10 : Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: _searchFocusNode.hasFocus ? primary : Colors.transparent, 
                width: 2
              ),
              boxShadow: [if(_searchFocusNode.hasFocus) BoxShadow(color: primary.withOpacity(0.15), blurRadius: 12)],
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (v) => _applyFilters(),
              decoration: InputDecoration(
                hintText: "Search name, email, or ID...",
                prefixIcon: Icon(Icons.search, color: _searchFocusNode.hasFocus ? primary : Colors.grey),
                border: InputBorder.none,
                suffixIcon: _searchController.text.isNotEmpty 
                  ? IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: Colors.grey[200], shape: BoxShape.circle),
                        child: const Icon(Icons.close, size: 12, color: Colors.black)
                      ),
                      onPressed: () { _searchController.clear(); _applyFilters(); },
                    ) 
                  : null,
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Custom Calendar Trigger
          InkWell(
            onTap: () => _openCustomPicker(primary),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primary.withOpacity(0.1)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.calendar_month, color: primary, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    "${DateFormat('dd MMM').format(_selectedStartDate!)} - ${DateFormat('dd MMM yyyy').format(_selectedEndDate!)}",
                    style: TextStyle(fontWeight: FontWeight.bold, color: primary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(
        initialStart: _selectedStartDate!,
        initialEnd: _selectedEndDate!,
        role: 'admin',
      ),
    );
    if (picked != null) {
      setState(() {
        _selectedStartDate = picked.start;
        _selectedEndDate = picked.end;
        _applyFilters();
      });
    }
  }

  // Rule 4: Centered Filters
  Widget _buildCenteredFilters(Color primary) {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: ['All', 'Admin', 'Enrollment Team', 'Collection Team', 'Fbo'].map((role) {
            final isSelected = _selectedRole == role;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(role, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                selected: isSelected,
                onSelected: (val) { if(val) setState(() { _selectedRole = role; _fetchUsers(); }); },
                selectedColor: primary,
                labelStyle: TextStyle(color: isSelected ? Colors.white : primary),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // Rule 5: Modern Animated User Cards
  Widget _buildUserList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filteredUsers.length,
        itemBuilder: (context, index) {
          final user = _filteredUsers[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 400),
            child: SlideAnimation(
              verticalOffset: 30.0,
              child: FadeInAnimation(child: _modernUserCard(user, primary)),
            ),
          );
        },
      ),
    );
  }

  Widget _modernUserCard(Map<String, dynamic> user, Color primary) {
    final status = (user['status'] ?? 'active').toString();
    final statusColor = _getStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: primary.withOpacity(0.1),
                  child: Text(user['name'][0].toUpperCase(), style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user['name'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      Text(user['email'] ?? 'No Email', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _badge(_formatRole(user['role'] ?? ''), primary),
                          const SizedBox(width: 8),
                          _badge(status.toUpperCase(), statusColor),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Row(
            children: [
              _actionBtn(Icons.visibility_outlined, "View", Colors.blue, () => _showUserDetails(user)),
              _actionBtn(Icons.edit_outlined, "Edit", primary, () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditUserScreen(user: user))).then((_) => _fetchUsers())),
              _actionBtn(Icons.delete_outline, "Delete", Colors.redAccent, () => _deleteUser(user['userId'].toString())),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    ),
  );

  Widget _badge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
    child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
  );

  Widget _buildShimmerLoading() => Shimmer.fromColors(
    baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
    highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
    child: ListView.builder(itemCount: 4, itemBuilder: (_, __) => Container(height: 120, margin: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)))),
  );

  // Helper Methods
  DateTime? _parseMongoDate(dynamic dateData) {
    if (dateData == null) return null;
    try {
      if (dateData is Map && dateData.containsKey('\$date')) return DateTime.parse(dateData['\$date'].toString());
      return DateTime.parse(dateData.toString());
    } catch (e) { return null; }
  }

  String _formatRole(String role) => role.replaceAll('_', ' ').toUpperCase();
  Color _getStatusColor(String status) {
    if (status.toLowerCase() == 'active') return Colors.green;
    if (status.toLowerCase() == 'pending') return Colors.orange;
    return Colors.red;
  }

  Future<void> _deleteUser(String userId) async {
    final bool? confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete User'),
        content: const Text('Are you sure you want to delete this user?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed == true) {
      final result = await AdminApiService.deleteUser(userId);
      if (result['success'] == true) _fetchUsers();
    }
  }

  void _showUserDetails(Map<String, dynamic> user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(color: _isDarkMode ? Colors.grey[900] : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('User Profile', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const Divider(height: 30),
            _detailRow('Full Name', user['name']),
            _detailRow('Email Address', user['email']),
            _detailRow('Phone Number', user['phone']),
            _detailRow('User Role', _formatRole(user['role'] ?? '')),
            _detailRow('Employee ID', user['employeeId'] ?? 'N/A'),
            _detailRow('Account Status', user['status']?.toUpperCase()),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
      Text(value?.toString() ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
    ]),
  );
}

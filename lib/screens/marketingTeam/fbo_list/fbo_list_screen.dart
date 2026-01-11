import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/enrollment_api_service.dart';
import '../../app_error_widget.dart'; // Rule 13
import '../../CustomDateRangePicker.dart'; // Custom Picker logic

class FBOListScreen extends StatefulWidget {
  const FBOListScreen({Key? key}) : super(key: key);

  @override
  State<FBOListScreen> createState() => _FBOListScreenState();
}

class _FBOListScreenState extends State<FBOListScreen> {
  // State Variables
  bool _isDarkMode = false;
  bool _isLoading = true;
  List<dynamic> _fboList = [];
  List<dynamic> _filteredFboList = [];
  
  // Rule 2: Search & Glow
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';

  // Rule 3: Strict Date Logic (Reset on every open)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Rule 4: Centered Filter
  String _selectedStatus = 'All Types';
  int _totalRecords = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Default to current month
    _fetchEnrollments();
    
    _searchFocusNode.addListener(() => setState(() {})); // Rule 2: Glow Effect
  }

  void _resetToDefaultDates() {
    final now = DateTime.now();
    _selectedStartDate = DateTime(now.year, now.month, 1);
    _selectedEndDate = DateTime(now.year, now.month + 1, 0);
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _fetchEnrollments() async {
    setState(() => _isLoading = true);
    try {
      final result = await EnrollmentApiService.getMyEnrollments();
      if (result['success'] == true) {
        _fboList = result['data'] ?? [];
        _applyFilters();
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredFboList = _fboList.where((fbo) {
        // 1. Search Filter
        final businessName = fbo['businessName']?.toString().toLowerCase() ?? '';
        final query = _searchController.text.toLowerCase();
        bool matchesSearch = query.isEmpty || businessName.contains(query);

        // 2. Status Filter
        final status = (fbo['status'] ?? 'pending').toString().toLowerCase();
        bool matchesStatus = _selectedStatus == 'All Types' || status == _selectedStatus.toLowerCase();

        // 3. Date Filter
        bool matchesDate = true;
        final dateStr = fbo['createdAt'] ?? fbo['enrollmentDate'];
        if (dateStr != null) {
          final fboDate = DateTime.parse(dateStr.toString());
          if (fboDate.isBefore(_selectedStartDate ?? DateTime.now()) || 
              fboDate.isAfter((_selectedEndDate ?? DateTime.now()).add(const Duration(days: 1)))) {
            matchesDate = false;
          }
        }
        return matchesSearch && matchesStatus && matchesDate;
      }).toList();
      
      _totalRecords = _filteredFboList.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final roleColors = AppColors.getRoleColors('enrollment_team');
    final primary = roleColors['primary'] ?? Colors.blue;
    final lightPrimary = roleColors['light'] ?? Colors.blue.shade50;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          title: const Text('Enrolled FBOs', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          backgroundColor: primary,
          centerTitle: true,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),

          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box with Countup
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Picker
            _buildActionSection(primary),

            // Rule 4: Centered Filters
            _buildCenteredFilters(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchEnrollments,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredFboList.isEmpty
                    ? AppErrorWidget(type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound)
                    : _buildFboList(primary, roleColors),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Separated Stats Header
  Widget _buildStatsHeader(Color bgColor, Color primary) {
    int activeCount = _filteredFboList.where((f) => f['status'] == 'active').length;
    int pendingCount = _filteredFboList.where((f) => f['status'] == 'pending').length;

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
          _statItem("TOTAL FBO", _totalRecords.toDouble(), primary),
          _divider(),
          _statItem("ACTIVE", activeCount.toDouble(), Colors.green),
          _divider(),
          _statItem("PENDING", pendingCount.toDouble(), Colors.orange),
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

  // Rule 2: Search with Glow + Rule 3: Custom Date Selection
  Widget _buildActionSection(Color primary) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: _isDarkMode ? Colors.white10 : Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: _searchFocusNode.hasFocus ? primary : Colors.transparent, width: 2),
              boxShadow: [if (_searchFocusNode.hasFocus) BoxShadow(color: primary.withOpacity(0.15), blurRadius: 12)],
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (v) => _applyFilters(),
              decoration: InputDecoration(
                hintText: "Search business name...",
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
          // Custom Date Range Trigger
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
                    "${DateFormat('dd MMM').format(_selectedStartDate ?? DateTime.now())} - ${DateFormat('dd MMM yyyy').format(_selectedEndDate ?? DateTime.now())}",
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
        initialStart: _selectedStartDate ?? DateTime.now(),
        initialEnd: _selectedEndDate ?? DateTime.now(),
        role: 'enrollment_team',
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
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: ['All Types', 'Active', 'Pending', 'Verified'].map((status) {
            final isSelected = _selectedStatus == status;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(status, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                selected: isSelected,
                onSelected: (val) { if(val) setState(() { _selectedStatus = status; _applyFilters(); }); },
                selectedColor: primary,
                labelStyle: TextStyle(color: isSelected ? Colors.white : primary),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // Rule 5: Modern Staggered List
  Widget _buildFboList(Color primary, Map<String, Color> roleColors) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        itemCount: _filteredFboList.length,
        itemBuilder: (context, index) {
          final fbo = _filteredFboList[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(
                child: _buildFBOCard(fbo, roleColors, primary),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFBOCard(Map<String, dynamic> fbo, Map<String, Color> roleColors, Color primary) {
    final status = (fbo['status'] ?? 'pending').toString();
    final statusColor = _getStatusColor(status);
    final ownerName = fbo['contactPerson']?['name'] ?? fbo['ownerName'] ?? 'N/A';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : AppColors.borderColor),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(fbo['businessName']?.toString() ?? 'Unnamed',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    _statusBadge(status, statusColor),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Owner: $ownerName', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
                Row(
                  children: [
                    _detailItem('LOCATION', fbo['address']?['city']?.toString() ?? 'N/A'),
                    _detailItem('PHONE', fbo['contactPerson']?['phone']?.toString() ?? 'N/A'),
                  ],
                ),
              ],
            ),
          ),
          // View Action
          InkWell(
            onTap: () => _showFBODetails(fbo, primary),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: _isDarkMode ? Colors.white10 : AppColors.borderColor)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.visibility_outlined, size: 16, color: primary),
                  const SizedBox(width: 8),
                  Text('VIEW PROFILE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primary, letterSpacing: 0.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
    child: Text(status.toUpperCase(), style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color)),
  );

  Widget _detailItem(String label, String value) => Expanded(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 8, color: Colors.grey, fontWeight: FontWeight.bold)),
      Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1),
    ]),
  );

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active': return Colors.green;
      case 'pending': return Colors.orange;
      case 'verified': return Colors.blue;
      default: return Colors.grey;
    }
  }

  Widget _buildShimmerLoading() => ListView.builder(
    padding: const EdgeInsets.all(20),
    itemCount: 4,
    itemBuilder: (_, __) => Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: Container(height: 120, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))),
    ),
  );

  void _showFBODetails(Map<String, dynamic> fbo, Color primary) {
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
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Text('FBO Profile Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(height: 30),
            _detailRow('Business', fbo['businessName']),
            _detailRow('Owner', fbo['contactPerson']?['name']),
            _detailRow('Email', fbo['contactPerson']?['email']),
            _detailRow('Status', fbo['status']?.toString().toUpperCase()),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String l, dynamic v) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(l, style: const TextStyle(color: Colors.grey)),
      Text(v?.toString() ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold)),
    ]),
  );
}


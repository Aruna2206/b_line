import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/collection_api_service.dart';
import '../../app_error_widget.dart'; // Requirement 13
import '../../CustomDateRangePicker.dart'; // Your custom picker

class AssignedFBOScreen extends StatefulWidget {
  const AssignedFBOScreen({super.key});

  @override
  State<AssignedFBOScreen> createState() => _AssignedFBOScreenState();
}

class _AssignedFBOScreenState extends State<AssignedFBOScreen> {
  // State variables
  bool _isLoading = true;
  bool _isDarkMode = false;
  List<dynamic> _assignedFBOs = [];
  List<dynamic> _filteredFBOs = [];

  // Rule 2: Search & Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Rule 3: Strict Date Logic (Reset on every entry)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Filters
  String _selectedStatus = 'All';
  String _selectedCity = 'All Cities';

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Set 1st of month to today
    _loadAssignedFBOs();

    _searchFocusNode.addListener(() => setState(() {})); // Rule 2: Focus Glow
  }

  void _resetToDefaultDates() {
    final now = DateTime.now();
    _selectedStartDate = DateTime(now.year, now.month, 1);
    _selectedEndDate = now;
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _loadAssignedFBOs() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final result = await CollectionApiService.getAssignedFBOs();

      if (result['success'] == true) {
        final data = result['data'];
        List<dynamic> fbosList = [];

        if (data is Map && data.containsKey('fbos')) {
          fbosList = data['fbos'] ?? [];
        } else if (data is List) {
          fbosList = data;
        }

        // Map data safely without '!' operators
        _assignedFBOs = fbosList.map((f) {
          final fboMap = Map<String, dynamic>.from(f);
          return {
            ...fboMap,
            'id': (fboMap['fboId'] ?? fboMap['id'] ?? '').toString(),
            'businessName': (fboMap['businessName'] ?? 'Unknown Business').toString(),
            'ownerName': (fboMap['contactPerson']?['name'] ?? fboMap['ownerName'] ?? 'Unknown Owner').toString(),
            'phone': (fboMap['contactPerson']?['phone'] ?? fboMap['phone'] ?? 'N/A').toString(),
            'city': (fboMap['address']?['city'] ?? fboMap['city'] ?? 'Unknown').toString(),
            'status': (fboMap['status'] ?? 'pending').toString(),
            'createdAt': (fboMap['createdAt'] ?? fboMap['assignedDate']).toString(),
          };
        }).toList();

        _applyFilters();
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredFBOs = _assignedFBOs.where((fbo) {
        // 1. Search Filter
        final query = _searchController.text.toLowerCase();
        bool matchesSearch = query.isEmpty ||
            fbo['businessName'].toLowerCase().contains(query) ||
            fbo['ownerName'].toLowerCase().contains(query) ||
            fbo['city'].toLowerCase().contains(query);

        // 2. Status Filter
        bool matchesStatus = _selectedStatus == 'All' ||
            fbo['status'].toString().toLowerCase() == _selectedStatus.toLowerCase();

        // 3. City Filter
        bool matchesCity = _selectedCity == 'All Cities' ||
            fbo['city'].toString().toLowerCase() == _selectedCity.toLowerCase();

        // 4. Date Filter (Assignment Date)
        bool matchesDate = true;
        if (fbo['createdAt'] != null && fbo['createdAt'] != "null") {
          final fDate = DateTime.parse(fbo['createdAt']);
          if (fDate.isBefore(_selectedStartDate!) || fDate.isAfter(_selectedEndDate!.add(const Duration(days: 1)))) {
            matchesDate = false;
          }
        }

        return matchesSearch && matchesStatus && matchesCity && matchesDate;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Role themed: Collection Team = Green
    final colors = AppColors.getRoleColors('collection_team');
    final primary = colors['primary'] ?? Colors.green;
    final lightPrimary = colors['light'] ?? Colors.green.shade50;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          backgroundColor: primary,
          elevation: 0,
          centerTitle: true,
          title: const Text('My Assigned FBOs', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Header
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Action Section & Custom Picker
            _buildActionSection(primary),

            // Rule 4: Centered Quick Filters
            _buildCenteredFilters(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadAssignedFBOs,
                color: primary,
                child: _isLoading
                    ? _buildShimmerLoading()
                    : _filteredFBOs.isEmpty
                        ? AppErrorWidget(
                            type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound,
                            onRetry: _loadAssignedFBOs,
                          )
                        : _buildFboList(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Standalone Header with Countup
  Widget _buildStatsHeader(Color bgColor, Color primary) {
    int activeCount = _filteredFBOs.where((f) => f['status'] == 'active').length;
    int pendingCount = _filteredFBOs.where((f) => f['status'] == 'pending').length;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem("ASSIGNED", _filteredFBOs.length.toDouble(), primary),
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
            begin: 0,
            end: val,
            duration: const Duration(seconds: 1),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
          ),
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
        ],
      );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2 & 3: Glow Search & Custom Date Picker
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
                hintText: "Search name, phone, or city...",
                prefixIcon: Icon(Icons.search, color: _searchFocusNode.hasFocus ? primary : Colors.grey),
                border: InputBorder.none,
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: Colors.grey[200], shape: BoxShape.circle),
                          child: const Icon(Icons.close, size: 12, color: Colors.black),
                        ),
                        onPressed: () {
                          _searchController.clear();
                          _applyFilters();
                        },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Custom Calendar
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
                  Icon(Icons.calendar_today_rounded, color: primary, size: 18),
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
        initialStart: _selectedStartDate!,
        initialEnd: _selectedEndDate!,
        role: 'collection_team',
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

  // Rule 4: Centered Quick Filters
  Widget _buildCenteredFilters(Color primary) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: _buildSimpleDropdown('Status', _selectedStatus, ['All', 'Active', 'Pending'], (v) => setState(() { _selectedStatus = v!; _applyFilters(); }))),
          const SizedBox(width: 12),
          Expanded(child: _buildSimpleDropdown('City', _selectedCity, ['All Cities', ..._getUniqueCities()], (v) => setState(() { _selectedCity = v!; _applyFilters(); }))),
        ],
      ),
    );
  }

  Widget _buildSimpleDropdown(String label, String value, List<String> items, Function(String?) onCh) {
    return DropdownButtonFormField<String>(
      value: value,
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12)))).toList(),
      onChanged: onCh,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Rule 5: Modern Staggered Animated Cards (Side Entrance)
  Widget _buildFboList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filteredFBOs.length,
        itemBuilder: (context, index) {
          final fbo = _filteredFBOs[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              horizontalOffset: 50.0, // Side-to-side entrance
              child: FadeInAnimation(child: _modernFBOCard(fbo, primary)),
            ),
          );
        },
      ),
    );
  }

  Widget _modernFBOCard(Map<String, dynamic> fbo, Color primary) {
    final status = fbo['status'].toString().toUpperCase();
    final statusColor = status == 'ACTIVE' ? Colors.green : Colors.orange;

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
                  backgroundColor: primary.withOpacity(0.1),
                  child: Icon(Icons.storefront_rounded, color: primary),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fbo['businessName'], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      Text("ID: #${fbo['id'].toString().substring(0, 5)}", style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                    ],
                  ),
                ),
                _badge(status, statusColor),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _detailItem(Icons.person_outline, "OWNER", fbo['ownerName']),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _detailItem(Icons.phone_android_rounded, "PHONE", fbo['phone'])),
                    Expanded(child: _detailItem(Icons.location_on_outlined, "CITY", fbo['city'])),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          InkWell(
            onTap: () => _showDetailsSheet(fbo, primary),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.visibility_outlined, size: 16, color: primary),
                  const SizedBox(width: 8),
                  Text("VIEW FULL DETAILS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primary, letterSpacing: 0.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailItem(IconData icon, String label, String value) => Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey),
          const SizedBox(width: 6),
          Text("$label: ", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      );

  Widget _badge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
        child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
      );

  Widget _buildShimmerLoading() => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (_, __) => Shimmer.fromColors(
          baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
          highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
          child: Container(height: 160, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
        ),
      );

  List<String> _getUniqueCities() {
    return _assignedFBOs.map((f) => f['city'].toString()).toSet().toList()..sort();
  }

  void _showDetailsSheet(Map<String, dynamic> fbo, Color primary) {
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
            const Text("FBO Assignment Profile", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(height: 30),
            _row("Business Name", fbo['businessName']),
            _row("Owner/Manager", fbo['ownerName']),
            _row("Phone Number", fbo['phone']),
            _row("City/Town", fbo['city']),
            _row("Registered Address", fbo['address']?['street']),
            _row("Current Status", fbo['status'].toString().toUpperCase()),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text("CLOSE"))),
          ],
        ),
      ),
    );
  }

  Widget _row(String l, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: const TextStyle(color: Colors.grey)), Text(v, style: const TextStyle(fontWeight: FontWeight.bold))]),
      );
}

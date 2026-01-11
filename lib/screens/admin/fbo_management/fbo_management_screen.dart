import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';
import '../../app_error_widget.dart';
import '../../CustomDateRangePicker.dart'; // Your custom picker
import './add_edit_fbo_screen.dart';
import './fbo_detail_screen.dart';

class FboManagementScreen extends StatefulWidget {
  const FboManagementScreen({super.key});

  @override
  State<FboManagementScreen> createState() => _FboManagementScreenState();
}

class _FboManagementScreenState extends State<FboManagementScreen> {
  // Data State
  List<dynamic> _allFBOs = [];
  List<dynamic> _filteredFBOs = [];
  Map<String, String> _collectorMap = {}; 
  bool _isLoading = true;
  bool _isDarkMode = false;
  
  // Rule 2: Search & Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  // Rule 4: Centered Filters
  String _selectedStatus = 'All';

  // Rule 3: Strict Date Logic (Reset on every init)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Dynamic Stats
  int _totalCount = 0;
  int _activeCount = 0;
  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Always default to current month
    _initialDataLoad();
    
    _searchFocusNode.addListener(() => setState(() {})); // For Glow Effect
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

  Future<void> _initialDataLoad() async {
    setState(() => _isLoading = true);
    await _fetchCollectors();
    await _fetchFBOs();
  }

  Future<void> _fetchCollectors() async {
    try {
      final collectors = await AdminApiService.getAllCollectors();
      for (var c in collectors) {
        _collectorMap[c['userId'].toString()] = c['name'].toString();
      }
    } catch (e) { debugPrint("Collector Map Error: $e"); }
  }

  Future<void> _fetchFBOs() async {
    try {
      final result = await AdminApiService.getFBOs(page: 1, limit: 200);
      if (result['success'] == true) {
        _allFBOs = result['data'] ?? [];
        _applyFiltersAndCalculateStats();
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFiltersAndCalculateStats() {
    setState(() {
      _filteredFBOs = _allFBOs.where((fbo) {
        // Search Filter
        final query = _searchController.text.toLowerCase();
        final bizName = (fbo['businessName'] ?? '').toString().toLowerCase();
        final matchesSearch = query.isEmpty || bizName.contains(query);

        // Status Filter
        final status = (fbo['status'] ?? 'Active').toString();
        bool matchesStatus = _selectedStatus == 'All' || status.toLowerCase() == _selectedStatus.toLowerCase();

        // Date Filter
        bool matchesDate = true;
        if (fbo['createdAt'] != null) {
          final fboDate = DateTime.parse(fbo['createdAt'].toString());
          if (fboDate.isBefore(_selectedStartDate!) || fboDate.isAfter(_selectedEndDate!.add(const Duration(days: 1)))) {
            matchesDate = false;
          }
        }
        return matchesSearch && matchesStatus && matchesDate;
      }).toList();

      // Rule 1: Calculate counts based on filtered data
      _totalCount = _filteredFBOs.length;
      _activeCount = _filteredFBOs.where((f) => f['status'].toString().toLowerCase() == 'active').length;
      _pendingCount = _filteredFBOs.where((f) => f['status'].toString().toLowerCase() == 'pending').length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.adminPrimary;
    final lightPrimary = AppColors.adminLight;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          backgroundColor: primary,
          elevation: 0,
          title: const Text('FBO Management', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_business_rounded, color: Colors.white),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditFboScreen())).then((_) => _fetchFBOs()),
            )
          ],
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box with Countup
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Date Picker
            _buildActionSection(primary),

            // Rule 4: Centered Status Filters
            _buildCenteredFilters(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchFBOs,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredFBOs.isEmpty
                    ? AppErrorWidget(type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound)
                    : _buildFboList(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Separate Stats Box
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
          _statItem("TOTAL FBO", _totalCount.toDouble(), primary),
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
              border: Border.all(
                color: _searchFocusNode.hasFocus ? primary : Colors.transparent, 
                width: 2
              ),
              boxShadow: [if(_searchFocusNode.hasFocus) BoxShadow(color: primary.withOpacity(0.15), blurRadius: 12)],
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (v) => _applyFiltersAndCalculateStats(),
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
                      onPressed: () { _searchController.clear(); _applyFiltersAndCalculateStats(); },
                    ) 
                  : null,
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Custom Date Range (Dashboard Style)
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
        _applyFiltersAndCalculateStats();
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
          children: ['All', 'Active', 'Inactive', 'Pending'].map((status) {
            final isSelected = _selectedStatus == status;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(status, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                selected: isSelected,
                onSelected: (val) { if(val) setState(() { _selectedStatus = status; _applyFiltersAndCalculateStats(); }); },
                selectedColor: primary,
                labelStyle: TextStyle(color: isSelected ? Colors.white : primary),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // Rule 5: Modern Staggered Animated Cards
  Widget _buildFboList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filteredFBOs.length,
        itemBuilder: (context, index) {
          final fbo = _filteredFBOs[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 400),
            child: SlideAnimation(
              verticalOffset: 30.0,
              child: FadeInAnimation(child: _modernFboCard(fbo, primary)),
            ),
          );
        },
      ),
    );
  }

  Widget _modernFboCard(Map<String, dynamic> fbo, Color primary) {
    final status = (fbo['status'] ?? 'Active').toString().toUpperCase();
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
                  child: Icon(Icons.business_rounded, color: primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fbo['businessName'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      Text(fbo['contactPerson']?['email'] ?? 'No Email', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _fboMetric("PHONE", fbo['contactPerson']?['phone'] ?? 'N/A'),
                    _fboMetric("JOINED", _formatDate(fbo['createdAt'])),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, size: 14, color: Colors.grey),
                    const SizedBox(width: 6),
                    Text("AGENT: ", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey[600])),
                    Text(_getCollectorName(fbo), style: TextStyle(fontSize: 12, color: primary, fontWeight: FontWeight.w900)),
                  ],
                )
              ],
            ),
          ),
          const Divider(height: 1),
          Row(
            children: [
              _actionBtn(Icons.visibility_outlined, "View", Colors.blue, () => Navigator.push(context, MaterialPageRoute(builder: (_) => FboDetailScreen(fbo: fbo)))),
              _actionBtn(Icons.edit_outlined, "Edit", primary, () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditFboScreen(fbo: fbo))).then((_) => _fetchFBOs())),
              _actionBtn(Icons.delete_outline, "Delete", Colors.redAccent, () => _deleteFbo(fbo['fboId'])),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fboMetric(String label, String val) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
      Text(val, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
    ],
  );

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
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    ),
  );

  Widget _badge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
    child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
  );

  // Shimmer
  Widget _buildShimmerLoading() => Shimmer.fromColors(
    baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
    highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
    child: ListView.builder(itemCount: 4, itemBuilder: (_, __) => Container(height: 160, margin: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)))),
  );

  // Helpers
  String _formatDate(dynamic date) {
    if (date == null) return "N/A";
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(date.toString())); } catch (_) { return "N/A"; }
  }

  String _getCollectorName(dynamic fbo) {
    if (fbo['assignedCollectors'] != null && (fbo['assignedCollectors'] as List).isNotEmpty) {
      final id = fbo['assignedCollectors'].first.toString();
      return _collectorMap[id] ?? 'Agent: $id';
    }
    return 'Unassigned';
  }

  Future<void> _deleteFbo(String id) async {
    final confirm = await showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Delete FBO"), content: const Text("Are you sure? This action is permanent."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: const Text("Delete")),
      ],
    ));
    if (confirm == true) {
      final res = await AdminApiService.deleteFBO(id);
      if (res['success']) _fetchFBOs();
    }
  }
}

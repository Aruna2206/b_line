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

class AdminTripTrackingScreen extends StatefulWidget {
  const AdminTripTrackingScreen({super.key});

  @override
  State<AdminTripTrackingScreen> createState() => _AdminTripTrackingScreenState();
}

class _AdminTripTrackingScreenState extends State<AdminTripTrackingScreen> {
  // State Variables
  bool _isDarkMode = false;
  bool _isLoading = true;
  List<dynamic> _allTrips = [];
  List<dynamic> _filteredTrips = [];
  Map<String, dynamic> _execPerformance = {};

  String _statusFilter = 'all';
  String _execFilter = 'all';

  // Rule 2: Search & Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Rule 3: Strict Date Logic (Reset on every open)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Dynamic Stats (Calculated based on filtered data)
  double _totalKm = 0;
  double _totalKg = 0;
  int _activeTrips = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Always default to current month
    _loadTrips();

    _searchFocusNode.addListener(() => setState(() {})); // Rule 2: Focus Glow
  }

  // Rule 3: Reset to 1st of current month
  void _resetToDefaultDates() {
    final now = DateTime.now();
    _selectedStartDate = DateTime(now.year, now.month, 1);
    _selectedEndDate = DateTime(now.year, now.month + 1, 0);
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _loadTrips() async {
    setState(() => _isLoading = true);
    final res = await AdminApiService.getAllTrips(limit: 200);
    if (res['success']) {
      _allTrips = res['data']['trips'] ?? [];
      _calculatePerformance(_allTrips);
      _applyFilters();
    }
    setState(() => _isLoading = false);
  }

  void _calculatePerformance(List<dynamic> trips) {
    Map<String, dynamic> stats = {};
    for (var trip in trips) {
      String id = trip['collectorId'] ?? 'Unknown';
      if (!stats.containsKey(id)) {
        stats[id] = {
          'name': trip['collectorName'] ?? 'Unknown',
          'totalTrips': 0,
          'km': 0.0,
          'kg': 0.0,
        };
      }
      stats[id]['totalTrips']++;
      stats[id]['km'] += (trip['totalKmTraveled'] ?? 0.0);
      stats[id]['kg'] += (trip['totalQuantityCollected'] ?? 0.0);
    }
    _execPerformance = stats;
  }

  // Filter Logic: Updates Stats based on Search + Dates + Filter
  void _applyFilters() {
    double tempKm = 0;
    double tempKg = 0;

    _filteredTrips = _allTrips.where((t) {
      // Status Filter
      bool matchStatus = _statusFilter == 'all' || 
          (_statusFilter == 'ongoing' ? t['status'] == 'in_progress' : t['status'] == 'completed');
      
      // Executive Filter
      bool matchExec = _execFilter == 'all' || t['collectorId'] == _execFilter;

      // Rule 2: Search Filter
      final query = _searchController.text.toLowerCase();
      bool matchSearch = query.isEmpty || 
          (t['collectorName'] ?? '').toString().toLowerCase().contains(query) ||
          (t['vehicleNumber'] ?? '').toString().toLowerCase().contains(query);

      // Rule 3: Date Filter
      bool matchDate = true;
      if (t['startTime'] != null) {
        final tripDate = DateTime.parse(t['startTime'].toString());
        if (tripDate.isBefore(_selectedStartDate!) || tripDate.isAfter(_selectedEndDate!.add(const Duration(days: 1)))) {
          matchDate = false;
        }
      }

      return matchStatus && matchExec && matchSearch && matchDate;
    }).toList();

    // Calculate dynamic totals for stats header
    for (var t in _filteredTrips) {
      tempKm += (t['totalKmTraveled'] ?? 0.0);
      tempKg += (t['totalQuantityCollected'] ?? 0.0);
    }

    setState(() {
      _totalKm = tempKm;
      _totalKg = tempKg;
      _activeTrips = _filteredTrips.where((t) => t['status'] == 'in_progress').length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.getRoleColors('admin');
    final primary = colors['primary']!;
    final lightPrimary = colors['light']!;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          backgroundColor: primary,
          elevation: 0,
          title: const Text("Trip Tracking", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),

          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box (Independent of AppBar)
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Date Picker
            _buildActionSection(primary),

            // Rule 4: Centered Dropdown Filters
            _buildCenteredFilters(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadTrips,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredTrips.isEmpty
                    ? AppErrorWidget(type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound)
                    : _buildMainContent(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Separated Stats Card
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
          Expanded(child: _statItem("TOTAL KM", _totalKm, primary)),
          _divider(),
          Expanded(child: _statItem("TOTAL KG", _totalKg, Colors.green)),
          _divider(),
          Expanded(child: _statItem("ONGOING", _activeTrips.toDouble(), Colors.orange)),
        ],
      ),
    );
  }

  Widget _statItem(String label, double val, Color color) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Countup(
          begin: 0, end: val, duration: const Duration(seconds: 1),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
      ),
    ],
  );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2 & 3: Glow Search & Custom Calendar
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
                hintText: "Search Collector or Vehicle...",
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
          // Rule 3: Custom Date Picker Trigger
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
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        "${_selectedStartDate == null ? "" : DateFormat('dd MMM').format(_selectedStartDate!)} - ${DateFormat('dd MMM yyyy').format(_selectedEndDate!)}",
                        style: TextStyle(fontWeight: FontWeight.bold, color: primary),
                      ),
                    ),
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

  // Rule 4: Centered Dropdown Filters
  Widget _buildCenteredFilters(Color primary) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: _filterDropdown('Status', _statusFilter, ['all', 'ongoing', 'completed'], (v) => setState(() { _statusFilter = v!; _applyFilters(); }))),
          const SizedBox(width: 12),
          Expanded(child: _filterDropdown(
            'Executive', 
            _execFilter, 
            ['all', ..._execPerformance.keys], 
            (v) => setState(() { _execFilter = v!; _applyFilters(); }),
            displayMapper: (id) => id == 'all' ? 'All' : (_execPerformance[id]?['name'] ?? id),
          )),
        ],
      ),
    );
  }

  Widget _filterDropdown(String label, String value, List<String> items, Function(String?) onCh, {String Function(String)? displayMapper}) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      value: value,
      items: items.map((e) {
        final text = displayMapper != null ? displayMapper(e) : e;
        return DropdownMenuItem(
          value: e, 
          child: Text(
            text.toUpperCase(), 
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          )
        );
      }).toList(),
      onChanged: onCh,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // Rule 5: Modern Trip List & Performance (Staggered Animations)
  Widget _buildMainContent(Color primary) {
    return SingleChildScrollView(
      child: AnimationLimiter(
        child: Column(
          children: AnimationConfiguration.toStaggeredList(
            duration: const Duration(milliseconds: 500),
            childAnimationBuilder: (w) => SlideAnimation(verticalOffset: 30, child: FadeInAnimation(child: w)),
            children: [
              _sectionHeader("Executive Performance", Icons.insights_rounded, primary),
              _buildExecScroll(primary),
              _sectionHeader("Recent Trip Records", Icons.history_rounded, primary),
              _buildTripList(primary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExecScroll(Color primary) {
    return SizedBox(
      height: 140,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _execPerformance.length,
        itemBuilder: (context, index) {
          final data = _execPerformance.values.elementAt(index);
          return Container(
            width: 180,
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: primary.withOpacity(0.1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(data['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14), maxLines: 1),
                const SizedBox(height: 8),
                _miniMetric(Icons.route, "${data['km'].toInt()} KM"),
                _miniMetric(Icons.scale, "${data['kg'].toInt()} KG"),
                _miniMetric(Icons.local_shipping, "${data['totalTrips']} Trips"),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTripList(Color primary) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _filteredTrips.length,
      itemBuilder: (context, index) {
        final trip = _filteredTrips[index];
        final isOngoing = trip['status'] == 'in_progress';
        final statusColor = isOngoing ? Colors.orange : Colors.green;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
            border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(backgroundColor: statusColor.withOpacity(0.1), child: Icon(Icons.local_shipping, color: statusColor)),
            title: Text(trip['collectorName'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Vehicle: ${trip['vehicleNumber']}", style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                Text("${trip['totalKmTraveled'] ?? 0} KM Traveled", style: TextStyle(color: primary, fontWeight: FontWeight.bold, fontSize: 11)),
              ],
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("${trip['totalQuantityCollected']} KG", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                  child: Text(isOngoing ? "ONGOING" : "DONE", style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _miniMetric(IconData icon, String val) => Row(children: [
    Icon(icon, size: 12, color: Colors.grey),
    const SizedBox(width: 6),
    Text(val, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
  ]);

  Widget _sectionHeader(String t, IconData i, Color c) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(children: [Icon(i, size: 18, color: c), const SizedBox(width: 8), Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))]),
  );

  Widget _buildShimmerLoading() => Shimmer.fromColors(
    baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
    highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
    child: ListView.builder(itemCount: 5, itemBuilder: (_, __) => Container(height: 100, margin: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)))),
  );
}


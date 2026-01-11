import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/vendor_api_service.dart';
import '../../app_error_widget.dart';
import '../../CustomDateRangePicker.dart';

class MyCollectionsScreen extends StatefulWidget {
  const MyCollectionsScreen({super.key});

  @override
  State<MyCollectionsScreen> createState() => _MyCollectionsScreenState();
}

class _MyCollectionsScreenState extends State<MyCollectionsScreen> {
  bool _isLoading = true;
  bool _isDarkMode = false;
  List<dynamic> _collections = [];
  List<dynamic> _filteredCollections = [];

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  DateTime? _startDate;
  DateTime? _endDate;

  double _totalVolume = 0;
  double _totalAmount = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); 
    _fetchCollections();
    _searchFocusNode.addListener(() => setState(() {}));
  }

  // Rule 3: Strict Date Logic (Synced with Website: 1st of month to end of month)
  void _resetToDefaultDates() {
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  // --- REWRITTEN FETCH LOGIC ---
  Future<void> _fetchCollections({bool silent = false}) async {
  if (!silent) {
    setState(() => _isLoading = true);
    print('🔄 STARTING _fetchCollections()');
  }
  
  try {
    // Debug: Print current dates
    print('📅 Current date range:');
    print('   _startDate: $_startDate');
    print('   _endDate: $_endDate');
    print('   Local time: ${DateTime.now()}');
    print('   UTC time: ${DateTime.now().toUtc()}');

    // FIX: Ensure UTC ISO strings without extra characters
    final String startStr = _startDate!.toUtc().toIso8601String();
    final String endStr = _endDate!.toUtc().toIso8601String();

    print('📤 Sending to API:');
    print('   startStr: $startStr');
    print('   endStr: $endStr');

    final result = await VendorApiService.getCollections(
      startDate: startStr,
      endDate: endStr,
    );

    print('📥 Received API Response:');
    print('   success: ${result['success']}');
    print('   error: ${result['error']}');
    print('   data length: ${result['data']?.length ?? 0}');
    
    if (result['data'] != null && result['data'] is List) {
      print('   Sample first item (if exists): ${result['data'].isNotEmpty ? result['data'][0] : "No items"}');
    }

    if (result['success'] == true) {
      print('✅ API call successful, updating UI');
      setState(() {
        _collections = result['data'] ?? [];
        _applyFilters();
        _isLoading = false;
      });
      print('✅ UI updated with ${_collections.length} collections');
    } else {
      print('❌ API returned success: false');
      print('❌ Error message: ${result['error']}');
      setState(() => _isLoading = false);
    }
  } catch (e, stackTrace) {
    print('💥 EXCEPTION in _fetchCollections:');
    print('   Error: $e');
    print('   Stack trace: $stackTrace');
    setState(() => _isLoading = false);
  }
}


  void _applyFilters() {
    setState(() {
      final query = _searchController.text.toLowerCase();
      _filteredCollections = _collections.where((c) {
        final collector = (c['collectorName'] ?? '').toString().toLowerCase();
        final id = (c['collectionId'] ?? '').toString().toLowerCase();
        return query.isEmpty || collector.contains(query) || id.contains(query);
      }).toList();

      _totalVolume = 0; _totalAmount = 0;
      for (var c in _filteredCollections) {
        _totalVolume += (double.tryParse(c['quantityCollected']?.toString() ?? '0') ?? 0);
        _totalAmount += (double.tryParse(c['totalAmount']?.toString() ?? '0') ?? 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final roleColors = AppColors.getRoleColors('fbo');
    final primary = roleColors['primary'] ?? Colors.orange;
    final lightPrimary = roleColors['light'] ?? Colors.orange.shade50;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          backgroundColor: primary,
          elevation: 0,
          title: const Text('Collections', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Picker
            _buildActionSection(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _fetchCollections(silent: true),
                color: primary,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredCollections.isEmpty
                    ? AppErrorWidget(
                        type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound,
                        onRetry: _fetchCollections,
                      )
                    : _buildCollectionList(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Stats Header
  Widget _buildStatsHeader(Color bgColor, Color primary) {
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
          _statItem("VOLUME", _totalVolume, primary, suffix: " kg"),
          _divider(),
          _statItem("VALUE", _totalAmount, Colors.green, prefix: "₹"),
          _divider(),
          _statItem("RECORDS", _filteredCollections.length.toDouble(), Colors.blue),
        ],
      ),
    );
  }

  Widget _statItem(String label, double val, Color color, {String prefix = "", String suffix = ""}) => Column(
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (prefix.isNotEmpty) Text(prefix, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
          Countup(begin: 0, end: val, duration: const Duration(seconds: 1), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
          if (suffix.isNotEmpty) Text(suffix, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
      Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
    ],
  );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2 & 5: Glow Search & Staggered Cards
  Widget _buildActionSection(Color primary) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                hintText: "Search Collector or ID...",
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
          InkWell(
            onTap: () => _openCustomPicker(primary),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: primary.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: primary.withOpacity(0.1))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.calendar_today_rounded, color: primary, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    "${DateFormat('dd MMM').format(_startDate!)} - ${DateFormat('dd MMM yyyy').format(_endDate!)}",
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

  Widget _buildCollectionList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _filteredCollections.length,
        itemBuilder: (context, index) {
          final item = _filteredCollections[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              horizontalOffset: 50.0,
              child: FadeInAnimation(child: _modernCollectionCard(item, primary)),
            ),
          );
        },
      ),
    );
  }

  Widget _modernCollectionCard(Map<String, dynamic> item, Color primary) {
    final status = (item['status'] ?? 'pending').toString().toLowerCase();
    final statusColor = status == 'paid' ? Colors.green : (status == 'pending' ? Colors.orange : Colors.blue);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(Icons.oil_barrel, color: primary)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(DateFormat('dd MMM yyyy').format(DateTime.parse(item['collectionDate'] ?? DateTime.now().toString())),
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      Text("ID: #${item['collectionId']?.toString().substring(0, 8)}", 
                          style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                    ],
                  ),
                ),
                _badge(status.toUpperCase(), statusColor),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _metric("VOLUME", "${item['quantityCollected']} kg", primary),
                _metric("GRADE", "${item['qualityGrade'] ?? 'N/A'}", Colors.teal),
                _metric("EARNED", "₹${item['totalAmount']}", Colors.green),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- HELPERS ---
  Widget _metric(String label, String val, Color color) => Column(children: [
    Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
    Text(val, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 14)),
  ]);

  Widget _badge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
    child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
  );

  Widget _buildShimmerLoading() => ListView.builder(
    padding: const EdgeInsets.all(16), itemCount: 4,
    itemBuilder: (_, __) => Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: Container(height: 150, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
    ),
  );

  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(initialStart: _startDate!, initialEnd: _endDate!, role: 'fbo'),
    );
    if (picked != null) {
      setState(() { _startDate = picked.start; _endDate = picked.end; });
      _fetchCollections();
    }
  }
}


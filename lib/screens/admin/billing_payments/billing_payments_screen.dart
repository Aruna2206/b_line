import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/collection_api_service.dart';
import '../../app_error_widget.dart';
import '../../CustomDateRangePicker.dart'; // Using your custom picker

class BillingPaymentsScreen extends StatefulWidget {
  const BillingPaymentsScreen({super.key});

  @override
  State<BillingPaymentsScreen> createState() => _BillingPaymentsScreenState();
}

class _BillingPaymentsScreenState extends State<BillingPaymentsScreen> {
  List<dynamic> _allBills = []; // Original data from API
  List<dynamic> _filteredBills = []; // Data shown after filters
  bool _isLoading = true;
  bool _isDarkMode = false;
  String _selectedStatus = 'all';

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Requirement 3: Strict Date Logic (Reset on every open)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Requirement: Dynamic totals based on filters
  double _filteredRevenue = 0;
  double _filteredPaid = 0;
  double _filteredPending = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Always default to current month
    _loadBills();
    
    _searchFocusNode.addListener(() {
      setState(() {}); // For border highlight glow
    });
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

  Future<void> _loadBills() async {
    setState(() => _isLoading = true);
    try {
      final res = await CollectionApiService.getBills();
      if (res['success'] == true) {
        _allBills = (res['data'] is List) ? res['data'] : (res['data']['bills'] ?? []);
        _applyFilters(); // This will calculate totals based on default dates
      }
    } catch (e) {
      debugPrint("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Logic to filter data AND update the count boxes at the top
  void _applyFilters() {
    double tempRev = 0;
    double tempPaid = 0;

    List<dynamic> results = _allBills.where((bill) {
      // 1. Search Filter
      final fboName = (bill['fboName'] ?? '').toString().toLowerCase();
      final billNo = (bill['billNumber'] ?? '').toString().toLowerCase();
      final query = _searchController.text.toLowerCase();
      final matchesSearch = query.isEmpty || fboName.contains(query) || billNo.contains(query);

      // 2. Status Filter
      final balance = double.tryParse(bill['totalBalance'].toString()) ?? 0;
      bool matchesStatus = true;
      if (_selectedStatus == 'paid') matchesStatus = balance <= 0;
      else if (_selectedStatus == 'pending') matchesStatus = balance > 0;

      // 3. Date Filter (Strict)
      bool matchesDate = true;
      if (bill['billDate'] != null) {
        final bDate = DateTime.parse(bill['billDate'].toString());
        // Normalize dates to ignore time
        final start = DateTime(_selectedStartDate!.year, _selectedStartDate!.month, _selectedStartDate!.day);
        final end = DateTime(_selectedEndDate!.year, _selectedEndDate!.month, _selectedEndDate!.day, 23, 59);
        if (bDate.isBefore(start) || bDate.isAfter(end)) matchesDate = false;
      }

      return matchesSearch && matchesStatus && matchesDate;
    }).toList();

    // Calculate totals ONLY for filtered data
    for (var bill in results) {
      tempRev += double.tryParse(bill['totalAmount'].toString()) ?? 0;
      tempPaid += double.tryParse(bill['totalPaid'].toString()) ?? 0;
    }

    setState(() {
      _filteredBills = results;
      _filteredRevenue = tempRev;
      _filteredPaid = tempPaid;
      _filteredPending = tempRev - tempPaid;
    });
  }

  @override
  Widget build(BuildContext context) {
    final roleColors = AppColors.getRoleColors('admin'); // Assume admin for this screen
    final primary = roleColors['primary']!;
    final lightPrimary = roleColors['light']!;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: primary,
          title: const Text("Billing & Payments", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box (Independent of AppBar)
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Calendar
            _buildActionSection(primary),

            // Rule 4: Middle Aligned Filters
            _buildFilterChips(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadBills,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredBills.isEmpty
                    ? AppErrorWidget(type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound)
                    : _buildBillList(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Requirement: Separated Stats Box with Countup
  Widget _buildStatsHeader(Color bgColor, Color primary) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem("REVENUE", _filteredRevenue, primary),
          _divider(),
          _statItem("COLLECTED", _filteredPaid, Colors.green),
          _divider(),
          _statItem("DUE", _filteredPending, Colors.redAccent),
        ],
      ),
    );
  }

  Widget _statItem(String label, double value, Color color) {
    return Column(
      children: [
        Countup(
          begin: 0, end: value, duration: const Duration(seconds: 1),
          prefix: "₹",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
      ],
    );
  }

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Requirement: Glow Search Bar + Custom Calendar Dialog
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
              border: Border.all(
                color: _searchFocusNode.hasFocus ? primary : Colors.transparent, 
                width: 2
              ),
              boxShadow: [
                if(_searchFocusNode.hasFocus) BoxShadow(color: primary.withOpacity(0.15), blurRadius: 12)
              ],
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (v) => _applyFilters(),
              decoration: InputDecoration(
                hintText: "Search bills...",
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
          // Using Custom Calendar Picker UI
          _buildDateRangeButton(primary),
        ],
      ),
    );
  }

  Widget _buildDateRangeButton(Color primary) {
    return InkWell(
      onTap: () => _openCustomPicker(primary),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: primary.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary.withOpacity(0.1)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today_rounded, size: 18, color: primary),
            const SizedBox(width: 12),
            Text(
              "${DateFormat('dd MMM').format(_selectedStartDate!)} - ${DateFormat('dd MMM yyyy').format(_selectedEndDate!)}",
              style: TextStyle(color: primary, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_drop_down, color: primary),
          ],
        ),
      ),
    );
  }

  // Requirement: Your Dashboard's Custom Picker Logic
  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(
        initialStart: _selectedStartDate!,
        initialEnd: _selectedEndDate!,
        role: 'admin', // Pass user role here
      ),
    );

    if (picked != null) {
      setState(() {
        _selectedStartDate = picked.start;
        _selectedEndDate = picked.end;
        _applyFilters(); // Re-calculate everything based on new dates
      });
    }
  }

  // Requirement: Centered Filters
  Widget _buildFilterChips(Color primary) {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: ['all', 'pending', 'paid'].map((f) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: ChoiceChip(
              label: Text(f.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              selected: _selectedStatus == f,
              onSelected: (val) { if(val) setState(() { _selectedStatus = f; _applyFilters(); }); },
              selectedColor: primary,
              labelStyle: TextStyle(color: _selectedStatus == f ? Colors.white : primary),
            ),
          )).toList(),
        ),
      ),
    );
  }

  // Requirement: Improved Modern Card Style with Staggered Animation
  Widget _buildBillList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filteredBills.length,
        itemBuilder: (context, index) {
          final bill = _filteredBills[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 400),
            child: SlideAnimation(
              verticalOffset: 30.0,
              child: FadeInAnimation(
                child: _modernCard(bill, primary),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _modernCard(Map<String, dynamic> bill, Color primary) {
    final balance = double.tryParse(bill['totalBalance'].toString()) ?? 0;
    bool isPaid = balance <= 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4))
        ],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: primary.withOpacity(0.1),
              child: Icon(Icons.receipt_long_rounded, color: primary),
            ),
            title: Text(bill['billNumber'] ?? "N/A", style: const TextStyle(fontWeight: FontWeight.w900)),
            subtitle: Text(bill['fboName'] ?? "N/A", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            trailing: _statusBadge(isPaid),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _metric("TOTAL", "₹${bill['totalAmount']}", Colors.blue),
                _metric("PAID", "₹${bill['totalPaid']}", Colors.green),
                _metric("DUE", "₹$balance", Colors.redAccent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String val, Color color) => Column(
    children: [
      Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
      const SizedBox(height: 4),
      Text(val, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 14)),
    ],
  );

  Widget _statusBadge(bool isPaid) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: isPaid ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(isPaid ? "PAID" : "PENDING", 
      style: TextStyle(color: isPaid ? Colors.green : Colors.orange, fontSize: 10, fontWeight: FontWeight.bold)),
  );

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
        highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
        child: Container(height: 140, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
      ),
    );
  }
}

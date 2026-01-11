import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/vendor_api_service.dart';
import '../../app_error_widget.dart'; // Rule 13
import '../../CustomDateRangePicker.dart'; // Custom Picker

class MyBillsScreen extends StatefulWidget {
  const MyBillsScreen({super.key});

  @override
  State<MyBillsScreen> createState() => _MyBillsScreenState();
}

class _MyBillsScreenState extends State<MyBillsScreen> {
  // --- STATE VARIABLES ---
  bool _isLoading = true;
  bool _isDarkMode = false;
  List<dynamic> _bills = [];
  List<dynamic> _filteredBills = [];

  // Rule 2: Search & Glow Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Rule 3: Strict Date Logic (Reset to current month)
  DateTime? _startDate;
  DateTime? _endDate;

  // Stats for Header
  double _totalBilledAmount = 0;
  int _totalStatements = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: 1st of month to end of month
    _fetchBills();
    
    _searchFocusNode.addListener(() => setState(() {})); // Rule 2: Glow Effect
  }

  void _resetToDefaultDates() {
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  // --- API LOGIC (Synced with Website) ---
  Future<void> _fetchBills({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      // MATCHING WEBSITE: UTC ISO strings
      final String startIso = _startDate!.toUtc().toIso8601String();
      final String endIso = _endDate!.toUtc().toIso8601String();

      final result = await VendorApiService.getBills(
        startDate: startIso,
        endDate: endIso,
      );

      if (result['success'] == true) {
        // Safe access matching website mapping
        final List data = result['data']?['bills'] ?? [];
        setState(() {
          _bills = data;
          _applyFilters();
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("API Error: $e");
      setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    setState(() {
      final query = _searchController.text.toLowerCase();
      _filteredBills = _bills.where((b) {
        final billNo = (b['billNumber'] ?? '').toString().toLowerCase();
        final status = (b['status'] ?? '').toString().toLowerCase();
        return query.isEmpty || billNo.contains(query) || status.contains(query);
      }).toList();

      // Rule 1: Dynamic Totals for Countup
      _totalBilledAmount = 0;
      for (var b in _filteredBills) {
        _totalBilledAmount += (double.tryParse(b['totalAmount']?.toString() ?? '0') ?? 0);
      }
      _totalStatements = _filteredBills.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Role based: Vendor = Orange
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
          title: const Text('Payment Statements', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Header Section
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Picker
            _buildActionSection(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _fetchBills(silent: true),
                color: primary,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredBills.isEmpty
                    ? AppErrorWidget(
                        type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound,
                        onRetry: _fetchBills,
                      )
                    : _buildBillsList(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Standalone Header with Countup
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
          _statItem("TOTAL STATEMENTS", _totalStatements.toDouble(), primary),
          _divider(),
          _statItem("TOTAL AMOUNT", _totalBilledAmount, Colors.green, prefix: "₹"),
        ],
      ),
    );
  }

  Widget _statItem(String label, double val, Color color, {String prefix = ""}) => Column(
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (prefix.isNotEmpty) Text(prefix, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color)),
          Countup(begin: 0, end: val, duration: const Duration(seconds: 1), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
      Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
    ],
  );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2: Search with Glow + Rule 3: Custom Date Picker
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
                hintText: "Search Bill No or Status...",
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
          // Rule 3: Date Trigger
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

  // Rule 5: Modern Side-Scrolling Staggered List
  Widget _buildBillsList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _filteredBills.length,
        itemBuilder: (context, index) {
          final bill = _filteredBills[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              horizontalOffset: 50.0, // Side-by-side entrance animation
              child: FadeInAnimation(
                child: _modernBillCard(bill, primary),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _modernBillCard(Map<String, dynamic> b, Color primary) {
    final status = (b['status'] ?? 'pending').toString().toLowerCase();
    final statusColor = status == 'paid' ? Colors.green : Colors.blue;
    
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
                CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(Icons.receipt_long, color: primary)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b['billNumber'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      Text("Date: ${DateFormat('dd MMM yyyy').format(DateTime.parse(b['billDate']))}", 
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
                _metric("PERIOD", "${_formatDateShort(b['dateFrom'])} - ${_formatDateShort(b['dateTo'])}", Colors.grey),
                _metric("TOTAL AMOUNT", "₹${b['totalAmount']}", Colors.green),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            onTap: () => _showBillDetails(b, primary),
            dense: true,
            leading: const Icon(Icons.info_outline, size: 18),
            title: const Text("Statement Overview", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            trailing: const Text("VIEW DETAILS", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blue)),
          )
        ],
      ),
    );
  }

  // --- HELPERS ---
  Widget _metric(String label, String val, Color color) => Column(children: [
    Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
    Text(val, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 13)),
  ]);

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
      child: Container(height: 150, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
    ),
  );

  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(
        initialStart: _startDate!,
        initialEnd: _endDate!,
        role: 'fbo',
      ),
    );
    if (picked != null) {
      setState(() { _startDate = picked.start; _endDate = picked.end; });
      _fetchBills();
    }
  }

  void _showBillDetails(Map<String, dynamic> b, Color primary) {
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
            const Text("Statement Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(height: 30),
            _row("Bill Number", b['billNumber']),
            _row("Billing Period", "${_formatDate(b['dateFrom'])} to ${_formatDate(b['dateTo'])}"),
            _row("Total Volume", "${b['totalVolume'] ?? 'N/A'} kg"),
            const Divider(height: 30),
            _row("Statement Total", "₹${b['totalAmount']}", isBold: true, color: Colors.green),
            _row("Paid Amount", "₹${b['totalPaid'] ?? '0'}", color: Colors.blue),
            _row("Net Balance", "₹${b['totalBalance'] ?? '0'}", isBold: true, color: Colors.red),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text("Close"))),
          ],
        ),
      ),
    );
  }

  Widget _row(String l, String v, {bool isBold = false, Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: const TextStyle(color: Colors.grey)), Text(v, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.bold, color: color))]),
  );

  String _formatDate(dynamic d) {
    if (d == null) return "N/A";
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); } catch (_) { return "N/A"; }
  }

  String _formatDateShort(dynamic d) {
    if (d == null) return "N/A";
    try { return DateFormat('dd MMM').format(DateTime.parse(d.toString())); } catch (_) { return "N/A"; }
  }
}































































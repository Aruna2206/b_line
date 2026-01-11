import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/collection_api_service.dart';
import '../../app_error_widget.dart'; // Rule 13
import '../../CustomDateRangePicker.dart'; // Your custom picker

class GenerateBillsScreen extends StatefulWidget {
  const GenerateBillsScreen({Key? key}) : super(key: key);

  @override
  State<GenerateBillsScreen> createState() => _GenerateBillsScreenState();
}

class _GenerateBillsScreenState extends State<GenerateBillsScreen> {
  // State variables
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isDarkMode = false;
  
  List<dynamic> _fbos = [];
  List<dynamic> _collectionsFound = [];
  List<dynamic> _generatedBillsHistory = [];
  Set<String> _selectedIds = {}; 

  // Rule 2: Focus Nodes for Glowing borders
  final FocusNode _fboFocusNode = FocusNode();
  String? _selectedFboId;

  // Rule 3: Strict Date Logic (Reset on every open)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Stats for Header (Dynamic)
  double _totalSelectedVol = 0;
  double _totalSelectedAmt = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Set 1st of month to today
    _loadInitialData();

    _fboFocusNode.addListener(() => setState(() {})); // Rule 2: Focus Glow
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

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        CollectionApiService.getAssignedFBOs(),
        CollectionApiService.getBills(),
      ]);

      if (mounted) {
        setState(() {
          _fbos = results[0]['data']?['fbos'] ?? [];
          final billData = results[1]['data'];
          _generatedBillsHistory = billData is Map ? (billData['bills'] ?? []) : [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Calculate dynamic stats for the header card
  void _calculateSelectedTotals() {
    double vol = 0;
    double amt = 0;
    final selectedItems = _collectionsFound.where((c) => _selectedIds.contains((c['collectionId'] ?? c['id']).toString()));
    for (var item in selectedItems) {
      vol += (double.tryParse(item['quantityCollected']?.toString() ?? '0') ?? 0);
      amt += (double.tryParse(item['totalAmount']?.toString() ?? '0') ?? 0);
    }
    setState(() {
      _totalSelectedVol = vol;
      _totalSelectedAmt = amt;
    });
  }

  Future<void> _handleSearch() async {
    if (_selectedFboId == null) {
      _showSnackBar("Select an FBO partner first", Colors.orange);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final res = await CollectionApiService.getMyCollections(
        fboId: _selectedFboId,
        startDate: _selectedStartDate?.toIso8601String(),
        endDate: _selectedEndDate?.toIso8601String(),
      );

      if (res['success']) {
        setState(() {
          _collectionsFound = res['data']['collections'] ?? [];
          _selectedIds.clear();
          _totalSelectedVol = 0;
          _totalSelectedAmt = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGenerateBill() async {
    if (_selectedIds.isEmpty) {
      _showSnackBar("Please select at least one collection", Colors.orange);
      return;
    }

    setState(() => _isSaving = true); // Use a saving state if you have one
    try {
      final fbo = _fbos.firstWhere((f) => f['fboId'] == _selectedFboId);
      final selectedItems = _collectionsFound.where((c) => _selectedIds.contains(c['collectionId'] ?? c['id'])).toList();
      
      double totalVol = 0;
      double totalAmt = 0;
      double totalPaid = 0;

      // Prepare sanitized collections list for backend BillCollection model
      List<Map<String, dynamic>> sanitizedCollections = selectedItems.map((c) {
        double vol = (c['quantityCollected'] ?? 0).toDouble();
        double amt = (c['totalAmount'] ?? 0).toDouble();
        double paid = (c['paymentDetails']?['amountPaid'] ?? 0).toDouble();
        
        totalVol += vol;
        totalAmt += amt;
        totalPaid += paid;

        return {
          "id": c['collectionId'] ?? c['id'],
          "date": c['collectionDate'],
          "volume": vol,
          "quality": c['displayQuality'],
          "rate": (c['pricePerKg'] ?? 0).toDouble(),
          "amount": amt,
          "paid": paid,
          "balance": amt - paid,
        };
      }).toList();

      // Change this call to match the updated Service parameter names
      final res = await CollectionApiService.createBill(
        fboId: _selectedFboId!,
        billNumber: "BILL-${DateTime.now().millisecondsSinceEpoch}",
        fboName: fbo['businessName'],
        fboAddress: fbo['address']?['street'] ?? 'N/A',
      dateFrom: (_selectedStartDate ?? DateTime.now()).toUtc().toIso8601String(),
dateTo: (_selectedEndDate ?? DateTime.now()).toUtc().toIso8601String(),
        collections: sanitizedCollections, // Matches backend model
        totalVolume: totalVol,
        totalAmount: totalAmt,
        totalPaid: totalPaid,
        totalBalance: totalAmt - totalPaid,
      );


      if (res['success']) {
        _showSnackBar("Bill Generated Successfully", Colors.green);
        _loadInitialData(); // Refresh history
        setState(() {
          _collectionsFound = [];
          _selectedIds.clear();
        });
      } else {
        _showSnackBar("Failed: ${res['error']}", Colors.red);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }


  @override
  Widget build(BuildContext context) {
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
          title: const Text("Generate Billing", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Header
            _buildStatsHeader(lightPrimary, primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadInitialData,
                child: _isLoading 
                  ? _buildShimmerLoading()
                  : AnimationLimiter(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        children: AnimationConfiguration.toStaggeredList(
                          duration: const Duration(milliseconds: 400),
                          childAnimationBuilder: (w) => SlideAnimation(horizontalOffset: 50, child: FadeInAnimation(child: w)),
                          children: [
                            _buildFilterCard(primary),
                            if (_collectionsFound.isNotEmpty) _buildResultsList(primary),
                            _sectionTitle("Generated History", Icons.history_rounded, primary),
                            _buildHistoryList(primary),
                            const SizedBox(height: 80),
                          ],
                        ),
                      ),
                    ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _selectedIds.isNotEmpty ? _buildFloatingGenerateBar(primary) : null,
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
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _statItem("SELECTED VOL", _totalSelectedVol, primary, suffix: " kg"),
          _divider(),
          _statItem("SELECTED VAL", _totalSelectedAmt, Colors.blue, prefix: "₹"),
          _divider(),
          _statItem("BILLS", _generatedBillsHistory.length.toDouble(), Colors.orange),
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

  // Rule 2 & 3: Glow Selector & Custom Calendar
  Widget _buildFilterCard(Color primary) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: Column(
        children: [
          _buildGlowDropdown(
            label: "Select FBO Partner",
            value: _selectedFboId,
            focusNode: _fboFocusNode,
            primary: primary,
            items: _fbos.map((f) => DropdownMenuItem<String>(value: f['fboId']?.toString(), child: Text(f['businessName']?.toString() ?? "N/A"))).toList(),
            onChanged: (val) => setState(() => _selectedFboId = val),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => _openCustomPicker(primary),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: primary.withOpacity(0.05), borderRadius: BorderRadius.circular(15), border: Border.all(color: primary.withOpacity(0.1))),
              child: Row(
                children: [
                  Icon(Icons.calendar_month, color: primary, size: 18),
                  const SizedBox(width: 10),
                  Text("${DateFormat('dd MMM').format(_selectedStartDate ?? DateTime.now())} - ${DateFormat('dd MMM yyyy').format(_selectedEndDate ?? DateTime.now())}",
                    style: TextStyle(fontWeight: FontWeight.bold, color: primary, fontSize: 13)),
                  const Spacer(),
                  const Icon(Icons.arrow_drop_down, color: Colors.grey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity, height: 48,
            child: ElevatedButton.icon(
              onPressed: _handleSearch,
              icon: const Icon(Icons.search_rounded),
              label: const Text("FIND UNBILLED RECORDS", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlowDropdown({required String label, required dynamic value, required FocusNode focusNode, required Color primary, required List<DropdownMenuItem<String>> items, required Function(String?) onChanged}) {
    bool hasFocus = focusNode.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white10 : Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: hasFocus ? primary : Colors.grey.shade300, width: hasFocus ? 2 : 1),
        boxShadow: [if (hasFocus) BoxShadow(color: primary.withOpacity(0.1), blurRadius: 10)],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButtonFormField<String>(
          focusNode: focusNode, value: value,
          hint: Text(label, style: const TextStyle(fontSize: 13)),
          items: items, onChanged: onChanged,
          decoration: const InputDecoration(border: InputBorder.none),
        ),
      ),
    );
  }

  // --- RESULTS SECTION ---
  Widget _buildResultsList(Color primary) {
    return Column(
      children: [
        _sectionTitle("Unbilled Records Found", Icons.inventory_2_rounded, primary),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _collectionsFound.length,
          itemBuilder: (context, index) {
            final c = _collectionsFound[index];
            final id = (c['collectionId'] ?? c['id']).toString();
            final isSelected = _selectedIds.contains(id);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: isSelected ? primary.withOpacity(0.05) : (_isDarkMode ? Colors.white10 : Colors.white),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isSelected ? primary : Colors.transparent),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
              ),
              child: CheckboxListTile(
                activeColor: primary,
                value: isSelected,
                onChanged: (v) {
                  setState(() { 
                    if (v == true) _selectedIds.add(id); 
                    else _selectedIds.remove(id); 
                    _calculateSelectedTotals();
                  });
                },
                title: Text(_formatDate(c['collectionDate']), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text("Weight: ${c['quantityCollected']}kg • Total: ₹${c['totalAmount']}", style: const TextStyle(fontSize: 12)),
              ),
            );
          },
        ),
      ],
    );
  }

  // --- HISTORY SECTION ---
  Widget _buildHistoryList(Color primary) {
    if (_generatedBillsHistory.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(20), child: Text("No billing history found.")));
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _generatedBillsHistory.length,
      itemBuilder: (context, index) {
        final bill = _generatedBillsHistory[index];
        final balance = (bill['totalBalance'] ?? 0).toDouble();

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: _isDarkMode ? Colors.white10 : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(Icons.receipt_long_rounded, color: primary)),
            title: Text(bill['billNumber'] ?? "N/A", style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${bill['fboName']}\n₹${bill['totalAmount']}"),
            trailing: Text(balance > 0 ? "DUE: ₹$balance" : "PAID", style: TextStyle(color: balance > 0 ? Colors.red : Colors.green, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
        );
      },
    );
  }

  Widget _buildFloatingGenerateBar(Color primary) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: _isDarkMode ? Colors.black : Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))]),
    child: ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(vertical: 16)),
      onPressed: _handleGenerateBill,
      child: Text("GENERATE BILL FOR ${_selectedIds.length} ITEMS", style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
    ),
  );

  // --- HELPERS ---
  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(initialStart: _selectedStartDate ?? DateTime.now(), initialEnd: _selectedEndDate ?? DateTime.now(), role: 'collection_team'),
    );
    if (picked != null) { setState(() { _selectedStartDate = picked.start; _selectedEndDate = picked.end; }); _handleSearch(); }
  }

  Widget _sectionTitle(String t, IconData i, Color c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Row(children: [Icon(i, size: 18, color: c), const SizedBox(width: 8), Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))]),
  );

  Widget _buildShimmerLoading() => ListView.builder(padding: const EdgeInsets.all(16), itemCount: 4, itemBuilder: (_, __) => Container(height: 100, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))));

  void _showSnackBar(String m, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: c, behavior: SnackBarBehavior.floating));

  String _formatDate(dynamic d) {
    if (d == null) return "N/A";
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); } catch (_) { return "N/A"; }
  }
}


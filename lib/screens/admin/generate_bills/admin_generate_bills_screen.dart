import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:open_file/open_file.dart';

import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';
import '../../../services/collection_api_service.dart';
import '../../app_error_widget.dart';
import '../../CustomDateRangePicker.dart';

class AdminGenerateBillsScreen extends StatefulWidget {
  const AdminGenerateBillsScreen({super.key});

  @override
  State<AdminGenerateBillsScreen> createState() => _AdminGenerateBillsScreenState();
}

class _AdminGenerateBillsScreenState extends State<AdminGenerateBillsScreen> {
  // State variables
  bool _isLoading = false;
  bool _isSearching = false;
  bool _isDarkMode = false;

  // Data
  List<dynamic> _fbos = [];
  List<dynamic> _executives = [];
  List<dynamic> _generatedBillsHistory = [];
  List<dynamic> _foundCollections = []; 
  Set<String> _selectedCollectionIds = {}; 
  Map<String, dynamic> _companySettings = {};

  // Rule 2: Focus for Glowing borders
  final FocusNode _fboFocusNode = FocusNode();
  final FocusNode _payerFocusNode = FocusNode();

  // Filters
  String? _selectedFboId;
  String? _selectedPayerId = 'all';
  
  // Rule 3: Date Logic (Reset to current month on init)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  // Stats
  double _totalSelectedVol = 0;
  double _totalSelectedAmt = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); 
    _loadInitialData();
    
    _fboFocusNode.addListener(() => setState(() {}));
    _payerFocusNode.addListener(() => setState(() {}));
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

  // 1. DATA LOADING (Kept from your old code)
  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        AdminApiService.getFBOs(limit: 1000), 
        AdminApiService.getUsers(limit: 1000),
        CollectionApiService.getBills(limit: 1000),
        AdminApiService.getSettings(),
      ]);

      if (mounted) {
        setState(() {
          _fbos = results[0]['data'] ?? [];
          final allUsers = results[1]['data'] as List? ?? [];
          _executives = allUsers.where((u) => u['role'] == 'admin' || u['role'] == 'collection_team').toList();
          
          final billData = results[2]['data'];
          _generatedBillsHistory = (billData is Map && billData.containsKey('bills')) ? billData['bills'] : (billData is List ? billData : []);
          _companySettings = results[3]['data'] ?? {};
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 2. SEARCH LOGIC (Restored from your old code logic to ensure display)
  Future<void> _handleSearch() async {
    if (_selectedFboId == null) {
      _showMsg("Select an FBO first", Colors.orange);
      return;
    }
    setState(() => _isSearching = true);
    try {
      final response = await AdminApiService.getCollections(
        fboId: _selectedFboId,
        payerId: _selectedPayerId == 'all' ? null : _selectedPayerId,
        startDate: _selectedStartDate?.toIso8601String(),
        endDate: _selectedEndDate?.toIso8601String(),
        limit: 1000,
      );

      if (response['success'] && mounted) {
        final List raw = response['data']?['collections'] ?? [];
        setState(() {
          // Restoring the specific filter from your working old code
          _foundCollections = raw.where((c) => 
            ['collected', 'paid', 'partial', 'pending', 'processed'].contains(c['status']?.toString().toLowerCase())
          ).toList();
          _selectedCollectionIds.clear();
          _totalSelectedVol = 0;
          _totalSelectedAmt = 0;
        });
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _calculateSelectedTotals() {
    double vol = 0; double amt = 0;
    final selectedItems = _foundCollections.where((c) => _selectedCollectionIds.contains((c['collectionId'] ?? c['id']).toString()));
    for (var item in selectedItems) {
      vol += (double.tryParse(item['quantityCollected']?.toString() ?? '0') ?? 0);
      amt += (double.tryParse(item['totalAmount']?.toString() ?? '0') ?? 0);
    }
    setState(() { _totalSelectedVol = vol; _totalSelectedAmt = amt; });
  }

  @override
  Widget build(BuildContext context) {
    final roleColors = AppColors.getRoleColors('admin');
    final primary = roleColors['primary'] ?? Colors.purple;
    final lightPrimary = roleColors['light'] ?? Colors.purple.shade50;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          backgroundColor: primary,
          elevation: 0,
          centerTitle: true,
          title: const Text("Generate Billing", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box
            _buildStatsHeader(lightPrimary, primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadInitialData,
                child: AnimationLimiter(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    children: AnimationConfiguration.toStaggeredList(
                      duration: const Duration(milliseconds: 400),
                      childAnimationBuilder: (w) => SlideAnimation(horizontalOffset: 50, child: FadeInAnimation(child: w)),
                      children: [
                        _buildFilterCard(primary),
                        if (_foundCollections.isNotEmpty) _buildResultsHeader(primary),
                        if (_foundCollections.isNotEmpty) _buildCollectionsList(primary),
                        _sectionTitle("Billing History", Icons.history_rounded, primary),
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
        bottomNavigationBar: _selectedCollectionIds.isNotEmpty ? _buildFloatingBottomBar(primary) : null,
      ),
    );
  }

  // Rule 1: Stats Header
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
          _statItem("SELECTED AMT", _totalSelectedAmt, Colors.green, prefix: "₹"),
          _divider(),
          _statItem("HISTORY", _generatedBillsHistory.length.toDouble(), Colors.blue),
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

  // Rule 2 & 3: Glow Filters & Custom Date Picker
  Widget _buildFilterCard(Color primary) {
    return Container(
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
          _buildGlowDropdown(
            label: "Collected By",
            value: _selectedPayerId,
            focusNode: _payerFocusNode,
            primary: primary,
            items: [
              const DropdownMenuItem(value: 'all', child: Text("All Executives")),
              ..._executives.map((u) => DropdownMenuItem<String>(value: u['userId']?.toString(), child: Text(u['name']?.toString() ?? "N/A")))
            ],
            onChanged: (val) => setState(() => _selectedPayerId = val),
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
                  Text("${_formatDate(_selectedStartDate)} - ${_formatDate(_selectedEndDate)}",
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
              onPressed: _isSearching ? null : _handleSearch,
              icon: const Icon(Icons.search_rounded),
              label: const Text("SEARCH COLLECTIONS", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            ),
          ),
        ],
      ),
    );
  }

  // Rule 5: Modern Card List for Collections
  Widget _buildCollectionsList(Color primary) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _foundCollections.length,
      itemBuilder: (context, index) {
        final c = _foundCollections[index];
        final id = (c['collectionId'] ?? c['id']).toString();
        final isSelected = _selectedCollectionIds.contains(id);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isSelected ? primary.withOpacity(0.05) : (_isDarkMode ? Colors.white10 : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isSelected ? primary : Colors.transparent),
          ),
          child: CheckboxListTile(
            activeColor: primary,
            value: isSelected,
            onChanged: (v) {
              setState(() { if (v == true) _selectedCollectionIds.add(id); else _selectedCollectionIds.remove(id); });
              _calculateSelectedTotals();
            },
            title: Text(_formatDate(c['collectionDate']), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            subtitle: Text("Vol: ${c['quantityCollected']}kg • Amt: ₹${c['totalAmount']}", style: const TextStyle(fontSize: 12)),
            secondary: IconButton(icon: const Icon(Icons.remove_red_eye_outlined, color: Colors.blue), onPressed: () => _viewCollectionDetail(c)),
          ),
        );
      },
    );
  }

  Widget _buildHistoryList(Color primary) {
    if (_generatedBillsHistory.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(20), child: Text("No billing history found.")));
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _generatedBillsHistory.length,
      itemBuilder: (context, index) {
        final bill = _generatedBillsHistory[index];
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
            subtitle: Text("${bill['fboName']}\n₹${bill['totalAmount']}", style: const TextStyle(fontSize: 12)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(icon: const Icon(Icons.remove_red_eye_outlined, color: Colors.blue), onPressed: () => _viewBillPreview(bill)),
                IconButton(icon: const Icon(Icons.download_for_offline_rounded, color: Colors.green), onPressed: () => _downloadPDF(bill)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFloatingBottomBar(Color primary) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: _isDarkMode ? Colors.black : Colors.white, boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -5))]),
    child: ElevatedButton(
      style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.symmetric(vertical: 16)),
      onPressed: _showFinalPreview,
      child: Text("VIEW & GENERATE BILL (${_selectedCollectionIds.length})", style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );

  // --- HELPERS (Rule 2 Glow & Rule 14 View Buttons) ---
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

  void _viewCollectionDetail(Map<String, dynamic> c) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      title: const Text("Collection Details"),
      content: Column(mainAxisSize: MainAxisSize.min, children: [_row("Date", _formatDate(c['collectionDate'])), _row("Volume", "${c['quantityCollected']}kg"), _row("Grade", c['qualityGrade']), _row("Amount", "₹${c['totalAmount']}")]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CLOSE"))],
    ));
  }

  void _showFinalPreview() {
    final selectedItems = _foundCollections.where((c) => _selectedCollectionIds.contains((c['collectionId'] ?? c['id']).toString())).toList();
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
            const Text("Billing Preview", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const Divider(height: 30),
            _row("FBO Partner", _fbos.firstWhere((f) => f['fboId'] == _selectedFboId)['businessName']),
            _row("Selected Records", "${selectedItems.length}"),
            _row("Total Weight", "$_totalSelectedVol kg"),
            _row("Total Payable", "₹$_totalSelectedAmt", color: Colors.blue, isBold: true),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size(double.infinity, 50)),
              onPressed: () { Navigator.pop(context); _finalizeBill(); },
              child: const Text("FINALIZE & CREATE BILL", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _viewBillPreview(Map<String, dynamic> bill) {
     showDialog(context: context, builder: (ctx) => AlertDialog(
        title: Text("Summary: ${bill['billNumber']}"),
        content: Column(mainAxisSize: MainAxisSize.min, children: [_row("Partner", bill['fboName']), _row("Total Volume", "${bill['totalVolume']}kg"), _row("Total Amount", "₹${bill['totalAmount']}"), _row("Balance", "₹${bill['totalBalance']}", color: Colors.red)]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CLOSE"))],
      ));
  }

  // --- LOGIC (DATE & PDF) ---
  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(initialStart: _selectedStartDate!, initialEnd: _selectedEndDate!, role: 'admin'),
    );
    if (picked != null) { setState(() { _selectedStartDate = picked.start; _selectedEndDate = picked.end; }); _handleSearch(); }
  }

  // 3. GENERATE BILL LOGIC: Gathering all data for PDF (from old code)
Future<void> _finalizeBill() async {
  if (_selectedCollectionIds.isEmpty) {
    _showMsg("No collections selected", Colors.orange);
    return;
  }
  
  setState(() => _isLoading = true);
  _showMsg("Generating bill, please wait...", Colors.blue);
  
  try {
    final selectedItems = _foundCollections.where((c) => 
      _selectedCollectionIds.contains((c['collectionId'] ?? c['id']).toString())
    ).toList();
    
    final fbo = _fbos.firstWhere(
      (f) => f['fboId'] == _selectedFboId, 
      orElse: () => null
    );
    
    if (fbo == null) {
      _showMsg("FBO not found", Colors.red);
      return;
    }

    double totalVol = 0;
    double totalAmt = 0;
    double totalPaid = 0;
    
    final List<Map<String, dynamic>> billCollections = selectedItems.map((c) {
      double vol = (double.tryParse(c['quantityCollected'].toString()) ?? 0.0);
      double amt = (double.tryParse(c['totalAmount'].toString()) ?? 0.0);
      double paid = (double.tryParse(c['paymentDetails']?['amountPaid']?.toString() ?? '0') ?? 0.0);
      
      totalVol += vol;
      totalAmt += amt;
      totalPaid += paid;
      
      return {
        'id': (c['collectionId'] ?? c['id']).toString(),
        'date': c['collectionDate'],
        'volume': vol,
        'quality': c['qualityGrade'] ?? 'Unknown',
        'rate': (double.tryParse(c['pricePerKg']?.toString() ?? '0') ?? 0.0),
        'amount': amt,
        'paid': paid,
        'balance': amt - paid,
      };
    }).toList();

    final result = await CollectionApiService.createBill(
      billNumber: "BILL-${DateTime.now().millisecondsSinceEpoch}",
      fboId: _selectedFboId!,
      fboName: fbo['businessName'] ?? "N/A",
      fboAddress: fbo['address']?['street'] ?? "N/A",
      dateFrom: _selectedStartDate?.toIso8601String() ?? "",
      dateTo: _selectedEndDate?.toIso8601String() ?? "",
      collections: billCollections,
      totalVolume: totalVol,
      totalAmount: totalAmt,
      totalPaid: totalPaid,
      totalBalance: totalAmt - totalPaid,
    );

    if (result['success'] == true) {
      _showMsg("Bill Created Successfully", Colors.green);
      
      // Pass the full structured object to the PDF function
      final Map<String, dynamic> billToPrint = {
        'billNumber': result['data']?['billNumber'] ?? "BILL-NEW",
        'billDate': DateTime.now().toIso8601String(),
        'fboName': fbo['businessName'],
        'fboAddress': fbo['address']?['street'],
        'dateFrom': _selectedStartDate?.toIso8601String(),
        'dateTo': _selectedEndDate?.toIso8601String(),
        'collections': billCollections,
        'totalVolume': totalVol,
        'totalAmount': totalAmt,
        'totalPaid': totalPaid,
        'totalBalance': totalAmt - totalPaid,
      };
      
      await _generateWebsiteStylePDF(billToPrint);
      await _loadInitialData();
      setState(() {
        _foundCollections = [];
        _selectedCollectionIds.clear();
        _totalSelectedVol = 0;
        _totalSelectedAmt = 0;
      });
    } else {
      _showMsg("Failed to create bill: ${result['message']}", Colors.red);
    }
  } catch (e) {
    debugPrint("Finalize Bill Error: $e");
    _showMsg("Error: ${e.toString()}", Colors.red);
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

// 4. PDF DESIGN: Matching Website style exactly (from old code)
Future<void> _downloadPDF(Map<String, dynamic> bill) async {
  _showMsg("PDF download started", Colors.green);
  await _generateWebsiteStylePDF(bill);
}

// Helper function for PDF generation
Future<void> _generateWebsiteStylePDF(Map<String, dynamic> bill) async {
  try {
    final pdf = pw.Document();
    final dateStr = _formatDate(bill['billDate']);
    final period = "${_formatDate(bill['dateFrom'])} - ${_formatDate(bill['dateTo'])}";

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header (Like Website Header)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    _companySettings['companyName'] ?? "KRB Clean Energy Pvt Ltd", 
                    style: pw.TextStyle(
                      fontSize: 18, 
                      fontWeight: pw.FontWeight.bold, 
                      color: PdfColors.grey900
                    )
                  ),
                  pw.Text("UCO Collection Statement", 
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)
                  ),
                  pw.Text("GST: ${_companySettings['gstNumber'] ?? 'N/A'}", 
                    style: const pw.TextStyle(fontSize: 10)
                  ),
                  pw.Text(
                    "${_companySettings['address'] ?? ''}, ${_companySettings['city'] ?? ''}", 
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.green50, 
                  borderRadius: pw.BorderRadius.circular(8)
                ),
                child: pw.Column(
                  children: [
                    pw.Text("Bill Number", 
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.green800)
                    ),
                    pw.Text(bill['billNumber'], 
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)
                    ),
                  ],
                ),
              ),
            ],
          ),
          
          pw.SizedBox(height: 20),
          
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text("Bill To:", 
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)
                  ),
                  pw.Text(bill['fboName'] ?? "N/A", 
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)
                  ),
                  pw.Text(bill['fboAddress'] ?? "", 
                    style: const pw.TextStyle(fontSize: 10)
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text("Bill Date: $dateStr", 
                    style: const pw.TextStyle(fontSize: 10)
                  ),
                  pw.Text("Period: $period", 
                    style: const pw.TextStyle(fontSize: 10)
                  ),
                ],
              ),
            ],
          ),
          
          pw.SizedBox(height: 20),

          // Table (Green Header like Website)
          pw.Table.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold, 
              color: PdfColors.white, 
              fontSize: 10
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.green600),
            cellStyle: const pw.TextStyle(fontSize: 9),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.5),
              1: const pw.FlexColumnWidth(1),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1.2),
              4: const pw.FlexColumnWidth(1.2),
              5: const pw.FlexColumnWidth(1.2),
            },
            headers: ['Date', 'Vol (kg)', 'Grade', 'Amount', 'Paid', 'Balance'],
            data: (bill['collections'] as List).map((i) => [
              _formatDate(i['date']),
              "${i['volume']}",
              i['quality'].toString(),
              "Rs. ${i['amount']?.toStringAsFixed(2)}",
              "Rs. ${i['paid']?.toStringAsFixed(2)}",
              "Rs. ${i['balance']?.toStringAsFixed(2)}"
            ]).toList(),
          ),
          
          pw.SizedBox(height: 20),
          pw.Divider(color: PdfColors.grey300),
          
          // Summary (Right Aligned like Website)
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 200,
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey50, 
                borderRadius: pw.BorderRadius.circular(8)
              ),
              child: pw.Column(
                children: [
                  _pdfRow("Total Volume:", "${bill['totalVolume']?.toStringAsFixed(2)} kg"),
                  _pdfRow("Total Amount:", "Rs. ${bill['totalAmount']?.toStringAsFixed(2)}"),
                  _pdfRow("Total Paid:", "Rs. ${bill['totalPaid']?.toStringAsFixed(2)}"),
                  pw.Divider(),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text("Net Payable:", 
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)
                      ),
                      pw.Text("Rs. ${bill['totalBalance']?.toStringAsFixed(2)}", 
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold, 
                          fontSize: 12, 
                          color: PdfColors.red600
                        )
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          pw.SizedBox(height: 40),
          pw.Text("Terms & Conditions:", 
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)
          ),
          pw.Bullet(text: "This is a computer generated statement."),
          pw.Bullet(text: "Payment is due within 30 days from bill date."),
          pw.Bullet(text: "Late payments may attract interest charges."),
        ],
      ),
    );

    final output = await getTemporaryDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = "${bill['billNumber']}_$timestamp.pdf";
    final file = File("${output.path}/$fileName");
    
    await file.writeAsBytes(await pdf.save());
    
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("PDF Generated"),
          content: Text("Bill saved as: $fileName"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("CLOSE")
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                OpenFile.open(file.path);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text("OPEN PDF", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    }
  } catch (e) {
    debugPrint("PDF Generation Error: $e");
    _showMsg("Failed to generate PDF: $e", Colors.red);
  }
}

// Helper function for PDF rows
pw.Widget _pdfRow(String label, String val) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 2),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      pw.Text(val, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
    ],
  ),
);


  Widget _row(String l, dynamic v, {Color? color, bool isBold = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: const TextStyle(color: Colors.grey)), Text(v.toString(), style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 14))]));
  Widget _sectionTitle(String t, IconData i, Color c) => Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Row(children: [Icon(i, size: 18, color: c), const SizedBox(width: 8), Text(t, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))]));
  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));
  Widget _buildResultsHeader(Color primary) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text("Results: ${_foundCollections.length}", style: const TextStyle(fontWeight: FontWeight.bold)), TextButton(onPressed: () => setState(() => _selectedCollectionIds = _foundCollections.map((c) => (c['collectionId'] ?? c['id']).toString()).toSet()), child: const Text("Select All"))]);
  Widget _buildShimmerLoading() => ListView.builder(padding: const EdgeInsets.all(16), itemCount: 4, itemBuilder: (_, __) => Container(height: 100, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))));
  void _showMsg(String m, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: c, behavior: SnackBarBehavior.floating));
  String _formatDate(dynamic d) { if (d == null) return "N/A"; try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); } catch (_) { return "N/A"; } }
}

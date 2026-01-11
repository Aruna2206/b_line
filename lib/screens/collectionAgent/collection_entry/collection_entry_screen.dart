import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/collection_api_service.dart';
import '../../app_error_widget.dart'; // Requirement 13

class CollectionEntryScreen extends StatefulWidget {
  const CollectionEntryScreen({Key? key}) : super(key: key);

  @override
  State<CollectionEntryScreen> createState() => _CollectionEntryScreenState();
}

class _CollectionEntryScreenState extends State<CollectionEntryScreen> {
  // --- STATE VARIABLES ---
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isDarkMode = false;
  bool _tripActive = false;
  Map<String, dynamic>? _activeTrip;
  
  List<dynamic> _fbos = [];
  List<dynamic> _todayCollections = [];
  List<dynamic> _filteredCollections = [];
  Map<String, double> _pricing = {'A': 0, 'B': 0, 'C': 0};

  // Rule 2: Focus Nodes for Glowing Borders
  final Map<String, FocusNode> _fn = {
    'vehicle': FocusNode(), 'startOdo': FocusNode(), 'endOdo': FocusNode(),
    'weight': FocusNode(), 'count': FocusNode(), 'ids': FocusNode(),
    'notes': FocusNode(), 'payAmt': FocusNode(), 'payRef': FocusNode(), 'search': FocusNode(),
  };

  // Controllers
  final Map<String, TextEditingController> _ctrl = {
    'vehicle': TextEditingController(), 'startOdo': TextEditingController(),
    'endOdo': TextEditingController(), 'weight': TextEditingController(),
    'count': TextEditingController(), 'ids': TextEditingController(),
    'notes': TextEditingController(), 'amt': TextEditingController(),
    'payAmt': TextEditingController(), 'payRef': TextEditingController(), 'search': TextEditingController(),
  };

  // Selections
  String? _selectedFboId;
  String _selectedQuality = 'A';
  String _selectedContainerType = 'Drum';
  String _selectedPaymentMethod = 'Cash';
  bool _isPayNow = false;
  String _paymentType = 'full'; 
  File? _paymentProof;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _loadAllData();
    // Rule 2: Listen for glow effect
    _fn.forEach((key, node) => node.addListener(() => setState(() {})));
  }

  @override
  void dispose() {
    _ctrl.forEach((k, v) => v.dispose());
    _fn.forEach((k, v) => v.dispose());
    super.dispose();
  }

  // ==================== LOGIC & API ====================

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _loadAllData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        CollectionApiService.getActiveTrip(),
        CollectionApiService.getAssignedFBOs(),
        CollectionApiService.getMyCollections(),
        CollectionApiService.getPricingSettings(),
      ]);

      if (mounted) {
        setState(() {
          _activeTrip = results[0]['data'];
          _tripActive = _activeTrip != null;
          if (_tripActive) {
            _ctrl['vehicle']!.text = _activeTrip?['vehicleNumber'] ?? "";
            _ctrl['ids']!.text = _activeTrip?['vehicleNumber'] ?? "";
          }
          _fbos = results[1]['data']?['fbos'] ?? [];
          _todayCollections = results[2]['data']?['collections'] ?? [];
          _filteredCollections = _todayCollections;
          if (results[3]['success']) {
            final p = results[3]['data'];
            _pricing['A'] = double.tryParse(p['gradeARate'].toString()) ?? 0;
            _pricing['B'] = double.tryParse(p['gradeBRate'].toString()) ?? 0;
            _pricing['C'] = double.tryParse(p['gradeCRate'].toString()) ?? 0;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _startTrip() async {
    if (_ctrl['vehicle']!.text.isEmpty || _ctrl['startOdo']!.text.isEmpty) {
      _showSnackBar("Please fill vehicle & odometer", Colors.orange);
      return;
    }
    final res = await CollectionApiService.startTrip(
      vehicleNumber: _ctrl['vehicle']!.text,
      startOdometer: double.parse(_ctrl['startOdo']!.text),
      plannedFBOs: [],
    );
    if (res['success']) {
      _showSnackBar("Trip Started!", Colors.green);
      _loadAllData();
    }
  }

  Future<void> _endTrip() async {
    if (_ctrl['endOdo']!.text.isEmpty) {
      _showSnackBar("End odometer is required", Colors.orange);
      return;
    }
    final tripId = _activeTrip?['tripId'] ?? _activeTrip?['id'];
    final res = await CollectionApiService.endTrip(
      tripId: tripId.toString(),
      endOdometer: double.parse(_ctrl['endOdo']!.text),
    );
    if (res['success']) {
      _showSnackBar("Trip Finished Successfully", Colors.blue);
      _loadAllData();
    }
  }

  void _updateAmount() {
    double weight = double.tryParse(_ctrl['weight']!.text) ?? 0;
    double rate = _pricing[_selectedQuality] ?? 0;
    double total = weight * rate;
    _ctrl['amt']!.text = total.toStringAsFixed(2);
    if (_paymentType == 'full') _ctrl['payAmt']!.text = total.toStringAsFixed(2);
    setState(() {});
  }

  void _applySearch(String q) {
    setState(() {
      _filteredCollections = _todayCollections.where((c) => 
        c['fboName'].toString().toLowerCase().contains(q.toLowerCase())).toList();
    });
  }

  Future<void> _submitCollection() async {
    // 1. Basic Validation (Prevent empty submission)
    if (_selectedFboId == null) {
      _showSnackBar("Please select an FBO Partner", Colors.orange);
      return;
    }

    if (_ctrl['weight']!.text.isEmpty) {
      _showSnackBar("Weight is required", Colors.orange);
      return;
    }

    // 2. Payment Validation (If "Pay Now" is active)
    if (_isPayNow) {
      if (_ctrl['payAmt']!.text.isEmpty) {
        _showSnackBar("Please enter the amount paid", Colors.orange);
        return;
      }
      if (_paymentProof == null) {
        _showSnackBar("Please capture payment proof", Colors.red);
        return;
      }
    }

    setState(() => _isSubmitting = true);

    try {
      // 3. API Call using Named Parameters
      // This matches exactly what your Service File is asking for
      final res = await CollectionApiService.addCollection(
        fboId: _selectedFboId!, // This fixes the 'fboId' required error
        quantityCollected: double.parse(_ctrl['weight']!.text), // This fixes 'quantityCollected' error
        qualityGrade: _selectedQuality, // This fixes 'qualityGrade' error
        
        // Pass the rest of your form fields
        tripId: _activeTrip?['tripId']?.toString(),
        qualityNotes: _ctrl['notes']!.text.trim(),
        containerType: _selectedContainerType,
        containerCount: int.tryParse(_ctrl['count']!.text) ?? 0,
        amount: double.tryParse(_ctrl['amt']!.text),
        isPayNow: _isPayNow,
        paymentMethod: _isPayNow ? _selectedPaymentMethod : null,
        amountPaid: _isPayNow ? double.tryParse(_ctrl['payAmt']!.text) : null,
        paymentProof: _paymentProof,
      );

      if (res['success'] == true) {
        _showSnackBar("Collection entry saved successfully!", Colors.green);
        _resetFormAfterSubmission();
        await _loadAllData(); // Refresh list to show the side-entrance animation
      } else {
        _showSnackBar(res['error'] ?? "Failed to save collection", Colors.red);
      }
    } catch (e) {
      _showSnackBar("Error: $e", Colors.red);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // Helper to clear form after success
  void _resetFormAfterSubmission() {
    _ctrl['weight']!.clear();
    _ctrl['count']!.clear();
    _ctrl['notes']!.clear();
    _ctrl['amt']!.clear();
    _ctrl['payAmt']!.clear();
    _ctrl['payRef']!.clear();
    setState(() {
      _selectedFboId = null;
      _isPayNow = false;
      _paymentProof = null;
    });
  }

  // ==================== UI BUILDER ====================

  @override
  Widget build(BuildContext context) {
    final roleColors = AppColors.getRoleColors('collection_team');
    final primary = roleColors['primary'] ?? Colors.green;
    final lightPrimary = roleColors['light'] ?? Colors.green.shade50;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          title: const Text("Collection Entry", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
          backgroundColor: primary,
          centerTitle: true,
          elevation: 0,
        ),
        body: _isLoading 
          ? _buildShimmerLoading()
          : RefreshIndicator(
              onRefresh: _loadAllData,
              color: primary,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: AnimationLimiter(
                  child: Column(
                    children: [
                      // Rule 1: Separated Stats Header (FIXED: Expanded children prevent 3.8px overflow)
                      _buildStatsHeader(lightPrimary, primary),
                      const SizedBox(height: 16),
                      
                      // Rule 5: Trip tracking card
                      _buildTripCard(primary),
                      const SizedBox(height: 16),

                      // Rule 5: Collection form
                      _buildEntryForm(primary),
                      const SizedBox(height: 24),

                      // Rule 7: Searchable Logs with Side Entrance
                      _buildLogsSection(primary),
                      const SizedBox(height: 50),
                    ],
                  ),
                ),
              ),
            ),
      ),
    );
  }

  // Rule 1: Separated Stats Box (Independence from AppBar)
  Widget _buildStatsHeader(Color bgColor, Color primary) {
    double totalKg = _todayCollections.fold(0.0, (sum, c) => sum + (double.tryParse(c['quantityCollected'].toString()) ?? 0));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Expanded(child: _statItem("TODAY KG", totalKg, primary, suffix: " kg")),
          _divider(),
          Expanded(child: _statItem("ENTRIES", _todayCollections.length.toDouble(), Colors.blue)),
          _divider(),
          Expanded(child: _statItem("TRIP", _tripActive ? 1 : 0, _tripActive ? Colors.green : Colors.orange, isStatus: true)),
        ],
      ),
    );
  }

  Widget _statItem(String l, double v, Color c, {String suffix = "", bool isStatus = false}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      isStatus ? Icon(v > 0 ? Icons.play_circle_fill : Icons.pause_circle_filled, color: c, size: 22) :
      Countup(begin: 0, end: v, duration: const Duration(seconds: 1), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: c)),
      const SizedBox(height: 4),
      Text(l, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.grey), overflow: TextOverflow.ellipsis),
    ],
  );

  Widget _divider() => Container(height: 20, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 5: Modern Professional Cards
  Widget _buildTripCard(Color primary) {
    return _cardWrapper([
      Row(children: [
        Icon(Icons.map_rounded, color: primary, size: 20),
        const SizedBox(width: 10),
        const Text("Trip Tracking", style: TextStyle(fontWeight: FontWeight.bold)),
        const Spacer(),
        if (_tripActive) _statusBadge("ACTIVE", Colors.green),
      ]),
      const Divider(height: 32),
      if (!_tripActive) ...[
        _buildGlowInput("Vehicle Number", 'vehicle', Icons.local_shipping, primary),
        const SizedBox(height: 12),
        _buildGlowInput("Start Odometer Reading", 'startOdo', Icons.speed, primary, isNum: true),
        const SizedBox(height: 16),
        _buildPrimaryButton("START NEW TRIP", primary, _startTrip),
      ] else ...[
        _infoDataRow("Assigned Vehicle", _activeTrip?['vehicleNumber'] ?? "N/A"),
        _infoDataRow("Start Reading", "${_activeTrip?['startOdometer']} km"),
        const SizedBox(height: 12),
        _buildGlowInput("Final Odometer Reading", 'endOdo', Icons.flag_rounded, Colors.red, isNum: true),
        const SizedBox(height: 16),
        _buildPrimaryButton("FINISH TRIP", Colors.red, _endTrip),
      ]
    ]);
  }

  Widget _buildEntryForm(Color primary) {
    return Opacity(
      opacity: _tripActive ? 1 : 0.5,
      child: AbsorbPointer(
        absorbing: !_tripActive,
        child: _cardWrapper([
          const Text("COLLECTION DATA", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.1)),
          const SizedBox(height: 16),
          _buildFboDropdown(),
          const SizedBox(height: 12),
          // FIXED: Flexible row prevents 16px overflow
          Row(
            children: [
              Expanded(child: _buildGlowInput("Weight (kg)", 'weight', Icons.scale, primary, isNum: true, onChanged: (_) => _updateAmount())),
              const SizedBox(width: 8),
              Expanded(child: _buildGradeDropdown()),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildContainerDropdown()),
              const SizedBox(width: 8),
              Expanded(child: _buildGlowInput("Units", 'count', Icons.list, primary, isNum: true)),
            ],
          ),
          const SizedBox(height: 12),
          _buildGlowInput("Container / Vehicle IDs", 'ids', Icons.qr_code_scanner, primary),
          const SizedBox(height: 16),
          _buildEstimationBox(primary),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text("Pay Partner Now?", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            value: _isPayNow,
            activeColor: Colors.green,
            onChanged: (v) => setState(() => _isPayNow = v),
          ),
          if (_isPayNow) _buildPaymentModule(primary),
          const SizedBox(height: 12),
          _buildGlowInput("Special Notes", 'notes', Icons.notes, primary),
          const SizedBox(height: 20),
          _buildPrimaryButton(_isPayNow ? "SAVE & PAY NOW" : "SAVE ENTRY", _isPayNow ? Colors.green : primary, _submitCollection, isLoading: _isSubmitting),
        ]),
      ),
    );
  }

  Widget _buildPaymentModule(Color primary) {
    return Column(children: [
      const Divider(height: 24),
      Row(children: [
        Expanded(child: RadioListTile(contentPadding: EdgeInsets.zero, title: const Text("Full", style: TextStyle(fontSize: 11)), value: 'full', groupValue: _paymentType, onChanged: (v) => setState(() { _paymentType = v!; _updateAmount(); }))),
        Expanded(child: RadioListTile(contentPadding: EdgeInsets.zero, title: const Text("Partial", style: TextStyle(fontSize: 11)), value: 'partial', groupValue: _paymentType, onChanged: (v) => setState(() => _paymentType = v!))),
      ]),
      _buildGlowInput("Amount Paid (₹)", 'payAmt', Icons.payments, Colors.green, isNum: true, enabled: _paymentType == 'partial'),
      const SizedBox(height: 12),
      _buildMethodDropdown(),
      const SizedBox(height: 12),
      _buildGlowInput("Transaction Ref", 'payRef', Icons.tag, Colors.green),
      const SizedBox(height: 16),
      _buildImageTrigger(),
    ]);
  }

  // Rule 7: Logs with Search and Details Button
  Widget _buildLogsSection(Color primary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("TODAY'S LOGS", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
        const SizedBox(height: 16),
        _buildGlowInput("Search log by FBO...", 'search', Icons.search, primary, onChanged: _applySearch, showClear: true),
        const SizedBox(height: 12),
        if (_filteredCollections.isEmpty) const AppErrorWidget(type: ErrorType.noData),
        ..._filteredCollections.map((item) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: _isDarkMode ? Colors.white10 : Colors.white, borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            dense: true,
            leading: Icon(Icons.water_drop_rounded, color: primary, size: 18),
            title: Text(item['fboName'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Text("${item['quantityCollected']} kg • Grade ${item['qualityGrade']}", style: const TextStyle(fontSize: 11)),
            trailing: const Icon(Icons.check_circle, color: Colors.green, size: 18),
            onTap: () => _showCollectionSummary(item, primary), // Rule 14: View Details
          ),
        )).toList(),
      ],
    );
  }

  // --- REUSABLE COMPONENTS (RULES) ---

  Widget _buildGlowInput(String label, String key, IconData icon, Color color, {bool isNum = false, Function(String)? onChanged, bool showClear = false, bool enabled = true}) {
    bool hasFocus = _fn[key]!.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.black26 : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hasFocus ? color : Colors.transparent, width: 1.5),
        boxShadow: [if(hasFocus) BoxShadow(color: color.withOpacity(0.1), blurRadius: 8)],
      ),
      child: TextField(
        controller: _ctrl[key], focusNode: _fn[key], enabled: enabled,
        keyboardType: isNum ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        onChanged: (v) { if(onChanged != null) onChanged(v); setState(() {}); },
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          labelText: label, labelStyle: TextStyle(color: hasFocus ? color : Colors.grey, fontSize: 11),
          prefixIcon: Icon(icon, size: 18, color: hasFocus ? color : Colors.grey),
          border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          suffixIcon: (showClear && _ctrl[key]!.text.isNotEmpty) ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _ctrl[key]!.clear(); _applySearch(""); }) : null,
        ),
      ),
    );
  }

  Widget _buildFboDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
    value: _selectedFboId,
    items: _fbos.map((f) => DropdownMenuItem(value: f['fboId'].toString(), child: Text(f['businessName'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
    onChanged: (v) => setState(() => _selectedFboId = v),
    decoration: const InputDecoration(labelText: "FBO Partner", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
  ));

  Widget _buildGradeDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
    value: _selectedQuality,
    items: ['A','B','C'].map((g) => DropdownMenuItem(value: g, child: Text("Grade $g", style: const TextStyle(fontSize: 12)))).toList(),
    onChanged: (v) { setState(() { _selectedQuality = v!; _updateAmount(); }); },
    decoration: const InputDecoration(labelText: "Grade", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
  ));

  Widget _buildContainerDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
    value: _selectedContainerType,
    items: ['Drum', 'Jerry Can', 'IBC Tank'].map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 12)))).toList(),
    onChanged: (v) => setState(() => _selectedContainerType = v!),
    decoration: const InputDecoration(labelText: "Container", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
  ));

  Widget _buildMethodDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
    value: _selectedPaymentMethod,
    items: ['Cash', 'UPI', 'Transfer'].map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 12)))).toList(),
    onChanged: (v) => setState(() => _selectedPaymentMethod = v!),
    decoration: const InputDecoration(labelText: "Payment Method", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
  ));

  // --- HELPERS ---

  Widget _cardWrapper(List<Widget> children) => Container(
    width: double.infinity, padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
  );

  Widget _dropdownWrapper(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(color: _isDarkMode ? Colors.black26 : Colors.grey[50], borderRadius: BorderRadius.circular(12)),
    child: DropdownButtonHideUnderline(child: child),
  );

  Widget _buildEstimationBox(Color primary) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: primary.withOpacity(0.05), borderRadius: BorderRadius.circular(15), border: Border.all(color: primary.withOpacity(0.1))),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      const Text("Estimated Amount", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
      Text("₹ ${_ctrl['amt']!.text}", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: primary)),
    ]),
  );

  Widget _buildImageTrigger() => InkWell(
    onTap: () async {
      final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 50);
      if (img != null) setState(() => _paymentProof = File(img.path));
    },
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.green.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.green.withOpacity(0.2), style: BorderStyle.solid)),
      child: Row(children: [
        const Icon(Icons.camera_alt_rounded, color: Colors.green),
        const SizedBox(width: 12),
        Text(_paymentProof == null ? "Capture Receipt Proof" : "Proof Attached ✅", style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13)),
      ]),
    ),
  );

  Widget _buildPrimaryButton(String label, Color color, VoidCallback onTap, {bool isLoading = false}) {
    return SizedBox(
      width: double.infinity, height: 48,
      child: ElevatedButton(
        onPressed: isLoading ? null : onTap,
        style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
        child: isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      ),
    );
  }

  Widget _buildShimmerLoading() => Shimmer.fromColors(
    baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
    highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
    child: ListView.builder(padding: const EdgeInsets.all(16), itemCount: 3, itemBuilder: (_, __) => Container(height: 150, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)))),
  );

  void _showCollectionSummary(Map<String, dynamic> item, Color primary) {
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(color: _isDarkMode ? Colors.grey[900] : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 20),
          const Text("Collection Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Divider(height: 30),
          _infoDataRow("FBO Partner", item['fboName']),
          _infoDataRow("Quantity", "${item['quantityCollected']} kg"),
          _infoDataRow("Quality", "Grade ${item['qualityGrade']}"),
          _infoDataRow("Total Amt", "₹ ${item['totalAmount']}"),
          const SizedBox(height: 24),
          _buildPrimaryButton("CLOSE", primary, () => Navigator.pop(context)),
        ]),
      ),
    );
  }

  Widget _infoDataRow(String l, dynamic v) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: const TextStyle(color: Colors.grey, fontSize: 13)), Text(v.toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))]));
  Widget _statusBadge(String l, Color c) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(6)), child: Text(l, style: TextStyle(color: c, fontSize: 9, fontWeight: FontWeight.bold)));
  void _showSnackBar(String m, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: c, behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))));
}















// import 'dart:async';
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import 'package:image_picker/image_picker.dart';
// import 'package:shimmer/shimmer.dart';
// import 'package:countup/countup.dart';
// import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
// import 'package:shared_preferences/shared_preferences.dart';

// import '../../../core/colors.dart';
// import '../../../services/collection_api_service.dart';
// import '../../app_error_widget.dart';

// class CollectionEntryScreen extends StatefulWidget {
//   const CollectionEntryScreen({Key? key}) : super(key: key);

//   @override
//   State<CollectionEntryScreen> createState() => _CollectionEntryScreenState();
// }

// class _CollectionEntryScreenState extends State<CollectionEntryScreen> {
//   // --- STATE ---
//   bool _isLoading = true;
//   bool _isSubmitting = false;
//   bool _isDarkMode = false;
//   bool _tripActive = false;
//   Map<String, dynamic>? _activeTrip;
  
//   List<dynamic> _fbos = [];
//   List<dynamic> _todayCollections = [];
//   List<dynamic> _filteredCollections = [];
//   Map<String, double> _pricing = {'A': 0, 'B': 0, 'C': 0};

//   final Map<String, TextEditingController> _ctrl = {
//     'vehicle': TextEditingController(),
//     'startOdo': TextEditingController(),
//     'endOdo': TextEditingController(),
//     'weight': TextEditingController(),
//     'count': TextEditingController(),
//     'ids': TextEditingController(),
//     'notes': TextEditingController(),
//     'amt': TextEditingController(),
//     'payAmt': TextEditingController(),
//     'payRef': TextEditingController(),
//     'search': TextEditingController(),
//   };

//   final Map<String, FocusNode> _fn = {
//     'vehicle': FocusNode(),
//     'startOdo': FocusNode(),
//     'endOdo': FocusNode(),
//     'weight': FocusNode(),
//     'count': FocusNode(),
//     'ids': FocusNode(),
//     'notes': FocusNode(),
//     'payAmt': FocusNode(),
//     'payRef': FocusNode(),
//     'search': FocusNode(),
//   };

//   String? _selectedFboId;
//   String _selectedQuality = 'A';
//   String _selectedContainerType = 'Drum';
//   String _selectedPaymentMethod = 'Cash';
//   bool _isPayNow = false;
//   String _paymentType = 'full'; 
//   File? _paymentProof;

//   @override
//   void initState() {
//     super.initState();
//     _loadTheme();
//     _loadAllData();
//     _fn.forEach((key, node) => node.addListener(() => setState(() {})));
//   }

//   // Logic functions remain the same as previous (startTrip, endTrip, fetch, etc.)
//   // ... (Skipping logic implementation for brevity to focus on UI fix)
//   Future<void> _loadTheme() async {
//     final prefs = await SharedPreferences.getInstance();
//     setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
//   }

//   Future<void> _loadAllData() async {
//     setState(() => _isLoading = true);
//     try {
//       final results = await Future.wait([
//         CollectionApiService.getActiveTrip(),
//         CollectionApiService.getAssignedFBOs(),
//         CollectionApiService.getMyCollections(),
//         CollectionApiService.getPricingSettings(),
//       ]);
//       if (mounted) {
//         setState(() {
//           _activeTrip = results[0]['data'];
//           _tripActive = _activeTrip != null;
//           if (_tripActive) _ctrl['vehicle']!.text = _activeTrip?['vehicleNumber'] ?? "";
//           _fbos = results[1]['data']?['fbos'] ?? [];
//           _todayCollections = results[2]['data']?['collections'] ?? [];
//           _filteredCollections = _todayCollections;
//           _isLoading = false;
//         });
//       }
//     } catch (e) { setState(() => _isLoading = false); }
//   }

//   void _applySearch(String q) {
//     setState(() {
//       _filteredCollections = _todayCollections.where((c) => 
//         c['fboName'].toString().toLowerCase().contains(q.toLowerCase())).toList();
//     });
//   }

//   @override
//   Widget build(BuildContext context) {
//     final roleColors = AppColors.getRoleColors('collection_team');
//     final primary = roleColors['primary'] ?? Colors.green;
//     final lightPrimary = roleColors['light'] ?? Colors.green.shade50;

//     return Theme(
//       data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
//       child: Scaffold(
//         backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
//         appBar: AppBar(
//           title: const Text("Collection Entry", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
//           backgroundColor: primary,
//           centerTitle: true,
//           elevation: 0,
//         ),
//         body: _isLoading 
//           ? _buildShimmerLoading()
//           : RefreshIndicator(
//               onRefresh: _loadAllData,
//               child: SingleChildScrollView(
//                 physics: const AlwaysScrollableScrollPhysics(),
//                 padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), // Reduced side padding to prevent overflow
//                 child: AnimationLimiter(
//                   child: Column(
//                     children: [
//                       // Rule 1: Stats Header (FIXED: Added Expanded to prevent 3.8px overflow)
//                       _buildStatsHeader(lightPrimary, primary),
//                       const SizedBox(height: 16),
//                       _buildTripTrackingSection(primary),
//                       const SizedBox(height: 16),
//                       _buildFormSection(primary),
//                       const SizedBox(height: 24),
//                       _buildLogsSection(primary),
//                       const SizedBox(height: 50),
//                     ],
//                   ),
//                 ),
//               ),
//             ),
//       ),
//     );
//   }

//   // Rule 1: Header (FIXED: Wrapped items in Expanded)
//   Widget _buildStatsHeader(Color bgColor, Color primary) {
//     double totalKg = _todayCollections.fold(0.0, (sum, c) => sum + (double.tryParse(c['quantityCollected'].toString()) ?? 0));
//     return Container(
//       padding: const EdgeInsets.symmetric(vertical: 20),
//       decoration: BoxDecoration(
//         color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.4),
//         borderRadius: BorderRadius.circular(20),
//         border: Border.all(color: primary.withOpacity(0.1)),
//       ),
//       child: Row(
//         children: [
//           Expanded(child: _statItem("TODAY KG", totalKg, primary, suffix: " kg")),
//           _divider(),
//           Expanded(child: _statItem("ENTRIES", _todayCollections.length.toDouble(), Colors.blue)),
//           _divider(),
//           Expanded(child: _statItem("TRIP", _tripActive ? 1 : 0, _tripActive ? Colors.green : Colors.orange, isStatus: true)),
//         ],
//       ),
//     );
//   }

//   Widget _statItem(String l, double v, Color c, {String suffix = "", bool isStatus = false}) => Column(
//     mainAxisSize: MainAxisSize.min, // Prevents vertical overflow
//     children: [
//       isStatus ? Icon(v > 0 ? Icons.play_circle_fill : Icons.pause_circle_filled, color: c, size: 22) :
//       Countup(begin: 0, end: v, duration: const Duration(seconds: 1), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: c)),
//       const SizedBox(height: 4),
//       Text(l, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.grey), overflow: TextOverflow.ellipsis),
//     ],
//   );

//   Widget _divider() => Container(height: 20, width: 1, color: Colors.grey.withOpacity(0.2));

//   // Card Wrapper with fixed constraints
//   Widget _cardWrapper(List<Widget> children) => Container(
//     width: double.infinity,
//     padding: const EdgeInsets.all(16), // Reduced padding to prevent 16px overflow
//     decoration: BoxDecoration(
//       color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
//       borderRadius: BorderRadius.circular(20),
//       boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
//     ),
//     child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
//   );

//   // FIXED: Form Section Rows
//   Widget _buildFormSection(Color primary) {
//     return Opacity(
//       opacity: _tripActive ? 1 : 0.5,
//       child: AbsorbPointer(
//         absorbing: !_tripActive,
//         child: _cardWrapper([
//           const Text("COLLECTION DATA", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.1)),
//           const SizedBox(height: 16),
//           _buildFboDropdown(),
//           const SizedBox(height: 12),
//           Row(
//             children: [
//               Expanded(child: _buildGlowInput("Weight (kg)", 'weight', Icons.scale, primary, isNum: true, onChanged: (_) => {})),
//               const SizedBox(width: 8), // Reduced gap
//               Expanded(child: _buildGradeDropdown()),
//             ],
//           ),
//           const SizedBox(height: 12),
//           Row(
//             children: [
//               Expanded(child: _buildContainerDropdown()),
//               const SizedBox(width: 8), // Reduced gap
//               Expanded(child: _buildGlowInput("Units", 'count', Icons.list, primary, isNum: true)),
//             ],
//           ),
//           const SizedBox(height: 20),
//           _buildPrimaryButton("SAVE COLLECTION", primary, () => {}),
//         ]),
//       ),
//     );
//   }

//   // --- CORE UI HELPERS (Rule 2: FIXED Overflow in TextField) ---

//   Widget _buildGlowInput(String label, String key, IconData icon, Color color, {bool isNum = false, Function(String)? onChanged, bool showClear = false, bool enabled = true}) {
//     bool hasFocus = _fn[key]!.hasFocus;
//     return AnimatedContainer(
//       duration: const Duration(milliseconds: 200),
//       decoration: BoxDecoration(
//         color: _isDarkMode ? Colors.black26 : Colors.grey[50],
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: hasFocus ? color : Colors.transparent, width: 1.5),
//         boxShadow: [if(hasFocus) BoxShadow(color: color.withOpacity(0.1), blurRadius: 5)],
//       ),
//       child: TextField(
//         controller: _ctrl[key],
//         focusNode: _fn[key],
//         enabled: enabled,
//         onChanged: onChanged,
//         keyboardType: isNum ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
//         style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
//         decoration: InputDecoration(
//           labelText: label,
//           labelStyle: TextStyle(color: hasFocus ? color : Colors.grey, fontSize: 11),
//           prefixIcon: Icon(icon, size: 16, color: hasFocus ? color : Colors.grey),
//           border: InputBorder.none,
//           contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//           suffixIcon: (showClear && _ctrl[key]!.text.isNotEmpty) 
//               ? IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () { _ctrl[key]!.clear(); }) 
//               : null,
//         ),
//       ),
//     );
//   }

//   // Dropdown fix (Wrapped in Flexible to prevent Row overflow)
//   Widget _dropdownWrapper(Widget child) => Container(
//     padding: const EdgeInsets.symmetric(horizontal: 10),
//     decoration: BoxDecoration(color: _isDarkMode ? Colors.black26 : Colors.grey[50], borderRadius: BorderRadius.circular(12)),
//     child: DropdownButtonHideUnderline(child: child),
//   );

//   Widget _buildFboDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
//     value: _selectedFboId,
//     items: _fbos.map((f) => DropdownMenuItem(value: f['fboId'].toString(), child: Text(f['businessName'].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)))).toList(),
//     onChanged: (v) => setState(() => _selectedFboId = v),
//     decoration: const InputDecoration(labelText: "Partner FBO", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
//   ));

//   Widget _buildGradeDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
//     value: _selectedQuality,
//     items: ['A','B','C'].map((g) => DropdownMenuItem(value: g, child: Text("Grade $g", style: const TextStyle(fontSize: 13)))).toList(),
//     onChanged: (v) => setState(() => _selectedQuality = v!),
//     decoration: const InputDecoration(labelText: "Quality", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
//   ));

//   Widget _buildContainerDropdown() => _dropdownWrapper(DropdownButtonFormField<String>(
//     value: _selectedContainerType,
//     items: ['Drum', 'Can', 'IBC'].map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13)))).toList(),
//     onChanged: (v) => setState(() => _selectedContainerType = v!),
//     decoration: const InputDecoration(labelText: "Type", labelStyle: TextStyle(fontSize: 11), border: InputBorder.none),
//   ));

//   Widget _buildLogsSection(Color primary) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         const Text("TODAY'S COLLECTIONS", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.1)),
//         const SizedBox(height: 12),
//         _buildGlowInput("Search logs...", 'search', Icons.search, primary, onChanged: (v) => _applySearch(v), showClear: true),
//         const SizedBox(height: 12),
//         if (_filteredCollections.isEmpty) const Center(child: Text("No records", style: TextStyle(fontSize: 12))),
//         ..._filteredCollections.map((item) => Container(
//           margin: const EdgeInsets.only(bottom: 8),
//           decoration: BoxDecoration(color: _isDarkMode ? Colors.white10 : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100)),
//           child: ListTile(
//             dense: true,
//             leading: Icon(Icons.water_drop_rounded, color: primary, size: 18),
//             title: Text(item['fboName'] ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis),
//             subtitle: Text("${item['quantityCollected']} kg • Grade ${item['qualityGrade']}", style: const TextStyle(fontSize: 11)),
//             trailing: const Icon(Icons.check_circle, color: Colors.green, size: 18),
//           ),
//         )).toList(),
//       ],
//     );
//   }

//   // Header helpers
//   Widget _buildTripTrackingSection(Color primary) => _cardWrapper([
//     Row(children: [
//       Icon(Icons.map_rounded, color: primary, size: 18),
//       const SizedBox(width: 8),
//       const Text("Trip Tracking", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
//     ]),
//     const SizedBox(height: 16),
//     if(!_tripActive) ...[
//       _buildGlowInput("Vehicle No", 'vehicle', Icons.local_shipping, primary),
//       const SizedBox(height: 10),
//       _buildGlowInput("Start KM", 'startOdo', Icons.speed, primary, isNum: true),
//       const SizedBox(height: 16),
//       _buildPrimaryButton("START TRIP", primary, () => {}),
//     ] else ...[
//       _infoDataRow("Assigned", _activeTrip?['vehicleNumber'] ?? "N/A"),
//       _infoDataRow("Reading", "${_activeTrip?['startOdometer']} km"),
//       const SizedBox(height: 10),
//       _buildGlowInput("End KM", 'endOdo', Icons.flag, Colors.red, isNum: true),
//       const SizedBox(height: 16),
//       _buildPrimaryButton("FINISH", Colors.red, () => {}),
//     ]
//   ]);

//   // Standard Shimmer fix
//   Widget _buildShimmerLoading() => Shimmer.fromColors(
//     baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
//     highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
//     child: Padding(
//       padding: const EdgeInsets.all(16),
//       child: Column(children: [
//         Container(height: 80, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
//         const SizedBox(height: 16),
//         Container(height: 200, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
//       ]),
//     ),
//   );

//   Widget _buildPrimaryButton(String l, Color c, VoidCallback t, {bool isLoading = false}) => SizedBox(width: double.infinity, height: 48, child: ElevatedButton(onPressed: isLoading ? null : t, style: ElevatedButton.styleFrom(backgroundColor: c, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0), child: Text(l, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))));
//   Widget _infoDataRow(String l, dynamic v) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: const TextStyle(color: Colors.grey, fontSize: 12)), Text(v.toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))]));
//   void _showSnackBar(String m, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: c, behavior: SnackBarBehavior.floating));
// }









// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import 'package:image_picker/image_picker.dart';
// import '../../../core/colors.dart';
// import '../../../services/collection_api_service.dart';

// class CollectionEntryScreen extends StatefulWidget {
//   const CollectionEntryScreen({Key? key}) : super(key: key);

//   @override
//   State<CollectionEntryScreen> createState() => _CollectionEntryScreenState();
// }

// class _CollectionEntryScreenState extends State<CollectionEntryScreen> {
//   // --- STATE VARIABLES ---
//   bool _isLoading = true;
//   bool _isSubmitting = false;
//   bool _tripActive = false;
//   Map<String, dynamic>? _activeTrip;
  
//   List<dynamic> _fbos = [];
//   List<dynamic> _todayCollections = [];
//   Map<String, double> _pricing = {'A': 0, 'B': 0, 'C': 0};

//   // --- CONTROLLERS ---
//   final _vehicleController = TextEditingController();
//   final _startOdoController = TextEditingController();
//   final _endOdoController = TextEditingController();
  
//   final _weightController = TextEditingController();
//   final _containerCountController = TextEditingController();
//   final _containerIdsController = TextEditingController();
//   final _notesController = TextEditingController();
//   final _amountController = TextEditingController();
  
//   final _payAmountController = TextEditingController();
//   final _payRefController = TextEditingController();

//   // --- SELECTIONS ---
//   String? _selectedFboId;
//   String _selectedQuality = 'A';
//   String _selectedContainerType = 'Drum';
//   bool _isPayNow = false;
//   String _paymentType = 'full'; 
//   String _paymentMethod = 'Cash';
//   File? _paymentProof;

//   @override
//   void initState() {
//     super.initState();
//     _loadAllData();
//   }

  
//   Future<void> _refreshData() async {
//     setState(() => _isLoading = true);
//     try {
//       final results = await Future.wait([
//         CollectionApiService.getActiveTrip(),
//         CollectionApiService.getAssignedFBOs(),
//         CollectionApiService.getMyCollections(),
//       ]);

//       final tripRes = results[0];
//       final fboRes = results[1];
//       final collRes = results[2];

//       setState(() {
//         if (tripRes['success'] == true && tripRes['data'] != null) {
//           _activeTrip = tripRes['data'];
//           _tripActive = true;
//           _vehicleController.text = _activeTrip?['vehicleNumber'] ?? "";
//         } else {
//           _activeTrip = null;
//           _tripActive = false;
//         }

//         if (fboRes['success'] == true) {
//           _fbos = fboRes['data']['fbos'] ?? [];
//         }

//         if (collRes['success'] == true) {
//           _todayCollections = collRes['data']['collections'] ?? [];
//         }
//       });
//     } catch (e) {
//       _showSnackBar("Sync Error: $e", Colors.red);
//     } finally {
//       setState(() => _isLoading = false);
//     }
//   }

//   Future<void> _loadAllData() async {
//     setState(() => _isLoading = true);
//     try {
//       final results = await Future.wait([
//         CollectionApiService.getActiveTrip(),
//         CollectionApiService.getAssignedFBOs(),
//         CollectionApiService.getMyCollections(),
//         CollectionApiService.getPricingSettings(),
//       ]);

//       setState(() {
//         _activeTrip = results[0]['data'];
//         _tripActive = _activeTrip != null;
//         if (_tripActive) {
//           _vehicleController.text = _activeTrip!['vehicleNumber'] ?? "";
//           _containerIdsController.text = _activeTrip!['vehicleNumber'] ?? "";
//         }
        
//         _fbos = results[1]['data']['fbos'] ?? [];
//         _todayCollections = results[2]['data']['collections'] ?? [];
        
//         if (results[3]['success']) {
//           final p = results[3]['data'];
//           _pricing['A'] = double.tryParse(p['gradeARate'].toString()) ?? 0;
//           _pricing['B'] = double.tryParse(p['gradeBRate'].toString()) ?? 0;
//           _pricing['C'] = double.tryParse(p['gradeCRate'].toString()) ?? 0;
//         }
//         _isLoading = false;
//       });
//     } catch (e) {
//       _showSnackBar("Sync Error: $e", Colors.red);
//       setState(() => _isLoading = false);
//     }
//   }

//   void _updateAmount() {
//     double weight = double.tryParse(_weightController.text) ?? 0;
//     double rate = _pricing[_selectedQuality] ?? 0;
//     double total = weight * rate;
//     _amountController.text = total.toStringAsFixed(2);
//     if (_paymentType == 'full') {
//       _payAmountController.text = total.toStringAsFixed(2);
//     }
//   }

//   // ==================== API ACTIONS ====================

//   Future<void> _startTrip() async {
//     if (_vehicleController.text.isEmpty || _startOdoController.text.isEmpty) {
//       _showSnackBar("Please fill trip details", Colors.orange);
//       return;
//     }
//     final res = await CollectionApiService.startTrip(
//       vehicleNumber: _vehicleController.text,
//       startOdometer: double.parse(_startOdoController.text),
//       plannedFBOs: [],
//     );
//     if (res['success']) {
//       _showSnackBar("Trip Started!", Colors.green);
//       _loadAllData();
//     }
//   }

//     Future<void> _endTrip() async {
//     if (_endOdoController.text.isEmpty) {
//       _showSnackBar("End odometer reading is required", Colors.orange);
//       return;
//     }

//     final tripId = _activeTrip?['tripId'] ?? _activeTrip?['id'];
//     final res = await CollectionApiService.endTrip(
//       tripId: tripId.toString(),
//       endOdometer: double.parse(_endOdoController.text),
//     );

//     if (res['success'] == true) {
//       _showSnackBar("Trip ended successfully", Colors.blue);
//       _vehicleController.clear();
//       _startOdoController.clear();
//       _endOdoController.clear();
//       _refreshData();
//     } else {
//       _showSnackBar(res['error'] ?? "Failed to end trip", Colors.red);
//     }
//   }

//   Future<void> _submitCollection() async {
//     if (_selectedFboId == null || _weightController.text.isEmpty) {
//       _showSnackBar("Please select FBO and weight", Colors.orange);
//       return;
//     }
//     if (_isPayNow && _paymentProof == null) {
//       _showSnackBar("Payment proof image is required", Colors.red);
//       return;
//     }

//     setState(() => _isSubmitting = true);
//     final res = await CollectionApiService.addCollection(
//       tripId: _activeTrip?['tripId'],
//       fboId: _selectedFboId!,
//       quantityCollected: double.parse(_weightController.text),
//       qualityGrade: _selectedQuality,
//       qualityNotes: _notesController.text,
//       containerType: _selectedContainerType,
//       containerCount: int.tryParse(_containerCountController.text) ?? 0,
//       // containerIds: [_containerIdsController.text],
//       amount: double.tryParse(_amountController.text),
//       isPayNow: _isPayNow,
//       paymentMethod: _isPayNow ? _paymentMethod : null,
//       paymentReference: _isPayNow ? _payRefController.text : null,
//       amountPaid: _isPayNow ? double.tryParse(_payAmountController.text) : null,
//       paymentProof: _isPayNow ? _paymentProof : null,
//     );

//     setState(() => _isSubmitting = false);
//     if (res['success']) {
//       _showSnackBar("Collection recorded successfully!", Colors.green);
//       _resetEntryForm();
//       _loadAllData();
//     } else {
//       _showSnackBar(res['error'] ?? "Failed to save", Colors.red);
//     }
//   }

//   void _resetEntryForm() {
//     _weightController.clear();
//     _notesController.clear();
//     _containerCountController.clear();
//     _amountController.clear();
//     _payAmountController.clear();
//     _payRefController.clear();
//     _paymentProof = null;
//     _isPayNow = false;
//   }

//   // ==================== UI BUILDER ====================

//   @override
//   Widget build(BuildContext context) {
//     final colors = AppColors.getRoleColors('collection_team');

//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(
//         title: const Text("Collection Entry", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
//         backgroundColor: colors['primary'],
//         iconTheme: const IconThemeData(color: Colors.white),

//         // actions: [IconButton(onPressed: _loadAllData, icon: const Icon(Icons.refresh, color: Colors.white))],
//       ),
//       body: _isLoading 
//         ? const Center(child: CircularProgressIndicator()) 
//         : SingleChildScrollView(
//             padding: const EdgeInsets.all(16),
//             child: Column(
//               children: [
//                 _buildTripSection(colors),
//                 const SizedBox(height: 16),
//                 _buildEntryForm(colors),
//                 const SizedBox(height: 24),
//                 _buildHistoryList(colors),
//               ],
//             ),
//           ),
//     );
//   }

//   Widget _buildTripSection(Map<String, Color> colors) {
//     return Card(
//       elevation: 4,
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(12),
//         side: BorderSide(color: _tripActive ? Colors.green : Colors.transparent, width: 2),
//       ),
//       child: Padding(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           children: [
//             Row(children: [
//               Icon(Icons.map, color: colors['primary']),
//               const SizedBox(width: 8),
//               const Text("Trip Tracking", style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
//               const Spacer(),
//               if (_tripActive) const Badge(label: Text("ACTIVE"), backgroundColor: Colors.green),
//             ]),
//             const Divider(height: 20),
//             if (!_tripActive) ...[
//               _buildInput("Vehicle Number *", _vehicleController, Icons.local_shipping),
//               _buildInput("Start Odometer Reading *", _startOdoController, Icons.speed, isNum: true),
//               ElevatedButton(
//                 onPressed: _startTrip,
//                 style: ElevatedButton.styleFrom(backgroundColor: colors['primary'], foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 45)),
//                 child: const Text("START TRIP"),
//               )
//             ] else ...[
//               _buildInfoRow("Vehicle", _activeTrip!['vehicleNumber']),
//               _buildInfoRow("Start KM", "${_activeTrip!['startOdometer']} km"),
//               const SizedBox(height: 10),
//               _buildInput("End Odometer Reading", _endOdoController, Icons.flag, isNum: true),
//               ElevatedButton(
//                 onPressed:  _endTrip, // End trip logic
//                 style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 45)),
//                 child: const Text("END TRIP"),
//               )
//             ]
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildEntryForm(Map<String, Color> colors) {
//     return AbsorbPointer(
//       absorbing: !_tripActive,
//       child: Opacity(
//         opacity: _tripActive ? 1.0 : 0.5,
//         child: Card(
//           elevation: 4,
//           child: Padding(
//             padding: const EdgeInsets.all(16),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text("New Collection Entry", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
//                 if (!_tripActive) const Padding(padding: EdgeInsets.only(top: 8), child: Text("⚠️ Start a trip first", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12))),
//                 const SizedBox(height: 16),
                
//                 // FBO Selector
//                 DropdownButtonFormField<String>(
//                   value: _selectedFboId,
//                   decoration: const InputDecoration(labelText: "Select FBO *", border: OutlineInputBorder()),
//                   items: _fbos.map((f) => DropdownMenuItem<String>(value: f['fboId'], child: Text(f['businessName']))).toList(),
//                   onChanged: (v) => setState(() => _selectedFboId = v),
//                 ),
//                 const SizedBox(height: 12),

//                 // Weight and Grade
//                 Row(
//                   children: [
//                     Expanded(child: _buildInput("Weight (kg) *", _weightController, Icons.scale, isNum: true, onChanged: (v) => _updateAmount())),
//                     const SizedBox(width: 10),
//                     Expanded(
//                       child: DropdownButtonFormField<String>(
//                         value: _selectedQuality,
//                         decoration: const InputDecoration(labelText: "Grade", border: OutlineInputBorder()),
//                         items: ['A', 'B', 'C'].map((g) => DropdownMenuItem(value: g, child: Text("Grade $g"))).toList(),
//                         onChanged: (v) { setState(() => _selectedQuality = v!); _updateAmount(); },
//                       ),
//                     ),
//                   ],
//                 ),

//                 // Container Details
//                 Row(
//                   children: [
//                     Expanded(
//                       child: DropdownButtonFormField<String>(
//                         value: _selectedContainerType,
//                         decoration: const InputDecoration(labelText: "Type", border: OutlineInputBorder()),
//                         items: ['Drum', 'Jerry Can', 'IBC Tank'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
//                         onChanged: (v) => setState(() => _selectedContainerType = v!),
//                       ),
//                     ),
//                     const SizedBox(width: 10),
//                     Expanded(child: _buildInput("Count", _containerCountController, Icons.list, isNum: true)),
//                   ],
//                 ),
//                 _buildInput("Vehicle ID / Container IDs", _containerIdsController, Icons.qr_code),

//                 // Pricing Info
//                 Container(
//                   padding: const EdgeInsets.all(12),
//                   decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.blue.shade200)),
//                   child: Row(
//                     mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                     children: [
//                       const Text("Estimated Amount:", style: TextStyle(fontWeight: FontWeight.bold)),
//                       Text("₹${_amountController.text}", style: TextStyle(color: colors['primary'], fontWeight: FontWeight.bold, fontSize: 17)),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(height: 12),

//                 // Instant Payment Switch
//                 SwitchListTile(
//                   title: const Text("Pay FBO Now?", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
//                   value: _isPayNow,
//                   onChanged: (v) => setState(() => _isPayNow = v),
//                   secondary: const Icon(Icons.payment, color: Colors.green),
//                 ),

//                 if (_isPayNow) _buildPaymentFields(colors),

//                 _buildInput("Notes", _notesController, Icons.notes),
//                 const SizedBox(height: 10),
                
//                 ElevatedButton(
//                   onPressed: _isSubmitting ? null : _submitCollection,
//                   style: ElevatedButton.styleFrom(backgroundColor: _isPayNow ? Colors.green : Colors.blue, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
//                   child: _isSubmitting ? const CircularProgressIndicator(color: Colors.white) : Text(_isPayNow ? "SAVE & PAY NOW" : "SAVE COLLECTION"),
//                 ),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   Widget _buildPaymentFields(Map<String, Color> colors) {
//     return Column(
//       children: [
//         Row(
//           children: [
//             Expanded(child: RadioListTile(title: const Text("Full", style: TextStyle(fontSize: 12)), value: 'full', groupValue: _paymentType, onChanged: (v) => setState(() { _paymentType = v!; _updateAmount(); }))),
//             Expanded(child: RadioListTile(title: const Text("Partial", style: TextStyle(fontSize: 12)), value: 'partial', groupValue: _paymentType, onChanged: (v) => setState(() => _paymentType = v!))),
//           ],
//         ),
//         _buildInput("Amount Paid (₹)", _payAmountController, Icons.currency_rupee, isNum: true, enabled: _paymentType == 'partial'),
//         DropdownButtonFormField<String>(
//           value: _paymentMethod,
//           decoration: const InputDecoration(labelText: "Payment Method", border: OutlineInputBorder()),
//           items: ['Cash', 'UPI', 'Bank Transfer'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
//           onChanged: (v) => setState(() => _paymentMethod = v!),
//         ),
//         const SizedBox(height: 12),
//         _buildInput("Reference (Optional)", _payRefController, Icons.tag),
//         ListTile(
//           tileColor: Colors.grey.shade100,
//           leading: Icon(Icons.camera_alt, color: colors['primary']),
//           title: Text(_paymentProof == null ? "Capture Proof Image *" : "Proof Attached ✅", style: const TextStyle(fontSize: 13)),
//           onTap: _pickImage,
//           trailing: const Icon(Icons.chevron_right),
//           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
//         ),
//         const SizedBox(height: 16),
//       ],
//     );
//   }

//   Widget _buildHistoryList(Map<String, Color> colors) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         const Text("Today's Entries", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
//         const SizedBox(height: 10),
//         if (_todayCollections.isEmpty) const Center(child: Text("No entries today")),
//         ..._todayCollections.map((item) {
//           final balance = (item['totalAmount'] ?? 0) - (item['paymentDetails']?['amountPaid'] ?? 0);
//           return Card(
//             child: ListTile(
//               title: Text(item['fboName'] ?? "N/A", style: const TextStyle(fontWeight: FontWeight.bold)),
//               subtitle: Text("${item['quantityCollected']} kg | Grade ${item['qualityGrade']}"),
//               trailing: balance > 0 
//                 ? OutlinedButton(onPressed: () => _showExistingPayDialog(item), child: const Text("Pay Now", style: TextStyle(color: Colors.red, fontSize: 11)))
//                 : const Icon(Icons.check_circle, color: Colors.green),
//             ),
//           );
//         }).toList()
//       ],
//     );
//   }

//   // ==================== HELPERS ====================

//   Widget _buildInput(String label, TextEditingController cont, IconData icon, {bool isNum = false, bool enabled = true, Function(String)? onChanged}) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 12),
//       child: TextField(
//         controller: cont,
//         enabled: enabled,
//         keyboardType: isNum ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
//         onChanged: onChanged,
//         decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon, size: 20), border: const OutlineInputBorder()),
//       ),
//     );
//   }

//   Widget _buildInfoRow(String label, dynamic value) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 4),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [Text(label, style: const TextStyle(color: Colors.grey)), Text("$value", style: const TextStyle(fontWeight: FontWeight.bold))],
//       ),
//     );
//   }

//   Future<void> _pickImage() async {
//     final ImagePicker picker = ImagePicker();
//     final XFile? image = await picker.pickImage(source: ImageSource.camera, imageQuality: 50);
//     if (image != null) setState(() => _paymentProof = File(image.path));
//   }

//   void _showExistingPayDialog(Map<String, dynamic> item) {
//     // Implement the same Pay Now Modal logic here for existing records
//     _showSnackBar("Processing Payment for #${item['collectionId']}", Colors.blue);
//   }

//   void _showSnackBar(String m, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: c));
// }


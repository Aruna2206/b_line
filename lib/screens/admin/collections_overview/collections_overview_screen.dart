import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';
import '../../app_error_widget.dart';
import 'package:image_picker/image_picker.dart';
import '../../CustomDateRangePicker.dart'; // Using your custom picker
import './add_collection_dialog.dart'; // Navigation Target

class CollectionsOverviewScreen extends StatefulWidget {
  final String? initialFBOFilter;
  const CollectionsOverviewScreen({super.key, this.initialFBOFilter});

  @override
  State<CollectionsOverviewScreen> createState() => _CollectionsOverviewScreenState();
}

class _CollectionsOverviewScreenState extends State<CollectionsOverviewScreen> {
  bool _isDarkMode = false;
  List<dynamic> _allCollections = [];
  List<dynamic> _filteredCollections = [];
  bool _isLoading = true;
  
  // Add these missing variables
  List<dynamic> _collections = [];
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalRecords = 0;
  int _limit = 200;

  // Requirement 2: Search & Glow Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Requirement 3: Strict Date Logic (Reset on every init)
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  String _selectedStatus = 'all';

  // Stats
  double _totalVolume = 0;
  double _totalAmount = 0;
  int _totalCount = 0;

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: Always default to current month
    _initDashboard();
    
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

  Future<void> _initDashboard() async {
    setState(() => _isLoading = true);
    try {
      final res = await AdminApiService.getCollections(page: 1, limit: 200);
      if (res['success']) {
        _allCollections = res['data']['collections'] ?? [];
        _applyFilters();
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Add this missing method
  Future<void> _loadCollections({int page = 1}) async {
    setState(() => _isLoading = true);
    try {
      final res = await AdminApiService.getCollections(
        page: page,
        limit: _limit,
        status: _selectedStatus == 'all' ? null : _selectedStatus,
      );

      if (res['success']) {
        setState(() {
          _collections = res['data']['collections'] ?? [];
          _applyFilters(); // Apply local filters after loading
          _currentPage = res['data']['pagination']['currentPage'] ?? 1;
          _totalPages = res['data']['pagination']['totalPages'] ?? 1;
          _totalRecords = res['data']['pagination']['totalRecords'] ?? 0;
        });
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _applyFilters() {
    double tempVol = 0;
    double tempAmt = 0;

    _filteredCollections = _allCollections.where((c) {
      final fbo = c['fboName']?.toString().toLowerCase() ?? "";
      final query = _searchController.text.toLowerCase();
      final matchesSearch = query.isEmpty || fbo.contains(query);

      final status = c['status']?.toString().toLowerCase() ?? 'pending';
      bool matchesStatus = _selectedStatus == 'all' || status == _selectedStatus;

      bool matchesDate = true;
      if (c['collectionDate'] != null) {
        final cDate = DateTime.parse(c['collectionDate'].toString());
        if (cDate.isBefore(_selectedStartDate!) || cDate.isAfter(_selectedEndDate!.add(const Duration(days: 1)))) {
          matchesDate = false;
        }
      }
      return matchesSearch && matchesStatus && matchesDate;
    }).toList();

    for (var c in _filteredCollections) {
      tempVol += double.tryParse(c['quantityCollected'].toString()) ?? 0;
      tempAmt += double.tryParse(c['totalAmount'].toString()) ?? 0;
    }

    setState(() {
      _totalVolume = tempVol;
      _totalAmount = tempAmt;
      _totalCount = _filteredCollections.length;
    });
  }

  // Add this method to handle local filtering for paginated data
  void _applyLocalFilters() {
    _filteredCollections = _collections.where((c) {
      final fbo = c['fboName']?.toString().toLowerCase() ?? "";
      final query = _searchController.text.toLowerCase();
      final matchesSearch = query.isEmpty || fbo.contains(query);

      bool matchesDate = true;
      if (c['collectionDate'] != null) {
        final cDate = DateTime.parse(c['collectionDate'].toString());
        if (cDate.isBefore(_selectedStartDate!) || cDate.isAfter(_selectedEndDate!.add(const Duration(days: 1)))) {
          matchesDate = false;
        }
      }
      return matchesSearch && matchesDate;
    }).toList();

    // Recalculate stats
    double tempVol = 0;
    double tempAmt = 0;
    for (var c in _filteredCollections) {
      tempVol += double.tryParse(c['quantityCollected'].toString()) ?? 0;
      tempAmt += double.tryParse(c['totalAmount'].toString()) ?? 0;
    }

    setState(() {
      _totalVolume = tempVol;
      _totalAmount = tempAmt;
      _totalCount = _filteredCollections.length;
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
          title: const Text("Collection Overview", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: Colors.white),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddCollectionScreen())).then((_) => _initDashboard()),
            )
          ],
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Header
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Date Picker
            _buildActionSection(primary),

            // Rule 4: Centered Status Filters
            _buildCenteredFilters(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: _initDashboard,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredCollections.isEmpty
                    ? AppErrorWidget(type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound)
                    : _buildCollectionList(primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Rule 1: Separated Stats Box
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
          _statItem("TOTAL VOL", _totalVolume, primary, suffix: " kg"),
          _divider(),
          _statItem("TOTAL VAL", _totalAmount, Colors.green, prefix: "₹"),
          _divider(),
          _statItem("RECORDS", _totalCount.toDouble(), Colors.blue),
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
          Countup(
            begin: 0, end: val, duration: const Duration(seconds: 1),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
          ),
          if (suffix.isNotEmpty) Text(suffix, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
      Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
    ],
  );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2: Glowing Search Bar + Rule 3: Custom Date Selection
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
                hintText: "Search FBO Name...",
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
                  Icon(Icons.calendar_month, color: primary, size: 18),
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
        _applyFilters();
      });
    }
  }

  // Rule 4: Centered Filters
  Widget _buildCenteredFilters(Color primary) {
    final statuses = ['all', 'pending', 'approved', 'paid', 'rejected'];
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: statuses.map((status) {
            final isSelected = _selectedStatus == status;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(status.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                selected: isSelected,
                onSelected: (val) { 
                  if(val) {
                    setState(() { 
                      _selectedStatus = status; 
                      _applyFilters(); 
                    });
                  }
                },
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
  Widget _buildCollectionList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filteredCollections.length,
        itemBuilder: (context, index) {
          final c = _filteredCollections[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 400),
            child: SlideAnimation(
              verticalOffset: 30.0,
              child: FadeInAnimation(child: _modernCollectionCard(c, primary)),
            ),
          );
        },
      ),
    );
  }

  Widget _modernCollectionCard(Map<String, dynamic> c, Color primary) {
    final status = (c['status'] ?? 'pending').toString().toLowerCase();
    final statusColor = status == 'paid' ? Colors.green : (status == 'pending' ? Colors.orange : Colors.red);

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
                  child: Icon(Icons.water_drop, color: primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c['fboName'] ?? 'Unknown', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                      Text(DateFormat('dd MMM yyyy').format(DateTime.parse(c['collectionDate'])), style: TextStyle(color: Colors.grey[500], fontSize: 12)),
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
                _metric("WEIGHT", "${c['quantityCollected']} kg", Colors.blue),
                _metric("GRADE", "${c['qualityGrade']}", Colors.teal),
                _metric("AMOUNT", "₹${c['totalAmount']}", primary),
              ],
            ),
          ),
          const Divider(height: 1),
          Row(
            children: [
              _actionBtn(Icons.visibility_outlined, "View", Colors.blue, () => _viewDetails(c)),
              if (status != 'paid')
                _actionBtn(Icons.payment_rounded, "Pay Now", Colors.green, () => _showPayNowModal(c)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String val, Color color) => Column(
    children: [
      Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
      Text(val, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 14)),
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
    child: ListView.builder(
      itemCount: 4, 
      itemBuilder: (_, __) => Container(
        height: 160, 
        margin: const EdgeInsets.all(16), 
        decoration: BoxDecoration(
          color: Colors.white, 
          borderRadius: BorderRadius.circular(20)
        )
      )
    ),
  );

  // View Details Modal
  void _viewDetails(Map<String, dynamic> c) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Collection Details"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow("FBO Name", c['fboName']),
            _detailRow("Collector", c['collectorName']),
            _detailRow("Grade", c['qualityGrade']),
            const Divider(),
            _detailRow("Weight", "${c['quantityCollected']} kg"),
            _detailRow("Amount", "₹${c['totalAmount']}"),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Close"))],
      ),
    );
  }

  Widget _detailRow(String l, dynamic v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [Text("$l: ", style: const TextStyle(fontWeight: FontWeight.bold)), Text(v?.toString() ?? "N/A")]),
  );

  void _showPayNowModal(Map<String, dynamic> collection) {
    double total = (collection['totalAmount'] ?? 0).toDouble();
    double paid = (collection['paymentDetails']?['amountPaid'] ?? 0).toDouble();
    double outstanding = total - paid;

    String paymentType = 'full';
    String method = 'Cash';
    final amountController = TextEditingController(text: outstanding.toString());
    final refController = TextEditingController();
    File? proofFile;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Process Payment - ${collection['fboName']}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Divider(),
              
              // Summary box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Payable: ₹${outstanding.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                    Text("Total: ₹${total.toStringAsFixed(2)}", style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Payment Type
              const Text("Payment Type", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Row(
                children: [
                  Radio(value: 'full', groupValue: paymentType, onChanged: (v) => setModalState(() {
                    paymentType = v!; 
                    amountController.text = outstanding.toString();
                  })),
                  const Text("Full"),
                  Radio(value: 'partial', groupValue: paymentType, onChanged: (v) => setModalState(() => paymentType = v!)),
                  const Text("Partial"),
                ],
              ),

              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                enabled: paymentType == 'partial',
                decoration: const InputDecoration(labelText: "Amount to Pay (₹)", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                value: method,
                decoration: const InputDecoration(labelText: "Method", border: OutlineInputBorder()),
                items: ['Cash', 'UPI', 'Bank Transfer', 'Cheque'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (v) => setModalState(() => method = v!),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: refController,
                decoration: const InputDecoration(labelText: "Reference (Optional)", border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),

              // Proof Upload
              OutlinedButton.icon(
                onPressed: () async {
                  final img = await ImagePicker().pickImage(source: ImageSource.gallery);
                  if (img != null) setModalState(() => proofFile = File(img.path));
                },
                icon: const Icon(Icons.upload_file),
                label: Text(proofFile == null ? "Upload Proof" : "Proof Selected ✅"),
              ),

              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, minimumSize: const Size(double.infinity, 50)),
                onPressed: () async {
                  // Validate amount
                  final amountText = amountController.text.trim();
                  if (amountText.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Please enter amount"))
                    );
                    return;
                  }
                  
                  final amount = double.tryParse(amountText);
                  if (amount == null || amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Please enter valid amount"))
                    );
                    return;
                  }
                  
                  // Get collection ID
                  final collectionId = collection['collectionId']?.toString() ?? '';
                  if (collectionId.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Invalid collection ID"))
                    );
                    return;
                  }
                  
                  // Call the adminUpdateCollectionPayment method
                  final res = await AdminApiService.adminUpdateCollectionPayment(
                    collectionId,        // First parameter - collectionId
                    method,              // Second parameter - paymentMethod
                    amount,              // Third parameter - amountPaid
                    paymentReference: refController.text.isNotEmpty ? refController.text : null,
                    paymentProof: proofFile,
                  );
                  
                  if (res['success'] == true) {
                    Navigator.pop(context);
                    _loadCollections();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Payment Successful"))
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res['error']?.toString() ?? "Payment failed"))
                    );
                  }
                },
                child: const Text("CONFIRM PAYMENT", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              )
            ],
          ),
        ),
      ),
    );
  }
}

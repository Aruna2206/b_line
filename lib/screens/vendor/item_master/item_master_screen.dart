import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/item_api_service.dart';
import '../../app_error_widget.dart'; // Rule 13
import '../../CustomDateRangePicker.dart'; // Your custom calendar

class VendorItemMasterScreen extends StatefulWidget {
  const VendorItemMasterScreen({super.key});

  @override
  State<VendorItemMasterScreen> createState() => _VendorItemMasterScreenState();
}

class _VendorItemMasterScreenState extends State<VendorItemMasterScreen> {
  // --- STATE VARIABLES ---
  bool _isLoading = true;
  bool _isDarkMode = false;
  bool _isSubmitting = false;
  List<dynamic> _items = [];
  List<dynamic> _filteredItems = [];

  // Rule 2: Search & Glow Focus
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Rule 3: Strict Date Logic (Reset to current month: 1st to Last Day)
  DateTime? _startDate;
  DateTime? _endDate;

  // Form controllers for Add Dialog
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _descFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _resetToDefaultDates(); // Rule 3: 1st of month to end of month
    _fetchItems();
    
    // Rule 2: Glow Border Listeners
    _searchFocusNode.addListener(() => setState(() {}));
    _nameFocus.addListener(() => setState(() {}));
    _descFocus.addListener(() => setState(() {}));
  }

  // FIXED: Logic to set 1st day to Last day of the month
  void _resetToDefaultDates() {
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59, 999);
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  // --- API LOGIC (Synced with UTC ISO Format for Website compatibility) ---
  Future<void> _fetchItems({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final String startIso = _startDate!.toUtc().toIso8601String();
      final String endIso = _endDate!.toUtc().toIso8601String();

      final res = await ItemApiService.getItems(
        limit: 100,
        startDate: startIso,
        endDate: endIso,
      );

      if (res['success'] == true) {
        setState(() {
          _items = res['data'] ?? [];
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
      _filteredItems = _items.where((item) {
        final name = (item['name'] ?? '').toString().toLowerCase();
        final id = (item['itemId'] ?? '').toString().toLowerCase();
        return query.isEmpty || name.contains(query) || id.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Role based: Vendor/FBO = Orange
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
          centerTitle: true,
          title: const Text('Item Master', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
        ),
        body: Column(
          children: [
            // Rule 1: Separated Stats Box (Independent of AppBar)
            _buildStatsHeader(lightPrimary, primary),

            // Rule 2 & 3: Glow Search & Custom Date Picker
            _buildActionSection(primary),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _fetchItems(silent: true),
                color: primary,
                child: _isLoading 
                  ? _buildShimmerLoading() 
                  : _filteredItems.isEmpty
                    ? AppErrorWidget(
                        type: _searchController.text.isEmpty ? ErrorType.noData : ErrorType.noSearchFound,
                        onRetry: _fetchItems,
                      )
                    : _buildItemList(primary),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showAddItemDialog,
          backgroundColor: primary,
          icon: const Icon(Icons.add_box_rounded, color: Colors.white),
          label: const Text("NEW ITEM", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  // Rule 1: Separated Stats Header with Countup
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
          _statItem("FILTERED", _filteredItems.length.toDouble(), primary),
          _divider(),
          _statItem("TOTAL MASTER", _items.length.toDouble(), Colors.blue),
        ],
      ),
    );
  }

  Widget _statItem(String label, double val, Color color) => Column(
    children: [
      Countup(
        begin: 0, end: val, duration: const Duration(seconds: 1),
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color),
      ),
      Text(label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
    ],
  );

  Widget _divider() => Container(height: 25, width: 1, color: Colors.grey.withOpacity(0.2));

  // Rule 2 & 3: Glow Search + Custom Date Selection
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
                hintText: "Search item name or ID...",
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
                  Icon(Icons.calendar_today_rounded, color: primary, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    "${DateFormat('dd MMM').format(_startDate ?? DateTime.now())} - ${DateFormat('dd MMM yyyy').format(_endDate ?? DateTime.now())}",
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

  // Rule 5: Modern Staggered List (Side-Entrance)
  Widget _buildItemList(Color primary) {
    return AnimationLimiter(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _filteredItems.length,
        itemBuilder: (context, index) {
          final item = _filteredItems[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 500),
            child: SlideAnimation(
              horizontalOffset: 50.0, // Slides in from the side
              child: FadeInAnimation(
                child: _modernItemCard(item, primary),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _modernItemCard(Map<String, dynamic> item, Color primary) {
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
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(Icons.inventory_2_rounded, color: primary)),
            title: Text(item['name'] ?? 'Unnamed', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            subtitle: Text(item['description'] ?? 'No description provided', style: TextStyle(color: Colors.grey[500], fontSize: 12), maxLines: 2),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
            onTap: () => _showItemDetails(item, primary),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Text("ID: ${item['itemId'] ?? 'N/A'}", style: TextStyle(fontSize: 10, color: Colors.grey[600], fontWeight: FontWeight.bold)),
                const Spacer(),
                Icon(Icons.history_rounded, size: 12, color: Colors.grey[400]),
                const SizedBox(width: 4),
                Text(_formatDate(item['createdAt']), style: TextStyle(fontSize: 10, color: Colors.grey[400])),
              ],
            ),
          )
        ],
      ),
    );
  }

  // --- ACTIONS & DIALOGS ---

  void _showAddItemDialog() {
    final primary = AppColors.getRoleColors('fbo')['primary'] ?? Colors.orange;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text("New Master Item", style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDialogField("Item Name", _nameController, _nameFocus, Icons.shopping_bag, primary),
              const SizedBox(height: 16),
              _buildDialogField("Description", _descController, _descFocus, Icons.notes, primary, maxLines: 3),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCEL")),
            ElevatedButton(
              onPressed: _isSubmitting ? null : () async {
                setDialogState(() => _isSubmitting = true);
                await _handleCreateItem();
                setDialogState(() => _isSubmitting = false);
              },
              style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: _isSubmitting ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text("CREATE"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDialogField(String label, TextEditingController ctrl, FocusNode fn, IconData icon, Color color, {int maxLines = 1}) {
    bool hasFocus = fn.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.black26 : Colors.grey[50],
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: hasFocus ? color : Colors.transparent, width: 2),
      ),
      child: TextField(
        controller: ctrl,
        focusNode: fn,
        maxLines: maxLines,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: hasFocus ? color : Colors.grey),
          prefixIcon: Icon(icon, size: 20, color: hasFocus ? color : Colors.grey),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }

  Future<void> _handleCreateItem() async {
    final res = await ItemApiService.createItem(name: _nameController.text.trim(), description: _descController.text.trim());
    if (res['success'] == true) {
      _nameController.clear(); _descController.clear();
      Navigator.pop(context);
      _fetchItems();
    }
  }

  Future<void> _openCustomPicker(Color primary) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(initialStart: _startDate!, initialEnd: _endDate!, role: 'fbo'),
    );
    if (picked != null) {
      setState(() { _startDate = picked.start; _endDate = picked.end; });
      _fetchItems();
    }
  }

  Widget _buildShimmerLoading() => ListView.builder(
    padding: const EdgeInsets.all(16), itemCount: 4,
    itemBuilder: (_, __) => Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: Container(height: 120, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
    ),
  );

  void _showItemDetails(Map<String, dynamic> item, Color primary) {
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
            const Text("Item Specification", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Divider(height: 30),
            _detailRow("Item Name", item['name']),
            _detailRow("Description", item['description']),
            _detailRow("Item ID", item['itemId']),
            _detailRow("Created On", _formatDate(item['createdAt'])),
            const SizedBox(height: 24),
            SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text("CLOSE"))),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)),
      const SizedBox(width: 20),
      Expanded(child: Text(value?.toString() ?? 'N/A', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
    ]),
  );

  String _formatDate(dynamic d) {
    if (d == null) return "N/A";
    try { return DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.parse(d.toString()).toLocal()); } catch (_) { return "N/A"; }
  }
}

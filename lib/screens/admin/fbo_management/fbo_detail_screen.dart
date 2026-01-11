import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';
import '../../app_error_widget.dart';

class FboDetailScreen extends StatefulWidget {
  final Map<String, dynamic> fbo;

  const FboDetailScreen({super.key, required this.fbo});

  @override
  State<FboDetailScreen> createState() => _FboDetailScreenState();
}

class _FboDetailScreenState extends State<FboDetailScreen> {
  bool _isDarkMode = false;
  Map<String, dynamic>? _fboDetails;
  bool _isLoading = true;
  Map<String, String> _collectorMap = {};

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _initialLoad();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _initialLoad() async {
    await _fetchCollectors();
    await _loadFboDetails();
  }

  Future<void> _fetchCollectors() async {
    try {
      final collectors = await AdminApiService.getAllCollectors();
      final Map<String, String> tempMap = {};
      for (var c in collectors) {
        tempMap[c['userId'].toString()] = c['name'].toString();
      }
      if (mounted) setState(() => _collectorMap = tempMap);
    } catch (e) {
      debugPrint("Collector error: $e");
    }
  }

  Future<void> _loadFboDetails() async {
    final fboId = widget.fbo['fboId'] ?? '';
    try {
      final result = await AdminApiService.getFBODetails(fboId);
      if (result['success'] == true) {
        if (mounted) setState(() { _fboDetails = result['data']; _isLoading = false; });
      } else {
        if (mounted) setState(() { _fboDetails = widget.fbo; _isLoading = false; });
      }
    } catch (e) {
      if (mounted) setState(() { _fboDetails = widget.fbo; _isLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.getRoleColors('admin');
    final primaryColor = colors['primary']!;
    final lightColor = colors['light']!;
    final data = _fboDetails ?? widget.fbo;

    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          title: const Text("FBO Profile", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.white)),
          backgroundColor: primaryColor,
          centerTitle: true,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          // leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20), onPressed: () => Navigator.pop(context)),
        ),
        body: _isLoading
            ? _buildShimmerLoading()
            : RefreshIndicator(
                onRefresh: _loadFboDetails,
                child: AnimationLimiter(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: AnimationConfiguration.toStaggeredList(
                      duration: const Duration(milliseconds: 500),
                      childAnimationBuilder: (widget) => SlideAnimation(verticalOffset: 50, child: FadeInAnimation(child: widget)),
                      children: [
                        // Rule 1: Separated Header Card
                        _buildBusinessHeader(data, lightColor, primaryColor),
                        
                        // Rule 5: Modern Professional Cards
                        _buildAssignmentSection(data, primaryColor),
                        
                        _buildDetailSection(
                          "Contact & Location",
                          Icons.contact_phone_rounded,
                          primaryColor,
                          [
                            _infoRow("Owner Name", data['contactPerson']?['name']),
                            _infoRow("Phone Number", data['contactPerson']?['phone']),
                            _infoRow("Email ID", data['contactPerson']?['email']),
                            _infoRow("Full Address", _getFullAddress(data['address'])),
                          ],
                          action: data['address']?['mapLink'] != null ? _buildMapBtn(data['address']?['mapLink']) : null,
                        ),

                        _buildDetailSection(
                          "Business & Legal",
                          Icons.gavel_rounded,
                          primaryColor,
                          [
                            _infoRow("Business Type", data['businessDetails']?['type']?.toString().toUpperCase()),
                            _infoRow("Establishment", data['businessDetails']?['establishmentYear']?.toString()),
                            _infoRow("FSSAI Number", data['businessDetails']?['fssaiNumber']),
                            _infoRow("GST Number", data['businessDetails']?['gstNumber']),
                          ],
                        ),

                        _buildDetailSection(
                          "Oil Collection Profile",
                          Icons.oil_barrel_rounded,
                          primaryColor,
                          [
                            _countRow("Monthly UCO", data['oilDetails']?['estimatedMonthlyUCO'], " kg"),
                            _countRow("Storage Capacity", data['oilDetails']?['storageCapacity'], " kg"),
                            _infoRow("Collection Frequency", data['oilDetails']?['collectionFrequency']),
                            _countRow("Price Agreement", data['oilDetails']?['pricePerKg'], " /kg", prefix: "₹"),
                          ],
                        ),

                        _buildDetailSection(
                          "Banking Details",
                          Icons.account_balance_rounded,
                          primaryColor,
                          [
                            _infoRow("Bank Name", data['bankDetails']?['bankName']),
                            _infoRow("Account Number", data['bankDetails']?['accountNumber']),
                            _infoRow("IFSC Code", data['bankDetails']?['ifscCode']),
                          ],
                        ),
                        
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  // Rule 1: Separated Header Card (Light Role Background)
  Widget _buildBusinessHeader(Map<String, dynamic> data, Color bgColor, Color primary) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : bgColor.withOpacity(0.3),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _badge(data['status']?.toString().toUpperCase() ?? 'PENDING', primary),
              Text(DateFormat('dd MMM yyyy').format(DateTime.parse(data['createdAt'].toString())),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 12),
          Text(data['businessName'] ?? 'N/A', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text("FBO ID: ${data['fboId']}", style: TextStyle(color: Colors.grey[600], fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildAssignmentSection(Map<String, dynamic> data, Color primary) {
    final collectors = data['assignedCollectors'] as List?;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Row(
        children: [
          CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(Icons.group, color: primary)),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("ASSIGNED COLLECTORS", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                Text(_getCollectorNames(collectors), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Rule 5: Modern Section Detail Cards
  Widget _buildDetailSection(String title, IconData icon, Color primary, List<Widget> children, {Widget? action}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: primary, size: 20),
                const SizedBox(width: 10),
                Text(title, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: primary)),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: children),
          ),
          if (action != null) ...[
            const Divider(height: 1),
            Padding(padding: const EdgeInsets.all(12), child: action),
          ]
        ],
      ),
    );
  }

  // Countup rows for Requirement 1
  Widget _countRow(String label, dynamic value, String suffix, {String prefix = ""}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
          Row(
            children: [
              if (prefix.isNotEmpty) Text(prefix, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
              Countup(
                begin: 0,
                end: double.tryParse(value.toString()) ?? 0,
                duration: const Duration(seconds: 1),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
              ),
              Text(suffix, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w500)),
          const SizedBox(width: 20),
          Expanded(child: Text(value?.toString() ?? 'N/A', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
        ],
      ),
    );
  }

  Widget _buildMapBtn(String link) {
    return SizedBox(
      width: double.infinity,
      child: TextButton.icon(
        onPressed: () async { if (await canLaunchUrl(Uri.parse(link))) await launchUrl(Uri.parse(link)); },
        icon: const Icon(Icons.location_on_outlined),
        label: const Text("VIEW LOCATION ON MAPS", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }

  // Requirement 4: Shimmer Loading
  Widget _buildShimmerLoading() {
    return Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(height: 120, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24))),
            const SizedBox(height: 16),
            Container(height: 200, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24))),
            const SizedBox(height: 16),
            Container(height: 200, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24))),
          ],
        ),
      ),
    );
  }

  String _getCollectorNames(List? ids) {
    if (ids == null || ids.isEmpty) return 'Unassigned';
    return ids.map((id) => _collectorMap[id.toString()] ?? id.toString()).join(', ');
  }

  String _getFullAddress(Map? address) {
    if (address == null) return "N/A";
    return [address['street'], address['area'], address['city'], address['state'], address['pincode']]
        .where((s) => s != null && s.toString().isNotEmpty)
        .join(', ');
  }
}

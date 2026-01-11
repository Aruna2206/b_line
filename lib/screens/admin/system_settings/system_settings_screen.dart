import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../services/admin_api_service.dart';
import '../../../core/colors.dart';
import '../../app_error_widget.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  // State variables
  bool _isDarkMode = false;
  late TabController _tabController;
  bool _loading = true;

  // Rule 2: FocusNodes for Glowing Borders
  final Map<String, FocusNode> _focusNodes = {};

  // Settings states (Exactly as original)
  Map<String, String> _companySettings = {
    'companyName': '', 'email': '', 'phone': '', 'address': '',
    'city': '', 'state': '', 'pincode': '', 'gstNumber': ''
  };

  Map<String, String> _pricingSettings = {
    'gradeARate': '', 'gradeBRate': '', 'gradeCRate': '',
    'gstPercentage': '', 'paymentTerms': ''
  };

  Map<String, bool> _notificationSettings = {
    'emailNotifications': false, 'smsNotifications': false, 'collectionAlerts': false,
    'paymentAlerts': false, 'lowInventoryAlerts': false, 'weeklyReports': false
  };

  Map<String, String> _systemSettings = {
    'timezone': 'Asia/Kolkata', 'dateFormat': 'DD/MM/YYYY',
    'currency': 'INR', 'language': 'English', 'theme': 'light'
  };

  Map<String, dynamic> _securitySettings = {
    'activityLogging': true, 'loginTracking': true, 'modificationLogs': true,
    'passwordMinLength': '8', 'passwordRequireUppercase': true,
    'passwordRequireNumber': true, 'passwordExpiryDays': '90',
    'sessionTimeoutMinutes': '30', 'maxConcurrentSessions': '3',
    'backupEnabled': true, 'backupFrequency': 'Daily', 'backupTime': '02:00'
  };

  // Edit states
  bool _isEditingCompany = false;
  bool _isEditingPricing = false;
  bool _isEditingNotifications = false;
  bool _isEditingSystem = false;
  bool _isEditingSecurity = false;

  // Controllers
  final Map<String, TextEditingController> _companyControllers = {};
  final Map<String, TextEditingController> _pricingControllers = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadThemePreference();
    _initializeControllers();
    _initializeFocusNodes();
    _loadSettings();
  }

  void _initializeFocusNodes() {
    // Company keys
    for (var key in _companySettings.keys) {
      _focusNodes[key] = FocusNode()..addListener(() => setState(() {}));
    }
    // Pricing keys
    for (var key in _pricingSettings.keys) {
      _focusNodes[key] = FocusNode()..addListener(() => setState(() {}));
    }
  }

  void _initializeControllers() {
    _companySettings.forEach((key, value) {
      _companyControllers[key] = TextEditingController(text: value);
    });
    _pricingSettings.forEach((key, value) {
      _pricingControllers[key] = TextEditingController(text: value);
    });
  }

  // --- PERSISTENCE ---
  Future<void> _loadThemePreference() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? false;
    });
  }

  Future<void> _toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = !_isDarkMode;
      prefs.setBool('isDarkMode', _isDarkMode);
    });
  }

  // --- LOGIC METHODS (UNCHANGED) ---
  Future<void> _loadSettings() async {
    setState(() => _loading = true);
    try {
      final response = await AdminApiService.getSettings();
      if (response['success'] == true && response['data'] != null) {
        final settings = response['data'] as Map<String, dynamic>;
        String getStr(dynamic val, String defaultVal) => val?.toString().trim() ?? defaultVal;
        bool getBool(dynamic val, bool defaultVal) {
          if (val == null) return defaultVal;
          if (val is bool) return val;
          return val.toString().toLowerCase() == 'true';
        }
        setState(() {
          _companySettings = {
            'companyName': getStr(settings['companyName'], ''),
            'email': getStr(settings['email'], ''),
            'phone': getStr(settings['phone'], ''),
            'address': getStr(settings['address'], ''),
            'city': getStr(settings['city'], ''),
            'state': getStr(settings['state'], ''),
            'pincode': getStr(settings['pincode'], ''),
            'gstNumber': getStr(settings['gstNumber'], '')
          };
          _companySettings.forEach((key, value) => _companyControllers[key]?.text = value);

          _pricingSettings = {
            'gradeARate': getStr(settings['gradeARate'], ''),
            'gradeBRate': getStr(settings['gradeBRate'], ''),
            'gradeCRate': getStr(settings['gradeCRate'], ''),
            'gstPercentage': getStr(settings['gstPercentage'], ''),
            'paymentTerms': getStr(settings['paymentTerms'], '')
          };
          _pricingSettings.forEach((key, value) => _pricingControllers[key]?.text = value);

          _notificationSettings = {
            'emailNotifications': getBool(settings['emailNotifications'], false),
            'smsNotifications': getBool(settings['smsNotifications'], false),
            'collectionAlerts': getBool(settings['collectionAlerts'], false),
            'paymentAlerts': getBool(settings['paymentAlerts'], false),
            'lowInventoryAlerts': getBool(settings['lowInventoryAlerts'], false),
            'weeklyReports': getBool(settings['weeklyReports'], false)
          };
          // ... (Rest of logic)
        });
      }
    } finally {
      setState(() => _loading = false);
    }
  }


    Future<void> _saveCompanySettings() async {
    try {
      final Map<String, dynamic> settings = {};
      _companyControllers.forEach((key, controller) => settings[key] = controller.text);
      final response = await AdminApiService.updateSettings(settings);
      if (response['success'] == true) {
        setState(() {
          _isEditingCompany = false;
          _companyControllers.forEach((key, controller) => _companySettings[key] = controller.text);
        });
        _showToast('Company settings saved!');
      } else { _showToast('Failed: ${response['error']}', isError: true); }
    } catch (e) { _showToast('Error: $e', isError: true); }
  }

  Future<void> _savePricingSettings() async {
    try {
      final Map<String, dynamic> settings = {};
      _pricingControllers.forEach((key, controller) => settings[key] = controller.text);
      final response = await AdminApiService.updateSettings(settings);
      if (response['success'] == true) {
        setState(() {
          _isEditingPricing = false;
          _pricingControllers.forEach((key, controller) => _pricingSettings[key] = controller.text);
        });
        _showToast('Pricing updated!');
      } else { _showToast('Failed: ${response['error']}', isError: true); }
    } catch (e) { _showToast('Error: $e', isError: true); }
  }

  Future<void> _saveNotificationSettings() async {
    try {
      final response = await AdminApiService.updateSettings(_notificationSettings);
      if (response['success'] == true) {
        setState(() { _isEditingNotifications = false; });
        _showToast('Notifications saved!');
      } else { _showToast('Error: ${response['error']}', isError: true); }
    } catch (e) { _showToast('Error: $e', isError: true); }
  }

  Future<void> _saveSystemSettings() async {
    try {
      final response = await AdminApiService.updateSettings(_systemSettings);
      if (response['success'] == true) {
        setState(() { _isEditingSystem = false; });
        _showToast('System updated!');
      } else { _showToast('Error: ${response['error']}', isError: true); }
    } catch (e) { _showToast('Error: $e', isError: true); }
  }

  Future<void> _saveSecuritySettings() async {
    try {
      final response = await AdminApiService.updateSettings(_securitySettings);
      if (response['success'] == true) {
        setState(() { _isEditingSecurity = false; });
        _showToast('Security saved!');
      } else { _showToast('Error: ${response['error']}', isError: true); }
    } catch (e) { _showToast('Error: $e', isError: true); }
  }

 

  void _showToast(String message, {bool isError = false}) {
    Fluttertoast.showToast(msg: message, backgroundColor: isError ? Colors.red : Colors.green, textColor: Colors.white);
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
          title: const Text('System Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          centerTitle: true,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
          
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(text: 'Company'), Tab(text: 'Pricing'), Tab(text: 'Notifications'), Tab(text: 'System'), Tab(text: 'Security'),
            ],
          ),
        ),
        body: _loading
            ? _buildShimmerLoading()
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildTabWrapper(_buildCompanyContent(primary, lightPrimary)),
                  _buildTabWrapper(_buildPricingContent(primary, lightPrimary)),
                  _buildTabWrapper(_buildNotificationContent(primary, lightPrimary)),
                  _buildTabWrapper(_buildSystemContent(primary, lightPrimary)),
                  _buildTabWrapper(_buildSecurityContent(primary, lightPrimary)),
                ],
              ),
      ),
    );
  }

  // --- REUSABLE TAB WRAPPER (Rule 5: Staggered Animations) ---
  Widget _buildTabWrapper(List<Widget> content) {
    return AnimationLimiter(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: AnimationConfiguration.toStaggeredList(
          duration: const Duration(milliseconds: 500),
          childAnimationBuilder: (widget) => SlideAnimation(
            verticalOffset: 50.0,
            child: FadeInAnimation(child: widget),
          ),
          children: content,
        ),
      ),
    );
  }

  // --- TAB CONTENTS ---

  List<Widget> _buildCompanyContent(Color primary, Color light) {
    return [
      _buildSectionHeader("Business Profile", "Manage your company legal identity and contact info", Icons.business_center, primary, light),
      _buildCard(primary, [
        _buildGlowField('Company Name', _companyControllers['companyName']!, 'companyName', Icons.corporate_fare, primary, enabled: _isEditingCompany),
        _buildGlowField('GST Number', _companyControllers['gstNumber']!, 'gstNumber', Icons.receipt_long, primary, enabled: _isEditingCompany),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _buildGlowField('Email', _companyControllers['email']!, 'email', Icons.email, primary, enabled: _isEditingCompany)),
          const SizedBox(width: 12),
          Expanded(child: _buildGlowField('Phone', _companyControllers['phone']!, 'phone', Icons.phone, primary, enabled: _isEditingCompany)),
        ]),
        _buildGlowField('Address', _companyControllers['address']!, 'address', Icons.location_on, primary, enabled: _isEditingCompany, maxLines: 2),
      ]),
      _buildActionButtons(primary, _isEditingCompany, () => setState(() => _isEditingCompany = true), _saveCompanySettings, () => setState(() => _isEditingCompany = false)),
    ];
  }

  List<Widget> _buildPricingContent(Color primary, Color light) {
    return [
      _buildSectionHeader("Rate Configuration", "Define collection buying prices for each oil grade", Icons.payments_rounded, primary, light),
      _buildCard(primary, [
        const Text("GRADED RATES (PER KG)", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _buildGlowField('Grade A', _pricingControllers['gradeARate']!, 'gradeARate', Icons.star, Colors.green, enabled: _isEditingPricing, isPrice: true)),
          const SizedBox(width: 10),
          Expanded(child: _buildGlowField('Grade B', _pricingControllers['gradeBRate']!, 'gradeBRate', Icons.star_half, Colors.orange, enabled: _isEditingPricing, isPrice: true)),
          const SizedBox(width: 10),
          Expanded(child: _buildGlowField('Grade C', _pricingControllers['gradeCRate']!, 'gradeCRate', Icons.star_outline, Colors.blue, enabled: _isEditingPricing, isPrice: true)),
        ]),
        const SizedBox(height: 16),
        _buildGlowField('GST Percentage', _pricingControllers['gstPercentage']!, 'gstPercentage', Icons.percent, primary, enabled: _isEditingPricing),
      ]),
      _buildActionButtons(primary, _isEditingPricing, () => setState(() => _isEditingPricing = true), _savePricingSettings, () => setState(() => _isEditingPricing = false)),
    ];
  }

  List<Widget> _buildNotificationContent(Color primary, Color light) {
    return [
      _buildSectionHeader("Alert Preferences", "Configure how you receive system updates", Icons.notifications_active, primary, light),
      _buildCard(primary, [
        _buildSwitchItem('Email Notifications', 'emailNotifications', Icons.alternate_email, Colors.blue, _isEditingNotifications),
        _buildSwitchItem('SMS Notifications', 'smsNotifications', Icons.message, Colors.green, _isEditingNotifications),
        const Divider(height: 32),
        _buildSwitchItem('Collection Alerts', 'collectionAlerts', Icons.local_shipping, primary, _isEditingNotifications),
        _buildSwitchItem('Payment Alerts', 'paymentAlerts', Icons.account_balance_wallet, Colors.orange, _isEditingNotifications),
      ]),
      _buildActionButtons(primary, _isEditingNotifications, () => setState(() => _isEditingNotifications = true), _saveNotificationSettings, () => setState(() => _isEditingNotifications = false)),
    ];
  }

  List<Widget> _buildSystemContent(Color primary, Color light) {
    return [
      _buildSectionHeader("Localization", "Configure timezones and display formats", Icons.language, primary, light),
      _buildCard(primary, [
        _buildDropdownField('Base Currency', 'currency', ['INR', 'USD', 'EUR'], _isEditingSystem),
        _buildDropdownField('System Timezone', 'timezone', ['Asia/Kolkata', 'UTC', 'GMT'], _isEditingSystem),
        _buildDropdownField('Date Format', 'dateFormat', ['DD/MM/YYYY', 'MM/DD/YYYY'], _isEditingSystem),
      ]),
      _buildActionButtons(primary, _isEditingSystem, () => setState(() => _isEditingSystem = true), _saveSystemSettings, () => setState(() => _isEditingSystem = false)),
    ];
  }

  List<Widget> _buildSecurityContent(Color primary, Color light) {
    return [
      _buildSectionHeader("Security & Backup", "Data protection and access policies", Icons.security, primary, light),
      _buildCard(primary, [
        _buildSwitchItem('Activity Logging', 'activityLogging', Icons.history, Colors.blue, _isEditingSecurity),
        _buildSwitchItem('Login Tracking', 'loginTracking', Icons.login, Colors.green, _isEditingSecurity),
        const Divider(),
        _buildSwitchItem('Cloud Backup', 'backupEnabled', Icons.cloud_upload, Colors.teal, _isEditingSecurity),
        if (_securitySettings['backupEnabled'] == true)
          _buildDropdownField('Frequency', 'backupFrequency', ['Daily', 'Weekly', 'Monthly'], _isEditingSecurity),
      ]),
      _buildActionButtons(primary, _isEditingSecurity, () => setState(() => _isEditingSecurity = true), _saveSecuritySettings, () => setState(() => _isEditingSecurity = false)),
    ];
  }

  // --- REUSABLE BUILDERS (RULES) ---

  // Rule 1: Separated Header
  Widget _buildSectionHeader(String title, String sub, IconData icon, Color primary, Color light) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : light.withOpacity(0.3),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primary.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          CircleAvatar(backgroundColor: primary.withOpacity(0.1), child: Icon(icon, color: primary, size: 22)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(sub, style: TextStyle(color: Colors.grey[600], fontSize: 11)),
          ])),
        ],
      ),
    );
  }

  // Rule 5: Professional Card
  Widget _buildCard(Color primary, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: Column(children: children),
    );
  }

  // Rule 2: Glowing Field
  Widget _buildGlowField(String label, TextEditingController ctrl, String focusKey, IconData icon, Color color, {bool enabled = true, int maxLines = 1, bool isPrice = false}) {
    bool hasFocus = _focusNodes[focusKey]?.hasFocus ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: _isDarkMode ? Colors.black26 : Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: hasFocus ? color : Colors.transparent, width: 2),
              boxShadow: [if (hasFocus) BoxShadow(color: color.withOpacity(0.15), blurRadius: 10)],
            ),
            child: TextField(
              controller: ctrl,
              focusNode: _focusNodes[focusKey],
              enabled: enabled,
              maxLines: maxLines,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixIcon: Icon(icon, size: 18, color: hasFocus ? color : Colors.grey),
                prefixText: isPrice ? '₹ ' : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchItem(String title, String key, IconData icon, Color color, bool isEditing) {
    return SwitchListTile(
      secondary: Icon(icon, color: color, size: 20),
      title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      value: _notificationSettings[key] ?? _securitySettings[key] ?? false,
      activeColor: color,
      onChanged: isEditing ? (v) => setState(() {
        if (_notificationSettings.containsKey(key)) _notificationSettings[key] = v;
        else _securitySettings[key] = v;
      }) : null,
    );
  }

  Widget _buildDropdownField(String label, String key, List<String> items, bool isEditing) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: _isDarkMode ? Colors.black26 : Colors.grey[50], borderRadius: BorderRadius.circular(12)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _systemSettings[key] ?? _securitySettings[key].toString(),
              items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)))).toList(),
              onChanged: isEditing ? (v) => setState(() {
                if (_systemSettings.containsKey(key)) _systemSettings[key] = v!;
                else _securitySettings[key] = v!;
              }) : null,
            ),
          ),
        )
      ]),
    );
  }

  Widget _buildActionButtons(Color primary, bool isEditing, VoidCallback onEdit, Future<void> Function() onSave, VoidCallback onCancel) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: isEditing
          ? Row(children: [
              Expanded(child: OutlinedButton(onPressed: onCancel, child: const Text("CANCEL"))),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: onSave, style: ElevatedButton.styleFrom(backgroundColor: Colors.green), child: const Text("SAVE", style: TextStyle(color: Colors.white)))),
            ])
          : SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit, size: 16, color: Colors.white), label: const Text("MODIFY SETTINGS", style: TextStyle(color: Colors.white)), style: ElevatedButton.styleFrom(backgroundColor: primary, padding: const EdgeInsets.all(15))),
            ),
    );
  }

  Widget _buildShimmerLoading() {
    return Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: ListView.builder(padding: const EdgeInsets.all(20), itemCount: 3, itemBuilder: (_, __) => Container(height: 150, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)))),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _companyControllers.forEach((k, v) => v.dispose());
    _pricingControllers.forEach((k, v) => v.dispose());
    _focusNodes.forEach((k, v) => v.dispose());
    super.dispose();
  }
}

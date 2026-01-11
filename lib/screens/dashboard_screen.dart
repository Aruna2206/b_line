import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:countup/countup.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Your existing imports
import '../core/colors.dart';
import './CustomDateRangePicker.dart';
import './CustomDateRangePicker.dart'; // The file we wrote in previous step

// Service Imports (Keep your existing ones)
import '../services/admin_api_service.dart';
import '../services/collection_api_service.dart';
import '../services/enrollment_api_service.dart';
import '../services/vendor_api_service.dart';

// Screen Imports (Keep your existing ones...)
import '../screens/admin/fbo_management/fbo_management_screen.dart';
import '../screens/admin/billing_payments/billing_payments_screen.dart';
import '../screens/admin/collections_overview/collections_overview_screen.dart';
import '../screens/admin/system_settings/system_settings_screen.dart';
import '../screens/admin/user_management/user_management_screen.dart';
import '../screens/admin/trip_tracking/trip_tracking_screen.dart';
import '../screens/marketingTeam/fbo_list/fbo_list_screen.dart';
import '../screens/collectionAgent/assigned_fbos/assigned_fbos_screen.dart';
import '../screens/collectionAgent/collection_entry/collection_entry_screen.dart';
import '../screens/collectionAgent/generate_bills/generate_bills_screen.dart';
import '../screens/vendor/my_bills/my_bills_screen.dart';
import '../screens/vendor/my_collections/my_collections_screen.dart';
import '../screens/vendor/payment_history/payment_history_screen.dart';
import '../screens/vendor/item_master/item_master_screen.dart';
import '../screens/vendor/support_help/support_help_screen.dart';
import '../screens/marketingTeam/fbo_enrollment/add_edit_fbo_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/admin/generate_bills/admin_generate_bills_screen.dart';



class DashboardScreen extends StatefulWidget {
  final String userRole;
  final Color roleColor;
  final String userName;
  final Map<String, dynamic>? userData;
  final String? token;

  const DashboardScreen({
    super.key,
    required this.userRole,
    required this.roleColor,
    required this.userName,
    this.userData,
    this.token,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isDarkMode = false;
  bool _isLoading = true;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  
  Map<String, dynamic> _stats = {};
  DateTime? _selectedStartDate;
  DateTime? _selectedEndDate;

  @override
  void initState() {
    super.initState();
    _loadThemeSettings(); // Requirement 8
    
    final now = DateTime.now();
    _selectedStartDate = DateTime(now.year, now.month, 1);
    _selectedEndDate = DateTime(now.year, now.month + 1, 0);
    
    _loadDashboardData();
  }

  // --- Requirement 8: Persistence ---
  Future<void> _loadThemeSettings() async {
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

  Future<void> _loadDashboardData({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      Map<String, dynamic> response = {};
      final role = widget.userRole.toLowerCase();
      String startDate = DateFormat('yyyy-MM-dd').format(_selectedStartDate!);
      String endDate = DateFormat('yyyy-MM-dd').format(_selectedEndDate!);

      // Your existing API logic
      if (role == 'admin') {
        response = await AdminApiService.getDashboardStats(startDate: startDate, endDate: endDate);
      } else if (role == 'enrollment_team') {
        response = await EnrollmentApiService.getDashboardStats(startDate: startDate, endDate: endDate);
      } else if (role == 'collection_team') {
        response = await CollectionApiService.getDashboardStats();
      } 
       else if (role == 'fbo') {
  print('🔄 Fetching vendor dashboard data...');
  response = await VendorApiService.getDashboardStats(
    startDate: startDate, 
    endDate: endDate
  );
  
  print('📊 Vendor Dashboard Response:');
  print('   Success: ${response['success']}');
  print('   Has Error: ${response.containsKey('error')}');
  print('   Data Keys: ${response.keys.where((k) => k != 'success' && k != 'error').toList()}');
  
  if (response['success'] == false) {
    print('❌ Dashboard Error: ${response['error']}');
    // Show error message to user
  }
}
      
      // else if (role == 'fbo') {
      //   print('working');
      //   response = await VendorApiService.getDashboardStats(startDate: startDate, endDate: endDate);
      // }


      if (response['success'] == true) {
        setState(() {
          _stats = response['data'] ?? {};
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // Helper to extract clean double for Countup animation
  double _parseNumber(dynamic val) {
    if (val == null) return 0.0;
    String clean = val.toString().replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(clean) ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final roleData = _getRoleSpecificData();
    final cards = roleData['cards'] as List;
    
    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        drawer: _buildDrawer(roleData['menuItems']),
        appBar: _buildAppBar(),
        body: RefreshIndicator( // Requirement 4: Pull to Refresh
          onRefresh: _loadDashboardData,
          color: widget.roleColor,
          child: _isLoading 
            ? _buildShimmerLoading() // Requirement 4: Shimmer
            : AnimationLimiter( // Requirement 9 & 10: One-by-one animation
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: AnimationConfiguration.toStaggeredList(
                    duration: const Duration(milliseconds: 600),
                    childAnimationBuilder: (widget) => SlideAnimation(
                      verticalOffset: 50.0,
                      child: FadeInAnimation(child: widget),
                    ),
                    children: [
                      _buildWelcomeSection(roleData['greeting']),
                      const SizedBox(height: 20),
                      _buildDateFilterSection(),
                      const SizedBox(height: 25),
                      _buildCardsGrid(cards),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }

  // --- Requirement 4: Shimmer Implementation ---
  Widget _buildShimmerLoading() {
    return Shimmer.fromColors(
      baseColor: _isDarkMode ? Colors.grey[800]! : Colors.grey[300]!,
      highlightColor: _isDarkMode ? Colors.grey[700]! : Colors.grey[100]!,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(height: 80, width: double.infinity, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15))),
            const SizedBox(height: 20),
            GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 15, mainAxisSpacing: 15),
              itemCount: 4,
              itemBuilder: (_, __) => Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20))),
            )
          ],
        ),
      ),
    );
  }

  // --- Requirement 1 & 5: Attractive Cards with Count Animation ---
  Widget _buildCardsGrid(List cards) {
    double screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount = screenWidth > 600 ? 3 : 2; // Requirement 6: Responsive

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.85,
      ),
      itemCount: cards.length,
      itemBuilder: (context, index) {
        final card = cards[index];
        return Container(
          decoration: BoxDecoration(
            color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: widget.roleColor.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 10),
              )
            ],
            border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: widget.roleColor.withOpacity(0.1),
                  child: Icon(card['icon'], color: widget.roleColor),
                ),
                const Spacer(),
                // Requirement 1: Count Animation
                Row(
                  children: [
                    if(card['value'].toString().contains('₹')) 
                       Text('₹', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: widget.roleColor)),
                    Countup(
                      begin: 0,
                      end: _parseNumber(card['value']),
                      duration: const Duration(seconds: 2),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: _isDarkMode ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    if(card['value'].toString().contains('kg'))
                      const Text(' kg', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  card['title'],
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[500]),
                ),
                const SizedBox(height: 2),
                Text(
                  card['subtitle'],
                  style: TextStyle(fontSize: 11, color: widget.roleColor.withOpacity(0.7)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

    Future<void> _openCustomRangePicker(BuildContext context) async {
    final DateTimeRange? picked = await showDialog<DateTimeRange>(
      context: context,
      builder: (context) => CustomDateRangePicker(
        initialStart: _selectedStartDate ?? DateTime.now().subtract(const Duration(days: 7)),
        initialEnd: _selectedEndDate ?? DateTime.now(),
        role: widget.userRole,
      ),
    );

    if (picked != null) {
      setState(() {
        _selectedStartDate = picked.start;
        _selectedEndDate = picked.end;
      });
      _loadDashboardData();
    }
  }

  // --- Requirement 7: Attractive Date Picker ---
  Widget _buildDateFilterSection() {
    return InkWell(
      onTap: () => _openCustomRangePicker(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [widget.roleColor, widget.roleColor.withOpacity(0.8)]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Date Range", style: TextStyle(color: Colors.white70, fontSize: 10)),
                Text(
                  '${DateFormat('dd MMM').format(_selectedStartDate!)} - ${DateFormat('dd MMM yyyy').format(_selectedEndDate!)}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Spacer(),
            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 14),
          ],
        ),
      ),
    );
  }

  // --- Requirement 8: Custom AppBar with Toggle ---
  // --- Requirement 8: Custom AppBar with Toggle ---
PreferredSizeWidget _buildAppBar() {
  return AppBar(
    backgroundColor: widget.roleColor, // Apply theme color
    elevation: 4,
    centerTitle: false,
    leading: IconButton(
      icon: Icon(Icons.menu_rounded, color: Colors.white), // White icon for better contrast
      onPressed: () => _scaffoldKey.currentState!.openDrawer(),
    ),
    title: Text(
      "Dashboard",
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20),
    ),
    actions: [
      // Profile Icon - Replaces the toggle button
      IconButton(
        icon: Icon(Icons.person, color: Colors.white, size: 26),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ProfileScreenS(), // Navigate to user profile
            ),
          );
        },
        tooltip: 'My Profile',
      ),
      const SizedBox(width: 8),
    ],
  );
}
  // PreferredSizeWidget _buildAppBar() {
  //   return AppBar(
  //     backgroundColor: Colors.transparent,
  //     elevation: 0,
  //     centerTitle: false,
  //     leading: IconButton(
  //       icon: Icon(Icons.menu_rounded, color: _isDarkMode ? Colors.white : Colors.black87),
  //       onPressed: () => _scaffoldKey.currentState!.openDrawer(),
  //     ),
  //     title: Text(
  //       "Dashboard",
  //       style: TextStyle(color: _isDarkMode ? Colors.white : Colors.black87, fontWeight: FontWeight.w800),
  //     ),
  //     actions: [
  //       IconButton(
  //         icon: Icon(_isDarkMode ? Icons.light_mode : Icons.dark_mode),
  //         onPressed: _toggleTheme,
  //       ),
  //       const SizedBox(width: 8),
  //     ],
  //   );
  // }

  Widget _buildWelcomeSection(String greeting) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Hello, ${widget.userName.split(' ')[0]}! 👋",
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
        ),
        Text(
          greeting,
          style: TextStyle(color: Colors.grey[600], fontSize: 16),
        ),
      ],
    );
  }



  // Helper logic to build role specific cards (Cleanly formatted)
  Map<String, dynamic> _getRoleSpecificData() {
     final role = widget.userRole.toLowerCase();
     final List<Map<String, dynamic>> _adminMenu = [
  {'title': 'Dashboard', 'icon': Icons.dashboard},
  {'title': 'User Management', 'icon': Icons.people},
  {'title': 'FBO Management', 'icon': Icons.business},
  {'title': 'Trip Tracking', 'icon': Icons.map},
  {'title': 'Collection Overview', 'icon': Icons.collections},
  // {'title': 'Trip Tracking', 'icon': Icons.map},
  {'title': 'Generate Billing & Payment', 'icon': Icons.receipt_long},
  // {'title': 'Billings & Payments', 'icon': Icons.payments},
  {'title': 'Settings', 'icon': Icons.settings},
];

final List<Map<String, dynamic>> _marketingMenu = [
  {'title': 'Dashboard', 'icon': Icons.dashboard},
  {'title': 'New FBO Enrollment', 'icon': Icons.person_add_alt},
  {'title': 'FBO List', 'icon': Icons.list_alt},
];

final List<Map<String, dynamic>> _collectionMenu = [
  {'title': 'Dashboard', 'icon': Icons.dashboard},
  {'title': 'Assigned FBOs', 'icon': Icons.assignment},
  {'title': 'Collection Entry', 'icon': Icons.add_circle},
  {'title': 'Generate Bills', 'icon': Icons.receipt_long},
];

final List<Map<String, dynamic>> _fboMenu = [
  {'title': 'Dashboard', 'icon': Icons.dashboard},
  {'title': 'item master', 'icon': Icons.manage_history_rounded},
  {'title': 'Collections', 'icon': Icons.history},
  {'title': 'Payments', 'icon': Icons.payments},
  {'title': 'Bills', 'icon': Icons.receipt},
  {'title': 'Support', 'icon': Icons.support_agent},
];

// Method to get menu items based on role
List<Map<String, dynamic>> _getMenuForRole(String role) {
  switch (role.toLowerCase()) {
    case 'admin':
      return _adminMenu;
    case 'enrollment_team':
      return _marketingMenu;
    case 'collection_team':
      return _collectionMenu;
    case 'fbo':
      return _fboMenu;
    default:
      return [];
  }
}

     // ... logic to return cards and menuItems (keep your existing mapping logic here)
     // Ensure values are passed to cards as strings/numbers
     return {
       'greeting': role == 'admin' ? 'System Overview' : 'Performance Tracking',
       'cards': _stats.isEmpty ? [] : _buildCardsForRole(role),
        'menuItems': _getMenuForRole(role),
     };
  }


    String _getVal(dynamic parent, String key, [String suffix = ""]) {
    if (parent == null) return "0" + suffix;
    
    // If parent is Map and contains the key
    if (parent is Map) {
      if (parent.containsKey(key)) {
        final value = parent[key];
        if (value == null) return "0" + suffix;
        
        // If the value is itself a Map with nested data
        if (value is Map) {
          // Try common nested keys
          if (value.containsKey('count')) {
            return value['count'].toString() + suffix;
          } else if (value.containsKey('value')) {
            return value['value'].toString() + suffix;
          } else if (value.containsKey('amount')) {
            return value['amount'].toString() + suffix;
          } else if (value.containsKey('quantity')) {
            return value['quantity'].toString() + suffix;
          }
          // Return first numeric value if found
          final numericEntry = value.entries.firstWhere(
            (entry) => entry.value is num,
            orElse: () => MapEntry('', 0)
          );
          if (numericEntry.value != 0) {
            return numericEntry.value.toString() + suffix;
          }
        }
        
        return value.toString() + suffix;
      }
    }
    
    // If parent itself is the value we want
    if (parent is num) return parent.toString() + suffix;
    if (parent is String) return parent + suffix;
    
    return "0" + suffix;
  }





  List<Map<String, dynamic>> _buildCardsForRole(String role) {
  if (role == 'admin') {
    return [
      {
        'title': 'Total FBOs', 
        'value': _getVal(_stats, 'totalFBOs'),
        'subtitle': 'Partner Businesses', 
        'icon': Icons.business
      },
      {
        'title': 'Active FBOs', 
        'value': _getVal(_stats, 'activeFBOs'),
        'subtitle': 'Currently Active', 
        'icon': Icons.check_circle
      },
      {
        'title': 'Total Collections', 
        'value': _getVal(_stats, 'totalCollections'),
        'subtitle': 'Volume Collected', 
        'icon': Icons.local_shipping
      },
      {
        'title': 'Total Revenue', 
        'value': '₹${_getVal(_stats, 'totalRevenue')}',
        'subtitle': 'Total Amount', 
        'icon': Icons.currency_rupee
      },
    ];
  } else if (role == 'enrollment_team') {
    return [
      {
        'title': 'Total Enrolled', 
        'value': _getVal(_stats, 'totalEnrolled'), 
        'subtitle': 'Added by you', 
        'icon': Icons.business
      },
      {
        'title': 'Active Clients', 
        'value': _getVal(_stats, 'activeClients'), 
        'subtitle': 'Approved FBOs', 
        'icon': Icons.people
      },
      {
        'title': 'Pending Approvals', 
        'value': _getVal(_stats, 'pendingApprovals'), 
        'subtitle': 'In Review', 
        'icon': Icons.pending_actions
      },
      {
        'title': 'Target', 
        'value': '${_getVal(_stats, 'achieved')}/${_getVal(_stats, 'monthlyTarget')}', 
        'subtitle': 'Monthly Goal', 
        'icon': Icons.trending_up
      },
    ];
  } else if (role == 'collection_team') {
    final today = _stats['todayStats'] ?? {};
    return [
      {
        'title': 'Assigned FBOs', 
        'value': _getVal(_stats, 'assignedFBOs'), 
        'subtitle': 'Total Assigned', 
        'icon': Icons.assignment
      },
      {
        'title': "Today's Volume", 
        'value': _getVal(today, 'quantity', ' kg'), 
        'subtitle': 'Pickups Today', 
        'icon': Icons.today
      },
      {
        'title': 'Total Trips', 
        'value': _getVal(_stats['weeklyStats'] ?? {}, 'trips'), 
        'subtitle': 'This Week', 
        'icon': Icons.calendar_today
      },
      {
        'title': 'Average Volume', 
        'value': _getVal(_stats, 'averageVolume', ' kg'), 
        'subtitle': 'Per Pickup', 
        'icon': Icons.oil_barrel
      },
    ];
  } else if (role == 'fbo') {
    return [
      {
        'title': 'Total Collections', 
        'value': _getVal(_stats, 'totalCollections'), 
        'subtitle': 'All Time', 
        'icon': Icons.collections
      },
      {
        'title': 'Total Volume', 
        'value': _getVal(_stats, 'totalVolume', ' kg'), 
        'subtitle': 'Handed Over', 
        'icon': Icons.oil_barrel
      },
      {
        'title': 'Total Earnings', 
        'value': '₹${_getVal(_stats, 'totalEarnings')}', 
        'subtitle': 'Amount Received', 
        'icon': Icons.currency_rupee
      },
      {
        'title': 'Pending Payment', 
        'value': '₹${_getVal(_stats, 'pendingAmount')}', 
        'subtitle': 'To be Received', 
        'icon': Icons.pending
      },
    ];
  }
  
  // Return empty list for unknown roles
  return [];
}

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _isDarkMode ? Colors.grey[900] : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Confirm Logout',
          style: TextStyle(
            color: widget.roleColor,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to logout from ${widget.userRole}?',
          style: TextStyle(
            color: _isDarkMode ? Colors.white70 : AppColors.textSecondary,
            fontSize: 15,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CANCEL',
              style: TextStyle(
                color: _isDarkMode ? Colors.white70 : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/',
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.roleColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'LOGOUT',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildDrawer(List<Map<String, dynamic>> menuItems) {
  return Drawer(
    backgroundColor: _isDarkMode ? Colors.grey[900] : Colors.white,
    width: 280,
    child: Column(
      children: [
        // Drawer Header with Role Color
        Container(
          height: 200,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                widget.roleColor,
                Color.lerp(widget.roleColor, Colors.black, 0.2)!,
              ],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  child: Icon(
                    Icons.person,
                    size: 60,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  widget.userName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    widget.userRole,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 20),
            children: [
              // Menu Items
              ...menuItems.map((item) {
                return ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.roleColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      item['icon'],
                      color: widget.roleColor,
                      size: 22,
                    ),
                  ),
                  title: Text(
                    item['title'],
                    style: TextStyle(
                      color: _isDarkMode ? Colors.white : AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: _isDarkMode ? Colors.white60 : Colors.grey.shade500,
                  ),
                  onTap: () => _handleNavigation(item['title']),
                );
              }).toList(),
              
              const SizedBox(height: 20),
              
              // Divider
              Divider(
                color: _isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                height: 1,
              ),
              
              const SizedBox(height: 10),
              
              // Theme Toggle Button - FIXED VERSION
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: _isDarkMode ? Colors.grey[800] : Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: widget.roleColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _isDarkMode ? Icons.light_mode : Icons.dark_mode,
                        color: widget.roleColor,
                        size: 22,
                      ),
                    ),
                    title: Text(
                      _isDarkMode ? 'Light' : 'Dark',
                      style: TextStyle(
                        color: _isDarkMode ? Colors.white : AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    trailing: Switch.adaptive(
                      value: _isDarkMode,
                      onChanged: (value) async {
                        await _toggleTheme(); // Call the toggle method
                        setState(() {
                          _isDarkMode = value;
                        });
                      },
                      activeColor: widget.roleColor,
                      activeTrackColor: widget.roleColor.withOpacity(0.3),
                      inactiveTrackColor: Colors.grey[400],
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 10),
              
              // Divider
              Divider(
                color: _isDarkMode ? Colors.grey.shade700 : Colors.grey.shade300,
                height: 1,
              ),
              
              const SizedBox(height: 10),
              
              // Logout Button
              Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: _handleLogout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.roleColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.logout, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        'LOGOUT',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

  void _handleNavigation(String title) {
    Navigator.pop(context);
    Widget? target;
    switch (title) {
      case 'Dashboard':
        // Already on dashboard
        break;
      case 'User Management':
        target = const UserManagementScreen();
        break;
      case 'FBO Management':
        target = const FboManagementScreen();
        break;
      case 'Collection Overview':
        target = const CollectionsOverviewScreen();
        break;
      case 'Trip Tracking':
        target = const AdminTripTrackingScreen();
        break;
      case 'Billings & Payments':
        target = const BillingPaymentsScreen();
        break;
      case 'Settings':
        target = const SettingsScreen();
        break;
      case 'New FBO Enrollment':
        target = const AddEditFboScreenS();
        break;
      case 'FBO List':
        target = const FBOListScreen();
        break;
      case 'Generate Billing & Payment':
        target = const AdminGenerateBillsScreen();
        break;

      case 'Assigned FBOs':
        target = const AssignedFBOScreen();
        break;
      case 'Collection Entry':
        target = const CollectionEntryScreen();
        break;
      case 'Generate Bills':
        target = const GenerateBillsScreen();
        break;
      case 'Collections':
        target = const MyCollectionsScreen();
        break;
      case 'Payments':
        target = const PaymentHistoryScreen();
        break;
      case 'Bills':
        target = const MyBillsScreen();
        break;
      case 'item master':
         target = const VendorItemMasterScreen();
        break;
      case 'Support':
        target = const SupportHelpScreen();
        break;
    }
    if (target != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => target!));
    }
  }
}
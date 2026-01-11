import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import '../../../core/colors.dart';
import '../../../services/admin_api_service.dart';
import '../../../services/common_api_service.dart';
import '../fbo_list/fbo_list_screen.dart';

class AddEditFboScreenS extends StatefulWidget {
  final Map<String, dynamic>? fbo;
  const AddEditFboScreenS({super.key, this.fbo});

  @override
  State<AddEditFboScreenS> createState() => _AddEditFboScreenState();
}

class _AddEditFboScreenState extends State<AddEditFboScreenS> {
  final _formKey = GlobalKey<FormState>();
  int _currentStep = 0;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isDarkMode = false;

  // --- CONTROLLERS (Consolidated like admin version) ---
  final Map<String, TextEditingController> _controllers = {
    'busName': TextEditingController(),
    'conName': TextEditingController(),
    'conDesig': TextEditingController(),
    'conPhone': TextEditingController(),
    'conEmail': TextEditingController(),
    'street': TextEditingController(),
    'area': TextEditingController(),
    'city': TextEditingController(),
    'state': TextEditingController(),
    'pincode': TextEditingController(),
    'mapLink': TextEditingController(),
    'landmark': TextEditingController(),
    'lat': TextEditingController(),
    'lng': TextEditingController(),
    'gst': TextEditingController(),
    'fssai': TextEditingController(),
    'pan': TextEditingController(),
    'aadhar': TextEditingController(),
    'kitchenCode': TextEditingController(),
    'estYear': TextEditingController(),
    'capacity': TextEditingController(),
    'uco': TextEditingController(),
    'price': TextEditingController(),
    'storageCap': TextEditingController(),
    'accHolder': TextEditingController(),
    'accNum': TextEditingController(),
    'bankName': TextEditingController(),
    'ifsc': TextEditingController(),
    'branch': TextEditingController(),
  };

  // --- FOCUS NODES (For better UI) ---
  final Map<String, FocusNode> _focusNodes = {};

  // Selection States
  String _selectedBizType = 'restaurant';
  String _selectedFboType = 'single';
  String _selectedFreq = 'weekly';
  String _selectedStatus = 'pending';
  List<String> _assignedCollectorIds = [];
  final List<String> _selectedDisposal = [];
  List<String> _dynamicDisposalItems = [];

  // Options (Updated)
  final List<String> _bizTypeOpts = [
    'restaurant', 'hotel', 'cloud_kitchen', 'mess', 'canteen', 
    'catering', 'manufacturer', 'street_vendor', 'other'
  ];
  final List<String> _fboTypeOpts = ['single', 'chain', 'bulk'];
  final List<String> _freqOpts = ['weekly', 'bi-weekly', 'monthly'];
  final List<String> _statusOpts = ['active', 'inactive', 'pending', 'verified'];
  final List<String> _disposalOpts = ['Used Cooking Oil', 'Fat Trap', 'ETP Oil', 'Spent Earth', 'Other'];

  List<Map<String, dynamic>> _allCollectors = [];
  List<dynamic> _fbos = [];
  
  String? _selectedVendorId;

  // @override
  // void initState() {
  //   super.initState();
  //   _loadTheme();
  //   // Initialize FocusNodes
  //   _controllers.forEach((key, value) {
  //     _focusNodes[key] = FocusNode();
  //     _focusNodes[key]!.addListener(() => setState(() {}));
  //   });
  //   _loadInitialData();
  // }

  @override
void initState() {
  super.initState();
  _loadTheme();
  // Initialize FocusNodes
  _controllers.forEach((key, value) {
    _focusNodes[key] = FocusNode();
    _focusNodes[key]!.addListener(() => setState(() {}));
  });
  _loadInitialData();
}

// Add this method to load item master when vendor is selected
void _onVendorSelected(String? vendorId) {
  if (vendorId == null) return;
  
  final vendor = _fbos.firstWhere(
    (v) => v['userId'] == vendorId, 
    orElse: () => null,
  );
  
  if (vendor != null) {
    setState(() {
      _selectedVendorId = vendorId;
      _controllers['conName']!.text = vendor['name'] ?? '';
      _controllers['conPhone']!.text = vendor['phone'] ?? '';
      _controllers['conEmail']!.text = vendor['email'] ?? '';
      _controllers['conDesig']!.text = vendor['metadata']?['designation'] ?? 'FBO';
    });
    // Load items for this specific vendor
    _loadItemMaster(vendorId);
  }
}

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _loadInitialData() async {
    try {
      final agentsResult = await CommonApiService.getUsersByRole('collection_team');
      final fbosResult = await AdminApiService.getUsers(role: 'fbo', limit: 1000);
      
      if (mounted) {
        setState(() {
          _allCollectors = (agentsResult['success'] == true) 
              ? List<Map<String, dynamic>>.from(agentsResult['data']) 
              : [];
          _fbos = fbosResult['data'] ?? [];
          if (widget.fbo != null) _populateData(widget.fbo!);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadItemMaster(String vendorId) async {
  try {
    // Using the getItems method - you may need to filter by vendorId
    final res = await AdminApiService.getItems(limit: 100);
    if (res['success']) {
      final List items = res['data'];
      
      // Filter items by vendorId if your API supports it
      // Or you can show all items and let user select
      setState(() {
        _dynamicDisposalItems = items.map((e) => e['name'].toString()).toList();
      });
    }
  } catch (e) {
    print("Error loading items: $e");
  }
}

  // Future<void> _loadItemMaster() async {
  //   try {
  //     final res = await AdminApiService.getItems(limit: 100);
  //     if (res['success']) {
  //       final List items = res['data'];
  //       setState(() {
  //         _dynamicDisposalItems = items.map((e) => e['name'].toString()).toList();
  //       });
  //     }
  //   } catch (e) {
  //     print("Error loading items: $e");
  //   }
  // }

  void _populateData(Map<String, dynamic> f) {
    // Business Name
    _controllers['busName']!.text = f['businessName'] ?? '';
    _selectedStatus = f['status'] ?? 'pending';
    
    // Contact Person Details
    final con = f['contactPerson'] ?? {};
    _controllers['conName']!.text = con['name'] ?? '';
    _controllers['conDesig']!.text = con['designation'] ?? '';
    _controllers['conPhone']!.text = con['phone'] ?? '';
    _controllers['conEmail']!.text = con['email'] ?? '';

    // Address Details
    final addr = f['address'] ?? {};
    _controllers['street']!.text = addr['street'] ?? '';
    _controllers['area']!.text = addr['area'] ?? '';
    _controllers['city']!.text = addr['city'] ?? '';
    _controllers['state']!.text = addr['state'] ?? '';
    _controllers['pincode']!.text = addr['pincode']?.toString() ?? '';
    _controllers['landmark']!.text = addr['landmark'] ?? '';
    _controllers['mapLink']!.text = addr['mapLink'] ?? '';
    _controllers['lat']!.text = addr['latitude']?.toString() ?? '0.0';
    _controllers['lng']!.text = addr['longitude']?.toString() ?? '0.0';

    // Business Details
    final biz = f['businessDetails'] ?? {};
    _selectedBizType = biz['type'] ?? 'restaurant';
    _selectedFboType = biz['fboType'] ?? 'single';
    _controllers['gst']!.text = biz['gstNumber'] ?? '';
    _controllers['fssai']!.text = biz['fssaiNumber'] ?? '';
    _controllers['pan']!.text = biz['panNumber'] ?? '';
    _controllers['aadhar']!.text = biz['aadharNumber'] ?? '';
    _controllers['kitchenCode']!.text = biz['kitchenCode'] ?? '';
    _controllers['estYear']!.text = biz['establishmentYear']?.toString() ?? '';
    _controllers['capacity']!.text = biz['seatingCapacity']?.toString() ?? '';

    // Oil Details
    final oil = f['oilDetails'] ?? {};
    _controllers['uco']!.text = oil['estimatedMonthlyUCO']?.toString() ?? '';
    _controllers['price']!.text = oil['pricePerKg']?.toString() ?? '';
    _controllers['storageCap']!.text = oil['storageCapacity']?.toString() ?? '';
    _selectedFreq = _freqOpts.contains(oil['collectionFrequency']) 
        ? oil['collectionFrequency'] 
        : 'weekly';

    // Bank Details
    final bank = f['bankDetails'] ?? {};
    _controllers['accHolder']!.text = bank['accountHolderName'] ?? '';
    _controllers['accNum']!.text = bank['accountNumber'] ?? '';
    _controllers['bankName']!.text = bank['bankName'] ?? '';
    _controllers['ifsc']!.text = bank['ifscCode'] ?? '';
    _controllers['branch']!.text = bank['branch'] ?? '';

    // Assigned Collectors
    _assignedCollectorIds = List<String>.from(f['assignedCollectors'] ?? []);

    if (f['vendorId'] != null) {
    _selectedVendorId = f['vendorId'];
    _loadItemMaster(f['vendorId']);
  }
  
  // Also populate selected disposal products
  // final oil = f['oilDetails'] ?? {};
  final List<dynamic> disposalProducts = oil['disposalProducts'] ?? [];
  _selectedDisposal.clear();
  _selectedDisposal.addAll(disposalProducts.map((e) => e.toString()).toList());
  }

  @override
  void dispose() {
    _controllers.forEach((k, v) => v.dispose());
    _focusNodes.forEach((k, v) => v.dispose());
    super.dispose();
  }

  // --- UI COMPONENTS (Using admin version's better UI) ---
  Widget _buildAnimatedField(String label, String key, IconData icon, {bool req = true, TextInputType? t, int? m}) {
    bool hasFocus = _focusNodes[key]!.hasFocus;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: _isDarkMode ? Colors.black26 : Colors.grey[50],
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: hasFocus ? AppColors.marketingPrimary : Colors.transparent, width: 2),
          boxShadow: [if (hasFocus) BoxShadow(color: AppColors.marketingPrimary.withOpacity(0.15), blurRadius: 10)],
        ),
        child: TextFormField(
          controller: _controllers[key],
          focusNode: _focusNodes[key],
          keyboardType: t,
          maxLength: m,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          validator: (v) => (req && (v == null || v.isEmpty)) ? "Field Required" : null,
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(color: hasFocus ? AppColors.marketingPrimary : Colors.grey, fontSize: 13),
            prefixIcon: Icon(icon, size: 20, color: hasFocus ? AppColors.marketingPrimary : Colors.grey),
            border: InputBorder.none,
            counterText: "",
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildDropdown(
    String label, 
    String value, 
    List<String> items, 
    Function(String?) onCh, {
    List<String>? displayNames,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: _isDarkMode ? Colors.black26 : Colors.grey[50],
          borderRadius: BorderRadius.circular(15),
        ),
        child: DropdownButtonFormField<String>(
          value: value.isEmpty ? null : (items.contains(value) ? value : null),
          items: List.generate(items.length, (index) {
            return DropdownMenuItem(
              value: items[index],
              child: Text(
                displayNames != null ? displayNames[index] : items[index].toUpperCase(),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }),
          onChanged: onCh,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
            border: InputBorder.none,
          ),
        ),
      ),
    );
  }

  Widget _buildStepHeader() {
    List<String> titles = ["Business Info", "Address", "Legal Documents", "Oil Production", "Banking Info", "Final Review"];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? Colors.white.withOpacity(0.05) : AppColors.marketingPrimary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.marketingPrimary.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("STEP ${_currentStep + 1} OF 6",
                  style: TextStyle(color: AppColors.marketingPrimary, fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1.2)),
              Text("${((_currentStep + 1) / 6 * 100).toInt()}% Complete",
                  style: TextStyle(color: AppColors.marketingPrimary.withOpacity(0.6), fontSize: 11, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          Text(titles[_currentStep], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (_currentStep + 1) / 6,
            backgroundColor: AppColors.marketingPrimary.withOpacity(0.1),
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.marketingPrimary),
            borderRadius: BorderRadius.circular(10),
            minHeight: 6,
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStepCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))],
        border: Border.all(color: _isDarkMode ? Colors.white10 : Colors.grey.shade100),
      ),
      child: _getStepFields(),
    );
  }

  Widget _getStepFields() {
    switch (_currentStep) {
      case 0:
        return Column(children: [
          _buildDropdown(
  "Auto-fill from Existing Vendor",
  _selectedVendorId ?? '',
  _fbos.map((v) => v['userId'].toString()).toList(),
  (v) => _onVendorSelected(v),
  displayNames: _fbos.map((v) => "${v['name']} (${v['phone']})").toList(),
),
          // _buildDropdown(
          //   "Auto-fill from Existing Vendor",
          //   _selectedVendorId ?? '',
          //   _fbos.map((v) => v['userId'].toString()).toList(),
          //   (v) {
          //     if (v != null) {
          //       final vendor = _fbos.firstWhere((ven) => ven['userId'] == v, orElse: () => null);
          //       if (vendor != null) {
          //         setState(() {
          //           _selectedVendorId = v;
          //           _controllers['conName']!.text = vendor['name'] ?? '';
          //           _controllers['conPhone']!.text = vendor['phone'] ?? '';
          //           _controllers['conEmail']!.text = vendor['email'] ?? '';
          //           _controllers['conDesig']!.text = vendor['metadata']?['designation'] ?? 'FBO';
          //         });
          //         _loadItemMaster();
          //       }
          //     }
          //   },
          //   displayNames: _fbos.map((v) => "${v['name']} (${v['phone']})").toList(),
          // ),
          const SizedBox(height: 10),
          _buildAnimatedField("Business Name", 'busName', Icons.store),
          _buildDropdown("Business Type", _selectedBizType, _bizTypeOpts, (v) => setState(() => _selectedBizType = v!)),
          _buildDropdown("FBO Type", _selectedFboType, _fboTypeOpts, (v) => setState(() => _selectedFboType = v!)),
          const Divider(height: 40),
          _buildAnimatedField("Contact Person Name", 'conName', Icons.person),
          _buildAnimatedField("Designation", 'conDesig', Icons.badge, req: false),
          _buildAnimatedField("Phone Number", 'conPhone', Icons.phone, t: TextInputType.phone, m: 10),
          _buildAnimatedField("Email ID", 'conEmail', Icons.email, req: false),
        ]);
      case 1:
        return Column(children: [
          _buildAnimatedField("Street Address", 'street', Icons.map),
          _buildAnimatedField("Area / Landmark", 'area', Icons.place),
          Row(children: [
            Expanded(child: _buildAnimatedField("City", 'city', Icons.location_city)),
            const SizedBox(width: 12),
            Expanded(child: _buildAnimatedField("State", 'state', Icons.public)),
          ]),
          _buildAnimatedField("Pincode", 'pincode', Icons.pin, t: TextInputType.number, m: 6),
          _buildAnimatedField("Landmark", 'landmark', Icons.flag, req: false),
          Row(
            children: [
              Expanded(child: _buildAnimatedField("Google Map Link", 'mapLink', Icons.link, req: false)),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () async {
                  try {
                    Position pos = await Geolocator.getCurrentPosition();
                    setState(() {
                      _controllers['lat']!.text = pos.latitude.toString();
                      _controllers['lng']!.text = pos.longitude.toString();
                      _controllers['mapLink']!.text = "https://www.google.com/maps?q=${pos.latitude},${pos.longitude}";
                    });
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Location error: $e")),
                    );
                  }
                },
                icon: const Icon(Icons.my_location),
                style: IconButton.styleFrom(backgroundColor: AppColors.marketingPrimary),
              ),
            ],
          ),
        ]);
      case 2:
        return Column(children: [
          Row(children: [
            Expanded(child: _buildAnimatedField("PAN Number", 'pan', Icons.badge, req: false, m: 10)),
            const SizedBox(width: 12),
            Expanded(child: _buildAnimatedField("Aadhar Number", 'aadhar', Icons.fingerprint, req: false, m: 12)),
          ]),
          _buildAnimatedField("GST Number", 'gst', Icons.receipt_long, m: 15),
          _buildAnimatedField("FSSAI License No", 'fssai', Icons.verified, m: 14),
          _buildAnimatedField("Kitchen Code", 'kitchenCode', Icons.code, req: false),
          Row(children: [
            Expanded(child: _buildAnimatedField("Establishment Year", 'estYear', Icons.calendar_today, t: TextInputType.number)),
            const SizedBox(width: 12),
            Expanded(child: _buildAnimatedField("Seating Capacity", 'capacity', Icons.chair, t: TextInputType.number)),
          ]),
        ]);
        case 3:
  return Column(children: [
    _buildAnimatedField("Estimated Monthly UCO (kg)", 'uco', Icons.water_drop, t: TextInputType.number),
    _buildAnimatedField("Oil Storage Capacity", 'storageCap', Icons.storage, t: TextInputType.number),
    _buildAnimatedField("Price Per Kg (₹)", 'price', Icons.currency_rupee, t: TextInputType.number),
    _buildDropdown("Collection Frequency", _selectedFreq, _freqOpts, (v) => setState(() => _selectedFreq = v!)),
    const SizedBox(height: 20),
    
    // Display vendor-specific items from Item Master
    if (_dynamicDisposalItems.isNotEmpty) ...[
      const Text(
        "Disposal Products (from Vendor's Item Master)",
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(
          color: AppColors.marketingPrimary.withOpacity(0.05),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.marketingPrimary.withOpacity(0.1)),
        ),
        child: _dynamicDisposalItems.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  "No items found. Add items in Item Master first.",
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                ),
              )
            : Column(
                children: _dynamicDisposalItems.map((item) {
                  return CheckboxListTile(
                    title: Text(item, style: const TextStyle(fontSize: 13)),
                    value: _selectedDisposal.contains(item),
                    dense: true,
                    activeColor: AppColors.marketingPrimary,
                    onChanged: (val) {
                      setState(() {
                        if (val!) {
                          _selectedDisposal.add(item);
                        } else {
                          _selectedDisposal.remove(item);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
      ),
    ] else if (_selectedVendorId != null) ...[
      const Text(
        "Disposal Products",
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
      const SizedBox(height: 10),
      const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          "Loading vendor's item master...",
          style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
        ),
      ),
    ],
    
    // Fallback to static options if no vendor selected
    if (_selectedVendorId == null) ...[
      const SizedBox(height: 20),
      const Text(
        "Disposal Products (Select vendor first for dynamic options)",
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: _disposalOpts.map((item) {
          return FilterChip(
            label: Text(item),
            selected: _selectedDisposal.contains(item),
            onSelected: (selected) {
              setState(() {
                if (selected) {
                  _selectedDisposal.add(item);
                } else {
                  _selectedDisposal.remove(item);
                }
              });
            },
            backgroundColor: _selectedDisposal.contains(item)
                ? AppColors.marketingPrimary.withOpacity(0.2)
                : null,
            selectedColor: AppColors.marketingPrimary.withOpacity(0.4),
            checkmarkColor: AppColors.marketingPrimary,
          );
        }).toList(),
      ),
    ],
  ]);
      // case 3:
      //   return Column(children: [
      //     _buildAnimatedField("Estimated Monthly UCO (kg)", 'uco', Icons.water_drop, t: TextInputType.number),
      //     _buildAnimatedField("Oil Storage Capacity", 'storageCap', Icons.storage, t: TextInputType.number),
      //     _buildAnimatedField("Price Per Kg (₹)", 'price', Icons.currency_rupee, t: TextInputType.number),
      //     _buildDropdown("Collection Frequency", _selectedFreq, _freqOpts, (v) => setState(() => _selectedFreq = v!)),
      //     const SizedBox(height: 20),
      //     const Text("Disposal Products", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      //     const SizedBox(height: 10),
      //     // Use both static and dynamic items
      //     Wrap(
      //       spacing: 8,
      //       children: [..._disposalOpts, ..._dynamicDisposalItems].map((item) {
      //         return FilterChip(
      //           label: Text(item),
      //           selected: _selectedDisposal.contains(item),
      //           onSelected: (selected) {
      //             setState(() {
      //               if (selected) {
      //                 _selectedDisposal.add(item);
      //               } else {
      //                 _selectedDisposal.remove(item);
      //               }
      //             });
      //           },
      //           backgroundColor: _selectedDisposal.contains(item) 
      //               ? AppColors.marketingPrimary.withOpacity(0.2) 
      //               : null,
      //           selectedColor: AppColors.marketingPrimary.withOpacity(0.4),
      //           checkmarkColor: AppColors.marketingPrimary,
      //         );
      //       }).toList(),
      //     ),
      //   ]);
      case 4:
        return Column(children: [
          _buildAnimatedField("Account Holder Name", 'accHolder', Icons.person),
          _buildAnimatedField("Account Number", 'accNum', Icons.numbers, t: TextInputType.number),
          _buildAnimatedField("Bank Name", 'bankName', Icons.account_balance),
          _buildAnimatedField("IFSC Code", 'ifsc', Icons.qr_code),
          _buildAnimatedField("Branch", 'branch', Icons.location_city),
        ]);
      case 5:
        return Column(children: [
          _buildDropdown("Review Status", _selectedStatus, _statusOpts, (v) => setState(() => _selectedStatus = v!)),
          const SizedBox(height: 20),
          InkWell(
            onTap: _showCollectorSelectionSheet,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.marketingPrimary.withOpacity(0.05),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: AppColors.marketingPrimary.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.group_add_rounded, color: AppColors.marketingPrimary),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Text(
                      _assignedCollectorIds.isEmpty 
                          ? "Tap to assign collectors" 
                          : "${_assignedCollectorIds.length} Collectors Selected",
                      style: TextStyle(color: AppColors.marketingPrimary, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios, size: 14),
                ],
              ),
            ),
          ),
        ]);
      default:
        return const SizedBox();
    }
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _isDarkMode ? const Color(0xFF1E1E1E) : Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Row(
        children: [
          if (_currentStep > 0)
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _currentStep--),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("BACK"),
              ),
            ),
          if (_currentStep > 0) const SizedBox(width: 15),
          Expanded(
            child: ElevatedButton(
              onPressed: _isSaving ? null : () {
                if (_currentStep < 5) {
                  if (_formKey.currentState!.validate()) setState(() => _currentStep++);
                } else {
                  _save();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.marketingPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.all(15),
              ),
              child: _isSaving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(_currentStep == 5 ? "SAVE FBO" : "NEXT STEP", style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _isDarkMode ? ThemeData.dark() : ThemeData.light(),
      child: Scaffold(
        backgroundColor: _isDarkMode ? const Color(0xFF121212) : AppColors.background,
        appBar: AppBar(
          title: Text(
            widget.fbo == null ? "Register New FBO" : "Modify FBO Details",
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18),
          ),
          backgroundColor: AppColors.marketingPrimary,
          centerTitle: true,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30), onPressed: () => Navigator.pop(context)),
        
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _buildStepHeader(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: AnimationLimiter(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            children: AnimationConfiguration.toStaggeredList(
                              duration: const Duration(milliseconds: 400),
                              childAnimationBuilder: (widget) => FadeInAnimation(
                                child: SlideAnimation(verticalOffset: 30, child: widget),
                              ),
                              children: [
                                _buildCurrentStepCard(),
                                const SizedBox(height: 100),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        bottomSheet: _buildFooter(),
      ),
    );
  }

  void _showCollectorSelectionSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Select Collectors",
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.marketingPrimary),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: _allCollectors.isEmpty
                        ? const Center(child: Text("No collectors found"))
                        : ListView.separated(
                            itemCount: _allCollectors.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final c = _allCollectors[index];
                              final String id = c['userId'].toString();
                              final int assignmentCount = c['metadata']?['assignmentCount'] ?? 0;
                              bool isSel = _assignedCollectorIds.contains(id);
                              bool isBusy = (assignmentCount > 0) && !isSel;
                              return ListTile(
                                title: Text(
                                  c['name'] + (isBusy ? ' (Assigned)' : ''),
                                  style: TextStyle(
                                    color: isBusy ? Colors.grey : Colors.black,
                                    fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.marketingPrimary.withOpacity(0.1),
                                  child: const Icon(Icons.person, color: AppColors.marketingPrimary),
                                ),
                                trailing: isBusy
                                    ? const Icon(Icons.block, color: Colors.grey)
                                    : (isSel
                                        ? const Icon(Icons.check_circle, color: AppColors.marketingPrimary)
                                        : const Icon(Icons.circle_outlined)),
                                enabled: !isBusy,
                                onTap: () {
                                  setModalState(() {
                                    if (isSel) {
                                      _assignedCollectorIds.remove(id);
                                    } else {
                                      _assignedCollectorIds.add(id);
                                    }
                                  });
                                  setState(() {});
                                },
                              );
                            },
                          ),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.marketingPrimary,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text("Done", style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _save() async {
    if (_assignedCollectorIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Assign at least one collector"), backgroundColor: Colors.red),
      );
      return;
    }
    
    setState(() => _isSaving = true);

    final payload = {
      "businessName": _controllers['busName']!.text.trim(),
      "status": _selectedStatus,
      "contactPerson": {
        "name": _controllers['conName']!.text.trim(),
        "designation": _controllers['conDesig']!.text.trim(),
        "phone": _controllers['conPhone']!.text.trim(),
        "email": _controllers['conEmail']!.text.trim(),
      },
      "address": {
        "street": _controllers['street']!.text.trim(),
        "area": _controllers['area']!.text.trim(),
        "city": _controllers['city']!.text.trim(),
        "state": _controllers['state']!.text.trim(),
        "pincode": _controllers['pincode']!.text.trim(),
        "landmark": _controllers['landmark']!.text.trim(),
        "mapLink": _controllers['mapLink']!.text.trim(),
        "latitude": double.tryParse(_controllers['lat']!.text) ?? 0.0,
        "longitude": double.tryParse(_controllers['lng']!.text) ?? 0.0,
      },
      "businessDetails": {
        "type": _selectedBizType,
        "fboType": _selectedFboType,
        "gstNumber": _controllers['gst']!.text.trim(),
        "fssaiNumber": _controllers['fssai']!.text.trim(),
        "panNumber": _controllers['pan']!.text.trim(),
        "aadharNumber": _controllers['aadhar']!.text.trim(),
        "kitchenCode": _controllers['kitchenCode']!.text.trim(),
        "establishmentYear": int.tryParse(_controllers['estYear']!.text) ?? 0,
        "seatingCapacity": int.tryParse(_controllers['capacity']!.text) ?? 0,
      },
      "oilDetails": {
  "estimatedMonthlyUCO": double.tryParse(_controllers['uco']!.text) ?? 0,
  "storageCapacity": double.tryParse(_controllers['storageCap']!.text) ?? 0,
  "collectionFrequency": _selectedFreq,
  "pricePerKg": double.tryParse(_controllers['price']!.text) ?? 0,
  "disposalProducts": _selectedDisposal, // This is important
},
    
      "bankDetails": {
        "accountHolderName": _controllers['accHolder']!.text.trim(),
        "accountNumber": _controllers['accNum']!.text.trim(),
        "bankName": _controllers['bankName']!.text.trim(),
        "ifscCode": _controllers['ifsc']!.text.trim(),
        "branch": _controllers['branch']!.text.trim(),
      },
      "assignedCollectors": _assignedCollectorIds,
    };

    try {
      final res = widget.fbo == null
          ? await AdminApiService.createFBO(payload)
          : await AdminApiService.updateFBO(widget.fbo!['fboId'], payload);

      if (res['success']) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("FBO Saved Successfully"), backgroundColor: Colors.green),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const FBOListScreen()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: ${res['error']}"), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("System Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }
}

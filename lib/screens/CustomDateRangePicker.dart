import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/colors.dart'; // Update with your actual path

class CustomDateRangePicker extends StatefulWidget {
  final DateTime initialStart;
  final DateTime initialEnd;
  final String role; // Added role argument

  const CustomDateRangePicker({
    super.key,
    required this.initialStart,
    required this.initialEnd,
    required this.role,
  });

  @override
  State<CustomDateRangePicker> createState() => _CustomDateRangePickerState();
}

class _CustomDateRangePickerState extends State<CustomDateRangePicker> {
  late DateTime _tempStart;
  late DateTime _tempEnd;
  late DateTime _viewDate;
  final DateTime _today = DateTime.now();
  int _clickCount = 0;

  @override
  void initState() {
    super.initState();
    _tempStart = widget.initialStart;
    _tempEnd = widget.initialEnd;
    _viewDate = DateTime(_tempStart.year, _tempStart.month);
  }

  // Helper to get role-based colors
  Map<String, Color> get _colors => AppColors.getRoleColors(widget.role);

  List<DateTime> _getDaysInMonth(DateTime date) {
    final firstDay = DateTime(date.year, date.month, 1);
    final prevMonthDays = firstDay.weekday % 7;
    final start = firstDay.subtract(Duration(days: prevMonthDays));
    return List.generate(42, (i) => start.add(Duration(days: i)));
  }

  void _onDateClick(DateTime date) {
    setState(() {
      _clickCount++;
      if (_clickCount % 2 != 0) {
        _tempStart = date;
        _tempEnd = date;
      } else {
        if (date.isBefore(_tempStart)) {
          _tempEnd = _tempStart;
          _tempStart = date;
        } else {
          _tempEnd = date;
        }
      }
    });
  }

  bool _isRange(DateTime date) => date.isAfter(_tempStart) && date.isBefore(_tempEnd);
  bool _isStart(DateTime date) => isSameDay(date, _tempStart);
  bool _isEnd(DateTime date) => isSameDay(date, _tempEnd);
  bool isSameDay(DateTime d1, DateTime d2) => d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;

  @override
  Widget build(BuildContext context) {
    final days = _getDaysInMonth(_viewDate);
    final Color primary = _colors['primary']!;
    final Color light = _colors['light']!;

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 20),
            Text(
              "SELECT DATE RANGE",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primary, letterSpacing: 0.5),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildDateBox("START DATE", _tempStart, primary, _clickCount % 2 != 0),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Icon(Icons.arrow_forward, color: Colors.grey, size: 18),
                  ),
                  _buildDateBox("END DATE", _tempEnd, primary, _clickCount % 2 == 0 && _clickCount != 0),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4),
              color: primary,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                    onPressed: () => setState(() => _viewDate = DateTime(_viewDate.year, _viewDate.month - 1)),
                  ),
                  Row(
                    children: [
                      _buildMonthDropdown(primary),
                      const SizedBox(width: 8),
                      _buildYearDropdown(primary),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    onPressed: () => setState(() => _viewDate = DateTime(_viewDate.year, _viewDate.month + 1)),
                  ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  Row(
                    children: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
                        .map((d) => Expanded(child: Center(child: Text(d, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54))))).toList(),
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: days.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 1.1),
                    itemBuilder: (context, index) {
                      final date = days[index];
                      bool isCurrentMonth = date.month == _viewDate.month;
                      bool isStart = _isStart(date);
                      bool isEnd = _isEnd(date);
                      bool inRange = _isRange(date);
                      bool isSelected = isStart || isEnd;

                      return GestureDetector(
                        onTap: () => _onDateClick(date),
                        child: Stack(
                          children: [
                            if (inRange || isStart || isEnd)
                              Positioned.fill(
                                child: Container(
                                  margin: EdgeInsets.only(top: 4, bottom: 4, left: isStart ? 20 : 0, right: isEnd ? 20 : 0),
                                  decoration: BoxDecoration(
                                    color: light,
                                    borderRadius: BorderRadius.only(
                                      topLeft: isStart ? const Radius.circular(20) : Radius.zero,
                                      bottomLeft: isStart ? const Radius.circular(20) : Radius.zero,
                                      topRight: isEnd ? const Radius.circular(20) : Radius.zero,
                                      bottomRight: isEnd ? const Radius.circular(20) : Radius.zero,
                                    ),
                                  ),
                                ),
                              ),
                            Center(
                              child: Container(
                                width: 36, height: 36,
                                decoration: BoxDecoration(
                                  color: isSelected ? primary : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: isSameDay(date, _today) && !isSelected ? Border.all(color: primary, width: 1) : null,
                                ),
                                alignment: Alignment.center,
                                child: Text("${date.day}",
                                  style: TextStyle(fontSize: 13, color: isSelected ? Colors.white : (isCurrentMonth ? Colors.black87 : Colors.grey[300]), fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12), backgroundColor: Colors.grey[100], shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                      child: const Text("Cancel", style: TextStyle(color: Colors.black54)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, DateTimeRange(start: _tempStart, end: _tempEnd)),
                      style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12), backgroundColor: primary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                      child: const Text("Apply", style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateBox(String label, DateTime date, Color color, bool isActive) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.05) : Colors.white,
          border: Border.all(color: isActive ? color : Colors.grey[300]!, width: 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[500], fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(DateFormat('dd MMM yyyy').format(date), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthDropdown(Color dropdownBg) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        value: _viewDate.month,
        dropdownColor: dropdownBg,
        icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        items: List.generate(12, (index) => DropdownMenuItem(value: index + 1, child: Text(DateFormat('MMMM').format(DateTime(2024, index + 1))))),
        onChanged: (val) => val != null ? setState(() => _viewDate = DateTime(_viewDate.year, val)) : null,
      ),
    );
  }

  Widget _buildYearDropdown(Color dropdownBg) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        value: _viewDate.year,
        dropdownColor: dropdownBg,
        icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        items: List.generate(10, (index) => DropdownMenuItem(value: DateTime.now().year - 5 + index, child: Text("${DateTime.now().year - 5 + index}"))),
        onChanged: (val) => val != null ? setState(() => _viewDate = DateTime(val, _viewDate.month)) : null,
      ),
    );
  }
}
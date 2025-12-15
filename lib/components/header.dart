import 'package:flutter/material.dart';
import 'package:dropdown_button2/dropdown_button2.dart';

class Header extends StatefulWidget implements PreferredSizeWidget {
  final String selectedYear;
  final String selectedType;
  final List<String> availableYears;
  final ValueChanged<String?> onYearChanged;
  final ValueChanged<String?> onTypeChanged;

  const Header({
    super.key,
    required this.selectedYear,
    required this.selectedType,
    required this.availableYears,
    required this.onYearChanged,
    required this.onTypeChanged, required Color color, required Future<void> Function() onRefresh,
  });

  @override
  State<Header> createState() => _HeaderState();

  @override
  Size get preferredSize => const Size.fromHeight(60);
}

class _HeaderState extends State<Header> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 80,
      elevation: 0,
      backgroundColor: Colors.transparent,
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [const Color.fromARGB(255, 255, 255, 255).withOpacity(0.9), Colors.white.withOpacity(0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border(
            bottom: BorderSide(
              color: Colors.grey[300]!,
              width: 1.0,
            ),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                            ),
                            child: Image.asset(
                              'assets/images/icon.png',
                              height: 36,
                              width: 36,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'TapatBudget',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 22, 
                                    color: Color.fromRGBO(16, 78, 131, 1),
                                    letterSpacing: -0.3,
                                    height: 1.2,
                            ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Philippine Budget Transparency', 
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 10,
                                    color: Color.fromARGB(179, 40, 40, 40),
                                    letterSpacing: 0.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SlideTransition(
                  position: _slideAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: _buildModernDropdown(
                      value: widget.selectedYear,
                      items: widget.availableYears,
                      onChanged: widget.onYearChanged,
                      width: 70,
                      dropdownWidth: 70,
                      dropdownMaxHeight: 400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModernDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    double width = 65,
    double dropdownWidth = 65,
    double dropdownMaxHeight = 300,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Container(
        height: 32,
        decoration: BoxDecoration(
          color: const Color.fromRGBO(16, 77, 130, 1),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: const Color.fromARGB(255, 221, 221, 221).withOpacity(0.3),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton2<String>(
            value: value,
            isExpanded: true,
            onChanged: onChanged,
            items: items.map((item) {
              return DropdownMenuItem<String>(
                value: item,
                child: Center(
                  child: Text(
                    item,
                    style: TextStyle(
                      color: item == value ? Colors.white : Colors.white.withOpacity(0.9),
                      fontSize: 13,
                      fontWeight: item == value ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
            buttonStyleData: ButtonStyleData(
              width: width,
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            dropdownStyleData: DropdownStyleData(
              maxHeight: dropdownMaxHeight,
              width: dropdownWidth,
              decoration: BoxDecoration(
                color: const Color.fromRGBO(16, 77, 130, 1),
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(vertical: 8),
              offset: const Offset(0, 1),
            ),
            menuItemStyleData: const MenuItemStyleData(
              height: 40,
              padding: EdgeInsets.symmetric(horizontal: 8),
            ),
            iconStyleData: const IconStyleData(
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 11,
                color: Colors.white,
              ),
            ),
            selectedItemBuilder: (context) {
              return items.map((item) {
                return Center(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }
}
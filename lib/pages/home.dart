import 'dart:convert';
import 'package:budget_gov/model/dep_details.dart';
import 'package:budget_gov/model/exp.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget_gov/model/dep_list.dart';
import 'package:budget_gov/service/dep_service.dart';
import 'package:budget_gov/model/reg_list.dart';
import 'package:budget_gov/service/nep_total_service.dart';
import 'package:budget_gov/service/reg_list_service.dart';
import 'package:budget_gov/service/exp_service.dart';
import 'package:budget_gov/service/dep_details_service.dart';
import 'package:budget_gov/components/header.dart';
import 'package:budget_gov/components/dep_cards.dart';
import 'package:budget_gov/components/reg_cards.dart';
import 'package:budget_gov/components/exp_cards.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _BudgetData {
  final List<ListOfAllDepartmets> departments;
  final int totalNepBudget;
  final int totalDepartments;
  final int totalAgencies;
  int totalProjects;

  _BudgetData({
    required this.departments,
    required this.totalNepBudget,
    required this.totalDepartments,
    required this.totalAgencies,
    required this.totalProjects,
  });

  factory _BudgetData.fromJson(Map<String, dynamic> json) {
    return _BudgetData(
      departments: (json['departments'] as List)
          .map((i) => ListOfAllDepartmets.fromJson(i))
          .toList(),
      totalNepBudget: json['totalNepBudget'],
      totalDepartments: json['totalDepartments'],
      totalAgencies: json['totalAgencies'],
      totalProjects: json['totalProjects'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'departments': departments.map((d) => d.toJson()).toList(),
      'totalNepBudget': totalNepBudget,
      'totalDepartments': totalDepartments,
      'totalAgencies': totalAgencies,
      'totalProjects': totalProjects,
    };
  }
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedYear = '2025';
  List<ListOfAllDepartmets> _departments = [];
  List<ListOfRegions> _regions = [];
  List<Expense> _expenses = [];
  bool _isLoading = false;
  bool _isRegionsLoading = false;
  bool _isExpensesLoading = false;
  String? _errorMessage;
  String? _regionsErrorMessage;
  String? _expensesErrorMessage;
  int _totalNepBudget = 0;
  int _totalDepartments = 0;
  int _totalProjects = 0;
  int _totalRegions = 0;

  final List<String> _years = [
    '2020', '2021', '2022', '2023', '2024', '2025', '2026',
  ];

  final Map<String, _BudgetData> _cache = {};
  final Map<String, List<ListOfRegions>> _regionsCache = {};
  final Map<String, List<Expense>> _expensesCache = {};

  // Modern color palette matching DepartmentCards
  final Color _primaryColor = const Color(0xFF0F4C81);
  final Color _secondaryColor = const Color(0xFF2E8BC0);
  final Color _accentColor = const Color(0xFF00B4D8);
  final Color _surfaceColor = Colors.white;
  final Color _backgroundColor = const Color(0xFFF8FAFC);

  @override
  void initState() {
    super.initState();
    _loadCacheAndFetchData();
  }

  Future<void> _loadCacheAndFetchData() async {
    await _loadCachesFromDisk();
    if (mounted) {
      _fetchDepartments();
      _fetchRegions();
      _fetchExpenses();
    }
  }

  Future<void> _loadCachesFromDisk() async {
    final prefs = await SharedPreferences.getInstance();
    final departmentsCacheString = prefs.getString('departments_cache');
    if (departmentsCacheString != null && departmentsCacheString.isNotEmpty) {
      final parsedCache = await compute(_parseDepartmentsCache, departmentsCacheString);
      _cache.addAll(parsedCache);
    }

    final regionsCacheString = prefs.getString('regions_cache');
    if (regionsCacheString != null) {
      final parsedCache = await compute(_parseRegionsCache, regionsCacheString);
      _regionsCache.addAll(parsedCache);
    }

    final expensesCacheString = prefs.getString('expenses_cache');
    if (expensesCacheString != null) {
      final parsedCache = await compute(_parseExpensesCache, expensesCacheString);
      _expensesCache.addAll(parsedCache);
    }
  }

  Future<void> _fetchDepartments() async {
    final cacheKey = '$_selectedYear-NEP';

    if (_cache.containsKey(cacheKey)) {
      final cachedData = _cache[cacheKey]!;
      setState(() {
        _departments = cachedData.departments;
        _totalNepBudget = cachedData.totalNepBudget;
        _totalDepartments = cachedData.totalDepartments;
        _totalProjects = cachedData.totalProjects;
      });

      _prefetchDepartmentDetails(cachedData.departments);
      _calculateTotalProjectsFromDetails(cachedData.departments);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        fetchTotalBudget(year: _selectedYear, type: 'NEP'),
        fetchListOfAllDepartments(withBudget: true, year: _selectedYear, type: 'NEP')
      ]);

      final totalBudgetResult = results[0] as dynamic;
      final departments = results[1] as List<ListOfAllDepartmets>;
      final yearlyNepBudget = totalBudgetResult.totalInPesos ~/ 2;

      _cache[cacheKey] = _BudgetData(
        departments: departments,
        totalNepBudget: yearlyNepBudget,
        totalDepartments: departments.length,
        totalAgencies: departments.fold<int>(0, (sum, dept) => sum + dept.totalAgencies),
        totalProjects: 0,
      );
      _saveDepartmentsCacheToDisk();

      setState(() {
        _departments = departments;
        _totalNepBudget = yearlyNepBudget;
        _totalDepartments = departments.length;
      });

      _prefetchDepartmentDetails(departments);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _calculateTotalProjectsFromDetails(List<ListOfAllDepartmets> departments) async {
    final prefs = await SharedPreferences.getInstance();
    final detailsCacheString = prefs.getString('department_details_cache');

    if (detailsCacheString != null) {
      final totalProjects = await compute(_parseAndCalculateProjects, _ParseData(detailsCacheString, _selectedYear));
      setState(() {
        _totalProjects = totalProjects;
      });

      final cacheKey = '$_selectedYear-NEP';
      if (_cache.containsKey(cacheKey)) {
        _cache[cacheKey]!.totalProjects = totalProjects;
        _saveDepartmentsCacheToDisk();
      }
    }
  }

  Future<void> _prefetchDepartmentDetails(List<ListOfAllDepartmets> departments) async {
    final prefs = await SharedPreferences.getInstance();
    final detailsCacheString = prefs.getString('department_details_cache');
    final payload = _PrefetchPayload(detailsCacheString, departments, _selectedYear);
    final prefetchResult = await compute(_backgroundPrefetch, payload);

    if (prefetchResult.needsSave) {
      await prefs.setString('department_details_cache', prefetchResult.encodedDetails);
      // After fetching and saving is complete, recalculate totals
      if (mounted) {
        await _calculateTotalProjectsFromDetails(departments);
      }
    }
  }

  Future<void> _saveDepartmentsCacheToDisk() async {
    final prefs = await SharedPreferences.getInstance();
    // Offload the heavy JSON encoding to a background isolate
    final String encodedMap = await compute(jsonEncode, _cache);
    await prefs.setString('departments_cache', encodedMap);
  }

  Future<void> _fetchRegions() async {
    final cacheKey = '$_selectedYear-NEP';

    if (_regionsCache.containsKey(cacheKey)) {
      final cachedRegions = _regionsCache[cacheKey]!;
      setState(() {
        _regions = cachedRegions;
        _totalRegions = cachedRegions.length;
      });
      return;
    }
    setState(() {
      _isRegionsLoading = true;
      _regionsErrorMessage = null;
    });

    try {
      final regions = await fetchListOfRegions(
        year: _selectedYear,
        type: 'NEP',
      );

      _regionsCache[cacheKey] = regions;
      _saveRegionsCacheToDisk();
      setState(() {
        _regions = regions;
        _totalRegions = regions.length;
      });
    } catch (e) {
      setState(() {
        _regionsErrorMessage = e.toString();
      });
    }
  }

  Future<void> _saveRegionsCacheToDisk() async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedMap = jsonEncode(_regionsCache.map((key, value) => MapEntry(key, value.map((r) => r.toJson()).toList())));
    await prefs.setString('regions_cache', encodedMap);
  }

  Future<void> _fetchExpenses() async {
    final cacheKey = '$_selectedYear-NEP';

    if (_expensesCache.containsKey(cacheKey)) {
      final cachedExpenses = _expensesCache[cacheKey]!;
      setState(() {
        _expenses = cachedExpenses;
      });
      return;
    }

    setState(() {
      _isExpensesLoading = true;
      _expensesErrorMessage = null;
    });

    try {
      final expenses = await fetchExpenseCategories(
        year: _selectedYear,
      );

      _expensesCache[cacheKey] = expenses;
      _saveExpensesCacheToDisk();
      setState(() {
        _expenses = expenses;
      });
    } catch (e) {
      setState(() {
        _expensesErrorMessage = e.toString();
      });
    }
  }

  Future<void> _saveExpensesCacheToDisk() async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedMap = jsonEncode(_expensesCache.map((key, value) => MapEntry(key, value.map((e) => e.toJson()).toList())));
    await prefs.setString('expenses_cache', encodedMap);
  }

  void _onYearChanged(String? newValue) {
    if (newValue != null && newValue != _selectedYear) {
      setState(() {
        _selectedYear = newValue;
      });
      _refreshData();
    }
  }

  Future<void> _refreshData() async {
    // Only set loading state if data is not in cache for the new year
    final departmentsCacheKey = '$_selectedYear-NEP';
    final regionsCacheKey = '$_selectedYear-NEP';
    final expensesCacheKey = '$_selectedYear-NEP';

    setState(() {
      _isLoading = !_cache.containsKey(departmentsCacheKey);
      _isRegionsLoading = !_regionsCache.containsKey(regionsCacheKey);
      _isExpensesLoading = !_expensesCache.containsKey(expensesCacheKey);
    });

    await Future.wait([
      _fetchDepartments(),
      _fetchRegions(),
      _fetchExpenses()
    ]);

    // Ensure loading spinners are turned off after fetches complete
    if (mounted) {
      setState(() { _isLoading = false; _isRegionsLoading = false; _isExpensesLoading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: Header(
        selectedYear: _selectedYear,
        selectedType: 'NEP',
        availableYears: _years,
        onYearChanged: _onYearChanged,
        onTypeChanged: (String? newValue) {},
        onRefresh: _refreshData,
        color: _primaryColor,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        color: _accentColor,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroSection(),
              const SizedBox(height: 10),
              _buildStatsGrid(),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: DepartmentCards(
                  key: ValueKey('departments-$_selectedYear'),
                  isLoading: _isLoading,
                  errorMessage: _errorMessage,
                  departments: _departments,
                  selectedYear: _selectedYear,
                  selectedType: 'NEP',
                ),
              ),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: RegionalBudgetCards(
                  key: ValueKey('regions-$_selectedYear'),
                  isLoading: _isRegionsLoading,
                  errorMessage: _regionsErrorMessage,
                  regions: _regions,
                  selectedYear: _selectedYear,
                ),
              ),
              const SizedBox(height: 35),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: ExpenseCards(
                  key: ValueKey('expenses-$_selectedYear'),
                  isLoading: _isExpensesLoading,
                  errorMessage: _expensesErrorMessage,
                  expenses: _expenses,
                  selectedYear: _selectedYear,
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroSection() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // You can layer the gradient over the image for a nice effect
        gradient: LinearGradient( 
          colors: [_primaryColor.withOpacity(0.9), _secondaryColor.withOpacity(0.9)], 
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        image: const DecorationImage(
          // Make sure to add the asset to your pubspec.yaml file 
          image: AssetImage('assets/images/background.png'),
          fit: BoxFit.cover,
          // Adjust the opacity to make the text more readable
          opacity: 0.3
        ),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withOpacity(0.3),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 40), 
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Text(
                "FISCAL YEAR $_selectedYear",
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              "Philippine National Budget",
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: -1,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "Track budget allocations and expenditures across departments, regions, and programs.",
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withOpacity(0.9),
                fontWeight: FontWeight.w400,
                height: 1.6,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Padding( 
      padding: const EdgeInsets.symmetric(horizontal: 16), 
      child: Column( 
        children: [ 
          _buildLargeStatCard( 
            iconWidget: Image.asset( 
              'assets/images/peso.png', 
              width: 35, 
              height: 35, 
              color: Colors.white, 
            ),
            title: "Total NEP Budget", 
            value: _totalNepBudget,
            subtitle: "National Expenditure Program $_selectedYear", 
          ), 
          const SizedBox(height: 5), 
          Row( 
            children: [ 
              Expanded( 
                child: _buildModernStatCard( 
                  icon: Icons.domain_rounded, 
                  title: "Departments", 
                  value: _totalDepartments, 
                  subtitleValue: _totalProjects,
                  accentColor: _primaryColor, 
                ), 
              ), 
              const SizedBox(width: 5), 
              Expanded( 
                child: _buildModernStatCard( 
                  icon: Icons.location_on_rounded, 
                  title: "Regions", 
                  value: _totalRegions, 
                  subtitle: "Geographic coverage", 
                  accentColor: _primaryColor, 
                ), 
              ), 
            ], 
          ), 
        ], 
      ), 
    ); 
  } 
 
  Widget _buildLargeStatCard({ 
    required Widget iconWidget, 
    required String title, 
    required num value, 
    required String subtitle, 
  }) { 
    return Container( 
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28), 
      decoration: BoxDecoration( 
        gradient: LinearGradient( 
          colors: [_primaryColor, _secondaryColor], 
          begin: Alignment.topLeft, 
          end: Alignment.bottomRight, 
        ), 
        borderRadius: BorderRadius.circular(16), 
        boxShadow: [ 
          BoxShadow( 
            color: _primaryColor.withOpacity(0.3), 
            blurRadius: 20, 
            offset: const Offset(0, 4), 
          ), 
        ], 
      ), 
      child: Row( 
        crossAxisAlignment: CrossAxisAlignment.start, 
        children: [ 
          Expanded( 
            child: Column( 
              crossAxisAlignment: CrossAxisAlignment.start, 
              children: [ 
                Text( 
                  title, 
                  style: TextStyle( 
                    color: Colors.white.withOpacity(0.8), 
                    fontSize: 14, 
                    fontWeight: FontWeight.w600, 
                    letterSpacing: 0.5, 
                  ), 
                ), 
                const SizedBox(height: 2), 
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: value.toDouble()),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedValue, child) {
                    return Text(
                      _formatLargeNumber(animatedValue.toInt()),
                      style: TextStyle(
                        color: _surfaceColor,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                        height: 1.2,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 4), 
                Text( 
                  subtitle, 
                  style: TextStyle( 
                    color: Colors.white.withOpacity(0.8), 
                    fontSize: 12, 
                    fontWeight: FontWeight.w500, 
                  ), 
                ), 
              ], 
            ), 
          ), 
          const SizedBox(width: 20), 
          iconWidget, 
        ], 
      ), 
    ); 
  } 
 
  Widget _buildModernStatCard({ 
    required IconData icon, 
    required String title, 
    required num value, 
    String? subtitle,
    required Color accentColor, 
    num? subtitleValue,
  }) { 
    return Container( 
      height: 140, 
      padding: const EdgeInsets.all(16), 
      decoration: BoxDecoration( 
        color: _surfaceColor, 
        borderRadius: BorderRadius.circular(16), 
        boxShadow: [ 
          BoxShadow( 
            color: accentColor.withOpacity(0.08), 
            blurRadius: 20, 
            offset: const Offset(0, 4), 
          ), 
        ], 
        border: Border.all(color: Colors.grey[200]!, width: 1), 
      ), 
      child: Column( 
        crossAxisAlignment: CrossAxisAlignment.start, 
        mainAxisAlignment: MainAxisAlignment.start, 
        children: [ 
          const SizedBox(height: 11), 
          Row( 
            crossAxisAlignment: CrossAxisAlignment.start, 
            mainAxisAlignment: MainAxisAlignment.spaceBetween, 
            children: [ 
              Column( 
                crossAxisAlignment: CrossAxisAlignment.start, 
                children: [ 
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: value.toDouble()),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (context, animatedValue, child) {
                      return Text(
                        _formatNumber(animatedValue.toInt()),
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          height: 1.1,
                        ),
                      );
                    },
                  ),
                  Text( 
                    title, 
                    style: TextStyle( 
                      color: _primaryColor, 
                      fontSize: 15, 
                      fontWeight: FontWeight.w700, 
                      letterSpacing: 0.2, 
                    ), 
                  ), 
                ], 
              ), 
              Icon( 
                icon, 
                color: accentColor, 
                size: 28, 
              ), 
            ], 
          ), 
          const SizedBox(height: 4), 
          if (subtitleValue != null)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: subtitleValue.toDouble()),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, child) {
                return Text(
                  '${_formatNumber(animatedValue.toInt())} Project Tracked',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.w500),
                );
              },
            )
          else
            Text(
              subtitle ?? '',
              style: TextStyle(
                color: Colors.grey[600], fontSize: 12, fontWeight: FontWeight.w500),
            ),
        ], 
      ), 
    ); 
  }

  String _formatNumber(num? number) {
    if (number == null) return "0";
    return number.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );
  }

  String _formatLargeNumber(num? number) {
    if (number == null || number == 0) return '₱0';
    if (number >= 1e12) return '₱${(number / 1e12).toStringAsFixed(2)}T';
    if (number >= 1e9) return '₱${(number / 1e9).toStringAsFixed(2)}B';
    if (number >= 1e6) return '₱${(number / 1e6).toStringAsFixed(2)}M';
    return '₱${_formatNumber(number)}';
  }
}

Map<String, _BudgetData> _parseDepartmentsCache(String encodedMap) {
  final Map<String, dynamic> decodedMap = jsonDecode(encodedMap);
  return decodedMap.map((key, value) => MapEntry(key, _BudgetData.fromJson(value)));
}

Map<String, List<ListOfRegions>> _parseRegionsCache(String encodedMap) {
  final Map<String, dynamic> decodedMap = jsonDecode(encodedMap);
  return decodedMap.map((key, value) => MapEntry(key, (value as List).map((i) => ListOfRegions.fromJson(i)).toList()));
}

Map<String, List<Expense>> _parseExpensesCache(String encodedMap) {
  final Map<String, dynamic> decodedMap = jsonDecode(encodedMap);
  return decodedMap.map((key, value) => MapEntry(key, (value as List).map((i) => Expense.fromJson(i)).toList()));
}

class _ParseData {
  final String data;
  final String year;

  _ParseData(this.data, this.year);
}

int _parseAndCalculateProjects(_ParseData payload) {
  final Map<String, dynamic> detailsCache = jsonDecode(payload.data);
  return detailsCache.entries
      .where((entry) => entry.key.contains(':${payload.year}:'))
      .fold<int>(0, (sum, entry) {
    final details = DepartmentDetails.fromJson(entry.value as Map<String, dynamic>);
    return sum + details.statistics.totalProjects;
  });
}

class _PrefetchPayload {
  final String? cacheString;
  final List<ListOfAllDepartmets> departments;
  final String year;

  _PrefetchPayload(
    this.cacheString,
    this.departments,
    this.year,
  );
}

class _PrefetchResult {
  final String encodedDetails;
  final bool needsSave;

  _PrefetchResult(this.encodedDetails, this.needsSave);
}

Future<_PrefetchResult> _backgroundPrefetch(_PrefetchPayload payload) async {
  Map<String, dynamic> detailsCache = {};
  if (payload.cacheString != null && payload.cacheString!.isNotEmpty) {
    detailsCache = jsonDecode(payload.cacheString!);
  }

  bool needsSave = false;
  for (final dept in payload.departments) {
    final cacheKey = 'department-details:${dept.code}:${payload.year}:NEP';
    if (!detailsCache.containsKey(cacheKey)) {
      try {
        final details = await fetchDepartmentDetails(
          code: dept.code,
          year: payload.year,
          combineBudgets: true,
        );
        detailsCache[cacheKey] = details.toJson();
        needsSave = true;
      } catch (e) {
        // Log error but continue prefetching other departments
      }
    }
  }
  return _PrefetchResult(jsonEncode(detailsCache), needsSave);
}

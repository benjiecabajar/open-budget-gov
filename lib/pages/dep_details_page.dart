import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:budget_gov/model/dep_details.dart';
import 'package:budget_gov/service/dep_details_service.dart';

class DepartmentDetailsPage extends StatefulWidget {
  final String departmentCode;
  final String departmentDescription;
  final String year;
  final int prefetchedCount;
  final int totalDepartments;
  final DepartmentDetails? prefetchedDetails;

  const DepartmentDetailsPage({
    super.key,
    required this.departmentCode,
    required this.departmentDescription,
    required this.year,
    required this.prefetchedCount,
    required this.totalDepartments,
    this.prefetchedDetails,
  });

  @override
  State<DepartmentDetailsPage> createState() => _DepartmentDetailsPageState();
}

class _DepartmentDetailsPageState extends State<DepartmentDetailsPage> {
  late Future<DepartmentDetails> _detailsFuture;
  final Map<String, bool> _isCardExpanded = {}; 
  bool _isAgenciesExpanded = false;
  bool _isOucsExpanded = false;
  bool _isRegionsExpanded = false;
  bool _isFundingSourcesExpanded = false;


  // Modern color palette from dep_cards.dart
  final Color _primaryColor = const Color(0xFF0F4C81); // Deep navy blue
  final Color _secondaryColor = const Color(0xFF2E8BC0); // Ocean blue
  final Color _accentColor = const Color(0xFF00B4D8); // Vibrant teal
  final Color _successColor = const Color(0xFF2E8B57); // Sea green
  final Color _errorColor = const Color(0xFFDC143C); // Crimson red
  final Color _surfaceColor = Colors.white;
  final Color _backgroundColor = const Color(0xFFF8FAFC); // Light gray background
  late Stream<int> _prefetchedCountStream;

  @override
  void initState() {
    super.initState();
    if (widget.prefetchedDetails != null) {
      _detailsFuture = Future.value(widget.prefetchedDetails);
    } else {
      _detailsFuture = fetchDepartmentDetails(
        code: widget.departmentCode,
        year: widget.year,
        combineBudgets: true,
      );
    }
    _prefetchedCountStream = _createPrefetchedCountStream();
  }

  Stream<int> _createPrefetchedCountStream() async* {
    final prefs = await SharedPreferences.getInstance();
    while (true) {
      final detailsCacheString = prefs.getString('department_details_cache');
      if (detailsCacheString == null) {
        yield 0;
      } else {
        final Map<String, dynamic> detailsCache = jsonDecode(detailsCacheString);
        final prefetchedKeys = detailsCache.keys.where((key) => key.contains(':${widget.year}:')).length;
        yield prefetchedKeys;
      }
      // Stop streaming if all departments are fetched
      if ((await _getPrefetchedCount()) >= widget.totalDepartments) break;
      
      await Future.delayed(const Duration(milliseconds: 500)); // Poll every 500ms
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(widget.departmentDescription,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: FutureBuilder<DepartmentDetails>(
        future: _detailsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoadingState();
          } else if (snapshot.hasError) {
            return _buildErrorState(snapshot.error.toString());
          } else if (snapshot.hasData) {
            final details = snapshot.data!;
            return _buildDepartmentDetails(details);
          } else {
            return _buildEmptyState();
          }
        },
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          children: [
            // Animated loading container
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _surfaceColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Background pulse animation
                  TweenAnimationBuilder(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 1500),
                    builder: (context, value, child) {
                      return Container(
                        width: 60 + (20 * value),
                        height: 60 + (20 * value),
                        decoration: BoxDecoration(
                          color: _primaryColor.withOpacity(0.05 * (1 - value)),
                          shape: BoxShape.circle,
                        ),
                      );
                    },
                  ),
                  
                  // Main spinner
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(_accentColor),
                    strokeWidth: 3,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Loading Department Details',
              style: TextStyle(
                color: _primaryColor,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<int>(
              stream: _prefetchedCountStream,
              initialData: widget.prefetchedCount,
              builder: (context, streamSnapshot) {
                final count = streamSnapshot.data ?? widget.prefetchedCount;
                final bool allDataFetched = count >= widget.totalDepartments;
                final String loadingText = allDataFetched
                    ? 'Preparing data… hang tight.'
                    : 'Loading data... ($count/${widget.totalDepartments})';
                return Text(
                  loadingText,
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _errorColor.withOpacity(0.2)),
            boxShadow: [
              BoxShadow(
                color: _primaryColor.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: _errorColor,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                'Unable to Load Data',
                style: TextStyle(
                  color: _errorColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error.isNotEmpty ? error : 'Please try again later',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  // Add retry logic here
                  setState(() {
                    _detailsFuture = fetchDepartmentDetails(
                      code: widget.departmentCode,
                      year: widget.year,
                      combineBudgets: true,
                    );
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _errorColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: _surfaceColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.1),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Icon(
                Icons.search_off_rounded,
                size: 48,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Details Found',
              style: TextStyle(
                color: _primaryColor,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'No data available for this department',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDepartmentDetails(DepartmentDetails details) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Section
          _buildHeaderSection(details),
          _buildContentSection(details),
        ],
      ),
    );
  }

Widget _buildHeaderSection(DepartmentDetails details) {
  final comparison = details.budgetComparison;
  final insertions = comparison.difference.amountPesos;
  final changePercent = comparison.difference.percentChange ?? 0.0;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: _surfaceColor,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: _primaryColor.withOpacity(0.08),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ],
      border: Border.all(color: Colors.grey[200]!, width: 1),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Department Info Section
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_primaryColor, _secondaryColor],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    details.description,
                    style: TextStyle(
                      color: _primaryColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      letterSpacing: -0.3,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),

        // Code and Year Badge
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _backgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Row(
            children: [
              _buildInfoBadge(
                label: 'Code',
                value: details.code,
                color: _primaryColor,
                icon: Icons.badge_outlined,
              ),
              const SizedBox(width: 12),
              _buildInfoBadge(
                label: 'Year',
                value: widget.year,
                color: _secondaryColor,
                icon: Icons.calendar_today_outlined,
              ),
            ],
          ),
        ),

        // Budget Comparison Section
        const SizedBox(height: 12),
        Divider(
          color: Colors.grey[300],
          height: 1,
        ),
        const SizedBox(height: 12),

        // Budget Cards
        Row(
          children: [
            _buildSimpleBudgetInfo(
              label: 'NEP Budget',
              amount: comparison.nep.amountPesos,
              color: _primaryColor,
            ),
            Container(
              width: 1,
              height: 40,
              color: Colors.grey[200],
            ),
            _buildSimpleBudgetInfo(
              label: 'GAA Budget',
              amount: comparison.gaa.amountPesos,
              color: _secondaryColor,
            ),
          ],
        ),

        // Insertions Card
        if (insertions != 0) ...[
          const SizedBox(height: 10),
          _buildInsertionsCard(insertions, changePercent),
        ],
      ],
    ),
  );
}

Widget _buildSimpleBudgetInfo({
  required String label,
  required num amount,
  required Color color,
}) {
  return Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: color.withOpacity(0.8),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _formatLargeNumber(amount),
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

Widget _buildInfoBadge({
  required String label,
  required String value,
  required Color color,
  required IconData icon,
}) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: TextStyle(
                  color: color.withOpacity(0.9),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _buildInsertionsCard(num insertions, num changePercent) {
  final isPositive = insertions >= 0;
  final color = isPositive ? _successColor : _errorColor;
  final icon = isPositive ? Icons.add_circle_outline : Icons.remove_circle_outline;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color.withOpacity(0.05),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withOpacity(0.2), width: 1),
    ),
    child: Row(
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Insertion',
                style: TextStyle(
                  color: color.withOpacity(0.8),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatLargeNumber(insertions, showSign: true),
                      style: TextStyle(
                        color: color, 
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${changePercent >= 0 ? '+' : ''}${changePercent.toStringAsFixed(1)}%',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: color,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}



  Widget _buildContentSection(DepartmentDetails details) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Key Statistics
        _buildSectionHeader(''),
        const SizedBox(height: 16),
        _buildStats(details),
        const SizedBox(height: 24),
        
        // Agencies
        _buildSectionHeader('Agencies'),
        const SizedBox(height: 12),
        _buildAgencies(details),
        const SizedBox(height: 24),
        
        // Operating Unit Classes
        _buildSectionHeader('Operating Unit Classes'),
        const SizedBox(height: 12),
        _buildOperatingUnitClasses(details),
        const SizedBox(height: 24),
        
        // Regions
        _buildSectionHeader('Regions'),
        const SizedBox(height: 12),
        _buildRegions(details),
        const SizedBox(height: 24),
        
        // Funding Sources
        _buildSectionHeader('Funding Sources'),
        const SizedBox(height: 12),
        _buildFundingSources(details),
        const SizedBox(height: 24),
        
        // Expense Classifications
        _buildSectionHeader('Expense Classifications'),
        const SizedBox(height: 12),
        _buildExpenseCategories(details.expenseClassifications),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _primaryColor,
            letterSpacing: -0.3,
          ),
        ),
        Text(
          "Detailed breakdown by ${title.toLowerCase()}",
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey[600],
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildStats(DepartmentDetails details) {
    final stats = details.statistics;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.5,
      children: [
        _buildStatCard(
          'Agencies',
          _formatNumber(stats.totalAgencies),
          Icons.business_rounded,
          _primaryColor,
        ),
        _buildStatCard(
          'Op. Classes',
          _formatNumber(stats.totalOperatingUnitClasses),
          Icons.class_rounded,
          _secondaryColor,
        ),
        _buildStatCard(
          'Regions',
          _formatNumber(stats.totalRegions),
          Icons.map_rounded,
          _accentColor,
        ),
        _buildStatCard(
          'Fund Sources',
          _formatNumber(stats.totalFundingSources),
          Icons.source_rounded,
          const Color(0xFF9C27B0), // Purple for variety
        ),
        _buildStatCard(
          'Expense Cats.',
          _formatNumber(stats.totalExpenseClassifications),
          Icons.category_rounded,
          _successColor,
        ),
        _buildStatCard(
          'Projects',
          _formatNumber(stats.totalProjects),
          Icons.assignment_rounded,
          const Color(0xFFFF9800), // Orange for variety
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.grey[200]!, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [_primaryColor, _secondaryColor]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgencies(DepartmentDetails details) {
    if (details.agencies.isEmpty) {
      return _buildEmptyCard('No agencies found for this department.');
    }

    final isCollapsible = details.agencies.length > 5;
    final visibleItems = isCollapsible && !_isAgenciesExpanded
        ? details.agencies.take(5).toList()
        : details.agencies;

    return Column(
      children: [
        ...visibleItems.map((agency) {
          return _buildDepartmentCard(
            title: agency.description,
            subtitle: 'Code: ${agency.code}',
            nepAmount: agency.nep.amountPesos,
            gaaAmount: agency.gaa.amountPesos,
            icon: Icons.business_rounded,
            iconColor: _primaryColor,
          );
        }),
        if (isCollapsible) ...[
          const SizedBox(height: 16),
          _buildExpansionButton(
            isExpanded: _isAgenciesExpanded,
            itemCount: details.agencies.length,
            itemType: 'Agencies',
            onPressed: () {
              setState(() {
                _isAgenciesExpanded = !_isAgenciesExpanded;
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildOperatingUnitClasses(DepartmentDetails details) {
    if (details.operatingUnitClasses.isEmpty) {
      return _buildEmptyCard('No operating unit classes found.');
    }
    
    final isCollapsible = details.operatingUnitClasses.length > 5;
    final visibleItems = isCollapsible && !_isOucsExpanded
        ? details.operatingUnitClasses.take(5).toList()
        : details.operatingUnitClasses;

    return Column(
      children: [
        ...visibleItems.map((ouc) {
          return _buildDepartmentCard(
            title: ouc.description,
            subtitle: 'Code: ${ouc.code}${ouc.operatingUnitCount != null ? " | Units: ${ouc.operatingUnitCount}" : ""}',
            nepAmount: ouc.nep.amountPesos,
            gaaAmount: ouc.gaa.amountPesos,
            icon: Icons.class_rounded,
            iconColor: _secondaryColor,
            status: ouc.status,
          );
        }),
        if (isCollapsible) ...[
          const SizedBox(height: 16),
          _buildExpansionButton(
            isExpanded: _isOucsExpanded,
            itemCount: details.operatingUnitClasses.length,
            itemType: 'Operating Unit Classes',
            onPressed: () {
              setState(() {
                _isOucsExpanded = !_isOucsExpanded;
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildRegions(DepartmentDetails details) {
    if (details.regions.isEmpty) {
      return _buildEmptyCard('No regions found.');
    }
    
    final isCollapsible = details.regions.length > 5;
    final visibleItems = isCollapsible && !_isRegionsExpanded
        ? details.regions.take(5).toList()
        : details.regions;

    return Column(
      children: [
        ...visibleItems.map((region) {
          String description;
          switch (region.code) {
            case '01': description = 'Region I - Ilocos'; break;
            case '02': description = 'Region II - Cagayan Valley'; break;
            case '03': description = 'Region III - Central Luzon'; break;
            case '04': description = 'Region IV-A - CALABARZON'; break;
            case '05': description = 'Region V - Bicol'; break;
            case '06': description = 'Region VI - Western Visayas'; break;
            case '07': description = 'Region VII - Central Visayas'; break;
            case '08': description = 'Region VIII - Eastern Visayas'; break;
            case '09': description = 'Region IX - Zamboanga Peninsula'; break;
            case '10': description = 'Region X - Northern Mindanao'; break;
            case '11': description = 'Region XI - Davao'; break;
            case '12': description = 'Region XII - SOCCSKSARGEN'; break;
            case '13': description = 'National Capital Region (NCR)'; break;
            case '14': description = 'Cordillera Administrative Region (CAR)'; break;
            case '15': description = 'Bangsamoro Autonomous Region in Muslim Mindanao (BARMM)'; break;
            case '16': description = 'Region XIII - Caraga'; break;
            case '17': description = 'Region IV-B - MIMAROPA'; break;
            default: description = region.description ?? 'N/A';
          }

          return _buildDepartmentCard(
            title: description,
            subtitle: 'Region Code: ${region.code}',
            nepAmount: region.nep.amountPesos,
            gaaAmount: region.gaa.amountPesos,
            icon: Icons.map_rounded,
            iconColor: _accentColor,
          );
        }),
        if (isCollapsible) ...[
          const SizedBox(height: 16),
          _buildExpansionButton(
            isExpanded: _isRegionsExpanded,
            itemCount: details.regions.length,
            itemType: 'Regions',
            onPressed: () {
              setState(() {
                _isRegionsExpanded = !_isRegionsExpanded;
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildFundingSources(DepartmentDetails details) {
    if (details.fundingSources.isEmpty) {
      return _buildEmptyCard('No funding sources found.');
    }
    
    final isCollapsible = details.fundingSources.length > 5;
    final visibleItems = isCollapsible && !_isFundingSourcesExpanded
        ? details.fundingSources.take(5).toList()
        : details.fundingSources;

    return Column(
      children: [
        ...visibleItems.map((fs) {
          return _buildDepartmentCard(
            title: fs.description,
            subtitle: 'UACS: ${fs.uacsCode} ${fs.clusterDescription ?? ''}',
            nepAmount: fs.totalBudget,
            gaaAmount: fs.totalBudgetPesos,
            icon: Icons.source_rounded,
            iconColor: const Color(0xFF9C27B0), // Purple
          );
        }),
        if (isCollapsible) ...[
          const SizedBox(height: 16),
          _buildExpansionButton(
            isExpanded: _isFundingSourcesExpanded,
            itemCount: details.fundingSources.length,
            itemType: 'Funding Sources',
            onPressed: () {
              setState(() {
                _isFundingSourcesExpanded = !_isFundingSourcesExpanded;
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildExpenseCategories(List<ExpenseCategory> expenses) {
    if (expenses.isEmpty) {
      return _buildEmptyCard('No expense categories found.');
    }

    final totalNep = expenses.fold<num>(0, (sum, exp) => sum + exp.budget);
    final totalGaa = expenses.fold<num>(0, (sum, exp) => sum + exp.budgetPesos);
    final difference = totalGaa - totalNep;
    final change = (totalNep != 0) ? (difference / totalNep) * 100 : 0.0;

    return _buildDepartmentCard(
      title: 'Total Expenses Summary',
      subtitle: 'All expense classifications combined',
      nepAmount: totalNep,
      gaaAmount: totalGaa,
      icon: Icons.category_rounded,
      iconColor: _successColor,
      isSummaryCard: true,
      difference: difference,
      change: change,
    );
  }

  Widget _buildDepartmentCard({
    required String title,
    required String subtitle,
    required num nepAmount,
    required num gaaAmount,
    required IconData icon,
    required Color iconColor,
    String? status,
    bool isSummaryCard = false,
    num? difference,
    double? change,
  }) {
    final cardDifference = difference ?? (gaaAmount - nepAmount);
    final cardChange = change ?? ((nepAmount != 0) ? (cardDifference / nepAmount) * 100 : 0.0);
    final cardKey = '$title-$subtitle';

    return Container(
      margin: const EdgeInsets.only(bottom: 4.0),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.grey[200]!, width: 1),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
          onExpansionChanged: (isExpanded) {
            setState(() {
              _isCardExpanded[cardKey] = isExpanded;
            });
          },
          leading: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [_primaryColor, _secondaryColor]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
              height: 1.3,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      color: _primaryColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (status != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (status.toLowerCase() == 'active' ? Colors.green : Colors.red).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: status.toLowerCase() == 'active' ? Colors.green.shade800 : Colors.red.shade800,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          trailing: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: (_isCardExpanded[cardKey] ?? false) ? 0.5 : 0.0),
            duration: const Duration(milliseconds: 300),
            builder: (context, value, child) => RotationTransition(
              turns: AlwaysStoppedAnimation(value),
              child: child,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: _primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.keyboard_arrow_down_rounded, color: _primaryColor, size: 20),
            ),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                children: [
                  const Divider(height: 8),
                  _buildBudgetInfo(nepAmount, gaaAmount),
                  if (cardDifference != 0) ...[
                    const SizedBox(height: 10),
                    _buildChangeIndicator(cardDifference, cardChange),
                  ],
                  if (isSummaryCard) ...[
                    const SizedBox(height: 12),
                    _buildExpenseStats(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBudgetInfo(num nepBudget, num gaaBudget) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NEP ${widget.year}',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                _formatLargeNumber(nepBudget),
                style: TextStyle(
                  color: _primaryColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GAA ${widget.year}',
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                _formatLargeNumber(gaaBudget),
                style: TextStyle(
                  color: _secondaryColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChangeIndicator(num difference, num change) {
    final isPositive = difference >= 0;
    final color = isPositive ? _successColor : _errorColor;
    final icon = isPositive ? Icons.trending_up : Icons.trending_down;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4.0, bottom: 4.0),
          child: Text(
            "Insertion",
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${isPositive ? '+' : ''}${_formatLargeNumber(difference)}',
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}%',
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExpenseStats() {
    return Row(
      children: [
        Expanded(
          child: _buildStatItem(
            'Total Categories',
            'Various',
            Icons.list_alt_rounded,
            _secondaryColor,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatItem(
            'Analysis',
            'Detailed',
            Icons.analytics_rounded,
            _primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildExpansionButton({
    required bool isExpanded,
    required int itemCount,
    required String itemType,
    required VoidCallback onPressed,
  }) {
    return Center(
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _surfaceColor,
          foregroundColor: _primaryColor,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isExpanded ? 'Show Less' : 'Show All $itemCount $itemType',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isExpanded ? Icons.expand_less : Icons.expand_more,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCard(String message) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.inbox_rounded, size: 40, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[700],
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "No data available for the selected year.",
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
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

  String _formatLargeNumber(num? number, {bool showSign = false}) {
    if (number == null || number == 0) return '₱0';
    if (number == 0) return '₱0';
    String sign = showSign ? (number > 0 ? '+' : '') : '';
    final absNumber = number.abs();
    
    if (absNumber >= 1e12) return '$sign₱${(absNumber / 1e12).toStringAsFixed(2)}T';
    if (absNumber >= 1e9) return '$sign₱${(absNumber / 1e9).toStringAsFixed(2)}B';
    if (absNumber >= 1e6) return '$sign₱${(absNumber / 1e6).toStringAsFixed(2)}M';
    return '$sign₱${_formatNumber(absNumber)}';
  }

  Future<int> _getPrefetchedCount() async {
    final prefs = await SharedPreferences.getInstance();
    final detailsCacheString = prefs.getString('department_details_cache');
    if (detailsCacheString == null) return 0;

    final Map<String, dynamic> detailsCache = jsonDecode(detailsCacheString);
    return detailsCache.keys.where((key) => key.contains(':${widget.year}:')).length;
  }
}
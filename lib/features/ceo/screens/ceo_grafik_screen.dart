import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_colors.dart';
import '../services/ceo_service.dart';
import '../services/ceo_privacy_controller.dart';
import '../widgets/ceo_privacy_eye_button.dart';
import '../../../core/widgets/gradient_header.dart';

class CeoGrafikScreen extends StatefulWidget {
  const CeoGrafikScreen({super.key, this.isFinance = false});

  final bool isFinance;

  @override
  State<CeoGrafikScreen> createState() => _CeoGrafikScreenState();
}

class _CeoGrafikScreenState extends State<CeoGrafikScreen>
    with SingleTickerProviderStateMixin {
  final _service = CeoService();
  late TabController _tabController;
  final ScrollController _orderScrollController = ScrollController();
  final ScrollController _chatScrollController = ScrollController();

  bool _isLoading = true;
  String _error = '';
  String _userName = 'CEO / Owner';

  // Filters
  String _selectedFilter = 'Bulan Ini';
  final List<String> _filters = [
    'Bulan Ini',
    'Bulan Lalu',
    'Hari Ini',
    'Kemarin',
    'Kustom Tanggal',
  ];

  DateTime? _customStartDate;
  DateTime? _customEndDate;

  // Selected tooltip index for charts
  int? _selectedOrderIndex;
  int? _selectedChatIndex;

  // Data Store
  Map<String, dynamic>? _komposisiData;
  List<Map<String, dynamic>> _dailyOrderData = [];
  List<Map<String, dynamic>> _dailyChatData = [];
  List<dynamic> _rawChatsList = [];
  Map<String, dynamic>? _peringkatData;

  // Static In-Memory Cache (Instant 0ms display for CEO)
  static Map<String, dynamic>? _cachedKomposisiData;
  static List<Map<String, dynamic>>? _cachedDailyOrderData;
  static List<Map<String, dynamic>>? _cachedDailyChatData;
  static List<dynamic>? _cachedRawChatsList;
  static Map<String, dynamic>? _cachedPeringkatData;

  final List<Color> _chartColors = [
    const Color(0xFF14264A), // Dark navy
    const Color(0xFF5B9BD5), // Sky blue
    const Color(0xFFED7D31), // Orange
    const Color(0xFFA5A5A5), // Grey
    const Color(0xFFFFC000), // Yellow
    const Color(0xFF4472C4), // Blue
    const Color(0xFF70AD47), // Green
    const Color(0xFF255E91), // Deep blue
    const Color(0xFF9E480E), // Brown
  ];

  // Safe parsing helper functions
  double _parseDouble(dynamic val, [double fallback = 0.0]) {
    if (val == null) return fallback;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? fallback;
    return fallback;
  }

  int _parseInt(dynamic val, [int fallback = 0]) {
    if (val == null) return fallback;
    if (val is num) return val.toInt();
    if (val is String) return int.tryParse(val) ?? fallback;
    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });

    // INSTANT RENDER (0ms): Tampilkan data dari cache memory
    if (_cachedKomposisiData != null) {
      _komposisiData = _cachedKomposisiData;
      _dailyOrderData = _cachedDailyOrderData ?? [];
      _dailyChatData = _cachedDailyChatData ?? [];
      _rawChatsList = _cachedRawChatsList ?? [];
      _peringkatData = _cachedPeringkatData;
      _isLoading = false;
    }

    _loadProfile();
    _fetchGrafikData();
    CeoPrivacyController.instance.addListener(_onPrivacyChanged);
  }

  void _onPrivacyChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    CeoPrivacyController.instance.removeListener(_onPrivacyChanged);
    _tabController.dispose();
    _orderScrollController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _userName = prefs.getString('user_name') ??
            (widget.isFinance ? 'Finance' : 'CEO / Owner');
      });
    }
  }

  String _formatShortDateLabel(String rawDate) {
    final parts = rawDate.split('-');
    if (parts.length >= 3) {
      return '${parts[2]}/${parts[1]}';
    }
    return rawDate;
  }

  double _niceAxisMax(double maxVal, {int ticks = 6, double minStep = 1.0}) {
    if (maxVal <= 0) return minStep * ticks;
    final rawStep = maxVal / ticks;
    if (rawStep <= minStep) return minStep * ticks;
    final magnitude = math.pow(10, (math.log(rawStep) / math.ln10).floor()).toDouble();
    final normalized = rawStep / magnitude;
    double niceFactor;
    if (normalized <= 1.0) {
      niceFactor = 1.0;
    } else if (normalized <= 2.0) {
      niceFactor = 2.0;
    } else if (normalized <= 5.0) {
      niceFactor = 5.0;
    } else {
      niceFactor = 10.0;
    }
    return niceFactor * magnitude * ticks;
  }

  List<String> _buildAxisLabels(double maxVal, {bool isMillions = false}) {
    const steps = 6;
    return List.generate(steps + 1, (i) {
      final v = maxVal * (steps - i) / steps;
      if (isMillions) {
        final jt = v / 1000000.0;
        return '${jt.toStringAsFixed(jt >= 10 ? 0 : 1)}Jt';
      }
      if (v == v.roundToDouble() || maxVal >= 6) {
        return v.round().toString();
      }
      return v.toStringAsFixed(1);
    });
  }

  Future<void> _fetchGrafikData() async {
    setState(() {
      _isLoading = _komposisiData == null;
      _error = '';
      _selectedOrderIndex = null;
      _selectedChatIndex = null;
    });

    try {
      final now = DateTime.now();
      DateTime startDt;
      DateTime endDt;

      if (_selectedFilter == 'Bulan Ini') {
        startDt = DateTime(now.year, now.month, 1);
        endDt = DateTime(now.year, now.month + 1, 0);
      } else if (_selectedFilter == 'Bulan Lalu') {
        startDt = DateTime(now.year, now.month - 1, 1);
        endDt = DateTime(now.year, now.month, 0);
      } else if (_selectedFilter == 'Hari Ini') {
        startDt = now;
        endDt = now;
      } else if (_selectedFilter == 'Kemarin') {
        final yesterday = now.subtract(const Duration(days: 1));
        startDt = yesterday;
        endDt = yesterday;
      } else if (_selectedFilter == 'Kustom Tanggal' &&
          _customStartDate != null &&
          _customEndDate != null) {
        startDt = _customStartDate!;
        endDt = _customEndDate!;
      } else {
        startDt = DateTime(now.year, now.month, 1);
        endDt = DateTime(now.year, now.month + 1, 0);
      }

      final startDate = DateFormat('yyyy-MM-dd').format(startDt);
      final endDate = DateFormat('yyyy-MM-dd').format(endDt);
      final chatPeriode = DateFormat('yyyy-MM').format(startDt);

      // Fetch real grafik data and chat history simultaneously
      final results = await Future.wait([
        _service.getGrafik(startDate: startDate, endDate: endDate),
        _service.getDataChat(periode: chatPeriode),
      ]);

      final resGrafik = results[0];
      final resChat = results[1];

      if (mounted) {
        if (resGrafik['status'] == true && resGrafik['data'] is Map) {
          final grafikData = Map<String, dynamic>.from(resGrafik['data']);

          // 1. Komposisi Omzet per Cabang
          final komposisiRaw = grafikData['komposisi'] as Map?;
          final komposisiListRaw = (komposisiRaw?['chart_data'] as List?) ?? [];
          double totalOmzet = _parseDouble(komposisiRaw?['total_omzet']);
          final List<Map<String, dynamic>> branchChartList = [];

          for (var item in komposisiListRaw) {
            if (item is Map) {
              final double val = _parseDouble(item['omzet']);
              final String name = item['nama_cabang']?.toString().toUpperCase() ?? '-';
              if (val > 0) {
                branchChartList.add({
                  'nama_cabang': name,
                  'omzet': val,
                });
              }
            }
          }
          if (totalOmzet <= 0 && branchChartList.isNotEmpty) {
            totalOmzet = branchChartList.fold(0.0, (sum, e) => sum + (e['omzet'] as double));
          }
          branchChartList.sort((a, b) => (b['omzet'] as double).compareTo(a['omzet'] as double));

          // 2. Order Harian
          final dailyOrderRaw = (grafikData['daily_order'] as List?) ?? [];
          final List<Map<String, dynamic>> orderList = dailyOrderRaw.asMap().entries.map((entry) {
            final row = entry.value is Map ? Map<String, dynamic>.from(entry.value) : <String, dynamic>{};
            final tgl = row['tanggal']?.toString() ?? '';
            return {
              'day': entry.key + 1,
              'tanggal': tgl,
              'label': _formatShortDateLabel(tgl),
              'jumlah_order': _parseInt(row['jumlah_order']),
              'omzet': _parseDouble(row['omzet']),
            };
          }).toList();

          // 3. Chat Harian
          final dailyChatRaw = (grafikData['daily_chat'] as List?) ?? [];
          final List<Map<String, dynamic>> processedChatDaily = dailyChatRaw.asMap().entries.map((entry) {
            final row = entry.value is Map ? Map<String, dynamic>.from(entry.value) : <String, dynamic>{};
            final tgl = row['tanggal']?.toString() ?? '';
            return {
              'day': entry.key + 1,
              'tanggal': tgl,
              'label': _formatShortDateLabel(tgl),
              'chat_organik': _parseInt(row['chat_organik']),
              'chat_iklan': _parseInt(row['chat_iklan']),
              'chat_lama': _parseInt(row['chat_lama']),
              'closing_organik': _parseInt(row['closing_organik']),
              'closing_iklan': _parseInt(row['closing_iklan']),
              'closing_lama': _parseInt(row['closing_lama']),
            };
          }).toList();

          final chatDataRaw = resChat['data'];
          final List<dynamic> chatsList = (chatDataRaw is Map ? chatDataRaw['chats'] : null) ?? [];

          // 4. Peringkat & Top 10
          final peringkatRaw = (grafikData['peringkat'] as Map?) ?? {};
          final topLayananList = ((peringkatRaw['top_layanan'] as List?) ?? []).map((e) {
            final m = e is Map ? e : {};
            return {
              'nama_layanan': m['nama_layanan']?.toString() ?? '-',
              'total_omzet': _parseDouble(m['total_omzet']),
            };
          }).toList();

          final topAlamatList = ((peringkatRaw['top_alamat'] as List?) ?? []).map((e) {
            final m = e is Map ? e : {};
            return {
              'alamat': m['alamat']?.toString() ?? '-',
              'jumlah_order': _parseInt(m['jumlah_order']),
            };
          }).toList();

          final topCleanerList = ((peringkatRaw['top_karyawan'] as List?) ?? []).map((e) {
            final m = e is Map ? e : {};
            return {
              'nama': m['nama_karyawan']?.toString() ?? m['nama']?.toString() ?? '-',
              'bonus': _parseDouble(m['total_bonus'] ?? m['bonus']),
            };
          }).toList();

          final topJamList = ((peringkatRaw['top_jam'] as List?) ?? []).map((e) {
            final m = e is Map ? e : {};
            return {
              'jam': m['waktu_pengerjaan']?.toString() ?? m['jam']?.toString() ?? '-',
              'jumlah': _parseInt(m['jumlah_order'] ?? m['jumlah']),
            };
          }).toList();

          setState(() {
            _komposisiData = {
              'chartData': branchChartList,
              'totalOmzet': totalOmzet,
            };
            _dailyOrderData = orderList;
            _dailyChatData = processedChatDaily;
            _rawChatsList = chatsList;
            _peringkatData = {
              'topLayanan': topLayananList,
              'topAlamat': topAlamatList,
              'topCleaner': topCleanerList,
              'topJam': topJamList,
            };
            _isLoading = false;
          });

          _cachedKomposisiData = _komposisiData;
          _cachedDailyOrderData = _dailyOrderData;
          _cachedDailyChatData = _dailyChatData;
          _cachedRawChatsList = _rawChatsList;
          _cachedPeringkatData = _peringkatData;

          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_orderScrollController.hasClients) {
              _orderScrollController.jumpTo(0);
            }
            if (_chatScrollController.hasClients) {
              _chatScrollController.jumpTo(0);
            }
          });
        } else {
          setState(() {
            _error = resGrafik['message'] ?? 'Gagal memuat data grafik';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _onFilterChanged(String filter) async {
    if (filter == 'Kustom Tanggal') {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2030),
      );
      if (picked != null) {
        setState(() {
          _selectedFilter = filter;
          _customStartDate = picked.start;
          _customEndDate = picked.end;
        });
        _fetchGrafikData();
      }
    } else {
      setState(() => _selectedFilter = filter);
      _fetchGrafikData();
    }
  }

  String _formatCurrency(dynamic value) {
    final num numValue = _parseDouble(value);
    if (widget.isFinance) {
      return NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(numValue);
    }
    return CeoPrivacyController.instance.formatCurrency(numValue);
  }

  String _formatDateClean(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    try {
      String clean = raw;
      if (clean.contains('T')) {
        clean = clean.split('T').first;
      }
      final parsed = DateTime.parse(clean);
      return DateFormat('dd MMM yyyy', 'id_ID').format(parsed);
    } catch (_) {
      return raw;
    }
  }

  String _formatPeriodRange() {
    final now = DateTime.now();
    if (_selectedFilter == 'Hari Ini') {
      return DateFormat('dd MMM yyyy', 'id_ID').format(now);
    } else if (_selectedFilter == 'Kemarin') {
      return DateFormat('dd MMM yyyy', 'id_ID').format(now.subtract(const Duration(days: 1)));
    } else if (_selectedFilter == 'Bulan Lalu') {
      final first = DateTime(now.year, now.month - 1, 1);
      final last = DateTime(now.year, now.month, 0);
      return '${DateFormat('dd MMM yyyy', 'id_ID').format(first)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(last)}';
    } else if (_selectedFilter == 'Kustom Tanggal' && _customStartDate != null && _customEndDate != null) {
      return '${DateFormat('dd MMM yyyy', 'id_ID').format(_customStartDate!)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(_customEndDate!)}';
    }
    final lastDay = DateTime(now.year, now.month + 1, 0);
    return '01 ${DateFormat('MMM yyyy', 'id_ID').format(now)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(lastDay)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // 1. Header (No overflow)
          _buildHeader(),

          // 2. Date Filter Pills
          _buildDateFilters(),

          // 3. Sub Tabs 2x2 Grid (No horizontal scrolling & no black underline)
          _buildTabBar(),

          // 4. Content Area
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error.isNotEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.error,
                              size: 40,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _error,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(color: AppColors.error),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _fetchGrafikData,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchGrafikData,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildTabKomposisi(),
                            _buildTabOrderHarian(),
                            _buildTabChatHarian(),
                            _buildTabPeringkat(),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final canPop = Navigator.canPop(context);
    return GradientHeader(
      padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (canPop) ...[
                          InkWell(
                            onTap: () => Navigator.pop(context),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.arrow_back_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Image.asset('assets/images/logo.png', height: 24),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _userName,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Grafik Penjualan',
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pantau grafik performa harian dan peringkat.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.isFinance) ...[
                    const CeoPrivacyEyeButton(),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shield_rounded, color: Colors.white, size: 13),
                        const SizedBox(width: 5),
                        Text(
                          widget.isFinance ? 'Finance' : 'CEO / Owner',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilters() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _filters.map((f) {
                final isSelected = _selectedFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => _onFilterChanged(f),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : Colors.grey.shade300,
                        ),
                      ),
                      child: Text(
                        f == 'Kustom Tanggal' && _customStartDate != null && isSelected
                            ? '${DateFormat('dd MMM').format(_customStartDate!)} - ${DateFormat('dd MMM').format(_customEndDate!)}'
                            : f,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected ? Colors.white : AppColors.textDark,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.calendar_today_rounded, size: 13, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                'Periode: ${_formatPeriodRange()}',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildSubTabBtn(
                  0,
                  'Komposisi Omzet',
                  Icons.donut_large_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSubTabBtn(
                  1,
                  'Order Harian',
                  Icons.bar_chart_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildSubTabBtn(
                  2,
                  'Chat Harian',
                  Icons.forum_rounded,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildSubTabBtn(
                  3,
                  'Peringkat & Top 10',
                  Icons.emoji_events_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubTabBtn(int index, String label, IconData icon) {
    final isSelected = _tabController.index == index;
    return InkWell(
      onTap: () {
        setState(() {
          _tabController.animateTo(index);
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade300,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? Colors.white : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.textDark,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: KOMPOSISI OMZET (Donut Chart & Branch Breakdown)
  // ===========================================================================
  Widget _buildTabKomposisi() {
    final chartData = (_komposisiData?['chartData'] as List?) ?? [];
    final double totalOmzet = _parseDouble(_komposisiData?['totalOmzet']);

    if (chartData.isEmpty) {
      return Center(
        child: Text(
          'Tidak ada data omzet pada periode ini.',
          style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Komposisi Omzet per Cabang',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 24),

              // Donut Chart Graphic
              Center(
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: CustomPaint(
                    painter: _DonutChartPainter(
                      data: chartData,
                      colors: _chartColors,
                      total: totalOmzet,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'TOTAL OMZET',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textMuted,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatCurrency(totalOmzet),
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 28),
              Divider(color: Colors.grey.shade100, height: 1),
              const SizedBox(height: 16),

              // Breakdown List
              ...chartData.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final name = item['nama_cabang']?.toString() ?? '-';
                final val = _parseDouble(item['omzet']);
                final pct = totalOmzet > 0 ? (val / totalOmzet * 100) : 0.0;
                final color = _chartColors[idx % _chartColors.length];

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      Text(
                        _formatCurrency(val),
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${pct.toStringAsFixed(1)}%',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 2: ORDER HARIAN (Dual-Axis Horizontally Scrollable High-Fidelity Chart)
  // ===========================================================================
  Widget _buildTabOrderHarian() {
    if (_dailyOrderData.isEmpty) {
      return Center(
        child: Text(
          'Tidak ada data order harian.',
          style: GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }

    final double chartPlotWidth = math.max(_dailyOrderData.length * 30.0, 720.0);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title & Legend
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Order Harian',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  Row(
                    children: [
                      _buildChartLegendItem('Jumlah Order (Bar)', const Color(0xFF5B9BD5)),
                      const SizedBox(width: 12),
                      _buildChartLegendItem('Omzet (Line)', const Color(0xFF14264A)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Tooltip Bar if a day is tapped
              if (_selectedOrderIndex != null && _selectedOrderIndex! < _dailyOrderData.length) ...[
                Builder(
                  builder: (context) {
                    final item = _dailyOrderData[_selectedOrderIndex!];
                    final ord = _parseInt(item['jumlah_order']);
                    final omz = _parseDouble(item['omzet']);
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Tanggal ${item['label']}',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                '$ord Order',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF5B9BD5),
                                ),
                              ),
                              if (omz > 0) ...[
                                const SizedBox(width: 10),
                                Text(
                                  _formatCurrency(omz),
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF10B981),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],

              // Dual-Axis Horizontally Scrollable Chart Area
              Builder(
                builder: (context) {
                  double rawMaxOrder = 0;
                  double rawMaxOmzet = 0;
                  for (final row in _dailyOrderData) {
                    final o = _parseDouble(row['jumlah_order']);
                    final m = _parseDouble(row['omzet']);
                    if (o > rawMaxOrder) rawMaxOrder = o;
                    if (m > rawMaxOmzet) rawMaxOmzet = m;
                  }
                  final maxOrder = _niceAxisMax(rawMaxOrder, minStep: 1.0);
                  final maxOmzet = _niceAxisMax(rawMaxOmzet, minStep: 200000.0);
                  final leftLabels = _buildAxisLabels(maxOrder);
                  final rightLabels = _buildAxisLabels(maxOmzet, isMillions: true);

                  return SizedBox(
                    height: 250,
                    child: Row(
                      children: [
                        // 1. Left Sticky Y-Axis (Jumlah Order)
                        SizedBox(
                          width: 28,
                          child: CustomPaint(
                            size: const Size(28, 250),
                            painter: _LeftYAxisPainter(
                              labels: leftLabels,
                              title: 'Jumlah Order',
                            ),
                          ),
                        ),

                        // 2. Scrollable Plot Canvas
                        Expanded(
                          child: ClipRect(
                            child: SingleChildScrollView(
                              controller: _orderScrollController,
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: chartPlotWidth,
                                height: 250,
                                child: GestureDetector(
                                  onTapDown: (details) {
                                    if (_dailyOrderData.isEmpty) return;
                                    final widthPerItem = chartPlotWidth / _dailyOrderData.length;
                                    final index = (details.localPosition.dx / widthPerItem).floor();
                                    if (index >= 0 && index < _dailyOrderData.length) {
                                      setState(() {
                                        _selectedOrderIndex = index;
                                      });
                                    }
                                  },
                                  child: CustomPaint(
                                    size: Size(chartPlotWidth, 250),
                                    painter: _OrderHarianScrollablePainter(
                                      data: _dailyOrderData,
                                      maxOrder: maxOrder,
                                      maxOmzet: maxOmzet,
                                      selectedIndex: _selectedOrderIndex,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 3. Right Sticky Y-Axis (Omzet)
                        SizedBox(
                          width: 38,
                          child: CustomPaint(
                            size: const Size(38, 250),
                            painter: _RightYAxisPainter(
                              labels: rightLabels,
                              title: 'Omzet (Rp)',
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.swipe_left_rounded, size: 14, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Geser horizontal untuk melihat seluruh tanggal. Sentuh tanggal untuk rincian.',
                        style: GoogleFonts.inter(fontSize: 10.5, color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 3: CHAT HARIAN (Horizontally Scrollable Conversion Chart matching Web)
  // ===========================================================================
  Widget _buildTabChatHarian() {
    final double chartPlotWidth = math.max(_dailyChatData.length * 30.0, 720.0);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chat Harian (Customer Masuk)',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 12),

              // Legend Chips (Exact matching Web)
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  _buildChatLegendDot('CHAT ORG', const Color(0xFF14264A)),
                  _buildChatLegendDot('CHAT IKLAN', const Color(0xFF5B9BD5)),
                  _buildChatLegendDot('CHAT LAMA', const Color(0xFFA5A5A5)),
                  _buildChatLegendDot('CLOSE ORG', const Color(0xFF70AD47)),
                  _buildChatLegendDot('CLOSE IKLAN', const Color(0xFFED7D31)),
                  _buildChatLegendDot('CLOSE LAMA', const Color(0xFFFFC000)),
                ],
              ),
              const SizedBox(height: 16),

              // Tooltip Bar if a day is tapped
              if (_selectedChatIndex != null && _selectedChatIndex! < _dailyChatData.length) ...[
                Builder(
                  builder: (context) {
                    final item = _dailyChatData[_selectedChatIndex!];
                    final chatIklan = _parseInt(item['chat_iklan']);
                    final chatOrg = _parseInt(item['chat_organik']);
                    final chatLama = _parseInt(item['chat_lama']);
                    final closeIklan = _parseInt(item['closing_iklan']);
                    final closeOrg = _parseInt(item['closing_organik']);
                    final closeLama = _parseInt(item['closing_lama']);

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tanggal ${item['label']}',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              Text(
                                'Chat Iklan: $chatIklan',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF5B9BD5), fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Chat Org: $chatOrg',
                                style: GoogleFonts.inter(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Chat Lama: $chatLama',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFA5A5A5), fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Close Org: $closeOrg',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF70AD47), fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Close Iklan: $closeIklan',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFED7D31), fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Close Lama: $closeLama',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFFFC000), fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],

              // Horizontally Scrollable Chart Area matching Web
              Builder(
                builder: (context) {
                  double rawMaxChat = 0;
                  for (final row in _dailyChatData) {
                    for (final key in [
                      'chat_organik',
                      'chat_iklan',
                      'chat_lama',
                      'closing_organik',
                      'closing_iklan',
                      'closing_lama',
                    ]) {
                      final v = _parseDouble(row[key]);
                      if (v > rawMaxChat) rawMaxChat = v;
                    }
                  }
                  final maxChatVal = _niceAxisMax(rawMaxChat, minStep: 1.0);
                  final chatLabels = _buildAxisLabels(maxChatVal);

                  return SizedBox(
                    height: 250,
                    child: Row(
                      children: [
                        // Sticky Left Y-Axis
                        SizedBox(
                          width: 28,
                          child: CustomPaint(
                            size: const Size(28, 250),
                            painter: _LeftYAxisPainter(
                              labels: chatLabels,
                              title: 'Jumlah',
                            ),
                          ),
                        ),

                        // Scrollable Plot Area
                        Expanded(
                          child: ClipRect(
                            child: SingleChildScrollView(
                              controller: _chatScrollController,
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: chartPlotWidth,
                                height: 250,
                                child: GestureDetector(
                                  onTapDown: (details) {
                                    if (_dailyChatData.isEmpty) return;
                                    final widthPerItem = chartPlotWidth / _dailyChatData.length;
                                    final index = (details.localPosition.dx / widthPerItem).floor();
                                    if (index >= 0 && index < _dailyChatData.length) {
                                      setState(() {
                                        _selectedChatIndex = index;
                                      });
                                    }
                                  },
                                  child: CustomPaint(
                                    size: Size(chartPlotWidth, 250),
                                    painter: _ChatHarianScrollablePainter(
                                      data: _dailyChatData,
                                      maxVal: maxChatVal,
                                      selectedIndex: _selectedChatIndex,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.swipe_left_rounded, size: 14, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Garis = Chat Masuk • Batang = Closing. Geser horizontal untuk melihat seluruh tanggal.',
                        style: GoogleFonts.inter(fontSize: 10.5, color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ),

              // Detailed History Cards
              if (_rawChatsList.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Riwayat Chat Customer',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                ..._rawChatsList.take(10).map((chat) {
                  final tgl = _formatDateClean(chat['tanggal']?.toString());
                  final cabang = chat['cabang']?['nama_cabang']?.toString().toUpperCase() ?? '-';
                  final jml = _parseInt(chat['jumlah_chat']);
                  final closing = _parseInt(chat['jumlah_closing']);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cabang,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tgl,
                              style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$jml Chat',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$closing Close',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 4: PERINGKAT & TOP 10 (4 Rich Cards matching Web)
  // ===========================================================================
  Widget _buildTabPeringkat() {
    final topLayanan = (_peringkatData?['topLayanan'] as List?) ?? [];
    final topAlamat = (_peringkatData?['topAlamat'] as List?) ?? [];
    final topCleaner = (_peringkatData?['topCleaner'] as List?) ?? [];
    final topJam = (_peringkatData?['topJam'] as List?) ?? [];

    double maxLayanan = 1;
    for (var l in topLayanan) {
      final omzet = _parseDouble(l['total_omzet']);
      if (omzet > maxLayanan) maxLayanan = omzet;
    }

    int maxAlamat = 1;
    for (var a in topAlamat) {
      final ord = _parseInt(a['jumlah_order']);
      if (ord > maxAlamat) maxAlamat = ord;
    }

    double maxBonus = 1;
    for (var c in topCleaner) {
      final b = _parseDouble(c['bonus']);
      if (b > maxBonus) maxBonus = b;
    }

    int maxJam = 1;
    for (var j in topJam) {
      final ord = _parseInt(j['jumlah']);
      if (ord > maxJam) maxJam = ord;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Top 10 Layanan
        _buildPeringkatCard(
          title: 'Top 10 Layanan — berdasarkan omzet',
          color: const Color(0xFF1E293B),
          items: topLayanan.asMap().entries.map((e) {
            final idx = e.key + 1;
            final item = e.value;
            final val = _parseDouble(item['total_omzet']);
            return _PeringkatItem(
              rank: idx,
              title: item['nama_layanan']?.toString() ?? '-',
              valueText: _formatCurrency(val),
              progress: maxLayanan > 0 ? (val / maxLayanan) : 0,
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        // 2. Top 10 Alamat
        _buildPeringkatCard(
          title: 'Top 10 Alamat — jumlah order',
          color: const Color(0xFFD97706),
          items: topAlamat.asMap().entries.map((e) {
            final idx = e.key + 1;
            final item = e.value;
            final ord = _parseInt(item['jumlah_order']);
            return _PeringkatItem(
              rank: idx,
              title: item['alamat']?.toString() ?? '-',
              valueText: '$ord order',
              progress: maxAlamat > 0 ? (ord / maxAlamat) : 0,
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        // 3. Top 10 Cleaner
        _buildPeringkatCard(
          title: 'Top 10 Cleaner — bonus tertinggi',
          color: const Color(0xFF059669),
          items: topCleaner.asMap().entries.map((e) {
            final idx = e.key + 1;
            final item = e.value;
            final b = _parseDouble(item['bonus']);
            return _PeringkatItem(
              rank: idx,
              title: item['nama']?.toString() ?? '-',
              valueText: _formatCurrency(b),
              progress: maxBonus > 0 ? (b / maxBonus) : 0,
            );
          }).toList(),
        ),

        const SizedBox(height: 16),

        // 4. Jam Pengerjaan Tersibuk
        _buildPeringkatCard(
          title: 'Jam Pengerjaan Tersibuk',
          color: const Color(0xFF0284C7),
          items: topJam.asMap().entries.map((e) {
            final idx = e.key + 1;
            final item = e.value;
            final ord = _parseInt(item['jumlah']);
            return _PeringkatItem(
              rank: idx,
              title: item['jam']?.toString() ?? '-',
              valueText: '$ord order',
              progress: maxJam > 0 ? (ord / maxJam) : 0,
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPeringkatCard({
    required String title,
    required Color color,
    required List<_PeringkatItem> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            Text(
              'Belum ada data di periode ini',
              style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
            )
          else
            ...items.map((it) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      child: Text(
                        '${it.rank}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: Text(
                        it.title,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: it.progress.clamp(0.05, 1.0),
                          backgroundColor: color.withValues(alpha: 0.12),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                          minHeight: 5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 90,
                      child: Text(
                        it.valueText,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildChartLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 9.5, color: AppColors.textMuted),
        ),
      ],
    );
  }

  Widget _buildChatLegendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
      ],
    );
  }
}

class _PeringkatItem {
  final int rank;
  final String title;
  final String valueText;
  final double progress;

  _PeringkatItem({
    required this.rank,
    required this.title,
    required this.valueText,
    required this.progress,
  });
}

// =============================================================================
// CUSTOM PAINTER: DONUT CHART
// =============================================================================
class _DonutChartPainter extends CustomPainter {
  final List<dynamic> data;
  final List<Color> colors;
  final double total;

  _DonutChartPainter({
    required this.data,
    required this.colors,
    required this.total,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    const strokeWidth = 28.0;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    if (total <= 0 || data.isEmpty) {
      paint.color = Colors.grey.shade200;
      canvas.drawCircle(center, radius - strokeWidth / 2, paint);
      return;
    }

    double startAngle = -math.pi / 2;

    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final double val = (item['omzet'] as num?)?.toDouble() ?? 0.0;
      final sweepAngle = (val / total) * 2 * math.pi;

      paint.color = colors[i % colors.length];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - strokeWidth / 2),
        startAngle,
        sweepAngle,
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// =============================================================================
// STICKY LEFT Y-AXIS PAINTER
// =============================================================================
class _LeftYAxisPainter extends CustomPainter {
  final List<String> labels;
  final String title;

  _LeftYAxisPainter({required this.labels, required this.title});

  @override
  void paint(Canvas canvas, Size size) {
    const double paddingTop = 20.0;
    const double paddingBottom = 28.0;
    final double chartHeight = size.height - paddingBottom - paddingTop;

    final textStyle = GoogleFonts.inter(fontSize: 8.5, color: Colors.grey.shade500, fontWeight: FontWeight.w500);

    for (int i = 0; i < labels.length; i++) {
      final double y = paddingTop + (chartHeight * i / (labels.length - 1));
      final textSpan = TextSpan(text: labels[i], style: textStyle);
      final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr);
      textPainter.layout();
      textPainter.paint(canvas, Offset(size.width - textPainter.width - 4, y - textPainter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _LeftYAxisPainter oldDelegate) =>
      oldDelegate.labels != labels || oldDelegate.title != title;
}

// =============================================================================
// STICKY RIGHT Y-AXIS PAINTER
// =============================================================================
class _RightYAxisPainter extends CustomPainter {
  final List<String> labels;
  final String title;

  _RightYAxisPainter({required this.labels, required this.title});

  @override
  void paint(Canvas canvas, Size size) {
    const double paddingTop = 20.0;
    const double paddingBottom = 28.0;
    final double chartHeight = size.height - paddingBottom - paddingTop;

    final textStyle = GoogleFonts.inter(fontSize: 8, color: const Color(0xFF14264A), fontWeight: FontWeight.w600);

    for (int i = 0; i < labels.length; i++) {
      final double y = paddingTop + (chartHeight * i / (labels.length - 1));
      final textSpan = TextSpan(text: labels[i], style: textStyle);
      final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr);
      textPainter.layout();
      textPainter.paint(canvas, Offset(4, y - textPainter.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RightYAxisPainter oldDelegate) =>
      oldDelegate.labels != labels || oldDelegate.title != title;
}

// =============================================================================
// HORIZONTALLY SCROLLABLE ORDER HARIAN PAINTER (Dual-Axis ApexCharts Clone)
// =============================================================================
class _OrderHarianScrollablePainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final double maxOrder;
  final double maxOmzet;
  final int? selectedIndex;

  _OrderHarianScrollablePainter({
    required this.data,
    required this.maxOrder,
    required this.maxOmzet,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    const double paddingTop = 20.0;
    const double paddingBottom = 28.0;
    final double chartWidth = size.width;
    final double chartHeight = size.height - paddingBottom - paddingTop;

    // 1. Draw horizontal grid lines (7 lines for 3, 2.5, 2, 1.5, 1, 0.5, 0)
    final gridPaint = Paint()
      ..color = Colors.grey.shade100
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 6; i++) {
      final double y = paddingTop + (chartHeight * i / 6);
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
    }

    final double stepX = chartWidth / data.length;
    final double barWidth = (stepX * 0.45).clamp(8.0, 16.0);

    // 2. Draw Columns (Jumlah Order)
    final barPaint = Paint()..color = const Color(0xFF5B9BD5);

    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final int count = item['jumlah_order'] as int? ?? 0;
      final double x = (i * stepX) + (stepX / 2);

      if (count > 0) {
        final double barH = (count / maxOrder) * chartHeight;
        final double topY = paddingTop + chartHeight - barH;
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x - barWidth / 2, topY, barWidth, barH),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        );
        canvas.drawRRect(rect, barPaint);
      }

      // X-Axis Date Labels (e.g. 01/08, 02/08 ... 25/08)
      final label = item['label']?.toString() ?? '';
      final isSelected = selectedIndex == i;
      final textSpan = TextSpan(
        text: label,
        style: GoogleFonts.inter(
          fontSize: 9,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? AppColors.primary : Colors.grey.shade600,
        ),
      );
      final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr);
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, size.height - paddingBottom + 8));
    }

    // 3. Draw Smooth Catmull-Rom Cubic Spline for Omzet
    final linePaint = Paint()
      ..color = const Color(0xFF14264A)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = const Color(0xFF14264A)
      ..style = PaintingStyle.fill;

    final List<Offset> points = [];
    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final double omz = (item['omzet'] as num?)?.toDouble() ?? 0.0;
      final double x = (i * stepX) + (stepX / 2);
      final double y = paddingTop + chartHeight - ((omz / maxOmzet) * chartHeight);
      points.add(Offset(x, y));
    }

    if (points.isNotEmpty) {
      final path = Path()..moveTo(points[0].dx, points[0].dy);
      for (int i = 0; i < points.length - 1; i++) {
        final p0 = points[i];
        final p1 = points[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      canvas.drawPath(path, linePaint);

      for (int i = 0; i < points.length; i++) {
        final item = data[i];
        final double omz = (item['omzet'] as num?)?.toDouble() ?? 0.0;
        if (omz > 0) {
          canvas.drawCircle(points[i], 4.0, dotPaint);
          canvas.drawCircle(points[i], 2.0, Paint()..color = Colors.white);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// =============================================================================
// HORIZONTALLY SCROLLABLE CHAT HARIAN PAINTER (Exact ApexCharts Multi-Series Clone)
// =============================================================================
class _ChatHarianScrollablePainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final double maxVal;
  final int? selectedIndex;

  _ChatHarianScrollablePainter({
    required this.data,
    required this.maxVal,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    const double paddingTop = 20.0;
    const double paddingBottom = 28.0;
    final double chartWidth = size.width;
    final double chartHeight = size.height - paddingBottom - paddingTop;

    // 1. Draw horizontal grid lines (7 lines for 3, 2.5, 2, 1.5, 1, 0.5, 0)
    final gridPaint = Paint()
      ..color = Colors.grey.shade100
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 6; i++) {
      final double y = paddingTop + (chartHeight * i / 6);
      canvas.drawLine(Offset(0, y), Offset(chartWidth, y), gridPaint);
    }

    final double stepX = chartWidth / data.length;
    final double barWidth = (stepX * 0.26).clamp(5.0, 10.0);

    // Paints for closings (Bars)
    final closeOrgPaint = Paint()..color = const Color(0xFF70AD47);
    final closeIklanPaint = Paint()..color = const Color(0xFFED7D31);
    final closeLamaPaint = Paint()..color = const Color(0xFFFFC000);

    // 2. Draw Grouped Bars (Closing)
    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final double centerX = (i * stepX) + (stepX / 2);

      final int closeOrg = item['closing_organik'] as int? ?? 0;
      final int closeIklan = item['closing_iklan'] as int? ?? 0;
      final int closeLama = item['closing_lama'] as int? ?? 0;

      if (closeOrg > 0) {
        final h = (closeOrg / maxVal) * chartHeight;
        final rect = Rect.fromLTWH(centerX - barWidth * 1.5, paddingTop + chartHeight - h, barWidth, h);
        canvas.drawRect(rect, closeOrgPaint);
      }
      if (closeIklan > 0) {
        final h = (closeIklan / maxVal) * chartHeight;
        final rect = Rect.fromLTWH(centerX - barWidth * 0.5, paddingTop + chartHeight - h, barWidth, h);
        canvas.drawRect(rect, closeIklanPaint);
      }
      if (closeLama > 0) {
        final h = (closeLama / maxVal) * chartHeight;
        final rect = Rect.fromLTWH(centerX + barWidth * 0.5, paddingTop + chartHeight - h, barWidth, h);
        canvas.drawRect(rect, closeLamaPaint);
      }

      // X-Axis Date Labels (e.g. 01/08, 02/08 ... 25/08)
      final label = item['label']?.toString() ?? '';
      final isSelected = selectedIndex == i;
      final textSpan = TextSpan(
        text: label,
        style: GoogleFonts.inter(
          fontSize: 9,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? AppColors.primary : Colors.grey.shade600,
        ),
      );
      final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr);
      textPainter.layout();
      textPainter.paint(canvas, Offset(centerX - textPainter.width / 2, size.height - paddingBottom + 8));
    }

    // 3. Draw Smooth Spline for Chat Organik (Navy Line #14264A - peaks at 3 on 20/08)
    _drawSmoothSpline(canvas, data, 'chat_organik', const Color(0xFF14264A), stepX, paddingTop, chartHeight, maxVal);

    // 4. Draw Smooth Spline for Chat Iklan (Sky Blue Line #5B9BD5 - at 1 on 20/08)
    _drawSmoothSpline(canvas, data, 'chat_iklan', const Color(0xFF5B9BD5), stepX, paddingTop, chartHeight, maxVal);

    // 5. Draw Smooth Spline for Chat Lama (Grey Line #A5A5A5 - at 1 on 20/08)
    _drawSmoothSpline(canvas, data, 'chat_lama', const Color(0xFFA5A5A5), stepX, paddingTop, chartHeight, maxVal);
  }

  void _drawSmoothSpline(
    Canvas canvas,
    List<Map<String, dynamic>> data,
    String key,
    Color color,
    double stepX,
    double paddingTop,
    double chartHeight,
    double maxVal,
  ) {
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final List<Offset> points = [];
    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final int count = item[key] as int? ?? 0;
      final double x = (i * stepX) + (stepX / 2);
      final double y = paddingTop + chartHeight - ((count / maxVal) * chartHeight);
      points.add(Offset(x, y));
    }

    if (points.isNotEmpty) {
      final path = Path()..moveTo(points[0].dx, points[0].dy);
      for (int i = 0; i < points.length - 1; i++) {
        final p0 = points[i];
        final p1 = points[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }
      canvas.drawPath(path, linePaint);

      for (int i = 0; i < points.length; i++) {
        final item = data[i];
        final int count = item[key] as int? ?? 0;
        if (count > 0) {
          canvas.drawCircle(points[i], 4.0, dotPaint);
          canvas.drawCircle(points[i], 2.0, Paint()..color = Colors.white);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

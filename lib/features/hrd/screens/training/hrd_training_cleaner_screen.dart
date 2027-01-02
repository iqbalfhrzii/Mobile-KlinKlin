import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../../training/services/training_cleaner_service.dart';

class HrdTrainingCleanerScreen extends StatefulWidget {
  const HrdTrainingCleanerScreen({super.key});

  @override
  State<HrdTrainingCleanerScreen> createState() => _HrdTrainingCleanerScreenState();
}

class _HrdTrainingCleanerScreenState extends State<HrdTrainingCleanerScreen>
    with SingleTickerProviderStateMixin {
  final _service = TrainingCleanerService();
  final _searchCtrl = TextEditingController();
  late TabController _tabController;

  bool _isLoading = true;
  String _error = '';
  String _filterVerifikasi = 'semua';
  String _filterStatusTraining = 'semua';
  String _selectedCabang = '';
  String _searchQuery = '';
  DateTimeRange? _dateRange;

  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _assignments = [];
  List<Map<String, dynamic>> _rekapInsentif = [];
  List<Map<String, dynamic>> _cleaners = [];
  List<Map<String, dynamic>> _laporans = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtRp(num v) => NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      ).format(v);

  String _fmtDate(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    try {
      return DateFormat('dd MMM yyyy', 'id_ID').format(DateTime.parse(raw));
    } catch (_) {
      return raw;
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  List<String> get _cabangNames {
    final set = <String>{};
    for (final c in _cleaners) {
      final n = (c['nama_cabang'] ?? '').toString().trim();
      if (n.isNotEmpty && n != '-') set.add(n);
    }
    for (final a in _assignments) {
      final n = (a['nama_cabang'] ?? '').toString().trim();
      if (n.isNotEmpty && n != '-') set.add(n);
    }
    final list = set.toList()..sort();
    return list;
  }

  Future<void> _fetchAll() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });
    try {
      final startStr = _dateRange != null ? DateFormat('yyyy-MM-dd').format(_dateRange!.start) : null;
      final endStr = _dateRange != null ? DateFormat('yyyy-MM-dd').format(_dateRange!.end) : null;
      final res = await Future.wait([
        _service.getHrdOverview(tanggalMulai: startStr, tanggalSelesai: endStr),
        _service.getHrdLaporans(tanggalMulai: startStr, tanggalSelesai: endStr),
      ]);
      final overview = res[0] as Map<String, dynamic>;
      final laporans = res[1] as List<Map<String, dynamic>>;

      if (!mounted) return;
      setState(() {
        _summary = overview['summary'] is Map
            ? Map<String, dynamic>.from(overview['summary'])
            : {};
        _assignments = overview['assignments'] is List
            ? (overview['assignments'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : [];
        _rekapInsentif = overview['rekap_insentif_trainer'] is List
            ? (overview['rekap_insentif_trainer'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : [];
        _cleaners = overview['cleaners'] is List
            ? (overview['cleaners'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : [];
        _laporans = laporans;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  /// Searchable + Branch-Filterable Cleaner Picker Sheet
  Future<Map<String, dynamic>?> _pickCleaner({
    required String title,
    required String subtitle,
    int? excludeId,
    int? selectedId,
  }) async {
    final searchCtrl = TextEditingController();
    String query = '';
    String branchFilter = _selectedCabang;

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setPicker) {
          final filtered = _cleaners.where((c) {
            final id = int.tryParse(c['id'].toString());
            if (excludeId != null && id == excludeId) return false;
            final nama = (c['nama'] ?? '').toString().toLowerCase();
            final cabang = (c['nama_cabang'] ?? '').toString();
            if (branchFilter.isNotEmpty && cabang != branchFilter) return false;
            if (query.isNotEmpty &&
                !nama.contains(query.toLowerCase()) &&
                !cabang.toLowerCase().contains(query.toLowerCase())) {
              return false;
            }
            return true;
          }).toList();

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.78,
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: searchCtrl,
                        autofocus: false,
                        onChanged: (v) => setPicker(() => query = v.trim()),
                        decoration: InputDecoration(
                          hintText: 'Ketik nama cleaner atau cabang...',
                          hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
                          prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.primary),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    setPicker(() => query = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF1F5F9),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_cabangNames.isNotEmpty)
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _branchChip('Semua Cabang', branchFilter.isEmpty, () => setPicker(() => branchFilter = '')),
                        ..._cabangNames.map(
                          (b) => _branchChip(b, branchFilter == b, () => setPicker(() => branchFilter = b)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    '${filtered.length} cleaner ditemukan',
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.person_search_rounded, size: 42, color: Colors.grey.shade300),
                              const SizedBox(height: 8),
                              Text('Cleaner tidak ditemukan', style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted)),
                            ],
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (ctx, idx) {
                            final c = filtered[idx];
                            final id = int.tryParse(c['id'].toString());
                            final isSelected = selectedId != null && id == selectedId;
                            final nama = (c['nama'] ?? '-').toString();
                            final cabang = (c['nama_cabang'] ?? '-').toString();
                            return InkWell(
                              onTap: () => Navigator.pop(ctx, c),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected ? AppColors.primary : const Color(0xFFE2E8F0),
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: isSelected
                                          ? AppColors.primary
                                          : const Color(0xFFE0F2FE),
                                      child: Text(
                                        _initials(nama),
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          color: isSelected ? Colors.white : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            nama,
                                            style: GoogleFonts.inter(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textDark,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              const Icon(Icons.storefront_rounded, size: 12, color: AppColors.textMuted),
                                              const SizedBox(width: 4),
                                              Text(
                                                cabang,
                                                style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isSelected)
                                      const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20)
                                    else
                                      Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400, size: 20),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _branchChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }

  void _openAssignModal() {
    if (_cleaners.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimal butuh 2 data cleaner untuk menunjuk Trainer Buddy & Cleaner Baru.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    Map<String, dynamic>? selectedTrainer;
    Map<String, dynamic>? selectedTrainee;
    DateTime startDate = DateTime.now();
    final catatanCtrl = TextEditingController();
    bool submitting = false;
    String? err;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.school_rounded, color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tunjuk Trainer Buddy', style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.bold)),
                          Text(
                            'Cari nama & filter cabang dengan cepat tanpa scroll panjang.',
                            style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Trainer Buddy Picker Field
                Text('1. Trainer Buddy (Cleaner Senior)', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                const SizedBox(height: 6),
                _pickerField(
                  placeholder: 'Cari & pilih Trainer Buddy...',
                  selected: selectedTrainer,
                  icon: Icons.workspace_premium_rounded,
                  accent: const Color(0xFF0B5C8F),
                  onTap: () async {
                    final picked = await _pickCleaner(
                      title: 'Pilih Trainer Buddy',
                      subtitle: 'Cleaner senior yang mendampingi training',
                      excludeId: int.tryParse((selectedTrainee?['id'] ?? '').toString()),
                      selectedId: int.tryParse((selectedTrainer?['id'] ?? '').toString()),
                    );
                    if (picked != null) setSheet(() => selectedTrainer = picked);
                  },
                ),
                const SizedBox(height: 14),

                // Cleaner Baru Picker Field
                Text('2. Cleaner Baru (Trainee)', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                const SizedBox(height: 6),
                _pickerField(
                  placeholder: 'Cari & pilih Cleaner Baru...',
                  selected: selectedTrainee,
                  icon: Icons.person_outline_rounded,
                  accent: const Color(0xFF059669),
                  onTap: () async {
                    final picked = await _pickCleaner(
                      title: 'Pilih Cleaner Baru',
                      subtitle: 'Karyawan baru yang akan menjalani masa training',
                      excludeId: int.tryParse((selectedTrainer?['id'] ?? '').toString()),
                      selectedId: int.tryParse((selectedTrainee?['id'] ?? '').toString()),
                    );
                    if (picked != null) setSheet(() => selectedTrainee = picked);
                  },
                ),
                const SizedBox(height: 14),

                Text('3. Tanggal Mulai Training', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: startDate,
                      firstDate: DateTime(2025),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setSheet(() => startDate = picked);
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 17, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Text(
                          DateFormat('dd MMMM yyyy', 'id_ID').format(startDate),
                          style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textDark),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                Text('Catatan HRD (Opsional)', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                const SizedBox(height: 6),
                TextField(
                  controller: catatanCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Fokus materi atau target hari training...',
                    hintStyle: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(err!, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF991B1B), fontWeight: FontWeight.w600)),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: submitting
                        ? null
                        : () async {
                            final tId = int.tryParse((selectedTrainer?['id'] ?? '').toString());
                            final nId = int.tryParse((selectedTrainee?['id'] ?? '').toString());
                            if (tId == null || nId == null) {
                              setSheet(() => err = 'Pilih Trainer Buddy dan Cleaner Baru terlebih dahulu.');
                              return;
                            }
                            if (tId == nId) {
                              setSheet(() => err = 'Trainer Buddy dan Cleaner Baru tidak boleh orang yang sama.');
                              return;
                            }
                            setSheet(() {
                              submitting = true;
                              err = null;
                            });
                            try {
                              await _service.createAssignment(
                                trainerId: tId,
                                traineeId: nId,
                                tanggalMulai: DateFormat('yyyy-MM-dd').format(startDate),
                                catatanHrd: catatanCtrl.text.trim(),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Trainer Buddy berhasil ditunjuk!'),
                                    backgroundColor: Color(0xFF059669),
                                  ),
                                );
                              }
                              _fetchAll();
                            } catch (e) {
                              setSheet(() {
                                submitting = false;
                                err = e.toString().replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    icon: submitting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      submitting ? 'Menyimpan...' : 'Simpan Penugasan',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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

  Widget _pickerField({
    required String placeholder,
    required Map<String, dynamic>? selected,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    final hasValue = selected != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: hasValue ? accent.withValues(alpha: 0.06) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasValue ? accent.withValues(alpha: 0.45) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: hasValue
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (selected['nama'] ?? '-').toString(),
                          style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.textDark),
                        ),
                        Text(
                          (selected['nama_cabang'] ?? '-').toString(),
                          style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ],
                    )
                  : Text(
                      placeholder,
                      style: GoogleFonts.inter(fontSize: 13, color: AppColors.textMuted),
                    ),
            ),
            Icon(Icons.search_rounded, size: 18, color: hasValue ? accent : AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  void _openLaporanDetail(Map<String, dynamic> l) {
    final verif = (l['status_verifikasi'] ?? 'menunggu').toString();
    final id = int.tryParse(l['id'].toString()) ?? 0;
    final nominalCtrl = TextEditingController(
      text: (l['insentif_nominal'] ?? 10000).toString(),
    );
    final catatanCtrl = TextEditingController();
    final tolakCtrl = TextEditingController();
    bool busy = false;
    String? err;

    final materi = (l['materi_dipelajari'] is List)
        ? (l['materi_dipelajari'] as List).map((e) => e.toString()).toList()
        : <String>[];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Detail Laporan Training', style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.bold)),
                Text(
                  '${_fmtDate(l['tanggal_training']?.toString())} • ${l['cabang']?['nama_cabang'] ?? '-'}',
                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Trainer Buddy', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted)),
                              const SizedBox(height: 2),
                              Text(l['trainer']?['nama']?.toString() ?? '-', style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      Container(width: 1, height: 36, color: const Color(0xFFE2E8F0)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Cleaner Baru', style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted)),
                            const SizedBox(height: 2),
                            Text(l['trainee']?['nama']?.toString() ?? '-', style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text('Materi yang Dipelajari', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: materi
                      .map((m) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Text(m, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF1D4ED8))),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 14),
                _evalBox('Sudah Dikuasai', l['materi_dikuasai']?.toString() ?? '-', const Color(0xFFECFDF5), const Color(0xFF059669)),
                const SizedBox(height: 8),
                _evalBox('Masih Kurang / Perlu Diulang', l['materi_kurang']?.toString() ?? '-', const Color(0xFFFFFBEB), const Color(0xFFD97706)),
                if ((l['catatan_trainer'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _evalBox('Catatan Trainer Buddy', l['catatan_trainer'].toString(), const Color(0xFFF8FAFC), AppColors.textDark),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Status Training: ${l['label_status_training'] ?? '-'}',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF0369A1)),
                  ),
                ),

                if (verif == 'menunggu') ...[
                  const SizedBox(height: 16),
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 10),
                  Text('Verifikasi & Insentif Trainer (Rp)', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nominalCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      prefixText: 'Rp ',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: catatanCtrl,
                    decoration: InputDecoration(
                      hintText: 'Catatan HRD (opsional)...',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: busy
                          ? null
                          : () async {
                              setSheet(() {
                                busy = true;
                                err = null;
                              });
                              try {
                                await _service.verifikasiLaporan(
                                  id,
                                  insentifNominal: int.tryParse(nominalCtrl.text.trim()) ?? 10000,
                                  catatanHrd: catatanCtrl.text.trim(),
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                _fetchAll();
                              } catch (e) {
                                setSheet(() {
                                  busy = false;
                                  err = e.toString().replaceFirst('Exception: ', '');
                                });
                              }
                            },
                      icon: const Icon(Icons.check_circle_rounded, size: 18),
                      label: Text('Verifikasi & Setujui Insentif', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tolakCtrl,
                    decoration: InputDecoration(
                      hintText: 'Alasan penolakan (wajib jika menolak)...',
                      filled: true,
                      fillColor: const Color(0xFFFEF2F2),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton(
                      onPressed: busy
                          ? null
                          : () async {
                              if (tolakCtrl.text.trim().isEmpty) {
                                setSheet(() => err = 'Alasan penolakan wajib diisi.');
                                return;
                              }
                              setSheet(() {
                                busy = true;
                                err = null;
                              });
                              try {
                                await _service.tolakLaporan(id, tolakCtrl.text.trim());
                                if (ctx.mounted) Navigator.pop(ctx);
                                _fetchAll();
                              } catch (e) {
                                setSheet(() {
                                  busy = false;
                                  err = e.toString().replaceFirst('Exception: ', '');
                                });
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text('Tolak Laporan (Tanpa Insentif)', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
                if (err != null) ...[
                  const SizedBox(height: 10),
                  Text(err!, style: GoogleFonts.inter(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w600)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _evalBox(String title, String value, Color bg, Color accent) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: accent)),
          const SizedBox(height: 2),
          Text(value, style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textDark, height: 1.4)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aktif = int.tryParse((_summary['penugasan_aktif'] ?? 0).toString()) ?? 0;
    final menunggu = int.tryParse((_summary['menunggu_verifikasi'] ?? 0).toString()) ?? 0;
    final totalInsentif = int.tryParse((_summary['total_insentif'] ?? 0).toString()) ?? 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAssignModal,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text('Tunjuk Trainer', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          GradientHeader(
            padding: const EdgeInsets.fromLTRB(20, 52, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    HeaderBackButton(onTap: () => Navigator.pop(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('HRD Monitoring', style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.85))),
                          Text('Training Cleaner', style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ),
                    HeaderIconButton(
                      icon: Icons.refresh_rounded,
                      onTap: () {
                        if (!_isLoading) _fetchAll();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _miniStat('Penugasan Aktif', '$aktif'),
                    const SizedBox(width: 8),
                    _miniStat('Menunggu ACC', '$menunggu'),
                    const SizedBox(width: 8),
                    _miniStat('Total Insentif', _fmtRp(totalInsentif)),
                  ],
                ),
              ],
            ),
          ),

          // Search + Date + Branch Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                        decoration: InputDecoration(
                          hintText: 'Cari trainer atau cleaner...',
                          hintStyle: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
                          prefixIcon: const Icon(Icons.search_rounded, size: 19, color: AppColors.primary),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF1F5F9),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2025),
                          lastDate: DateTime(2030),
                          initialDateRange: _dateRange,
                        );
                        if (picked != null) {
                          setState(() => _dateRange = picked);
                          _fetchAll();
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                        decoration: BoxDecoration(
                          color: _dateRange != null ? AppColors.primary : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.date_range_rounded,
                              size: 17,
                              color: _dateRange != null ? Colors.white : AppColors.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _dateRange != null
                                  ? '${DateFormat('d/M').format(_dateRange!.start)}-${DateFormat('d/M').format(_dateRange!.end)}'
                                  : 'Tanggal',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: _dateRange != null ? Colors.white : AppColors.textDark,
                              ),
                            ),
                            if (_dateRange != null) ...[
                              const SizedBox(width: 4),
                              GestureDetector(
                                onTap: () {
                                  setState(() => _dateRange = null);
                                  _fetchAll();
                                },
                                child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_cabangNames.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 30,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _branchChip('Semua Cabang', _selectedCabang.isEmpty, () => setState(() => _selectedCabang = '')),
                        ..._cabangNames.map(
                          (b) => _branchChip(b, _selectedCabang == b, () => setState(() => _selectedCabang = b)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textMuted,
              indicatorColor: AppColors.primary,
              dividerColor: const Color(0xFFE2E8F0),
              labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              tabs: const [
                Tab(text: 'Laporan'),
                Tab(text: 'Perkembangan'),
                Tab(text: 'Insentif'),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error.isNotEmpty
                    ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error, textAlign: TextAlign.center)))
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildLaporanTab(),
                          _buildPerkembanganTab(),
                          _buildInsentifTab(),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String val) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: GoogleFonts.inter(fontSize: 10, color: Colors.white.withValues(alpha: 0.85))),
            const SizedBox(height: 2),
            Text(val, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _buildLaporanTab() {
    final filtered = _laporans.where((l) {
      final verif = (l['status_verifikasi'] ?? 'menunggu').toString();
      if (_filterVerifikasi != 'semua' && verif != _filterVerifikasi) return false;
      final stTrain = (l['status_training'] ?? 'training').toString();
      if (_filterStatusTraining != 'semua' && stTrain != _filterStatusTraining) return false;
      final cabang = (l['cabang']?['nama_cabang'] ?? '').toString();
      if (_selectedCabang.isNotEmpty && cabang != _selectedCabang) return false;
      if (_searchQuery.isNotEmpty) {
        final t = (l['trainer']?['nama'] ?? '').toString().toLowerCase();
        final n = (l['trainee']?['nama'] ?? '').toString().toLowerCase();
        if (!t.contains(_searchQuery) && !n.contains(_searchQuery)) return false;
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _fetchAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['semua', 'menunggu', 'disetujui', 'ditolak'].map((st) {
                final sel = _filterVerifikasi == st;
                final label = st == 'semua'
                    ? 'Semua'
                    : (st == 'menunggu'
                        ? 'Menunggu'
                        : (st == 'disetujui' ? 'Terverifikasi' : 'Ditolak'));
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _filterVerifikasi = st),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: sel ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: sel ? AppColors.primary : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : AppColors.textDark,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('semua', 'Semua Tahap'),
                ('training', 'Perlu Lanjutan'),
                ('evaluasi', 'Evaluasi'),
                ('siap_mandiri', 'Siap Mandiri'),
              ].map((entry) {
                final sel = _filterStatusTraining == entry.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => setState(() => _filterStatusTraining = entry.$1),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: sel ? const Color(0xFF0B5C8F) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: sel ? const Color(0xFF0B5C8F) : const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        entry.$2,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: sel ? Colors.white : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            _emptyState('Belum ada laporan training', 'Laporan harian dari Trainer Buddy akan muncul di sini.')
          else
            ...filtered.map((l) {
              final verif = (l['status_verifikasi'] ?? 'menunggu').toString();
              final badgeColor = verif == 'disetujui'
                  ? const Color(0xFF059669)
                  : (verif == 'ditolak' ? AppColors.error : const Color(0xFFD97706));
              final badgeBg = verif == 'disetujui'
                  ? const Color(0xFFECFDF5)
                  : (verif == 'ditolak' ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB));
              final trainee = (l['trainee']?['nama'] ?? '-').toString();
              final trainer = (l['trainer']?['nama'] ?? '-').toString();
              final cabang = (l['cabang']?['nama_cabang'] ?? '-').toString();
              final nominal = num.tryParse((l['insentif_nominal'] ?? 0).toString()) ?? 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [AppColors.cardShadow],
                ),
                child: InkWell(
                  onTap: () => _openLaporanDetail(l),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 19,
                              backgroundColor: const Color(0xFFE0F2FE),
                              child: Text(_initials(trainee), style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(trainee, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                                  Text('Trainer: $trainer • $cabang', style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(20)),
                              child: Text(
                                verif == 'disetujui' ? 'Valid' : (verif == 'ditolak' ? 'Ditolak' : 'Menunggu'),
                                style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: badgeColor),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.calendar_today_rounded, size: 13, color: AppColors.textMuted),
                            const SizedBox(width: 5),
                            Text(_fmtDate(l['tanggal_training']?.toString()), style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textDark)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(6)),
                              child: Text(l['label_status_training']?.toString() ?? '-', style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.primary)),
                            ),
                            const Spacer(),
                            Text(
                              _fmtRp(nominal),
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: verif == 'ditolak' ? AppColors.textMuted : const Color(0xFF059669),
                                decoration: verif == 'ditolak' ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Dikuasai: ${l['materi_dikuasai'] ?? '-'}', style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF065F46)), maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text('Kurang: ${l['materi_kurang'] ?? '-'}', style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF92400E)), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        if (verif == 'menunggu') ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _openLaporanDetail(l),
                              icon: const Icon(Icons.fact_check_outlined, size: 15),
                              label: Text('Periksa & Verifikasi', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPerkembanganTab() {
    final filtered = _assignments.where((a) {
      final cabang = (a['nama_cabang'] ?? '').toString();
      if (_selectedCabang.isNotEmpty && cabang != _selectedCabang) return false;
      if (_searchQuery.isNotEmpty) {
        final t = (a['trainer_nama'] ?? '').toString().toLowerCase();
        final n = (a['trainee_nama'] ?? '').toString().toLowerCase();
        if (!t.contains(_searchQuery) && !n.contains(_searchQuery)) return false;
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _fetchAll,
      child: filtered.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [_emptyState('Belum ada penugasan Trainer Buddy', 'Tap tombol "Tunjuk Trainer" di kanan bawah untuk memulai.')],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final a = filtered[i];
                final isAktif = (a['status'] ?? '') == 'aktif';
                final id = int.tryParse(a['id'].toString()) ?? 0;
                final trainee = (a['trainee_nama'] ?? '-').toString();
                final materi = (a['materi_dipelajari'] is List)
                    ? (a['materi_dipelajari'] as List).map((e) => e.toString()).toList()
                    : <String>[];

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [AppColors.cardShadow],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: isAktif ? const Color(0xFFECFDF5) : Colors.grey.shade200,
                            child: Text(_initials(trainee), style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: isAktif ? const Color(0xFF059669) : AppColors.textMuted)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(trainee, style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold)),
                                Text('Trainer: ${a['trainer_nama'] ?? '-'} • ${a['nama_cabang'] ?? '-'}', style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: isAktif ? const Color(0xFFECFDF5) : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isAktif ? 'AKTIF' : (a['status'] ?? '-').toString().toUpperCase(),
                              style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: isAktif ? const Color(0xFF059669) : AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _statPill('Total Hari', '${a['total_hari_training'] ?? 0} hr', const Color(0xFFF1F5F9), AppColors.textDark),
                          const SizedBox(width: 8),
                          _statPill('Valid', '${a['hari_terverifikasi'] ?? 0} hr', const Color(0xFFECFDF5), const Color(0xFF059669)),
                          const SizedBox(width: 8),
                          _statPill('Insentif', _fmtRp(num.tryParse((a['total_insentif_trainer'] ?? 0).toString()) ?? 0), const Color(0xFFEFF6FF), AppColors.primary),
                        ],
                      ),
                      if (materi.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: materi.take(4).map((m) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFE2E8F0))),
                            child: Text(m, style: GoogleFonts.inter(fontSize: 10.5, color: AppColors.textDark)),
                          )).toList(),
                        ),
                      ],
                      if ((a['materi_kurang_terakhir'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Perlu dilatih: ${a['materi_kurang_terakhir']}', style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF92400E))),
                      ],
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: () async {
                            await _service.updateAssignmentStatus(id, isAktif ? 'selesai' : 'aktif');
                            _fetchAll();
                          },
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: isAktif ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                            foregroundColor: isAktif ? const Color(0xFF059669) : AppColors.textDark,
                            side: BorderSide(
                              color: isAktif ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
                            ),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(isAktif ? 'Tandai Selesai Training' : 'Aktifkan Kembali', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _statPill(String label, String val, Color bg, Color fg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Column(
          children: [
            Text(label, style: GoogleFonts.inter(fontSize: 10, color: AppColors.textMuted)),
            const SizedBox(height: 2),
            Text(val, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: fg), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }

  Widget _buildInsentifTab() {
    final filtered = _rekapInsentif.where((r) {
      final cabang = (r['nama_cabang'] ?? '').toString();
      if (_selectedCabang.isNotEmpty && cabang != _selectedCabang) return false;
      if (_searchQuery.isNotEmpty) {
        final t = (r['trainer_nama'] ?? '').toString().toLowerCase();
        if (!t.contains(_searchQuery)) return false;
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _fetchAll,
      child: filtered.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [_emptyState('Belum ada rekap insentif', 'Insentif Rp10.000/hari valid akan terakumulasi otomatis di sini.')],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final r = filtered[i];
                final nama = (r['trainer_nama'] ?? '-').toString();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [AppColors.cardShadow],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFFECFDF5),
                        child: Text(_initials(nama), style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(nama, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold)),
                            Text('${r['nama_cabang'] ?? '-'} • ${r['hari_valid'] ?? 0} hari valid • ${r['hari_menunggu'] ?? 0} menunggu', style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      Text(
                        _fmtRp(num.tryParse((r['total_insentif'] ?? 0).toString()) ?? 0),
                        style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _emptyState(String title, String sub) {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Icon(Icons.school_outlined, size: 42, color: Colors.grey.shade300),
          const SizedBox(height: 10),
          Text(title, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark)),
          const SizedBox(height: 4),
          Text(sub, textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

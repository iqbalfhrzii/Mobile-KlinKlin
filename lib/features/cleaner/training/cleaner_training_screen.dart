import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_confirmation_dialog.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../training/services/training_cleaner_service.dart';

class CleanerTrainingScreen extends StatefulWidget {
  const CleanerTrainingScreen({super.key});

  @override
  State<CleanerTrainingScreen> createState() => _CleanerTrainingScreenState();
}

class _CleanerTrainingScreenState extends State<CleanerTrainingScreen> {
  final _service = TrainingCleanerService();
  final _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String _error = '';
  String _filterStatus = 'semua';
  String _searchQuery = '';
  DateTimeRange? _dateRange;

  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _assignments = [];
  List<Map<String, dynamic>> _laporans = [];
  List<String> _materiDefault = const [
    'Pengenalan alat dan perlengkapan cleaning',
    'Cara penggunaan chemical',
    'Teknik membersihkan kamar mandi',
    'Teknik membersihkan kaca',
    'Teknik menyapu & mengepel lantai',
    'Teknik dusting & pembersihan furnitur',
    'SOP pelayanan & komunikasi customer',
    'Keselamatan kerja (K3) & penggunaan APD',
  ];

  @override
  void initState() {
    super.initState();
    _fetchAll();
  }

  @override
  void dispose() {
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

  Future<void> _fetchAll() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });
    try {
      final res = await Future.wait([
        _service.getCleanerAssignments(),
        _service.getCleanerLaporans(),
      ]);
      final assignPayload = res[0] as Map<String, dynamic>;
      final laporans = res[1] as List<Map<String, dynamic>>;

      if (!mounted) return;
      setState(() {
        _summary = (assignPayload['summary'] is Map)
            ? Map<String, dynamic>.from(assignPayload['summary'])
            : {};
        _assignments = (assignPayload['assignments'] is List)
            ? (assignPayload['assignments'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : [];
        if (assignPayload['materi_default'] is List) {
          _materiDefault = (assignPayload['materi_default'] as List)
              .map((e) => e.toString())
              .toList();
        }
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

  void _openLaporanSheet({int? initialAssignmentId}) {
    final activeAssignments = _assignments
        .where((a) => (a['status'] ?? '') == 'aktif')
        .toList();
    if (activeAssignments.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada penugasan Trainer Buddy yang aktif dari HRD.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    int selectedAssignmentId = initialAssignmentId ??
        int.tryParse(activeAssignments.first['id'].toString()) ??
        0;
    DateTime selectedDate = DateTime.now();
    final selectedMateri = <String>{};
    final materiTambahanCtrl = TextEditingController();
    final dikuasaiCtrl = TextEditingController();
    final kurangCtrl = TextEditingController();
    final catatanCtrl = TextEditingController();
    String statusTraining = 'training';
    bool submitting = false;
    String? sheetError;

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
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.assignment_turned_in_rounded, color: Color(0xFF059669), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Isi Laporan Training', style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                          Text('Kirim laporan harian ke HRD • Insentif Rp 10.000/hari valid', style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Step 1: Identitas
                _stepLabel('1', 'Identitas Training'),
                const SizedBox(height: 8),
                if (activeAssignments.length == 1)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F9FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBAE6FD)),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.primary,
                          child: Text(
                            _initials(activeAssignments.first['trainee']?['nama']?.toString() ?? '-'),
                            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cleaner Baru', style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF0369A1))),
                              Text(
                                activeAssignments.first['trainee']?['nama']?.toString() ?? '-',
                                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: activeAssignments.map((a) {
                      final id = int.tryParse(a['id'].toString()) ?? 0;
                      final name = a['trainee']?['nama']?.toString() ?? '-';
                      final isSel = selectedAssignmentId == id;
                      return InkWell(
                        onTap: () => setSheet(() => selectedAssignmentId = id),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSel ? AppColors.primary : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isSel ? AppColors.primary : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            name,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isSel ? Colors.white : AppColors.textDark,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 10),

                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime(2025),
                      lastDate: DateTime.now().add(const Duration(days: 7)),
                    );
                    if (picked != null) setSheet(() => selectedDate = picked);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text('Tanggal: ', style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted)),
                        Text(
                          DateFormat('dd MMMM yyyy', 'id_ID').format(selectedDate),
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textDark),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Step 2: Materi
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _stepLabel('2', 'Materi yang Dipelajari'),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: selectedMateri.isNotEmpty ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${selectedMateri.length} dipilih',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: selectedMateri.isNotEmpty ? const Color(0xFF059669) : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._materiDefault.map((m) {
                  final isSel = selectedMateri.contains(m);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () {
                        setSheet(() {
                          if (isSel) {
                            selectedMateri.remove(m);
                          } else {
                            selectedMateri.add(m);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSel ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? AppColors.primary : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSel ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                              size: 20,
                              color: isSel ? AppColors.primary : AppColors.textMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                m,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 4),
                TextField(
                  controller: materiTambahanCtrl,
                  decoration: InputDecoration(
                    hintText: '+ Materi tambahan lain (opsional, pisahkan koma)...',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 18),

                // Step 3: Penilaian
                _stepLabel('3', 'Penilaian Perkembangan'),
                const SizedBox(height: 10),
                Text('Materi yang Sudah Dikuasai *', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF059669))),
                const SizedBox(height: 5),
                TextField(
                  controller: dikuasaiCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Contoh: Sudah memahami penggunaan alat dan chemical dasar.',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                    filled: true,
                    fillColor: const Color(0xFFECFDF5).withValues(alpha: 0.4),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFA7F3D0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFA7F3D0))),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Materi yang Masih Kurang *', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFFD97706))),
                const SizedBox(height: 5),
                TextField(
                  controller: kurangCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Contoh: Masih perlu latihan membersihkan kaca agar tidak berbekas.',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                    filled: true,
                    fillColor: const Color(0xFFFFFBEB).withValues(alpha: 0.6),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFDE68A))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFDE68A))),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Catatan Trainer Buddy (Opsional)', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                const SizedBox(height: 5),
                TextField(
                  controller: catatanCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Catatan sikap, kecepatan memahami arahan, dll.',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                ),
                const SizedBox(height: 18),

                // Step 4: Status Training (Interactive Cards)
                _stepLabel('4', 'Status Training Saat Ini'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _statusOptionCard(
                      label: 'Perlu\nLanjutan',
                      icon: Icons.autorenew_rounded,
                      color: const Color(0xFFD97706),
                      selected: statusTraining == 'training',
                      onTap: () => setSheet(() => statusTraining = 'training'),
                    ),
                    const SizedBox(width: 8),
                    _statusOptionCard(
                      label: 'Siap\nEvaluasi',
                      icon: Icons.fact_check_rounded,
                      color: const Color(0xFF0284C7),
                      selected: statusTraining == 'evaluasi',
                      onTap: () => setSheet(() => statusTraining = 'evaluasi'),
                    ),
                    const SizedBox(width: 8),
                    _statusOptionCard(
                      label: 'Siap\nMandiri',
                      icon: Icons.verified_rounded,
                      color: const Color(0xFF059669),
                      selected: statusTraining == 'siap_mandiri',
                      onTap: () => setSheet(() => statusTraining = 'siap_mandiri'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.monetization_on_rounded, color: Color(0xFF059669), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Insentif Trainer Rp 10.000/hari diberikan setelah laporan ini diverifikasi oleh HRD.',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF065F46)),
                        ),
                      ),
                    ],
                  ),
                ),

                if (sheetError != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(sheetError!, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF991B1B), fontWeight: FontWeight.w600)),
                  ),
                ],
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: submitting
                        ? null
                        : () async {
                            final allMateri = <String>[...selectedMateri];
                            if (materiTambahanCtrl.text.trim().isNotEmpty) {
                              for (final part in materiTambahanCtrl.text.split(',')) {
                                if (part.trim().isNotEmpty) allMateri.add(part.trim());
                              }
                            }
                            if (allMateri.isEmpty) {
                              setSheet(() => sheetError = 'Centang minimal 1 materi yang dipelajari hari ini.');
                              return;
                            }
                            if (dikuasaiCtrl.text.trim().isEmpty || kurangCtrl.text.trim().isEmpty) {
                              setSheet(() => sheetError = 'Materi yang sudah dikuasai & masih kurang wajib diisi.');
                              return;
                            }

                            setSheet(() {
                              submitting = true;
                              sheetError = null;
                            });
                            try {
                              await _service.submitCleanerLaporan(
                                assignmentId: selectedAssignmentId,
                                tanggalTraining: DateFormat('yyyy-MM-dd').format(selectedDate),
                                materiDipelajari: allMateri,
                                materiDikuasai: dikuasaiCtrl.text.trim(),
                                materiKurang: kurangCtrl.text.trim(),
                                catatanTrainer: catatanCtrl.text.trim(),
                                statusTraining: statusTraining,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Laporan training berhasil dikirim ke HRD!'),
                                    backgroundColor: Color(0xFF059669),
                                  ),
                                );
                              }
                              _fetchAll();
                            } catch (e) {
                              setSheet(() {
                                submitting = false;
                                sheetError = e.toString().replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    icon: submitting
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      submitting ? 'Mengirim Laporan...' : 'Kirim Laporan ke HRD',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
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

  Widget _stepLabel(String num, String title) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          child: Text(num, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
        ),
        const SizedBox(width: 8),
        Text(title, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textDark)),
      ],
    );
  }

  Widget _statusOptionCard({
    required String label,
    required IconData icon,
    required Color color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? color : const Color(0xFFE2E8F0),
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: selected ? color : AppColors.textMuted),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: selected ? color : AppColors.textDark,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _batalkanLaporan(int id) async {
    final ok = await AppConfirmationDialog.show(
      context,
      title: 'Batalkan Laporan Training?',
      message: 'Laporan yang masih menunggu verifikasi HRD akan dihapus.',
      type: ConfirmationDialogType.danger,
      confirmText: 'Ya, Batalkan',
      cancelText: 'Tutup',
    );
    if (ok != true) return;
    try {
      await _service.deleteCleanerLaporan(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Laporan dibatalkan'), backgroundColor: Color(0xFF059669)),
        );
      }
      _fetchAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = int.tryParse((_summary['penugasan_aktif'] ?? 0).toString()) ?? 0;
    final hariValid = int.tryParse((_summary['hari_valid'] ?? 0).toString()) ?? 0;
    final menunggu = int.tryParse((_summary['menunggu_verifikasi'] ?? 0).toString()) ?? 0;
    final totalInsentif = int.tryParse((_summary['total_insentif_valid'] ?? 0).toString()) ?? 0;

    final filteredLaporans = _laporans.where((l) {
      if (_filterStatus != 'semua' &&
          (l['status_verifikasi'] ?? 'menunggu').toString() != _filterStatus) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final name = (l['trainee']?['nama'] ?? '').toString().toLowerCase();
        if (!name.contains(_searchQuery)) return false;
      }
      if (_dateRange != null) {
        final rawDate = (l['tanggal_training'] ?? '').toString();
        final parsed = DateTime.tryParse(rawDate);
        if (parsed != null) {
          final d = DateTime(parsed.year, parsed.month, parsed.day);
          final start = DateTime(_dateRange!.start.year, _dateRange!.start.month, _dateRange!.start.day);
          final end = DateTime(_dateRange!.end.year, _dateRange!.end.month, _dateRange!.end.day);
          if (d.isBefore(start) || d.isAfter(end)) return false;
        }
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      floatingActionButton: activeCount > 0
          ? FloatingActionButton.extended(
              onPressed: () => _openLaporanSheet(),
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit_note_rounded),
              label: Text('Isi Laporan', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
            )
          : null,
      body: Column(
        children: [
          GradientHeader(
            padding: const EdgeInsets.fromLTRB(20, 52, 20, 20),
            child: Row(
              children: [
                HeaderBackButton(onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Program Trainer Buddy', style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.85))),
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
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error.isNotEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.error_outline_rounded, size: 42, color: AppColors.error),
                              const SizedBox(height: 8),
                              Text(_error, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              ElevatedButton(onPressed: _fetchAll, child: const Text('Coba Lagi')),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchAll,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                          children: [
                            // Panduan singkat + Insentif Hero Card
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF0B5C8F), Color(0xFF1D4ED8)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF0B5C8F).withValues(alpha: 0.25),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text('Total Insentif Trainer', style: GoogleFonts.inter(fontSize: 12, color: Colors.white.withValues(alpha: 0.9))),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text('Rp 10.000 / hari valid', style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(_fmtRp(totalInsentif), style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      _heroBadge('$hariValid Hari Valid', Icons.check_circle_rounded),
                                      const SizedBox(width: 8),
                                      _heroBadge('$menunggu Menunggu HRD', Icons.schedule_rounded),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            Text('Cleaner Baru yang Anda Dampingi', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                            const SizedBox(height: 8),
                            if (_assignments.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.school_outlined, size: 40, color: Colors.grey.shade300),
                                    const SizedBox(height: 8),
                                    Text('Belum Ada Penugasan Trainer Buddy', style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Penugasan pendampingan cleaner baru akan muncul otomatis di sini setelah ditunjuk oleh HRD.',
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ..._assignments.map((a) {
                                final isAktif = (a['status'] ?? '') == 'aktif';
                                final id = int.tryParse(a['id'].toString()) ?? 0;
                                final traineeName = a['trainee']?['nama']?.toString() ?? '-';
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: isAktif ? const Color(0xFFBAE6FD) : const Color(0xFFE2E8F0)),
                                    boxShadow: [AppColors.cardShadow],
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 21,
                                        backgroundColor: isAktif ? const Color(0xFFE0F2FE) : Colors.grey.shade100,
                                        child: Text(_initials(traineeName), style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: isAktif ? AppColors.primary : AppColors.textMuted)),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(traineeName, style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold)),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Mulai ${_fmtDate(a['tanggal_mulai']?.toString())} • ${a['total_disetujui'] ?? 0}/${a['total_laporan'] ?? 0} hari valid',
                                              style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isAktif)
                                        ElevatedButton.icon(
                                          onPressed: () => _openLaporanSheet(initialAssignmentId: id),
                                          icon: const Icon(Icons.add_rounded, size: 16),
                                          label: Text('Laporan', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF059669),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        )
                                      else
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(20)),
                                          child: Text((a['status'] ?? '-').toString().toUpperCase(), style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                                        ),
                                    ],
                                  ),
                                );
                              }),

                            const SizedBox(height: 18),
                            Text('Riwayat Laporan Harian', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _searchCtrl,
                                    onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                                    decoration: InputDecoration(
                                      hintText: 'Cari nama cleaner baru...',
                                      hintStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
                                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppColors.primary),
                                      suffixIcon: _searchQuery.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(Icons.close_rounded, size: 16),
                                              onPressed: () {
                                                _searchCtrl.clear();
                                                setState(() => _searchQuery = '');
                                              },
                                            )
                                          : null,
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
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
                                    if (picked != null) setState(() => _dateRange = picked);
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _dateRange != null ? AppColors.primary : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _dateRange != null ? AppColors.primary : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.date_range_rounded,
                                          size: 16,
                                          color: _dateRange != null ? Colors.white : AppColors.primary,
                                        ),
                                        const SizedBox(width: 4),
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
                                            onTap: () => setState(() => _dateRange = null),
                                            child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: ['semua', 'menunggu', 'disetujui', 'ditolak'].map((st) {
                                  final sel = _filterStatus == st;
                                  final label = st == 'semua'
                                      ? 'Semua'
                                      : (st == 'menunggu'
                                          ? 'Menunggu'
                                          : (st == 'disetujui' ? 'Valid' : 'Ditolak'));
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: InkWell(
                                      onTap: () => setState(() => _filterStatus = st),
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
                            const SizedBox(height: 10),
                            if (filteredLaporans.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Text(
                                  'Belum ada laporan pada status ini.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textMuted),
                                ),
                              )
                            else
                              ...filteredLaporans.map(_buildLaporanCard),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _heroBadge(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Text(text, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildLaporanCard(Map<String, dynamic> l) {
    final verif = (l['status_verifikasi'] ?? 'menunggu').toString();
    final Color badgeColor = verif == 'disetujui'
        ? const Color(0xFF059669)
        : (verif == 'ditolak' ? AppColors.error : const Color(0xFFD97706));
    final Color badgeBg = verif == 'disetujui'
        ? const Color(0xFFECFDF5)
        : (verif == 'ditolak' ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB));
    final String badgeText = verif == 'disetujui'
        ? 'Valid • ${_fmtRp(num.tryParse((l['insentif_nominal'] ?? 0).toString()) ?? 0)}'
        : (verif == 'ditolak' ? 'Ditolak' : 'Menunggu HRD');
    final materi = (l['materi_dipelajari'] is List)
        ? (l['materi_dipelajari'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final catatanHrd = (l['catatan_hrd'] ?? '').toString();
    final id = int.tryParse(l['id'].toString()) ?? 0;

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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l['trainee']?['nama']?.toString() ?? '-', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text('${_fmtDate(l['tanggal_training']?.toString())} • ${l['label_status_training'] ?? ''}', style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(20)),
                child: Text(badgeText, style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.bold, color: badgeColor)),
              ),
            ],
          ),
          if (materi.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: materi
                  .map((m) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(6)),
                        child: Text(m, style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFF1D4ED8))),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dikuasai: ${l['materi_dikuasai'] ?? '-'}', style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF065F46))),
                const SizedBox(height: 3),
                Text('Masih kurang: ${l['materi_kurang'] ?? '-'}', style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFF92400E))),
              ],
            ),
          ),
          if (catatanHrd.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(10)),
              child: Text('Catatan HRD: $catatanHrd', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: badgeColor)),
            ),
          ],
          if (verif == 'menunggu' && id > 0) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _batalkanLaporan(id),
                icon: const Icon(Icons.delete_outline_rounded, size: 15),
                label: Text('Batalkan Laporan', style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700)),
                style: TextButton.styleFrom(foregroundColor: AppColors.error, visualDensity: VisualDensity.compact),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

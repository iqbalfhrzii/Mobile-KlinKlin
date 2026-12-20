import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/data/hrd_models.dart';
import '../../../core/widgets/gradient_header.dart';
import '../jobs/cleaner_job_list_screen.dart';
import '../services/cleaner_klaim_service.dart';

/// Riwayat pengajuan klaim milik cleaner: bukti review Google dan karcis parkir.
/// Klaim yang disetujui HRD masuk ke slip gaji sebagai penggantian biaya / bonus.
///
/// Pengajuan baru dibuat dari halaman detail tugas masing-masing pelanggan,
/// sedangkan pengajuan yang masih berstatus "Menunggu" bisa diubah atau dibatalkan di sini.
class CleanerKlaimScreen extends StatefulWidget {
  const CleanerKlaimScreen({super.key});

  @override
  State<CleanerKlaimScreen> createState() => _CleanerKlaimScreenState();
}

class _CleanerKlaimScreenState extends State<CleanerKlaimScreen> {
  final CleanerKlaimService _service = CleanerKlaimService();
  final NumberFormat _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  bool _isLoading = true;
  String _error = '';
  String _jenis = 'review'; // review | parkir
  String _status = ''; // '' = semua status
  String _periodeTanggal = 'semua'; // semua | hari_ini | bulan_ini | custom
  DateTimeRange? _rentangTanggal;
  int _tarifReview = KlaimCleanerModel.defaultTarifReview;
  List<KlaimCleanerModel> _semuaKlaimJenis = [];

  static const Color _slateDark = Color(0xFF0F172A);
  static const Color _slateBody = Color(0xFF334155);
  static const Color _slateSub = Color(0xFF475569);

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      final res = await _service.fetchKlaimWithMeta(
        jenis: _jenis.isEmpty ? null : _jenis,
      );
      if (!mounted) return;
      final list = (res['data'] as List? ?? const []);
      final tarif = (res['tarif_review'] as int?) ?? KlaimCleanerModel.defaultTarifReview;
      setState(() {
        _tarifReview = tarif > 0 ? tarif : KlaimCleanerModel.defaultTarifReview;
        _semuaKlaimJenis = list
            .whereType<Map>()
            .map((e) => KlaimCleanerModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  bool _cocokTanggal(KlaimCleanerModel klaim) {
    if (_periodeTanggal == 'semua') return true;
    final dt = klaim.createdAt?.toLocal();
    if (dt == null) return false;

    final now = DateTime.now();
    if (_periodeTanggal == 'hari_ini') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }
    if (_periodeTanggal == 'bulan_ini') {
      return dt.year == now.year && dt.month == now.month;
    }
    if (_periodeTanggal == 'custom' && _rentangTanggal != null) {
      final start = DateTime(_rentangTanggal!.start.year, _rentangTanggal!.start.month, _rentangTanggal!.start.day);
      final end = DateTime(_rentangTanggal!.end.year, _rentangTanggal!.end.month, _rentangTanggal!.end.day, 23, 59, 59);
      return !dt.isBefore(start) && !dt.isAfter(end);
    }
    return true;
  }

  List<KlaimCleanerModel> get _klaimSesuaiTanggal =>
      _semuaKlaimJenis.where(_cocokTanggal).toList();

  List<KlaimCleanerModel> get _klaimTerfilter {
    final base = _klaimSesuaiTanggal;
    if (_status.isEmpty) return base;
    return base.where((k) => k.status == _status).toList();
  }

  Future<void> _pilihRentangTanggal() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _rentangTanggal ??
          DateTimeRange(
            start: DateTime(now.year, now.month, 1),
            end: now,
          ),
      helpText: 'Pilih Rentang Tanggal Klaim',
      saveText: 'Terapkan',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      _rentangTanggal = picked;
      _periodeTanggal = 'custom';
    });
  }

  String _formatRupiah(dynamic value) => _rupiah.format(value ?? 0);

  void _bukaDaftarTugas() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CleanerJobListScreen()),
    ).then((_) => _fetch());
  }

  Future<void> _batalkan(KlaimCleanerModel klaim) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Batalkan Pengajuan?',
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _slateDark),
        ),
        content: Text(
          'Pengajuan ${klaim.labelJenis} (${_formatRupiah(klaim.nominalUntukTampil(tarifReview: _tarifReview))}) ini akan dihapus dan tidak masuk ke slip gaji.',
          style: GoogleFonts.inter(fontSize: 13, color: _slateBody, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Tidak', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: _slateSub)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Ya, Batalkan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    setState(() => _isLoading = true);
    try {
      await _service.batalkanKlaim(klaim.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengajuan klaim berhasil dibatalkan'), backgroundColor: AppColors.statusDone),
      );
      await _fetch();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppColors.error),
      );
    }
  }

  void _bukaSheetEdit(KlaimCleanerModel klaim) {
    final picker = ImagePicker();
    File? fotoBaru;
    final nominalCtrl = TextEditingController(
      text: klaim.nominalDiajukan > 0 ? klaim.nominalDiajukan.toString() : '',
    );
    final catatanCtrl = TextEditingController(text: klaim.catatanCleaner);
    bool mengirim = false;
    int progres = 0;

    showModalBottomSheet(
      useSafeArea: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Future<void> pilihFoto(ImageSource source) async {
              final picked = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 1600);
              if (picked != null) {
                setSheetState(() => fotoBaru = File(picked.path));
              }
            }

            Future<void> simpanPerubahan() async {
              int? nominal;
              if (klaim.jenis == 'parkir') {
                nominal = int.tryParse(nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
                if (nominal == null || nominal < 1) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Nominal parkir wajib diisi'), backgroundColor: AppColors.error),
                  );
                  return;
                }
                if (nominal > 1000000) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Nominal parkir maksimal Rp 1.000.000'), backgroundColor: AppColors.error),
                  );
                  return;
                }
              }

              setSheetState(() {
                mengirim = true;
                progres = 0;
              });

              try {
                await _service.perbaruiKlaim(
                  klaim.id,
                  foto: fotoBaru,
                  nominal: nominal,
                  catatan: catatanCtrl.text.trim(),
                  onProgress: (dikirim, total) {
                    if (total <= 0 || !ctx.mounted) return;
                    setSheetState(() => progres = ((dikirim / total) * 100).clamp(0, 100).round());
                  },
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Klaim berhasil diperbarui dan tetap menunggu ACC HRD'),
                    backgroundColor: AppColors.statusDone,
                  ),
                );
                await _fetch();
              } catch (e) {
                if (!ctx.mounted) return;
                setSheetState(() => mengirim = false);
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppColors.error),
                );
              }
            }

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Ubah ${klaim.labelJenis}',
                      style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _slateDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      klaim.jenis == 'review'
                          ? 'Ganti tangkapan layar review atau catatan Anda. Nominal mengikuti tarif review (${_formatRupiah(_tarifReview)}).'
                          : 'Ganti foto karcis parkir, nominal biaya parkir, atau catatan Anda.',
                      style: GoogleFonts.inter(fontSize: 12.5, color: _slateSub, height: 1.45),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: mengirim
                          ? null
                          : () async {
                              final src = await showModalBottomSheet<ImageSource>(
                                context: ctx,
                                builder: (c) => SafeArea(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: const Icon(Icons.photo_camera_rounded, color: AppColors.primary),
                                        title: const Text('Ambil dari Kamera'),
                                        onTap: () => Navigator.pop(c, ImageSource.camera),
                                      ),
                                      ListTile(
                                        leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
                                        title: const Text('Pilih dari Galeri'),
                                        onTap: () => Navigator.pop(c, ImageSource.gallery),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (src != null) await pilihFoto(src);
                            },
                      child: Container(
                        width: double.infinity,
                        height: 175,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF93C5FD), width: 1.2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (fotoBaru != null)
                              Image.file(fotoBaru!, fit: BoxFit.cover)
                            else if (klaim.fotoUrl.isNotEmpty)
                              Image.network(
                                klaim.fotoUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Icon(Icons.image_outlined, size: 32, color: Color(0xFF64748B)),
                                ),
                              )
                            else
                              const Center(child: Icon(Icons.add_a_photo_rounded, size: 34, color: AppColors.primary)),
                            Positioned(
                              left: 10,
                              bottom: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.68),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white),
                                    const SizedBox(width: 6),
                                    Text(
                                      fotoBaru != null ? 'Foto baru dipilih — ketuk untuk ganti' : 'Ketuk untuk ganti foto bukti',
                                      style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (klaim.jenis == 'parkir') ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: nominalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Nominal Karcis Parkir',
                          prefixText: 'Rp ',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      controller: catatanCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Catatan (opsional)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (mengirim) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Menyimpan perubahan…',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: _slateBody)),
                          Text('$progres%',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progres <= 0 ? null : progres / 100,
                          minHeight: 8,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: mengirim ? null : () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _slateBody,
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text('Batal', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: mengirim ? null : simpanPerubahan,
                            icon: const Icon(Icons.save_rounded, size: 17),
                            label: Text('Simpan Perubahan', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final daftarTampil = _klaimTerfilter;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Column(
        children: [
          GradientHeader(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                HeaderBackButton(onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Penggantian Biaya & Bonus',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Klaim Review & Parkir',
                        style: GoogleFonts.inter(fontSize: 19, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                HeaderIconButton(
                  icon: Icons.refresh_rounded,
                  onTap: () {
                    if (!_isLoading) _fetch();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetch,
              color: AppColors.primary,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                children: [
                  _bannerPanduanPengajuan(),
                  const SizedBox(height: 14),
                  if (!_isLoading && _error.isEmpty && _semuaKlaimJenis.isNotEmpty) ...[
                    _ringkasanNominal(),
                    const SizedBox(height: 14),
                  ],
                  _filterBar(),
                  const SizedBox(height: 14),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error.isNotEmpty)
                    _pesanKosong(Icons.error_outline_rounded, 'Gagal memuat data klaim', _error, tampilkanTombolTugas: false)
                  else if (daftarTampil.isEmpty)
                    _pesanKosong(
                      _jenis == 'review' ? Icons.star_rounded : Icons.local_parking_rounded,
                      _status.isEmpty
                          ? 'Belum ada pengajuan ${_jenis == 'review' ? 'Review Google' : 'Karcis Parkir'}'
                          : 'Belum ada klaim berstatus ini',
                      'Untuk mengajukan klaim Review Google atau pelunasan biaya karcis parkir, buka halaman Detail Tugas pada pesanan pelanggan Anda.',
                      tampilkanTombolTugas: _status.isEmpty,
                    )
                  else
                    ...daftarTampil.map(_kartuKlaim),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Banner informasi yang menonjol & jelas agar cleaner langsung paham cara klaim.
  Widget _bannerPanduanPengajuan() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEFF6FF), Color(0xFFE0F2FE)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF93C5FD), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.assignment_turned_in_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Cara Klaim Review & Karcis Parkir',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1E3A8A),
                            ),
                          ),
                        ),
                        if (_jenis == 'review')
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFFCD34D)),
                            ),
                            child: Text(
                              '${_formatRupiah(_tarifReview)} / review',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFB45309),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    RichText(
                      text: TextSpan(
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: const Color(0xFF1E293B),
                          height: 1.5,
                        ),
                        children: const [
                          TextSpan(text: 'Untuk mendapatkan '),
                          TextSpan(
                            text: 'bonus klaim Review Google',
                            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                          ),
                          TextSpan(text: ' atau '),
                          TextSpan(
                            text: 'pelunasan biaya karcis parkir',
                            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                          ),
                          TextSpan(text: ', silakan buka '),
                          TextSpan(
                            text: 'Halaman Detail Tugas',
                            style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF1E3A8A)),
                          ),
                          TextSpan(text: ' pada masing-masing pesanan pelanggan Anda.'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBAE6FD)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_rounded, size: 15, color: Color(0xFF059669)),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Klaim yang sudah disetujui (ACC) HRD otomatis masuk ke slip gaji Anda.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF065F46),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _bukaDaftarTugas,
              icon: const Icon(Icons.work_outline_rounded, size: 16),
              label: Text(
                'Buka Daftar Tugas Pelanggan',
                style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Ringkasan total klaim menunggu & disetujui untuk kategori & tanggal yang sedang dibuka.
  Widget _ringkasanNominal() {
    final base = _klaimSesuaiTanggal;
    final menungguList = base.where((k) => k.isMenunggu).toList();
    final disetujuiList = base.where((k) => k.isDisetujui).toList();

    final totalMenunggu = menungguList.fold<int>(
      0,
      (sum, k) => sum + k.nominalUntukTampil(tarifReview: _tarifReview),
    );
    final totalDisetujui = disetujuiList.fold<int>(
      0,
      (sum, k) => sum + k.nominalUntukTampil(tarifReview: _tarifReview),
    );

    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 14, color: Color(0xFFD97706)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Menunggu (${menungguList.length})',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFFB45309)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  _formatRupiah(totalMenunggu),
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF92400E)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Disetujui (${disetujuiList.length})',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF047857)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  _formatRupiah(totalDisetujui),
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: const Color(0xFF065F46)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _filterBar() {
    final base = _klaimSesuaiTanggal;
    final jmlSemua = base.length;
    final jmlMenunggu = base.where((k) => k.isMenunggu).length;
    final jmlDisetujui = base.where((k) => k.isDisetujui).length;
    final jmlDitolak = base.where((k) => k.isDitolak).length;

    String labelCustomTanggal = 'Pilih Tanggal';
    if (_periodeTanggal == 'custom' && _rentangTanggal != null) {
      final s = DateFormat('d MMM', 'id_ID').format(_rentangTanggal!.start);
      final e = DateFormat('d MMM yyyy', 'id_ID').format(_rentangTanggal!.end);
      labelCustomTanggal = _rentangTanggal!.start == _rentangTanggal!.end ? e : '$s - $e';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: Row(
            children: [
              Expanded(child: _tabJenis('Review Google', 'review', Icons.star_rounded, const Color(0xFFF59E0B))),
              const SizedBox(width: 4),
              Expanded(child: _tabJenis('Karcis Parkir', 'parkir', Icons.local_parking_rounded, const Color(0xFF2563EB))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Filter Tanggal',
          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: _slateBody),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chipTanggal('Semua', 'semua'),
            _chipTanggal('Hari Ini', 'hari_ini'),
            _chipTanggal('Bulan Ini', 'bulan_ini'),
            GestureDetector(
              onTap: _pilihRentangTanggal,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _periodeTanggal == 'custom' ? AppColors.primary : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _periodeTanggal == 'custom' ? AppColors.primary : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.date_range_rounded,
                      size: 14,
                      color: _periodeTanggal == 'custom' ? Colors.white : AppColors.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      labelCustomTanggal,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _periodeTanggal == 'custom' ? Colors.white : _slateBody,
                      ),
                    ),
                    if (_periodeTanggal == 'custom') ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() {
                          _periodeTanggal = 'semua';
                          _rentangTanggal = null;
                        }),
                        child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Filter Status',
          style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: _slateBody),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chipStatus('Semua', '', jmlSemua, AppColors.primary),
            _chipStatus('Menunggu', 'menunggu', jmlMenunggu, const Color(0xFFD97706)),
            _chipStatus('Disetujui', 'disetujui', jmlDisetujui, const Color(0xFF059669)),
            _chipStatus('Ditolak', 'ditolak', jmlDitolak, const Color(0xFFDC2626)),
          ],
        ),
      ],
    );
  }

  Widget _chipTanggal(String label, String nilai) {
    final aktif = _periodeTanggal == nilai;
    return GestureDetector(
      onTap: () {
        if (_periodeTanggal == nilai) return;
        setState(() {
          _periodeTanggal = nilai;
          if (nilai != 'custom') _rentangTanggal = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: aktif ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: aktif ? AppColors.primary : const Color(0xFFCBD5E1)),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: aktif ? Colors.white : _slateBody,
          ),
        ),
      ),
    );
  }

  Widget _tabJenis(String label, String nilai, IconData icon, Color accentIconColor) {
    final aktif = _jenis == nilai;
    return GestureDetector(
      onTap: () {
        if (_jenis == nilai) return;
        setState(() => _jenis = nilai);
        _fetch();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          color: aktif ? AppColors.primary : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(11),
          boxShadow: aktif
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: aktif ? Colors.white : accentIconColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: aktif ? Colors.white : _slateBody,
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

  Widget _chipStatus(String label, String nilai, int jumlah, Color warnaAktif) {
    final aktif = _status == nilai;
    return GestureDetector(
      onTap: () {
        if (_status == nilai) return;
        setState(() => _status = nilai);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: aktif ? warnaAktif : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: aktif ? warnaAktif : const Color(0xFFCBD5E1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: aktif ? Colors.white : _slateBody,
              ),
            ),
            if (!_isLoading) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: aktif ? Colors.white.withValues(alpha: 0.22) : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$jumlah',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: aktif ? Colors.white : _slateDark,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _kartuKlaim(KlaimCleanerModel klaim) {
    final warna = klaim.isDisetujui
        ? const Color(0xFF059669)
        : klaim.isDitolak
            ? const Color(0xFFDC2626)
            : const Color(0xFFD97706);
    final bg = klaim.isDisetujui
        ? const Color(0xFFECFDF5)
        : klaim.isDitolak
            ? const Color(0xFFFEF2F2)
            : const Color(0xFFFFFBEB);
    final borderStatus = klaim.isDisetujui
        ? const Color(0xFFA7F3D0)
        : klaim.isDitolak
            ? const Color(0xFFFECACA)
            : const Color(0xFFFDE68A);

    final nominal = klaim.nominalUntukTampil(tarifReview: _tarifReview);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => _pratinjauFoto(klaim),
                child: Stack(
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: klaim.fotoUrl.isEmpty
                          ? const Icon(Icons.image_not_supported_outlined, size: 22, color: _slateSub)
                          : Image.network(
                              klaim.fotoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.broken_image_outlined, size: 22, color: _slateSub),
                            ),
                    ),
                    if (klaim.fotoUrl.isNotEmpty)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(Icons.zoom_in_rounded, size: 12, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          klaim.jenis == 'review' ? Icons.star_rounded : Icons.local_parking_rounded,
                          size: 16,
                          color: klaim.jenis == 'review' ? const Color(0xFFF59E0B) : const Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            klaim.labelJenis,
                            style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: _slateDark),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: borderStatus),
                          ),
                          child: Text(
                            klaim.status.toUpperCase(),
                            style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w800, color: warna),
                          ),
                        ),
                      ],
                    ),
                    if (klaim.namaPelanggan != '-' && klaim.namaPelanggan.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.person_outline_rounded, size: 14, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              klaim.namaPelanggan,
                              style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w600, color: _slateBody),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (klaim.nomorPesanan != '-' && klaim.nomorPesanan.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                klaim.nomorPesanan,
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          _formatRupiah(nominal),
                          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: warna),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              klaim.keteranganSumberNominal,
                              style: GoogleFonts.inter(fontSize: 10.5, fontWeight: FontWeight.w600, color: _slateSub),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (klaim.jenis == 'parkir' &&
                        klaim.isDisetujui &&
                        klaim.nominalDiajukan > 0 &&
                        klaim.nominalDiajukan != klaim.nominalDisetujui) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Diajukan sebelumnya: ${_formatRupiah(klaim.nominalDiajukan)}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: _slateSub,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                    if (klaim.createdAt != null) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 12.5, color: _slateSub),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat('d MMM yyyy • HH:mm', 'id_ID').format(klaim.createdAt!.toLocal()),
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w500, color: _slateSub),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (klaim.catatanCleaner.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Text(
                'Catatan Anda: ${klaim.catatanCleaner}',
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: _slateBody, height: 1.4),
              ),
            ),
          ],
          if (klaim.catatanHrd.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: klaim.isDitolak ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: klaim.isDitolak ? const Color(0xFFFECACA) : const Color(0xFFA7F3D0),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    klaim.isDitolak ? Icons.info_outline_rounded : Icons.check_circle_outline_rounded,
                    size: 15,
                    color: klaim.isDitolak ? const Color(0xFFDC2626) : const Color(0xFF059669),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Catatan HRD: ${klaim.catatanHrd}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: klaim.isDitolak ? const Color(0xFF991B1B) : const Color(0xFF065F46),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (klaim.isMenunggu) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : () => _bukaSheetEdit(klaim),
                    icon: const Icon(Icons.edit_rounded, size: 15),
                    label: Text('Ubah Bukti', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      backgroundColor: const Color(0xFFEFF6FF),
                      side: const BorderSide(color: Color(0xFF93C5FD)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : () => _batalkan(klaim),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: Text('Batalkan', style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      backgroundColor: const Color(0xFFFEF2F2),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _pratinjauFoto(KlaimCleanerModel klaim) {
    if (klaim.fotoUrl.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${klaim.labelJenis} — ${klaim.status.toUpperCase()}',
                    style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.bold, color: _slateDark),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.65),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: InteractiveViewer(
                        child: Image.network(klaim.fotoUrl, fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Tutup'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _slateDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pesanKosong(IconData ikon, String judul, String pesan, {bool tampilkanTombolTugas = true}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(color: Color(0xFFEFF6FF), shape: BoxShape.circle),
            child: Icon(ikon, size: 32, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          Text(
            judul,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: _slateDark),
          ),
          const SizedBox(height: 6),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.5, color: _slateSub, height: 1.5),
          ),
          if (tampilkanTombolTugas) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _bukaDaftarTugas,
              icon: const Icon(Icons.work_outline_rounded, size: 16),
              label: Text('Ke Daftar Tugas Pelanggan', style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 12.5)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

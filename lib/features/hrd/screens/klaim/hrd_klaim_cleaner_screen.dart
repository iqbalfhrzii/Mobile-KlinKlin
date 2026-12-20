import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/data/hrd_models.dart';
import '../../../../core/widgets/gradient_header.dart';
import '../../services/hrd_service.dart';

/// Pemeriksaan klaim cleaner oleh HRD: bukti review Google dan karcis parkir.
/// Klaim yang di-ACC otomatis masuk ke slip gaji cleaner sebagai bonus.
///
/// Padanan aplikasi mobile dari halaman web `/hrd/klaim-cleaner`.
class HrdKlaimCleanerScreen extends StatefulWidget {
  const HrdKlaimCleanerScreen({super.key});

  @override
  State<HrdKlaimCleanerScreen> createState() => _HrdKlaimCleanerScreenState();
}

class _HrdKlaimCleanerScreenState extends State<HrdKlaimCleanerScreen> {
  final HrdService _service = HrdService();
  final NumberFormat _rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final TextEditingController _searchCtrl = TextEditingController();

  bool _isLoading = true;
  String _error = '';

  String _jenis = 'review'; // review | parkir
  String _status = 'menunggu'; // menunggu | disetujui | ditolak | '' (semua)
  int? _cabangId;
  String _bulan = '';

  int _menungguReview = 0;
  int _menungguParkir = 0;
  int _tarifReview = KlaimCleanerModel.defaultTarifReview;
  List<Map<String, dynamic>> _cabangs = [];
  List<KlaimCleanerModel> _klaims = [];
  final Set<int> _terpilih = <int>{};

  static const Color _slateDark = Color(0xFF0F172A);
  static const Color _slateBody = Color(0xFF334155);
  static const Color _slateSub = Color(0xFF475569);

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    setState(() {
      _isLoading = true;
      _error = '';
      _terpilih.clear();
    });

    try {
      final res = await _service.fetchKlaimCleaner(
        jenis: _jenis,
        status: _status,
        cabangId: _cabangId,
        bulan: _bulan.isEmpty ? null : _bulan,
        search: _searchCtrl.text,
      );
      if (!mounted) return;
      final tarif = (res['tarif_review'] as int?) ?? KlaimCleanerModel.defaultTarifReview;
      setState(() {
        _klaims = (res['data'] as List).cast<KlaimCleanerModel>();
        _menungguReview = res['menunggu_review'] as int;
        _menungguParkir = res['menunggu_parkir'] as int;
        _tarifReview = tarif > 0 ? tarif : KlaimCleanerModel.defaultTarifReview;
        _cabangs = (res['cabangs'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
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

  String _formatRupiah(dynamic value) => _rupiah.format(value ?? 0);

  Future<void> _pilihBulan() async {
    final sekarang = DateTime.now();
    final dipilih = await showDatePicker(
      context: context,
      initialDate: _bulan.isEmpty ? sekarang : DateTime.tryParse('$_bulan-01') ?? sekarang,
      firstDate: DateTime(sekarang.year - 2),
      lastDate: DateTime(sekarang.year + 1, 12, 31),
      helpText: 'Pilih bulan pengajuan',
      initialDatePickerMode: DatePickerMode.year,
    );
    if (dipilih == null) return;
    setState(() => _bulan = DateFormat('yyyy-MM').format(dipilih));
    await _fetch();
  }

  // --- Aksi HRD ---

  Future<void> _dialogSetujui(KlaimCleanerModel klaim) async {
    final nominalDefault = klaim.nominalUntukTampil(tarifReview: _tarifReview);
    final ctrl = TextEditingController(text: nominalDefault.toString());
    final catatanCtrl = TextEditingController();

    final hasil = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'ACC ${klaim.labelJenis}',
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _slateDark),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${klaim.namaCleaner} • ${klaim.namaCabang}',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: _slateBody),
              ),
              if (klaim.namaPelanggan != '-' && klaim.namaPelanggan.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Pelanggan: ${klaim.namaPelanggan}',
                  style: GoogleFonts.inter(fontSize: 12, color: _slateSub),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                klaim.jenis == 'review'
                    ? 'Tarif review berlaku: ${_formatRupiah(_tarifReview)}'
                    : 'Diajukan cleaner: ${_formatRupiah(klaim.nominalDiajukan)}',
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
              ),
              if (klaim.fotoUrl.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 190),
                    width: double.infinity,
                    color: const Color(0xFFF1F5F9),
                    child: Image.network(
                      klaim.fotoUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 80,
                        child: Center(child: Icon(Icons.broken_image_outlined, color: _slateSub)),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Nominal disetujui (masuk slip gaji)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: catatanCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Catatan HRD (opsional)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: _slateSub)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final nominal = int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
              if (nominal == null || nominal < 1) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Nominal wajib diisi dan lebih dari 0'), backgroundColor: AppColors.error),
                );
                return;
              }
              Navigator.pop(ctx, {'nominal': nominal, 'catatan': catatanCtrl.text});
            },
            icon: const Icon(Icons.check_rounded, size: 16),
            label: const Text('ACC & Masuk Slip', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );

    ctrl.dispose();
    catatanCtrl.dispose();
    if (hasil == null) return;

    await _jalankan(
      () => _service.setujuiKlaim(
        klaim.id,
        nominal: hasil['nominal'] as int,
        catatan: hasil['catatan'] as String?,
      ),
      sukses: 'Klaim disetujui dan otomatis masuk ke slip gaji.',
    );
  }

  Future<void> _setujuiTerpilihMassal() async {
    if (_terpilih.isEmpty) return;
    final daftar = _klaims.where((k) => k.isMenunggu && _terpilih.contains(k.id)).toList();
    if (daftar.isEmpty) return;

    final totalNominal = daftar.fold<int>(
      0,
      (sum, k) => sum + k.nominalUntukTampil(tarifReview: _tarifReview),
    );

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'ACC ${daftar.length} Klaim Terpilih?',
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _slateDark),
        ),
        content: Text(
          'Seluruh ${daftar.length} klaim terpilih akan disetujui dengan nominal default (total ${_formatRupiah(totalNominal)}) dan otomatis masuk ke slip gaji masing-masing cleaner.',
          style: GoogleFonts.inter(fontSize: 13, color: _slateBody, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Batal', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: _slateSub)),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.done_all_rounded, size: 16),
            label: Text('ACC ${daftar.length} Klaim', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    await _jalankan(
      () async {
        for (final k in daftar) {
          await _service.setujuiKlaim(k.id);
        }
      },
      sukses: '${daftar.length} klaim berhasil di-ACC dan masuk ke slip gaji.',
    );
  }

  Future<void> _dialogTolak(KlaimCleanerModel klaim) async {
    final ctrl = TextEditingController();

    final alasan = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Tolak ${klaim.labelJenis}',
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _slateDark),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${klaim.namaCleaner} • ${klaim.namaCabang}',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: _slateBody),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Alasan penolakan (wajib)',
                  helperText: 'Ditampilkan sebagai Catatan HRD di aplikasi cleaner',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: _slateSub)),
          ),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Alasan penolakan wajib diisi'), backgroundColor: AppColors.error),
                );
                return;
              }
              Navigator.pop(ctx, ctrl.text.trim());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Tolak Klaim', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    ctrl.dispose();
    if (alasan == null) return;

    await _jalankan(() => _service.tolakKlaim(klaim.id, alasan), sukses: 'Klaim ditolak.');
  }

  Future<void> _dialogTarifReview() async {
    final ctrl = TextEditingController(text: _tarifReview.toString());

    final nominal = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Tarif Bonus Review Google',
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: _slateDark),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tarif ini berlaku untuk seluruh cabang dan diterapkan pada klaim Review Google yang di-ACC setelah perubahan.',
              style: GoogleFonts.inter(fontSize: 12.5, color: _slateSub, height: 1.5),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Nominal per review valid',
                prefixText: 'Rp ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Batal', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: _slateSub)),
          ),
          ElevatedButton(
            onPressed: () {
              final n = int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
              if (n == null || n < 1) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Tarif harus lebih dari 0'), backgroundColor: AppColors.error),
                );
                return;
              }
              Navigator.pop(ctx, n);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Simpan Tarif', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    ctrl.dispose();
    if (nominal == null) return;

    await _jalankan(() => _service.aturTarifReview(nominal), sukses: 'Tarif review berhasil diperbarui.');
  }

  Future<void> _jalankan(Future<void> Function() aksi, {required String sukses}) async {
    setState(() => _isLoading = true);
    try {
      await aksi();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(sukses), backgroundColor: AppColors.statusDone),
      );
      await _fetch();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final klaimMenungguDiLayar = _klaims.where((k) => k.isMenunggu).toList();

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
                        'Pemeriksaan HRD',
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
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _dialogTarifReview,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.tune_rounded, size: 15, color: Colors.white),
                        const SizedBox(height: 2),
                        Text('Tarif', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                      ],
                    ),
                  ),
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
                  _bannerInfoHrd(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _kartuRingkasan(
                          'Review Google',
                          _menungguReview,
                          'review',
                          Icons.star_rounded,
                          const Color(0xFFF59E0B),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _kartuRingkasan(
                          'Karcis Parkir',
                          _menungguParkir,
                          'parkir',
                          Icons.local_parking_rounded,
                          const Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _filterBar(),
                  if (!_isLoading && klaimMenungguDiLayar.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _barAksiMassal(klaimMenungguDiLayar),
                  ],
                  const SizedBox(height: 14),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_error.isNotEmpty)
                    _pesanKosong(Icons.error_outline_rounded, 'Gagal memuat data', _error)
                  else if (_klaims.isEmpty)
                    _pesanKosong(
                      Icons.inbox_rounded,
                      'Tidak ada klaim untuk filter ini',
                      'Coba ubah kategori, status, cabang, atau kata kunci pencarian.',
                    )
                  else
                    ..._klaims.map(_kartuKlaim),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerInfoHrd() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEFF6FF), Color(0xFFE0F2FE)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF93C5FD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.verified_user_rounded, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Periksa bukti Review Google & karcis parkir cleaner. Klaim yang di-ACC otomatis masuk ke slip gaji.',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF1E3A8A), height: 1.45),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _dialogTarifReview,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.payments_rounded, size: 16, color: Color(0xFF059669)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.inter(fontSize: 12, color: _slateBody),
                        children: [
                          const TextSpan(text: 'Tarif Review Aktif: '),
                          TextSpan(
                            text: _formatRupiah(_tarifReview),
                            style: const TextStyle(fontWeight: FontWeight.w800, color: _slateDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    'Ubah',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.primary),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.primary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barAksiMassal(List<KlaimCleanerModel> daftarMenunggu) {
    final semuaTerpilih = daftarMenunggu.isNotEmpty && daftarMenunggu.every((k) => _terpilih.contains(k.id));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _terpilih.isNotEmpty ? const Color(0xFF6EE7B7) : const Color(0xFFCBD5E1)),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (semuaTerpilih) {
                  _terpilih.clear();
                } else {
                  _terpilih
                    ..clear()
                    ..addAll(daftarMenunggu.map((k) => k.id));
                }
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Checkbox(
                  value: semuaTerpilih,
                  activeColor: const Color(0xFF059669),
                  visualDensity: VisualDensity.compact,
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _terpilih
                          ..clear()
                          ..addAll(daftarMenunggu.map((k) => k.id));
                      } else {
                        _terpilih.clear();
                      }
                    });
                  },
                ),
                Text(
                  _terpilih.isEmpty ? 'Pilih klaim untuk ACC massal' : '${_terpilih.length} dipilih',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: _slateBody),
                ),
              ],
            ),
          ),
          const Spacer(),
          if (_terpilih.isNotEmpty)
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _setujuiTerpilihMassal,
              icon: const Icon(Icons.done_all_rounded, size: 15),
              label: Text(
                'ACC ${_terpilih.length} Terpilih',
                style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kartuRingkasan(String judul, int jumlah, String jenis, IconData ikon, Color warnaIkon) {
    final aktif = _jenis == jenis;
    return GestureDetector(
      onTap: () {
        if (_jenis == jenis) return;
        setState(() => _jenis = jenis);
        _fetch();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: aktif ? const Color(0xFFECFDF5) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: aktif ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
            width: aktif ? 1.6 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (aktif ? const Color(0xFF10B981) : _slateDark).withValues(alpha: aktif ? 0.12 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ikon, size: 16, color: warnaIkon),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    judul.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: aktif ? const Color(0xFF065F46) : _slateBody,
                      letterSpacing: 0.4,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$jumlah',
                  style: GoogleFonts.inter(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: aktif ? const Color(0xFF065F46) : _slateDark,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'menunggu ACC',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: aktif ? const Color(0xFF047857) : _slateSub,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _status,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Status',
                    labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: _slateBody),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'menunggu', child: Text('Menunggu', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                    DropdownMenuItem(value: 'disetujui', child: Text('Disetujui', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                    DropdownMenuItem(value: 'ditolak', child: Text('Ditolak', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                    DropdownMenuItem(value: '', child: Text('Semua status', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                  ],
                  onChanged: (v) {
                    setState(() => _status = v ?? '');
                    _fetch();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int?>(
                  initialValue: _cabangId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Cabang',
                    labelStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: _slateBody),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Semua cabang', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                    ..._cabangs.map((c) => DropdownMenuItem<int?>(
                          value: int.tryParse(c['id'].toString()),
                          child: Text(
                            c['nama_cabang']?.toString() ?? '-',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        )),
                  ],
                  onChanged: (v) {
                    setState(() => _cabangId = v);
                    _fetch();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pilihBulan,
                  icon: const Icon(Icons.calendar_month_rounded, size: 16, color: AppColors.primary),
                  label: Text(
                    _bulan.isEmpty ? 'Semua bulan' : 'Bulan: $_bulan',
                    style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFFEFF6FF),
                    side: const BorderSide(color: Color(0xFF93C5FD)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              if (_bulan.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () {
                    setState(() => _bulan = '');
                    _fetch();
                  },
                  icon: const Icon(Icons.close_rounded, size: 18, color: _slateBody),
                  tooltip: 'Hapus filter bulan',
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _fetch(),
            decoration: InputDecoration(
              hintText: 'Cari nama cleaner atau pelanggan…',
              hintStyle: GoogleFonts.inter(fontSize: 13, color: _slateSub),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.primary),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18, color: _slateBody),
                      onPressed: () {
                        _searchCtrl.clear();
                        _fetch();
                      },
                    ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kartuKlaim(KlaimCleanerModel klaim) {
    final warnaStatus = klaim.isDisetujui
        ? const Color(0xFF059669)
        : klaim.isDitolak
            ? const Color(0xFFDC2626)
            : const Color(0xFFD97706);
    final bgStatus = klaim.isDisetujui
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
    final dipilih = _terpilih.contains(klaim.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dipilih ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
          width: dipilih ? 1.6 : 1.0,
        ),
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
              if (klaim.isMenunggu)
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 10),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: dipilih,
                      activeColor: const Color(0xFF059669),
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _terpilih.add(klaim.id);
                          } else {
                            _terpilih.remove(klaim.id);
                          }
                        });
                      },
                    ),
                  ),
                ),
              GestureDetector(
                onTap: () => _pratinjauFoto(klaim),
                child: Stack(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: klaim.fotoUrl.isEmpty
                          ? const Icon(Icons.image_not_supported_outlined, size: 20, color: _slateSub)
                          : Image.network(
                              klaim.fotoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.broken_image_outlined, size: 20, color: _slateSub),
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
                        Expanded(
                          child: Text(
                            klaim.namaCleaner,
                            style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: _slateDark),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: bgStatus,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: borderStatus),
                          ),
                          child: Text(
                            klaim.status.toUpperCase(),
                            style: GoogleFonts.inter(fontSize: 9.5, fontWeight: FontWeight.w800, color: warnaStatus),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: klaim.jenis == 'review' ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            klaim.labelJenis,
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: klaim.jenis == 'review' ? const Color(0xFFB45309) : const Color(0xFF1D4ED8),
                            ),
                          ),
                        ),
                        Text(
                          '• ${klaim.namaCabang}',
                          style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: _slateBody),
                        ),
                      ],
                    ),
                    if (klaim.namaPelanggan != '-' && klaim.namaPelanggan.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Pelanggan: ${klaim.namaPelanggan}${klaim.nomorPesanan != '-' ? ' (${klaim.nomorPesanan})' : ''}',
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w500, color: _slateSub),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (klaim.tanggalPengerjaan != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Dikerjakan ${DateFormat('d MMM yyyy', 'id_ID').format(klaim.tanggalPengerjaan!)}',
                        style: GoogleFonts.inter(fontSize: 11, color: _slateSub),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nominal (${klaim.keteranganSumberNominal})',
                        style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: _slateSub),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(
                            _formatRupiah(nominal),
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: klaim.isDisetujui
                                  ? const Color(0xFF059669)
                                  : (klaim.isDitolak ? const Color(0xFFDC2626) : _slateDark),
                            ),
                          ),
                          if (klaim.jenis == 'parkir' &&
                              klaim.isDisetujui &&
                              klaim.nominalDiajukan > 0 &&
                              klaim.nominalDisetujui != klaim.nominalDiajukan) ...[
                            const SizedBox(width: 8),
                            Text(
                              _formatRupiah(klaim.nominalDiajukan),
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: _slateSub,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (klaim.createdAt != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Dikirim', style: GoogleFonts.inter(fontSize: 10.5, color: _slateSub)),
                      Text(
                        DateFormat('d MMM yyyy', 'id_ID').format(klaim.createdAt!.toLocal()),
                        style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700, color: _slateBody),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (klaim.catatanCleaner.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                'Catatan cleaner: "${klaim.catatanCleaner}"',
                style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF1E3A8A)),
              ),
            ),
          ],
          if (klaim.catatanHrd.isNotEmpty || klaim.diprosesAt != null) ...[
            const SizedBox(height: 8),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (klaim.catatanHrd.isNotEmpty)
                    Text(
                      'Catatan HRD: ${klaim.catatanHrd}',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: klaim.isDitolak ? const Color(0xFF991B1B) : const Color(0xFF065F46),
                      ),
                    ),
                  if (klaim.diprosesAt != null)
                    Padding(
                      padding: EdgeInsets.only(top: klaim.catatanHrd.isNotEmpty ? 3 : 0),
                      child: Text(
                        'Diproses ${klaim.namaPemroses.isNotEmpty ? '${klaim.namaPemroses} • ' : ''}${DateFormat('d MMM yyyy HH:mm', 'id_ID').format(klaim.diprosesAt!.toLocal())}',
                        style: GoogleFonts.inter(fontSize: 10.5, color: _slateSub),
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
                    onPressed: _isLoading ? null : () => _dialogTolak(klaim),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: Text('Tolak', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      backgroundColor: const Color(0xFFFEF2F2),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : () => _dialogSetujui(klaim),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text('ACC', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 0,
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
                    '${klaim.labelJenis} — ${klaim.namaCleaner}',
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

  Widget _pesanKosong(IconData ikon, String judul, String pesan) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(30),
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
          const SizedBox(height: 12),
          Text(judul, style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800, color: _slateDark)),
          const SizedBox(height: 5),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.5, color: _slateSub, height: 1.45),
          ),
        ],
      ),
    );
  }
}

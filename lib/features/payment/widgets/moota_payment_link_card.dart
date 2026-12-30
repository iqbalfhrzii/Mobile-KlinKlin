import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/data/order_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/image_compress_helper.dart';
import '../../../core/widgets/app_confirmation_dialog.dart';
import '../services/payment_service.dart';

/// Kartu & sheet untuk alur pembayaran otomatis Moota (matching Web CS Laravel).
class MootaPaymentLinkCard extends StatefulWidget {
  const MootaPaymentLinkCard({
    super.key,
    required this.order,
    required this.paymentLinkMeta,
    required this.isPaid,
    required this.isCancelled,
    required this.onChanged,
    required this.onOpenManualPayment,
  });

  final OrderModel order;
  final Map<String, dynamic> paymentLinkMeta;
  final bool isPaid;
  final bool isCancelled;
  final Future<void> Function() onChanged;
  final VoidCallback onOpenManualPayment;

  @override
  State<MootaPaymentLinkCard> createState() => _MootaPaymentLinkCardState();
}

class _MootaPaymentLinkCardState extends State<MootaPaymentLinkCard> {
  final _paymentService = PaymentService();
  final _picker = ImagePicker();
  bool _isBusy = false;

  Map<String, dynamic>? get _link {
    final raw = widget.paymentLinkMeta['payment_link'];
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  List<Map<String, dynamic>> get _rekenings {
    final raw = widget.paymentLinkMeta['rekening'];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  String _fmt(num n) =>
      'Rp ${n.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';

  String _formatExpiresAt(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    try {
      final dt = DateTime.parse(iso).toUtc().add(const Duration(hours: 7));
      return '${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(dt)} WIB';
    } catch (_) {
      return iso;
    }
  }

  String _displayUrl(Map<String, dynamic> link) {
    final singkat = (link['url_singkat'] ?? '').toString().trim();
    if (singkat.isNotEmpty) return singkat;
    return (link['url'] ?? '').toString().trim();
  }

  Future<void> _copyLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Link pembayaran disalin ke clipboard'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    }
  }

  Future<void> _sendWaLink(String url) async {
    final rawPhone = widget.order.customer.phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (rawPhone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nomor WhatsApp customer tidak tersedia'),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }
    final phone = rawPhone.startsWith('0') ? '62${rawPhone.substring(1)}' : rawPhone;
    final nama = widget.order.customer.name.isNotEmpty ? widget.order.customer.name : 'Kak';
    final kode = widget.order.nomorPesanan.isNotEmpty ? widget.order.nomorPesanan : '#${widget.order.id}';
    final teks =
        'Halo Kak $nama, berikut link pembayaran untuk pesanan $kode:\n'
        '$url\n\n'
        'Silakan pilih bank tujuan di halaman tersebut, lalu transfer sesuai nominal yang tertera (termasuk 3 angka kode unik). Terima kasih 🙏';

    final waUrl = Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(teks)}');
    try {
      await launchUrl(waUrl, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka WhatsApp'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _handleCancelLink() async {
    final confirmed = await AppConfirmationDialog.show(
      context,
      title: 'Batalkan Link Pembayaran?',
      message: 'Link pembayaran aktif akan dibatalkan sehingga customer tidak bisa menggunakannya lagi.',
      type: ConfirmationDialogType.danger,
      confirmText: 'Ya, Batalkan',
      cancelText: 'Tutup',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await _paymentService.cancelPaymentLink(widget.order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Link pembayaran berhasil dibatalkan'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
      await widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleRecreateLink() async {
    setState(() => _isBusy = true);
    try {
      await _paymentService.recreatePaymentLink(widget.order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Link pembayaran baru berhasil dibuat'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
      await widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleUploadBukti() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Pilih Sumber Foto Bukti Transfer',
              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: const Text('Galeri'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text('Kamera'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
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
    if (source == null || !mounted) return;

    final List<File> files = [];
    if (source == ImageSource.gallery) {
      final picked = await _picker.pickMultiImage(limit: 3);
      for (final x in picked.take(3)) {
        final compressed = await ImageCompressHelper.compressIfNeeded(File(x.path));
        files.add(compressed);
      }
    } else {
      final picked = await _picker.pickImage(source: ImageSource.camera);
      if (picked != null) {
        final compressed = await ImageCompressHelper.compressIfNeeded(File(picked.path));
        files.add(compressed);
      }
    }

    if (files.isEmpty || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await _paymentService.uploadPaymentLinkBukti(
        orderId: widget.order.id,
        files: files,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bukti transfer tersimpan. Status lunas tetap mengikuti mutasi bank.'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
      await widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void showCreateMootaLinkSheet() {
    final o = widget.order;
    final int rawSubtotal = o.subtotal > 0
        ? o.subtotal
        : (o.services.isNotEmpty
            ? o.services.fold(0, (sum, item) => sum + item.subtotal)
            : o.total);
    final int diskonNominal = (rawSubtotal * (o.diskonPersen / 100)).round();
    final int setelahDiskon = (rawSubtotal - diskonNominal) > 0 ? (rawSubtotal - diskonNominal) : 0;
    final bool isWajibPpn = o.isWajibPpn;
    bool usePpn = isWajibPpn || (o.ppn ?? o.pembayaran?.ppn ?? 0) > 0;
    bool usePph = (o.pph ?? o.pembayaran?.pph ?? 0) > 0;
    bool isSubmitting = false;
    String? sheetError = o.status == OrderStatus.draft
        ? 'Pesanan masih berstatus Draf. Tugaskan cleaner terlebih dahulu sebelum membuat link pembayaran.'
        : null;

    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final int ppnVal = usePpn ? (setelahDiskon * 0.11).round() : 0;
          final int pphVal = usePph ? (setelahDiskon * 0.02).round() : 0;
          final int totalBayar = setelahDiskon + ppnVal - pphVal;

          return Container(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.bolt_rounded,
                        color: Color(0xFF059669),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Buat Link Pembayaran Otomatis',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                          Text(
                            'Verifikasi otomatis via mutasi bank (Moota)',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Text(
                    _rekenings.isEmpty
                        ? 'Belum ada rekening penerimaan Moota yang aktif. Hubungi admin.'
                        : 'Customer akan memilih bank tujuan sendiri di halaman bayar (${_rekenings.map((r) => r['bank']).join(', ')}). Kode unik 3 digit dibuat otomatis setelah bank dipilih.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: _rekenings.isEmpty ? AppColors.error : const Color(0xFF1E40AF),
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // PPN toggle
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        dense: true,
                        value: usePpn,
                        onChanged: isWajibPpn
                            ? null
                            : (v) => setSheetState(() => usePpn = v),
                        title: Text(
                          isWajibPpn ? 'PPN 11% (Wajib Cabang)' : 'Kenakan PPN 11%',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        subtitle: Text(
                          usePpn ? '+ ${_fmt(ppnVal)}' : 'Tanpa PPN',
                          style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      SwitchListTile(
                        dense: true,
                        value: usePph,
                        onChanged: (v) => setSheetState(() => usePph = v),
                        title: Text(
                          'Potongan PPh 2%',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        subtitle: Text(
                          usePph ? '- ${_fmt(pphVal)}' : 'Tidak ada PPh',
                          style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Tagihan',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF166534),
                        ),
                      ),
                      Text(
                        _fmt(totalBayar),
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF15803D),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (sheetError != null) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Color(0xFFDC2626),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sheetError!,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF991B1B),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: (isSubmitting || _rekenings.isEmpty)
                        ? null
                        : () async {
                            setSheetState(() {
                              isSubmitting = true;
                              sheetError = null;
                            });
                            try {
                              await _paymentService.createPaymentLink(
                                orderId: o.id,
                                metode: 'transfer',
                                usePpn: usePpn,
                                usePph: usePph,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Link pembayaran berhasil dibuat!'),
                                    backgroundColor: Color(0xFF059669),
                                  ),
                                );
                              }
                              await widget.onChanged();
                            } catch (e) {
                              setSheetState(() {
                                isSubmitting = false;
                                sheetError = e.toString().replaceAll('Exception: ', '');
                              });
                            }
                          },
                    icon: isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.link_rounded, size: 18),
                    label: Text(
                      isSubmitting ? 'Membuat Link...' : 'Buat Link Pembayaran',
                      style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: isSubmitting
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            widget.onOpenManualPayment();
                          },
                    child: Text(
                      'Metode lain (Cash, QRIS, Transfer Manual)',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final link = _link;
    final status = (link?['status'] ?? '').toString().toLowerCase();
    final metode = (link?['metode'] ?? '').toString().toLowerCase();
    final pembStatus = (widget.paymentLinkMeta['pembayaran_status'] ?? 'unpaid').toString().toLowerCase();
    final canUploadBukti = link != null &&
        metode == 'transfer' &&
        ['active', 'expired', 'paid'].contains(status);

    // Tidak ada link & sudah lunas / dibatalkan -> tidak perlu tampilkan kartu kosong
    if (link == null && (widget.isPaid || widget.isCancelled)) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: status == 'active'
              ? const Color(0xFF6EE7B7)
              : AppColors.border,
        ),
        boxShadow: [AppColors.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: Color(0xFF059669),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Link Pembayaran Otomatis',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    Text(
                      'Moota • Verifikasi mutasi otomatis',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isBusy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  tooltip: 'Refresh status link',
                  onPressed: widget.onChanged,
                  icon: const Icon(Icons.refresh_rounded, size: 18, color: AppColors.primary),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 12),

          // State 1: Belum ada link
          if (link == null) ...[
            Text(
              'Buat link pembayaran agar customer dapat memilih bank tujuan dan transfer dengan kode unik otomatis.',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isBusy ? null : showCreateMootaLinkSheet,
                icon: const Icon(Icons.link_rounded, size: 18),
                label: Text(
                  'Buat Link Pembayaran',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ]

          // State 2: Link Aktif
          else if (status == 'active') ...[
            _buildActiveLinkBody(link),
          ]

          // State 3: Expired / Cancelled -> bisa buat ulang / buat link baru
          else if ((status == 'expired' || status == 'cancelled') &&
              !widget.isPaid &&
              !widget.isCancelled) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    status == 'expired'
                        ? 'Link Pembayaran Kedaluwarsa'
                        : 'Link Pembayaran Dibatalkan',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF991B1B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kamu bisa membuat link pembayaran baru agar customer dapat melanjutkan transfer.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFFB91C1C),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isBusy
                    ? null
                    : (['pending', 'kurang_bayar'].contains(pembStatus)
                        ? _handleRecreateLink
                        : showCreateMootaLinkSheet),
                icon: const Icon(Icons.replay_rounded, size: 17),
                label: Text(
                  ['pending', 'kurang_bayar'].contains(pembStatus)
                      ? 'Buat Ulang Link'
                      : 'Buat Link Pembayaran Baru',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ]

          // State 4: Paid / Review / Pending Finance / Pending Cancel
          else ...[
            _buildStatusBanner(status, link),
          ],

          // Optional Upload Bukti Transfer (active / expired / paid)
          if (canUploadBukti) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Upload Bukti Transfer (Opsional)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        link['bukti_diunggah_at'] != null
                            ? 'Bukti sudah diunggah • Status lunas tetap mengikuti mutasi bank.'
                            : 'Untuk arsip & pengecekan jika salah transfer. Status lunas mengikuti mutasi bank.',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _isBusy ? null : _handleUploadBukti,
                  icon: const Icon(Icons.upload_file_rounded, size: 15),
                  label: Text(
                    link['bukti_diunggah_at'] != null ? 'Tambah' : 'Upload',
                    style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveLinkBody(Map<String, dynamic> link) {
    final url = _displayUrl(link);
    final rekening = link['rekening'] is Map ? Map<String, dynamic>.from(link['rekening']) : null;
    final kodeUnik = int.tryParse((link['kode_unik'] ?? 0).toString()) ?? 0;
    final nominalBayar = double.tryParse((link['nominal_bayar'] ?? link['nominal'] ?? 0).toString()) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'LINK AKTIF',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rekening != null
                          ? '${rekening['bank']} • ${rekening['nomor']}'
                          : 'Customer belum pilih bank',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF166534),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (nominalBayar > 0) ...[
                Text(
                  kodeUnik > 0
                      ? '${_fmt(nominalBayar)} (termasuk kode unik +$kodeUnik)'
                      : _fmt(nominalBayar),
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF14532D),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                url,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF0B5C8F),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Berlaku sampai ${_formatExpiresAt(link['expires_at']?.toString())}',
                style: GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isBusy || url.isEmpty ? null : () => _sendWaLink(url),
            icon: const Icon(Icons.chat_rounded, size: 17),
            label: Text(
              'Kirim WA ke Customer',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isBusy || url.isEmpty ? null : () => _copyLink(url),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: Text(
                  'Salin Link',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF059669),
                  side: const BorderSide(color: Color(0xFF059669)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isBusy ? null : _handleCancelLink,
                icon: const Icon(Icons.close_rounded, size: 15),
                label: Text(
                  'Batalkan Link',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBanner(String status, Map<String, dynamic> link) {
    String title;
    String subtitle;
    Color bg;
    Color border;
    Color text;

    if (status == 'paid') {
      title = 'Lunas Otomatis (Mutasi Bank)';
      final nominalBayar = double.tryParse((link['nominal_bayar'] ?? link['nominal'] ?? 0).toString()) ?? 0;
      subtitle = nominalBayar > 0
          ? 'Pembayaran sebesar ${_fmt(nominalBayar)} telah terverifikasi otomatis.'
          : 'Pembayaran telah terverifikasi otomatis melalui mutasi bank.';
      bg = const Color(0xFFECFDF5);
      border = const Color(0xFFA7F3D0);
      text = const Color(0xFF065F46);
    } else if (status == 'review') {
      title = 'Sedang Ditinjau Finance';
      subtitle = 'Link baru bisa dibuat setelah Finance memutuskan.';
      bg = const Color(0xFFFFFBEB);
      border = const Color(0xFFFDE68A);
      text = const Color(0xFF92400E);
    } else if (status == 'pending_finance') {
      title = 'Menunggu Verifikasi Finance';
      subtitle = 'Mutasi belum cocok otomatis dan sedang ditangani Finance.';
      bg = const Color(0xFFFFFBEB);
      border = const Color(0xFFFDE68A);
      text = const Color(0xFF92400E);
    } else if (status == 'pending_cancel') {
      title = 'Pembatalan Sedang Diproses';
      subtitle = 'Link baru bisa dibuat setelah pembatalan selesai.';
      bg = const Color(0xFFF8FAFC);
      border = AppColors.border;
      text = AppColors.textDark;
    } else {
      title = 'Status Link: ${status.toUpperCase()}';
      subtitle = 'Periksa status pembayaran pada halaman detail.';
      bg = const Color(0xFFF8FAFC);
      border = AppColors.border;
      text = AppColors.textDark;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.bold, color: text),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: GoogleFonts.inter(fontSize: 11.5, color: text.withValues(alpha: 0.9)),
          ),
        ],
      ),
    );
  }
}

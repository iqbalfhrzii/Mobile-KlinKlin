import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/api/api_client.dart';
import 'dart:io';

class PaymentService {
  final Dio _dio;

  PaymentService() : _dio = ApiClient.instance;

  Future<void> submitPayment({
    required String orderId,
    required String metodePembayaran,
    String? catatanPembayaran,
    required int diskonPersen,
    required int ppn,
    required bool usePph,
    required int totalTagihan,
    required int totalSetelahDiskon,
    required int totalAkhir,
    required dynamic buktiTransfer, // File or List<File>
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token');

      if (token == null) throw Exception('Sesi telah berakhir, silakan login kembali.');

      final List<File> files = [];
      if (buktiTransfer is List<File>) {
        files.addAll(buktiTransfer);
      } else if (buktiTransfer is File) {
        files.add(buktiTransfer);
      }

      final Map<String, dynamic> formMap = {
        'metode_pembayaran': metodePembayaran,
        'diskon_persen': diskonPersen,
        'ppn': ppn,
        'use_ppn': ppn > 0 ? 1 : 0,
        'use_pph': usePph ? 1 : 0,
        'total_tagihan': totalTagihan,
        'total_setelah_diskon': totalSetelahDiskon,
        'total_akhir': totalAkhir,
      };

      if (catatanPembayaran != null && catatanPembayaran.isNotEmpty) {
        formMap['catatan_pembayaran'] = catatanPembayaran;
      }

      if (files.isNotEmpty) {
        final f1 = files[0];
        formMap['bukti_transfer'] = await MultipartFile.fromFile(
          f1.path,
          filename: f1.path.split(r'/').last.split(r'\').last,
        );
      }

      if (files.length > 1) {
        final f2 = files[1];
        formMap['bukti_transfer_2'] = await MultipartFile.fromFile(
          f2.path,
          filename: f2.path.split(r'/').last.split(r'\').last,
        );
      }

      FormData formData = FormData.fromMap(formMap);
      await _dio.post(
        '/pesanan/$orderId/pembayaran',
        data: formData,
        options: Options(
          receiveTimeout: const Duration(seconds: 120),
          sendTimeout: const Duration(seconds: 120),
        ),
      );
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        String errMsg = e.message ?? 'Terjadi kesalahan koneksi';
        if (data is Map<String, dynamic>) {
          errMsg = data['message'] ?? data.toString();
        } else if (data != null) {
          errMsg = data.toString();
        }
        throw Exception(errMsg);
      }
      throw Exception('Gagal mengirim data pembayaran: $e');
    }
  }

  /// Ambil status payment link (Moota / Winpay) untuk pesanan ini.
  Future<Map<String, dynamic>> getPaymentLink(String orderId) async {
    try {
      final response = await _dio.get('/pesanan/$orderId/payment-link');
      final body = response.data;
      if (body is Map<String, dynamic> && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal mengambil status link pembayaran'));
    }
  }

  /// Buat payment link baru (Moota: metode = 'transfer', customer pilih bank di halaman bayar).
  Future<Map<String, dynamic>> createPaymentLink({
    required String orderId,
    String metode = 'transfer',
    bool? usePpn,
    bool usePph = false,
    int? rekeningId,
    String? channel,
  }) async {
    try {
      final payload = <String, dynamic>{
        'metode': metode,
        'use_pph': usePph,
      };
      if (usePpn != null) payload['use_ppn'] = usePpn;
      if (rekeningId != null) payload['rekening_id'] = rekeningId;
      if (channel != null && channel.isNotEmpty) payload['channel'] = channel;

      final response = await _dio.post(
        '/pesanan/$orderId/payment-link',
        data: payload,
      );
      final body = response.data;
      if (body is Map<String, dynamic> && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal membuat link pembayaran'));
    }
  }

  /// Upload bukti transfer (opsional) ke tagihan Moota (status lunas tetap dari mutasi bank).
  Future<Map<String, dynamic>> uploadPaymentLinkBukti({
    required String orderId,
    required List<File> files,
  }) async {
    try {
      final multipartFiles = <MultipartFile>[];
      for (final file in files) {
        multipartFiles.add(
          await MultipartFile.fromFile(
            file.path,
            filename: file.path.split(r'/').last.split(r'\').last,
          ),
        );
      }

      final formData = FormData.fromMap({
        'bukti[]': multipartFiles,
      });

      final response = await _dio.post(
        '/pesanan/$orderId/payment-link/bukti',
        data: formData,
        options: Options(
          receiveTimeout: const Duration(seconds: 120),
          sendTimeout: const Duration(seconds: 120),
        ),
      );
      final body = response.data;
      if (body is Map<String, dynamic> && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal mengunggah bukti transfer'));
    }
  }

  /// Batalkan link pembayaran yang sedang aktif.
  Future<Map<String, dynamic>> cancelPaymentLink(String orderId) async {
    try {
      final response = await _dio.post('/pesanan/$orderId/payment-link/cancel');
      final body = response.data;
      if (body is Map<String, dynamic> && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal membatalkan link pembayaran'));
    }
  }

  /// Buat ulang link pembayaran yang sudah kedaluwarsa atau dibatalkan.
  Future<Map<String, dynamic>> recreatePaymentLink(String orderId) async {
    try {
      final response = await _dio.post('/pesanan/$orderId/payment-link/recreate');
      final body = response.data;
      if (body is Map<String, dynamic> && body['data'] is Map) {
        return Map<String, dynamic>.from(body['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal membuat ulang link pembayaran'));
    }
  }

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map) {
      if (data['errors'] is Map) {
        final errors = data['errors'] as Map;
        if (errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            return first.first.toString();
          }
          return first.toString();
        }
      }
      if (data['message'] != null && data['message'].toString().isNotEmpty) {
        return data['message'].toString();
      }
    }
    return e.message ?? fallback;
  }
}

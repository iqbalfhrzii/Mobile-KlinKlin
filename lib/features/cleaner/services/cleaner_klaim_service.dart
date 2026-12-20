import 'dart:io';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/api/api_client.dart';
import '../../../core/services/auth_service.dart';

/// Klaim cleaner dari aplikasi mobile: bukti review Google & karcis parkir
/// (diperiksa HRD lalu masuk slip gaji) serta video sebelum/sesudah pengerjaan.
///
/// Endpoint dan aturannya sama dengan halaman web cleaner, lihat
/// App\Http\Controllers\Api\CleanerKlaimController di API_KLINKLIN.
class CleanerKlaimService {
  final Dio _dio = ApiClient.instance;

  Future<String?> _getCleanerId() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('karyawan_id');
    if (id != null && id.isNotEmpty) return id;

    final idInt = prefs.getInt('karyawan_id');
    if (idInt != null) return idInt.toString();

    final userId = prefs.getString('user_id');
    if (userId != null && userId.isNotEmpty) {
      final digits = RegExp(r'\d+').allMatches(userId).map((m) => m.group(0)).join();
      if (digits.isNotEmpty) {
        final parsed = int.tryParse(digits)?.toString();
        if (parsed != null && parsed != '0') {
          await prefs.setString('karyawan_id', parsed);
          return parsed;
        }
      }
    }

    try {
      final me = await AuthService.getMe().timeout(const Duration(seconds: 5));
      final data = me['data'] ?? me;
      if (data is Map && data['id'] != null) {
        final kId = data['id'].toString();
        await prefs.setString('karyawan_id', kId);
        return kId;
      }
    } catch (_) {}

    return null;
  }

  /// Riwayat klaim milik cleaner yang sedang login beserta tarif review aktif (bila tersedia).
  Future<Map<String, dynamic>> fetchKlaimWithMeta({String? jenis, String? status}) async {
    final cleanerId = await _getCleanerId();
    if (cleanerId == null) throw Exception('Cleaner ID tidak ditemukan');

    try {
      final response = await _dio.get(
        '/cleaner/klaim',
        queryParameters: {
          'cleaner_id': cleanerId,
          'per_page': 50,
          if (jenis != null && jenis.isNotEmpty) 'jenis': jenis,
          if (status != null && status.isNotEmpty) 'status': status,
        },
        options: Options(
          sendTimeout: const Duration(seconds: 35),
          receiveTimeout: const Duration(seconds: 35),
        ),
      );

      final resBody = response.data;
      if (resBody is Map && resBody['status'] == true) {
        final data = resBody['data'];
        List<dynamic> list = <dynamic>[];
        if (data is Map && data['data'] is List) {
          list = data['data'] as List<dynamic>;
        } else if (data is List) {
          list = data;
        }
        final rawTarif = double.tryParse((resBody['tarif_review'] ?? 0).toString())?.toInt() ?? 0;
        return {
          'data': list,
          'tarif_review': rawTarif > 0 ? rawTarif : 5000,
        };
      }
      throw Exception((resBody is Map ? resBody['message'] : null) ?? 'Gagal mengambil data klaim');
    } on DioException catch (e) {
      throw Exception(_pesanError(e, 'Gagal mengambil data klaim'));
    }
  }

  /// Riwayat klaim milik cleaner yang sedang login.
  Future<List<dynamic>> fetchKlaim({String? jenis, String? status}) async {
    final res = await fetchKlaimWithMeta(jenis: jenis, status: status);
    return (res['data'] as List<dynamic>? ?? <dynamic>[]);
  }

  /// Kirim bukti review Google atau karcis parkir untuk satu job.
  ///
  /// [nominal] wajib untuk jenis `parkir` (Rp1 - Rp1.000.000) dan diabaikan untuk
  /// `review`, karena nominal review mengikuti tarif yang diatur HRD.
  Future<void> kirimKlaim(
    int pesananCleanerId, {
    required String jenis,
    required File foto,
    int? nominal,
    String? catatan,
    void Function(int dikirim, int total)? onProgress,
  }) async {
    final cleanerId = await _getCleanerId();
    if (cleanerId == null) throw Exception('Cleaner ID tidak ditemukan');

    try {
      final formData = FormData.fromMap({
        'cleaner_id': cleanerId,
        'jenis': jenis,
        if (nominal != null) 'nominal': nominal,
        if (catatan != null && catatan.trim().isNotEmpty) 'catatan': catatan.trim(),
        'foto': await MultipartFile.fromFile(
          foto.path,
          filename: foto.path.split(RegExp(r'[/\\]')).last,
        ),
      });

      final response = await _dio.post(
        '/cleaner/jobs/$pesananCleanerId/klaim',
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      if (response.data['status'] != true) {
        throw Exception(response.data['message'] ?? 'Gagal mengirim klaim');
      }
    } on DioException catch (e) {
      throw Exception(_pesanError(e, 'Gagal mengirim klaim'));
    }
  }

  /// Perbaiki klaim yang belum diproses HRD: ganti foto, nominal, atau catatan.
  /// Boleh memilih sebagian saja — yang tidak dikirim akan dibiarkan apa adanya.
  Future<void> perbaruiKlaim(
    int klaimId, {
    File? foto,
    int? nominal,
    String? catatan,
    void Function(int dikirim, int total)? onProgress,
  }) async {
    final cleanerId = await _getCleanerId();
    if (cleanerId == null) throw Exception('Cleaner ID tidak ditemukan');

    try {
      final formData = FormData.fromMap({
        // Laravel memakai method spoofing karena body multipart tidak bisa PUT.
        '_method': 'PUT',
        'cleaner_id': cleanerId,
        if (nominal != null) 'nominal': nominal,
        if (catatan != null) 'catatan': catatan,
        if (foto != null)
          'foto': await MultipartFile.fromFile(
            foto.path,
            filename: foto.path.split(RegExp(r'[/\\]')).last,
          ),
      });

      final response = await _dio.post(
        '/cleaner/klaim/$klaimId',
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );

      if (response.data['status'] != true) {
        throw Exception(response.data['message'] ?? 'Gagal memperbarui klaim');
      }
    } on DioException catch (e) {
      throw Exception(_pesanError(e, 'Gagal memperbarui klaim'));
    }
  }

  /// Batalkan klaim yang belum diproses HRD.
  Future<void> batalkanKlaim(int klaimId) async {
    try {
      final response = await _dio.delete('/cleaner/klaim/$klaimId');

      if (response.data['status'] != true) {
        throw Exception(response.data['message'] ?? 'Gagal membatalkan klaim');
      }
    } on DioException catch (e) {
      throw Exception(_pesanError(e, 'Gagal membatalkan klaim'));
    }
  }

  /// Unggah video sebelum (`start`) atau sesudah (`finish`) pengerjaan.
  /// Mengunggah ulang akan menggantikan video lama, bukan menambah.
  Future<void> uploadVideo(
    int pesananCleanerId, {
    required String tipe,
    required File video,
    void Function(int dikirim, int total)? onProgress,
  }) async {
    final cleanerId = await _getCleanerId();
    if (cleanerId == null) throw Exception('Cleaner ID tidak ditemukan');

    try {
      final formData = FormData.fromMap({
        'cleaner_id': cleanerId,
        'tipe': tipe,
        'video': await MultipartFile.fromFile(
          video.path,
          filename: video.path.split(RegExp(r'[/\\]')).last,
        ),
      });

      final response = await _dio.post(
        '/cleaner/jobs/$pesananCleanerId/video',
        data: formData,
        onSendProgress: onProgress,
        options: Options(
          sendTimeout: const Duration(minutes: 10),
          receiveTimeout: const Duration(minutes: 10),
        ),
      );

      if (response.data['status'] != true) {
        throw Exception(response.data['message'] ?? 'Gagal mengunggah video');
      }
    } on DioException catch (e) {
      throw Exception(_pesanError(e, 'Gagal mengunggah video'));
    }
  }

  /// Hapus video before/after milik job ini.
  Future<void> hapusVideo(int pesananCleanerId, {required String tipe}) async {
    try {
      final response = await _dio.delete(
        '/cleaner/jobs/$pesananCleanerId/video',
        data: {'tipe': tipe},
      ).timeout(const Duration(seconds: 30));

      if (response.data['status'] != true) {
        throw Exception(response.data['message'] ?? 'Gagal menghapus video');
      }
    } on DioException catch (e) {
      throw Exception(_pesanError(e, 'Gagal menghapus video'));
    }
  }

  String _pesanError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map) {
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final pertama = errors.values.first;
        if (pertama is List && pertama.isNotEmpty) return pertama.first.toString();
        return pertama.toString();
      }
      if (data['message'] != null) return data['message'].toString();
    }
    if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout) {
      return 'Koneksi lambat, proses dihentikan. Coba lagi dengan jaringan yang lebih stabil.';
    }
    return fallback;
  }
}

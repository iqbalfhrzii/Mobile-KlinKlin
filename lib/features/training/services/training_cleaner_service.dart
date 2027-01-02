import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class TrainingCleanerService {
  final Dio _dio = ApiClient.instance;

  // ===================== CLEANER (TRAINER BUDDY) =====================

  Future<Map<String, dynamic>> getCleanerAssignments() async {
    try {
      final res = await _dio.get('/cleaner/training/assignments');
      final data = res.data;
      if (data is Map && data['data'] is Map) {
        return Map<String, dynamic>.from(data['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal memuat data penugasan training'));
    }
  }

  Future<List<Map<String, dynamic>>> getCleanerLaporans({
    int? assignmentId,
    String? statusVerifikasi,
  }) async {
    try {
      final params = <String, dynamic>{'per_page': 50};
      if (assignmentId != null) params['assignment_id'] = assignmentId;
      if (statusVerifikasi != null && statusVerifikasi.isNotEmpty) {
        params['status_verifikasi'] = statusVerifikasi;
      }
      final res = await _dio.get('/cleaner/training/laporans', queryParameters: params);
      final raw = res.data?['data'];
      final list = (raw is Map && raw['data'] is List)
          ? raw['data'] as List
          : (raw is List ? raw : const []);
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal memuat riwayat laporan training'));
    }
  }

  Future<void> submitCleanerLaporan({
    required int assignmentId,
    required String tanggalTraining,
    required List<String> materiDipelajari,
    required String materiDikuasai,
    required String materiKurang,
    String? catatanTrainer,
    required String statusTraining,
  }) async {
    try {
      await _dio.post('/cleaner/training/laporans', data: {
        'training_assignment_id': assignmentId,
        'tanggal_training': tanggalTraining,
        'materi_dipelajari': materiDipelajari,
        'materi_dikuasai': materiDikuasai,
        'materi_kurang': materiKurang,
        'catatan_trainer': catatanTrainer,
        'status_training': statusTraining,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal mengirim laporan training'));
    }
  }

  Future<void> deleteCleanerLaporan(int laporanId) async {
    try {
      await _dio.delete('/cleaner/training/laporans/$laporanId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal membatalkan laporan training'));
    }
  }

  // ===================== HRD =====================

  Future<Map<String, dynamic>> getHrdOverview({
    int? cabangId,
    String? tanggalMulai,
    String? tanggalSelesai,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (cabangId != null) params['cabang_id'] = cabangId;
      if (tanggalMulai != null && tanggalMulai.isNotEmpty) {
        params['tanggal_mulai'] = tanggalMulai;
      }
      if (tanggalSelesai != null && tanggalSelesai.isNotEmpty) {
        params['tanggal_selesai'] = tanggalSelesai;
      }
      final res = await _dio.get('/hrd/training/overview', queryParameters: params);
      final data = res.data;
      if (data is Map && data['data'] is Map) {
        return Map<String, dynamic>.from(data['data']);
      }
      return {};
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal memuat ringkasan training cleaner'));
    }
  }

  Future<List<Map<String, dynamic>>> getHrdLaporans({
    int? cabangId,
    String? statusVerifikasi,
    String? statusTraining,
    String? tanggalMulai,
    String? tanggalSelesai,
    String? search,
  }) async {
    try {
      final params = <String, dynamic>{'per_page': 60};
      if (cabangId != null) params['cabang_id'] = cabangId;
      if (statusVerifikasi != null && statusVerifikasi.isNotEmpty && statusVerifikasi != 'semua') {
        params['status_verifikasi'] = statusVerifikasi;
      }
      if (statusTraining != null && statusTraining.isNotEmpty) {
        params['status_training'] = statusTraining;
      }
      if (tanggalMulai != null && tanggalMulai.isNotEmpty) {
        params['tanggal_mulai'] = tanggalMulai;
      }
      if (tanggalSelesai != null && tanggalSelesai.isNotEmpty) {
        params['tanggal_selesai'] = tanggalSelesai;
      }
      if (search != null && search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      final res = await _dio.get('/hrd/training/laporans', queryParameters: params);
      final raw = res.data?['data'];
      final list = (raw is Map && raw['data'] is List)
          ? raw['data'] as List
          : (raw is List ? raw : const []);
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal memuat daftar laporan training'));
    }
  }

  Future<void> createAssignment({
    required int trainerId,
    required int traineeId,
    required String tanggalMulai,
    String? catatanHrd,
  }) async {
    try {
      await _dio.post('/hrd/training/assignments', data: {
        'trainer_id': trainerId,
        'trainee_id': traineeId,
        'tanggal_mulai': tanggalMulai,
        'catatan_hrd': catatanHrd,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal menunjuk Trainer Buddy'));
    }
  }

  Future<void> updateAssignmentStatus(int assignmentId, String status) async {
    try {
      await _dio.patch(
        '/hrd/training/assignments/$assignmentId/status',
        data: {'status': status},
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal memperbarui status penugasan'));
    }
  }

  Future<void> verifikasiLaporan(
    int laporanId, {
    int? insentifNominal,
    String? catatanHrd,
  }) async {
    try {
      await _dio.post('/hrd/training/laporans/$laporanId/verifikasi', data: {
        if (insentifNominal != null) 'insentif_nominal': insentifNominal,
        if (catatanHrd != null && catatanHrd.trim().isNotEmpty) 'catatan_hrd': catatanHrd.trim(),
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal memverifikasi laporan'));
    }
  }

  Future<void> tolakLaporan(int laporanId, String alasan) async {
    try {
      await _dio.post('/hrd/training/laporans/$laporanId/tolak', data: {
        'catatan_hrd': alasan,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Gagal menolak laporan'));
    }
  }

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map) {
      if (data['errors'] is Map) {
        final errs = data['errors'] as Map;
        if (errs.isNotEmpty) {
          final first = errs.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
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

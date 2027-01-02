import 'package:dio/dio.dart' as dio;
import '../../../core/api/api_client.dart';

class StokOpnameService {
  static final _dio = ApiClient.instance;

  static String _extractDioError(dynamic e) {
    if (e is dio.DioException) {
      if (e.response?.data != null) {
        final resData = e.response!.data;
        if (resData is Map) {
          if (resData['message'] != null && resData['message'].toString().isNotEmpty) {
            return resData['message'].toString();
          }
          if (resData['errors'] != null && resData['errors'] is Map) {
            final errorsMap = resData['errors'] as Map;
            if (errorsMap.isNotEmpty) {
              final firstVal = errorsMap.values.first;
              if (firstVal is List && firstVal.isNotEmpty) {
                return firstVal.first.toString();
              }
              return firstVal.toString();
            }
          }
        }
      }
      if (e.type == dio.DioExceptionType.connectionError ||
          e.type == dio.DioExceptionType.connectionTimeout ||
          e.type == dio.DioExceptionType.receiveTimeout) {
        return 'Koneksi ke server terputus. Pastikan internet stabil lalu coba lagi.';
      }
    }
    return e.toString().replaceFirst('Exception: ', '');
  }

  static Future<List<dynamic>> getSessions({int? cabangId, String? periodeBulan}) async {
    try {
      String url = '/stok-opname';
      final List<String> params = [];
      if (cabangId != null) params.add('cabang_id=$cabangId');
      if (periodeBulan != null && periodeBulan.isNotEmpty) params.add('periode_bulan=$periodeBulan');
      if (params.isNotEmpty) {
        url += '?${params.join('&')}';
      }
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data['success'] == true) {
          return data['data'] ?? [];
        } else if (data['data'] is List) {
          return data['data'];
        }
      }
      return [];
    } catch (e) {
      throw Exception(_extractDioError(e));
    }
  }

  static Future<Map<String, dynamic>?> getJadwal({String? periodeBulan}) async {
    try {
      String url = '/stok-opname/jadwal';
      if (periodeBulan != null && periodeBulan.isNotEmpty) {
        url += '?periode_bulan=$periodeBulan';
      }
      final response = await _dio.get(url);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data['success'] == true && data['data'] != null) {
          return data['data'] as Map<String, dynamic>;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> startSession(Map<String, dynamic> requestData) async {
    try {
      final response = await _dio.post('/stok-opname/start', data: requestData);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final resData = response.data;
        if (resData['success'] == true) {
          return resData['data'];
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getSessionDetails(int id) async {
    try {
      final response = await _dio.get('/stok-opname/$id');
      if (response.statusCode == 200) {
        final resData = response.data;
        if (resData['success'] == true) {
          return resData['data'];
        }
      }
      return null;
    } catch (e) {
      throw Exception('getSessionDetails error: $e');
    }
  }

  static Future<Map<String, dynamic>?> finishSession(int id) async {
    try {
      final response = await _dio.post('/stok-opname/$id/finish');
      if (response.statusCode == 200) {
        final resData = response.data;
        if (resData['success'] == true) {
          return resData['data'];
        }
        throw Exception(resData['message'] ?? 'Gagal menyelesaikan sesi stok opname');
      }
      throw Exception('Gagal menyelesaikan sesi stok opname (${response.statusCode})');
    } catch (e) {
      throw Exception(_extractDioError(e));
    }
  }

  static Future<Map<String, dynamic>?> scanQr(String kodeQr) async {
    try {
      final response = await _dio.post('/stok-opname/scan', data: {'kode_qr': kodeQr});
      if (response.statusCode == 200) {
        final resData = response.data;
        if (resData['success'] == true) {
          return resData['data'];
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> submitItem(dynamic data) async {
    try {
      final response = await _dio.post('/stok-opname/item', data: data);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': response.data['success'] == true, 'message': response.data['message'] ?? 'Berhasil'};
      }
      return {'success': false, 'message': response.data['message'] ?? 'Gagal menyimpan item'};
    } catch (e) {
      return {'success': false, 'message': _extractDioError(e)};
    }
  }

  static Future<Map<String, dynamic>> submitBhpOpname(dynamic data) async {
    try {
      final response = await _dio.post('/stok-opname/consumable', data: data);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return {'success': response.data['success'] == true, 'message': response.data['message'] ?? 'Berhasil'};
      }
      return {'success': false, 'message': response.data['message'] ?? 'Gagal menyimpan opname BHP'};
    } catch (e) {
      return {'success': false, 'message': _extractDioError(e)};
    }
  }

  static Future<List<dynamic>> getBhps({int? bulan, int? tahun, int? cabangId}) async {
    try {
      final Map<String, dynamic> params = {};
      if (bulan != null) params['bulan'] = bulan;
      if (tahun != null) params['tahun'] = tahun;
      if (cabangId != null) params['cabang_id'] = cabangId;

      final response = await _dio.get('/pembelian-bhp', queryParameters: params);
      if (response.data != null && response.data['data'] != null) {
        if (response.data['data'] is Map<String, dynamic> && response.data['data']['data'] is List) {
          return response.data['data']['data'] as List;
        } else if (response.data['data'] is List) {
          return response.data['data'] as List;
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> deleteDetail(int id) async {
    try {
      final response = await _dio.delete('/stok-opname/detail/$id');
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}

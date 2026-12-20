import '../api/api_client.dart';

class AppConstants {
  AppConstants._();

  // Base URL mengikuti ApiClient.baseUrl supaya seluruh aplikasi menunjuk server
  // yang sama. Sebelumnya nilai ini ditulis terpisah dan sempat tidak sinkron:
  // ApiClient menunjuk staging, sedangkan DioClient (dipakai layanan absensi)
  // masih menunjuk produksi. Akibatnya token staging ditolak 401 di produksi
  // dan pengguna terlempar ke layar login.
  static const String baseUrl = ApiClient.baseUrl;

  // Timeout dalam milidetik
  static const int connectTimeout = 15000;
  static const int receiveTimeout = 15000;

  // Shared Preferences keys
  static const String tokenKey = 'auth_token';
}

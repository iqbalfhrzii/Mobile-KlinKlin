import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/app.dart';
import '../../features/auth/screens/login_screen.dart';

class ApiClient {
  static const String baseUrl = 'https://erp.klinklin.online/api';

  static final Dio _dio =
      Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 35),
            receiveTimeout: const Duration(seconds: 35),
            followRedirects: true,
            maxRedirects: 5,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              final prefs = await SharedPreferences.getInstance();
              final token = prefs.getString('auth_token');
              if (token != null) {
                options.headers['Authorization'] = 'Bearer $token';
              }
              return handler.next(options);
            },
            onError: (error, handler) async {
              // Otomatis retry hingga 2x bila koneksi terputus sementara (mis. stale keep-alive
              // setelah kamera/scanner aktif: "Connection reset by peer", errno 104).
              final retryCount =
                  (error.requestOptions.extra['retry_count'] as int?) ?? 0;
              final errText = '${error.message ?? ''} ${error.error ?? ''}'
                  .toLowerCase();
              final isTransientReset =
                  error.type == DioExceptionType.connectionError ||
                  error.error is SocketException ||
                  errText.contains('connection reset by peer') ||
                  errText.contains('connection closed before full header') ||
                  errText.contains('broken pipe');
              final isMultipart = error.requestOptions.data is FormData;

              if (isTransientReset && !isMultipart && retryCount < 2) {
                await Future.delayed(
                  Duration(milliseconds: 350 * (retryCount + 1)),
                );
                try {
                  final opts = error.requestOptions;
                  opts.extra['retry_count'] = retryCount + 1;
                  opts.headers['Connection'] = 'close';
                  final response = await _dio.fetch(opts);
                  return handler.resolve(response);
                } catch (_) {
                  // Biarkan lanjut ke error handler normal jika retry gagal
                }
              }

              if (error.response?.statusCode == 401) {
                try {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.remove('auth_token');
                  await prefs.remove('user_name');
                  await prefs.remove('user_role');

                  globalNavigatorKey.currentState?.pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                } catch (_) {}
              }
              return handler.next(error);
            },
          ),
        );

  static Dio get instance => _dio;
}

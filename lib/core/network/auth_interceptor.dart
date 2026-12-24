import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../services/supabase_service.dart';
import '../constants/app_colors.dart';

/// Interceptor that dynamically injects the active Supabase JWT Bearer token
/// into outgoing HTTP requests if the user is signed in.
class AuthInterceptor extends Interceptor {
  static const String _retriedKey = '_auth_retried';
  static bool _handlingSessionExpiry = false;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      final token = SupabaseService.client.auth.currentSession?.accessToken;
      if (token != null && token.isNotEmpty && !options.headers.containsKey('Authorization')) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {
      // In offline environments, unit tests, or prior to Supabase init, pass through safely.
    }
    super.onRequest(options, handler);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final isUnauthorized = err.response?.statusCode == 401;
    final isSignOutCall = err.requestOptions.path.contains('/auth/signout');

    if (isUnauthorized && !isSignOutCall && SupabaseService.instance.isInitialized) {
      if (err.requestOptions.extra[_retriedKey] != true) {
        try {
          final refreshed = await SupabaseService.client.auth.refreshSession();
          final newToken = refreshed.session?.accessToken;
          if (newToken != null && newToken.isNotEmpty) {
            final opts = err.requestOptions;
            opts.extra[_retriedKey] = true;
            opts.headers['Authorization'] = 'Bearer $newToken';
            final dio = Dio(BaseOptions(
              baseUrl: opts.baseUrl,
              connectTimeout: opts.connectTimeout,
              receiveTimeout: opts.receiveTimeout,
              sendTimeout: opts.sendTimeout,
            ));
            try {
              final res = await dio.fetch(opts);
              return handler.resolve(res);
            } on DioException catch (retryErr) {
              if (retryErr.response?.statusCode == 401) {
                await _handleSessionExpired();
              }
              return super.onError(retryErr, handler);
            }
          }
        } catch (_) {}
      }

      // Refresh failed or retried request still returned 401
      await _handleSessionExpired();
    }

    super.onError(err, handler);
  }

  static Future<void> _handleSessionExpired() async {
    if (_handlingSessionExpiry) return;
    _handlingSessionExpiry = true;
    try {
      final hasSession = SupabaseService.instance.isInitialized &&
          SupabaseService.client.auth.currentSession != null;
      if (!hasSession) return;

      if (Get.isRegistered<AuthController>()) {
        await Get.find<AuthController>().signOut();
      } else {
        await SupabaseService.client.auth.signOut();
      }

      if (Get.context != null && !(Get.isDialogOpen ?? false)) {
        Get.dialog(
          AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              'Session Expired'.tr,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Text(
              'Your login session has expired for security. Please sign in again to continue.'.tr,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(),
                child: Text(
                  'OK'.tr,
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          barrierDismissible: false,
        );
      }
    } catch (_) {
    } finally {
      _handlingSessionExpiry = false;
    }
  }
}


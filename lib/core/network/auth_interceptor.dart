import 'package:dio/dio.dart';
import '../services/supabase_service.dart';

/// Interceptor that dynamically injects the active Supabase JWT Bearer token
/// into outgoing HTTP requests if the user is signed in.
class AuthInterceptor extends Interceptor {
  static const String _retriedKey = '_auth_retried';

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
    if (err.response?.statusCode == 401 &&
        err.requestOptions.extra[_retriedKey] != true &&
        SupabaseService.instance.isInitialized) {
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
          final res = await dio.fetch(opts);
          return handler.resolve(res);
        }
      } catch (_) {}
    }
    super.onError(err, handler);
  }
}


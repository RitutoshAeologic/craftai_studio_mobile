import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

typedef OnPaymentSuccessCallback = void Function(PaymentSuccessResponse response);
typedef OnPaymentErrorCallback = void Function(PaymentFailureResponse response);
typedef OnExternalWalletCallback = void Function(ExternalWalletResponse response);

/// Handles native Razorpay Checkout SDK lifecycle for Android & iOS.
class PaymentService {
  Razorpay? _razorpay;
  bool _isInitialized = false;

  OnPaymentSuccessCallback? _onSuccess;
  OnPaymentErrorCallback? _onError;
  OnExternalWalletCallback? _onExternalWallet;

  PaymentService() {
    _initializeRazorpay();
  }

  void _initializeRazorpay() {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return;
    }
    try {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
      _isInitialized = true;
    } catch (e) {
      debugPrint('[PAYMENT_SERVICE] Razorpay init failed: $e');
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    _onSuccess?.call(response);
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _onError?.call(response);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    _onExternalWallet?.call(response);
  }

  void openCheckout({
    required String keyId,
    required String orderId,
    required int amountPaise,
    required String packageName,
    required int totalCredits,
    required String userEmail,
    String? userPhone,
    required OnPaymentSuccessCallback onSuccess,
    required OnPaymentErrorCallback onError,
    required OnExternalWalletCallback onExternalWallet,
  }) {
    if (!_isInitialized || _razorpay == null) {
      onError(PaymentFailureResponse(0, 'Razorpay SDK is unavailable on this device.', null));
      return;
    }

    _onSuccess = onSuccess;
    _onError = onError;
    _onExternalWallet = onExternalWallet;

    final options = <String, dynamic>{
      'key': keyId,
      'order_id': orderId,
      'amount': amountPaise,
      'currency': 'INR',
      'name': 'CraftAI Studio',
      'description': '$packageName ($totalCredits Credits)',
      'retry': {'enabled': true, 'max_count': 3},
      'prefill': {
        'email': userEmail.isNotEmpty ? userEmail : 'creator@craftai.studio',
        if (userPhone != null && userPhone.isNotEmpty) 'contact': userPhone,
      },
      'theme': {
        'color': '#E87DB3',
      },
    };

    try {
      _razorpay!.open(options);
    } catch (e) {
      onError(PaymentFailureResponse(0, 'Could not open Razorpay checkout: $e', null));
    }
  }

  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
    _isInitialized = false;
  }
}

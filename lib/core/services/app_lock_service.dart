import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class AppLockService {
  AppLockService._();

  static final AppLockService instance = AppLockService._();
  final LocalAuthentication _auth = LocalAuthentication();

  Future<bool> authenticate() async {
    try {
      final bool isSupported = await _auth.isDeviceSupported();
      final bool canCheck = await _auth.canCheckBiometrics;
      if (!isSupported && !canCheck) {
        return false;
      }

      final List<BiometricType> available = await _auth
          .getAvailableBiometrics();
      if (!isSupported && available.isEmpty) {
        return false;
      }

      return await _auth.authenticate(
        localizedReason: 'تحقق من هويتك لفتح التطبيق',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
          sensitiveTransaction: false,
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}

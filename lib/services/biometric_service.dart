import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';

/// Thin wrapper around local_auth so the rest of the app never has to care
/// about platform differences. On the web (the PWA) there is no biometric
/// support, so everything simply reports "not available".
class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();

  /// True when this device can do biometrics AND the user has enrolled at
  /// least one fingerprint (or face).
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      if (!await _auth.canCheckBiometrics) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Shows the system fingerprint prompt. Returns false if the user cancels,
  /// fails, or anything goes wrong.
  Future<bool> authenticate(String reason) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }
}

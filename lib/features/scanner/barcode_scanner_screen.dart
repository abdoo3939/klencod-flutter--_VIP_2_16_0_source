import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/app_theme.dart';

/// شاشة مسح باركود بالكاميرا. ترجع أول قيمة مقروءة عبر
/// `Navigator.pop<String>`، أو null عند الإلغاء/الرفض.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

enum _PermissionState { requesting, granted, denied }

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  MobileScannerController? _controller;
  _PermissionState _permission = _PermissionState.requesting;
  bool _handled = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestPermission());
  }

  Future<void> _requestPermission() async {
    PermissionStatus status;
    try {
      status = await Permission.camera.request();
    } catch (_) {
      status = PermissionStatus.denied;
    }
    if (!mounted) return;
    if (status.isGranted || status.isLimited) {
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
      );
      setState(() => _permission = _PermissionState.granted);
    } else {
      setState(() => _permission = _PermissionState.denied);
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final Barcode barcode in capture.barcodes) {
      final String? value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) {
        _handled = true;
        unawaited(_controller?.stop());
        Navigator.of(context).pop<String>(value);
        return;
      }
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller?.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {
      // بعض الأجهزة لا تدعم الفلاش؛ نتجاهل بهدوء.
    }
  }

  @override
  void dispose() {
    final MobileScannerController? controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: AppTheme.emeraldDeep,
        foregroundColor: Colors.white,
        title: const Text(
          'مسح الباركود',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: <Widget>[
          if (_permission == _PermissionState.granted)
            IconButton(
              tooltip: _torchOn ? 'إطفاء الفلاش' : 'تشغيل الفلاش',
              icon: Icon(
                _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              ),
              onPressed: _toggleTorch,
            ),
        ],
      ),
      body: switch (_permission) {
        _PermissionState.requesting => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CircularProgressIndicator(color: AppTheme.gold),
              SizedBox(height: 10),
              Text(
                'جارٍ طلب إذن الكاميرا…',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ],
          ),
        ),
        _PermissionState.denied => _DeniedView(
          onCancel: () => Navigator.of(context).pop<String>(),
        ),
        _PermissionState.granted => Stack(
          fit: StackFit.expand,
          children: <Widget>[
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (BuildContext context, MobileScannerException e) {
                return _CameraErrorView(
                  onCancel: () => Navigator.of(context).pop<String>(),
                );
              },
            ),
            const _ScanFrameOverlay(),
          ],
        ),
      },
    );
  }
}

class _ScanFrameOverlay extends StatelessWidget {
  const _ScanFrameOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        children: <Widget>[
          const Spacer(),
          Container(
            width: 270,
            height: 190,
            decoration: BoxDecoration(
              border: Border.all(color: AppTheme.gold, width: 3),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Center(
              child: Icon(
                Icons.qr_code_scanner_rounded,
                color: Colors.white54,
                size: 44,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'وجّه الكاميرا نحو الباركود',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _DeniedView extends StatelessWidget {
  const _DeniedView({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.no_photography_rounded,
              color: AppTheme.gold,
              size: 56,
            ),
            const SizedBox(height: 10),
            const Text(
              'لم يُمنح إذن الكاميرا',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'مسح الباركود يحتاج إذن الكاميرا. فعّله من إعدادات التطبيق ثم حاول مرة أخرى.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => openAppSettings(),
              icon: const Icon(Icons.settings_rounded, size: 18),
              label: const Text('فتح الإعدادات'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.gold,
                foregroundColor: AppTheme.emeraldDeep,
                minimumSize: const Size(200, 50),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onCancel,
              child: const Text(
                'إلغاء',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.videocam_off_rounded,
                color: AppTheme.gold,
                size: 52,
              ),
              const SizedBox(height: 10),
              const Text(
                'تعذّر تشغيل الكاميرا',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'تأكد أن الكاميرا غير مستخدمة في تطبيق آخر، ثم حاول مرة أخرى.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 22),
              OutlinedButton(
                onPressed: onCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppTheme.gold),
                  minimumSize: const Size(160, 48),
                ),
                child: const Text('إلغاء'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

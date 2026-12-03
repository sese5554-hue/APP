import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  static final _barcodePattern = RegExp(r'^\d{8,14}$');

  late final MobileScannerController _controller;
  bool _hasScanned = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const [
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned) return;

    final barcode = capture.barcodes
        .map((item) => item.rawValue)
        .whereType<String>()
        .map((value) => value.trim())
        .firstWhere(
          (value) => _barcodePattern.hasMatch(value),
          orElse: () => '',
        );
    if (barcode.isEmpty) return;

    _hasScanned = true;
    Navigator.of(context).pop(barcode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('바코드 스캔'),
        foregroundColor: Colors.white,
        backgroundColor: Colors.black,
      ),
      body: _ScannerPreview(
        controller: _controller,
        onDetect: _onDetect,
      ),
    );
  }
}

class _ScannerPreview extends StatelessWidget {
  const _ScannerPreview({required this.controller, required this.onDetect});

  final MobileScannerController controller;
  final void Function(BarcodeCapture capture) onDetect;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: controller,
          onDetect: onDetect,
          errorBuilder: (context, error) => _ScannerErrorMessage(
            permissionDenied:
                error.errorCode == MobileScannerErrorCode.permissionDenied,
          ),
        ),
        const _ScanTargetFrame(),
        const _ScannerPrompt(),
      ],
    );
  }
}

class _ScannerErrorMessage extends StatelessWidget {
  const _ScannerErrorMessage({required this.permissionDenied});

  final bool permissionDenied;

  @override
  Widget build(BuildContext context) {
    final message = permissionDenied
        ? '바코드를 스캔하려면 카메라 권한을 허용해 주세요.'
        : '카메라를 시작할 수 없어요. 직접 식재료명을 입력해 주세요.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
    );
  }
}

class _ScanTargetFrame extends StatelessWidget {
  const _ScanTargetFrame();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 300,
          height: 150,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

class _ScannerPrompt extends StatelessWidget {
  const _ScannerPrompt();

  @override
  Widget build(BuildContext context) {
    return const Positioned(
      left: 24,
      right: 24,
      bottom: 40,
      child: Text(
        '상품 바코드를 화면 안에 맞춰 주세요',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          shadows: [Shadow(blurRadius: 8, color: Colors.black)],
        ),
      ),
    );
  }
}

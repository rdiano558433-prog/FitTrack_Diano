import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../services/functions_service.dart';
import '../../widgets/common.dart';

/// Front-desk QR check-in. The scanned payload is verified server-side
/// (member exists, account active, membership not expired, no duplicate).
class ScanScreen extends StatefulWidget {
  final bool active;
  const ScanScreen({super.key, this.active = true});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _processing = false;

  @override
  void didUpdateWidget(covariant ScanScreen old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) widget.active ? _controller.start() : _controller.stop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handle(String raw) async {
    if (_processing) return;
    setState(() => _processing = true);
    await _controller.stop();
    try {
      final r = await Api.checkIn(raw);
      if (mounted) await showCheckInResult(context, r);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    } finally {
      if (mounted) {
        setState(() => _processing = false);
        if (widget.active) await _controller.start();
      }
    }
  }

  Future<void> _manual() async {
    final c = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Enter QR data'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'FITTRACK:<uid>:<member id>')),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Verify'))],
      ),
    );
    if (code != null && code.isNotEmpty) _handle(code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Check-in'),
        actions: [
          IconButton(icon: const Icon(Icons.flash_on), onPressed: () => _controller.toggleTorch()),
          IconButton(icon: const Icon(Icons.cameraswitch), onPressed: () => _controller.switchCamera()),
          IconButton(icon: const Icon(Icons.keyboard), tooltip: 'Manual entry', onPressed: _manual),
        ],
      ),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          onDetect: (cap) {
            final v = cap.barcodes.isNotEmpty ? cap.barcodes.first.rawValue : null;
            if (v != null) _handle(v);
          },
          errorBuilder: (_, e) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Camera unavailable: ${e.errorCode.name}', textAlign: TextAlign.center))),
        ),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(border: Border.all(color: AppColors.orange, width: 4), borderRadius: BorderRadius.circular(20)),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 32,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(24)),
              child: Text(_processing ? 'Verifying membership…' : 'Point the camera at the member QR code', style: const TextStyle(color: Colors.white)),
            ),
          ),
        ),
      ]),
    );
  }
}

Future<void> showCheckInResult(BuildContext context, Map<String, dynamic> r) {
  final result = r['result'] as String;
  final m = r['member'] as Map?;
  final (color, icon, title) = switch (result) {
    'granted' => (AppColors.success, Icons.check_circle, 'ACCESS GRANTED'),
    'duplicate' => (AppColors.warning, Icons.info, 'ALREADY CHECKED IN'),
    'expired' => (AppColors.danger, Icons.cancel, 'MEMBERSHIP EXPIRED'),
    'denied' => (AppColors.danger, Icons.block, 'ACCESS DENIED'),
    _ => (AppColors.danger, Icons.error, 'INVALID QR CODE'),
  };
  final end = m?['membershipEnd'] != null ? DateTime.tryParse(m!['membershipEnd'])?.toLocal() : null;
  return showDialog(
    context: context,
    builder: (d) => AlertDialog(
      icon: Icon(icon, color: color, size: 72),
      title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w900)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(r['message'] ?? '', textAlign: TextAlign.center),
        if (m != null) ...[
          const SizedBox(height: 16),
          Avatar(url: m['photoUrl'], name: m['fullName'] ?? '?', radius: 36),
          const SizedBox(height: 8),
          Text(m['fullName'] ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(m['memberId'] ?? '', style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 8),
          InfoRow('Plan', m['plan'] ?? '—'),
          InfoRow('Expires', fmtDate(end)),
          if (end != null) InfoRow('Days left', '${daysRemaining(end)}'),
        ],
      ]),
      actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('NEXT MEMBER'))],
    ),
  );
}

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/i18n.dart';
import '../core/product_codes.dart';

class ProductScanButton extends StatelessWidget {
  const ProductScanButton({super.key, required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('item_code'),
    icon: const Icon(Icons.qr_code_scanner_rounded),
    onPressed: () async {
      FocusScope.of(context).unfocus();
      final name = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const _ProductScanner()),
      );
      if (!context.mounted || name == null) return;
      final previous = controller.text.trimRight();
      controller.text = previous.isEmpty ? name : '$previous, $name';
    },
  );
}

class _ProductScanner extends StatefulWidget {
  const _ProductScanner();
  @override
  State<_ProductScanner> createState() => _ProductScannerState();
}

class _ProductScannerState extends State<_ProductScanner> {
  final _scanner = MobileScannerController();
  final _code = TextEditingController();
  final _name = TextEditingController();
  ProductCode? _product;
  String? _error;
  bool _busy = false, _remember = true, _typing = false;

  @override
  void dispose() {
    _scanner.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  void _detect(BarcodeCapture? capture) {
    if (!mounted || _busy || _product != null) return;
    final values = capture?.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .toSet();
    if (values == null || values.length != 1) {
      if (_error == null) setState(() => _error = tr('item_code_invalid'));
      return;
    }
    _read(values.single);
  }

  Future<void> _photo() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    BarcodeCapture? capture;
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image == null || !mounted) return;
      capture = await _scanner.analyzeImage(image.path);
    } catch (_) {
      if (mounted) _error = tr('ledger_led_scan_none');
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _detect(capture);
  }

  Future<void> _read(String raw) async {
    if (!mounted || _busy || _product != null) return;
    final product = ProductCode.parse(raw);
    if (product == null) {
      if (_error == null) setState(() => _error = tr('item_code_invalid'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final label = await product.lookup();
      if (!mounted) return;
      await _scanner.stop();
      if (!mounted) return;
      _name.text = label ?? '';
      _product = product;
    } catch (_) {
      if (mounted) _error = tr('ledger_purchases_save_err');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    if (_busy || _product == null) return;
    final name = _name.text.trim();
    if (!ProductCode.validName(name)) {
      setState(() => _error = tr('ledger_purchases_name_req'));
      return;
    }
    setState(() => _busy = true);
    try {
      if (_remember) await _product!.remember(name);
      if (mounted) Navigator.of(context).pop(name);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = tr('ledger_purchases_save_err');
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    return Scaffold(
      appBar: AppBar(title: Text(tr('grp_qr_scan_title'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (product == null) ...[
                  SizedBox(
                    height: 240,
                    child: MobileScanner(
                      controller: _scanner,
                      onDetect: (capture) {
                        if (!_typing) _detect(capture);
                      },
                      errorBuilder: (_, _) =>
                          Center(child: Text(tr('item_camera_error'))),
                    ),
                  ),
                  if (!kIsWeb &&
                      defaultTargetPlatform == TargetPlatform.android)
                    TextButton.icon(
                      onPressed: _busy ? null : _photo,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(tr('ledger_card_upload')),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    maxLength: 1024,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: tr('item_code'),
                      counterText: '',
                    ),
                    onChanged: (text) => _typing = text.isNotEmpty,
                    onSubmitted: _read,
                  ),
                ] else ...[
                  if (product.id != null) Text(product.id!),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _name,
                    autofocus: _name.text.isEmpty,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: tr('ledger_purchases_item'),
                    ),
                    onSubmitted: (_) => _add(),
                  ),
                  if (product.id != null)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(tr('item_remember')),
                      value: _remember,
                      onChanged: (v) => setState(() => _remember = v ?? false),
                    ),
                ],
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : product == null
                      ? () => _read(_code.text)
                      : _add,
                  child: Text(
                    tr(product == null ? 'setup_continue' : 'grp_add_btn'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

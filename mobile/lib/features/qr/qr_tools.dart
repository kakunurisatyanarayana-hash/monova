import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/qr_payloads.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../property/map_picker.dart';
import 'qr_common.dart';
import '../../core/i18n.dart';

/// Monova QR: wedding invitations, location codes, guest entry, any code, and scanning.
class QrHubScreen extends StatelessWidget {
  const QrHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    Widget tile(IconData icon, String title, String subtitle, String route) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: MonovaCard(
            padding: const EdgeInsets.all(14),
            onTap: () => context.push(route),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: c.accentStart.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: c.accentStart),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.muted),
              ],
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('ledger_svc_sec_qr'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MonovaCard(
            padding: const EdgeInsets.all(14),
            child: Text(
              tr('grp_qr_intro'),
              style: TextStyle(color: c.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          tile(Icons.celebration_outlined, tr('grp_qr_wedding_title'), tr('grp_qr_wedding_sub'), '/qr/invites'),
          tile(Icons.place_rounded, tr('grp_qr_location_title'), tr('grp_qr_location_sub'), '/qr/location'),
          tile(Icons.qr_code_2_rounded, tr('grp_qr_make_title'), tr('grp_qr_make_sub'), '/qr/make'),
          tile(Icons.qr_code_scanner_rounded, tr('grp_qr_scan_title'), tr('grp_qr_scan_sub'), '/qr/scan'),
        ],
      ),
    );
  }
}

/// A map code for a place: a map link (works in any map app) or a standard location code, with directions and parking.
class LocationQrScreen extends StatefulWidget {
  const LocationQrScreen({super.key});

  @override
  State<LocationQrScreen> createState() => _LocationQrScreenState();
}

class _LocationQrScreenState extends State<LocationQrScreen> {
  final _name = TextEditingController();
  final _directions = TextEditingController();
  final _parking = TextEditingController();
  final _cardKey = GlobalKey();
  LatLng? _point;
  bool _mapLink = true;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _directions.dispose();
    _parking.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final pick = await Navigator.of(context).push<MapPick>(MaterialPageRoute(builder: (_) => MapPickerScreen(initial: _point)));
    if (pick == null || !mounted) return;
    setState(() {
      _point = pick.point;
      _error = null;
    });
  }

  String? _payload() {
    final p = _point;
    if (p == null) return null;
    return _mapLink ? mapLinkPayload(p.latitude, p.longitude) : geoPayload(p.latitude, p.longitude, label: _name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final payload = _payload();
    final problem = payload == null ? null : payloadProblem(payload);
    final info = [
      if (_directions.text.trim().isNotEmpty) trf('grp_qr_directions_line', {'text': _directions.text.trim()}),
      if (_parking.text.trim().isNotEmpty) trf('grp_qr_parking_line', {'text': _parking.text.trim()}),
    ].join('\n');
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('grp_qr_location_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(label: MonovaFieldLabel(tr('grp_qr_place_name'))), onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pick,
            icon: const Icon(Icons.map_rounded, size: 18),
            label: Text(_point == null ? tr('grp_qr_pick_place') : tr('grp_qr_place_chosen')),
          ),
          if (_point != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                trf('qrs_lat_lng', {'lat': _point!.latitude.toStringAsFixed(5), 'lng': _point!.longitude.toStringAsFixed(5)}),
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          TextField(controller: _directions, minLines: 1, maxLines: 3, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: tr('grp_qr_directions_opt')), onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          TextField(controller: _parking, decoration: InputDecoration(labelText: tr('grp_qr_parking_opt')), onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(tr('grp_qr_map_link'))),
              ButtonSegment(value: false, label: Text(tr('grp_qr_map_code'))),
            ],
            selected: {_mapLink},
            onSelectionChanged: (s) => setState(() => _mapLink = s.first),
          ),
          const SizedBox(height: 6),
          Text(
            _mapLink
                ? tr('grp_qr_note_link')
                : tr('grp_qr_note_code'),
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          if (problem != null) ...[
            const SizedBox(height: 10),
            Text(problem, style: TextStyle(color: c.expense)),
          ],
          if (payload != null && problem == null) ...[
            const SizedBox(height: 16),
            QrCard(payload: payload, boundaryKey: _cardKey, title: _name.text.trim().isEmpty ? tr('grp_qr_location') : _name.text.trim(), subtitle: info, size: 220),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                final png = await captureQrPng(_cardKey);
                if (png != null) await shareQrPng(png, fileName: 'location.png', text: trf('grp_qr_location_share', {'name': _name.text.trim()}));
              },
              icon: const Icon(Icons.share_rounded),
              label: Text(tr('grp_qr_share_picture')),
            ),
          ],
          if (_error != null) Text(_error!, style: TextStyle(color: c.expense)),
        ],
      ),
    );
  }
}

/// Makes a code for any content: text, a web link, a contact card, Wi-Fi, business details, profile or listing or payment links.
class MakeQrScreen extends StatefulWidget {
  const MakeQrScreen({super.key});

  @override
  State<MakeQrScreen> createState() => _MakeQrScreenState();
}

class _MakeQrScreenState extends State<MakeQrScreen> {
  static const _kinds = <String>[
    'Text',
    'Web link',
    'Contact card',
    'Wi-Fi',
    'Business details',
    'Personal profile link',
    'Property or service listing link',
    'Payment link',
  ];

  String _kind = 'Text';
  final _a = TextEditingController();
  final _b = TextEditingController();
  final _c = TextEditingController();
  String _security = 'WPA';
  final _cardKey = GlobalKey();
  String? _error;
  void _clearError() {
    if (_error != null || _payload != null) {
      setState(() { _error = null; _payload=null; });
    }
  }
  String? _payload;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    _c.dispose();
    super.dispose();
  }

  String get _label => switch (_kind) {
        'Text' => tr('grp_qr_k_text'),
        'Web link' || 'Personal profile link' || 'Property or service listing link' || 'Payment link' => tr('grp_qr_l_web'),
        'Contact card' => tr('grp_name'),
        'Wi-Fi' => tr('grp_qr_l_ssid'),
        'Business details' => tr('grp_qr_l_business'),
        _ => '',
      };

  String _kindLabel(String k) => switch (k) {
        'Text' => tr('grp_qr_k_text'),
        'Web link' => tr('grp_qr_k_web'),
        'Contact card' => tr('grp_qr_k_contact'),
        'Business details' => tr('grp_qr_k_business'),
        'Personal profile link' => tr('grp_qr_k_profile'),
        'Property or service listing link' => tr('grp_qr_k_listing'),
        'Payment link' => tr('grp_qr_k_payment'),
        _ => k,
      };

  void _make() {
    String? problem;
    String? payload;
    final a = _a.text.trim();
    switch (_kind) {
      case 'Text':
        if (a.isEmpty) problem = tr('grp_qr_e_text');
        payload = a;
      case 'Web link' || 'Personal profile link' || 'Property or service listing link' || 'Payment link':
        final uri = Uri.tryParse(a);
        if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http') || uri.host.isEmpty) {
          problem = tr('grp_qr_e_url');
        }
        payload = a;
      case 'Contact card':
        if (a.isEmpty) problem = tr('grp_qr_e_name');
        payload = contactPayload(name: a, phone: _b.text.trim(), email: _c.text.trim());
      case 'Wi-Fi':
        if (a.isEmpty) problem = tr('grp_qr_e_ssid');
        if (_security != 'nopass' && _b.text.isEmpty) problem = tr('grp_qr_e_wifi_pw');
        payload = wifiPayload(ssid: a, password: _b.text, security: _security);
      case 'Business details':
        if (a.isEmpty) problem = tr('grp_qr_e_business');
        payload = contactPayload(name: a, phone: _b.text.trim(), email: _c.text.trim(), organisation: a);
    }
    if (problem == null && payload != null) problem = payloadProblem(payload);
    setState(() {
      _error = problem;
      _payload = problem == null ? payload : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final showSecond = _kind == 'Contact card' || _kind == 'Business details' || _kind == 'Wi-Fi';
    final secondLabel = switch (_kind) {
      'Wi-Fi' => tr('grp_qr_l_password'),
      'Contact card' || 'Business details' => tr('grp_qr_l_phone'),
      _ => '',
    };
    return Scaffold(
      appBar: AppBar(title: MonovaPageTitle(tr('grp_qr_make_a_code'))),
      body: ListView(
        // Extra top space so the floating label of the first field is not touching the app bar.
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _kind,
          itemHeight: null,
          isExpanded: true,
            decoration: InputDecoration(labelText: tr('grp_qr_what_for')),
            items: [for (final k in _kinds) DropdownMenuItem(value: k, child: Text(_kindLabel(k)))],
            onChanged: (v) => setState(() {
              _kind = v ?? _kind;
              _payload = null;
              _error = null;
            }),
          ),
          const SizedBox(height: 12),
          if (_label.isNotEmpty)
            TextField(onChanged: (_) => _clearError(), controller: _a, keyboardType: _kind.contains('link') || _kind == 'Payment link' ? TextInputType.url : TextInputType.text, decoration: InputDecoration(labelText: _label)),
          if (showSecond) ...[
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), controller: _b, obscureText: false, keyboardType: _kind == 'Wi-Fi' ? TextInputType.visiblePassword : TextInputType.phone, decoration: InputDecoration(labelText: secondLabel)),
          ],
          if (_kind == 'Contact card' || _kind == 'Business details') ...[
            const SizedBox(height: 12),
            TextField(onChanged: (_) => _clearError(), controller: _c, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: tr('grp_qr_l_email_opt'))),
          ],
          if (_kind == 'Wi-Fi') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              itemHeight: null,
              initialValue: _security,
              decoration: InputDecoration(labelText: tr('grp_qr_security')),
              items: [
                DropdownMenuItem(value: 'WPA', child: Text(tr('grp_qr_sec_wpa'))),
                DropdownMenuItem(value: 'WEP', child: Text(tr('grp_qr_sec_wep'))),
                DropdownMenuItem(value: 'nopass', child: Text(tr('grp_qr_sec_open'))),
              ],
              onChanged: (v) => setState(() { _security = v ?? _security; _payload=null; _error=null; }),
            ),
          ],
          if (_kind == 'Payment link')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                tr('grp_qr_payment_note'),
                style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _make, child: Text(tr('grp_qr_make_btn'))),
          FormErrorLine(_error, gap: 10),
          if (_payload != null) ...[
            const SizedBox(height: 16),
            QrCard(payload: _payload!, boundaryKey: _cardKey, title: _kindLabel(_kind), subtitle: '', size: 220),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                final png = await captureQrPng(_cardKey);
                if (png != null) await shareQrPng(png, fileName: 'monova-code.png');
              },
              icon: const Icon(Icons.share_rounded),
              label: Text(tr('grp_qr_share_picture')),
            ),
          ],
        ],
      ),
    );
  }
}

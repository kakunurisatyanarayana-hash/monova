import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'voice_sheet.dart';

/// Opened from the home-screen microphone widget (monova://app/voice).
/// Opens the voice sheet, which starts listening straight away, then returns to the dashboard when it closes.
class VoiceWidgetScreen extends StatefulWidget {
  const VoiceWidgetScreen({super.key});

  @override
  State<VoiceWidgetScreen> createState() => _VoiceWidgetScreenState();
}

class _VoiceWidgetScreenState extends State<VoiceWidgetScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showVoiceSheet(context);
      if (mounted) context.go('/home');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.shrink());
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The round picture for the person using this phone: their photo if they set one, otherwise the first letter
/// of their name, otherwise a person icon. Never a question mark.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, this.photo = '', this.radius = 20});

  final String name;

  /// Base64 image bytes from the profile. Empty when no photo is set.
  final String photo;

  final double radius;

  /// The letter shown for a name: its first letter, in capitals. Empty when there is no name.
  static String initialOf(String name) {
    final t = name.trim();
    if (t.isEmpty) return '';
    return t.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final image = _decode(photo);
    if (image != null) {
      return CircleAvatar(radius: radius, backgroundColor: c.accentStart, backgroundImage: MemoryImage(image));
    }
    final letter = initialOf(name);
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.accentStart,
      child: letter.isEmpty
          ? Icon(Icons.person_rounded, size: radius, color: c.onAccent)
          : Text(
              letter,
              style: TextStyle(color: c.onAccent, fontWeight: FontWeight.w800, fontSize: radius * 0.85),
            ),
    );
  }

  static Uint8List? _decode(String photo) {
    if (photo.isEmpty) return null;
    try {
      return base64Decode(photo);
    } catch (_) {
      // A damaged photo must not break the screen; the letter is shown instead.
      return null;
    }
  }
}

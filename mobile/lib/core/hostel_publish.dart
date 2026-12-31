import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'cloud.dart';
import 'local_store.dart';
import 'public_complaints.dart';

/// Turns on QR complaints for a hostel. The owner's phone makes a random hostel code, and publishes
/// the hostel's name and owner in the shared store, so the complaint form knows where to send reports.
/// The code is kept on this phone, so the owner can print the room QR codes with it.
const hostelCodesKey = 'monova.hostelCodes';

class HostelPublish {
  HostelPublish._();

  static const _codesKey = hostelCodesKey;

  /// The code already made for [propertyId] on this phone, or null.
  static Future<String?> codeFor(String propertyId) async {
    final store = await LocalStore.open();
    for (final m in store.readList(_codesKey)) {
      if (m['property'] == propertyId) return '${m['code']}';
    }
    return null;
  }

  /// Every code on this phone, mapped to its property ID. Used to match shared complaints back to a property.
  static Future<Map<String, String>> propertyByCode() async {
    final store = await LocalStore.open();
    return {
      for (final m in store.readList(_codesKey))
        '${m['code']}': '${m['property']}',
    };
  }

  /// Publishes the hostel and returns its code. The code never changes after this, so the printed QR stays valid.
  /// Throws a plain message when it cannot be done.
  static Future<String> publish({
    required String propertyId,
    required String name,
    List<HostelRoom> rooms = const [],
  }) async {
    if (!cloudReady) throw 'Cloud sync is not set up in this build.';
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw 'Sign in with your owner account first.';
    if (!user.emailVerified) {
      throw 'Verify your email first, then turn on QR complaints.';
    }
    final existing = await codeFor(propertyId);
    if (existing != null) return existing;
    await user.getIdToken(true);
    final code = newHostelCode(math.Random.secure());
    final now = DateTime.now().toIso8601String();
    await FirebaseFirestore.instance.collection('hostels').doc(code).set({
      'name': name.trim(),
      'ownerUid': user.uid,
      'createdAt': now,
      'rooms': hostelRoomsToStore(rooms),
      'updatedAt': now,
    });
    final store = await LocalStore.open();
    final list = store.readList(_codesKey);
    await store.writeList(_codesKey, [
      ...list,
      {'code': code, 'property': propertyId},
    ]);
    return code;
  }

  /// Sends the current room list to the shared hostel record, so the complaint form shows the rooms.
  /// Returns false when QR complaints are not on for this property yet (nothing to update).
  static Future<bool> syncRooms({
    required String propertyId,
    required List<HostelRoom> rooms,
  }) async {
    if (!cloudReady) throw 'Cloud sync is not set up in this build.';
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw 'Sign in with your owner account first.';
    if (!user.emailVerified) throw 'Verify your email first.';
    final code = await codeFor(propertyId);
    if (code == null) return false;
    await FirebaseFirestore.instance.collection('hostels').doc(code).update({
      'rooms': hostelRoomsToStore(rooms),
      'updatedAt': DateTime.now().toIso8601String(),
    });
    return true;
  }

  /// The room list last sent for each property, as JSON, so an unchanged list is not sent again.
  static final Map<String, String> _lastSent = {};

  /// Sends each published hostel's room list when it has changed since the last send. Called after every save of
  /// the property book, so rooms added, renamed or removed show up in the complaint form at once.
  /// Hostels that are not published, and a signed-out owner, are skipped without an error for the owner.
  static Future<void> syncChangedRooms(
    Map<String, List<HostelRoom>> roomsByProperty,
  ) async {
    if (!cloudReady) return;
    for (final entry in roomsByProperty.entries) {
      final key = jsonEncode(hostelRoomsToStore(entry.value));
      if (_lastSent[entry.key] == key) continue;
      try {
        final sent = await syncRooms(propertyId: entry.key, rooms: entry.value);
        if (sent) _lastSent[entry.key] = key;
      } catch (e) {
        debugPrint('Room list not sent yet: $e');
      }
    }
  }
}

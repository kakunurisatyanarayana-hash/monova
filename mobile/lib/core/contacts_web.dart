import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'contacts_picker.dart';

/// Uses the browser's Contact Picker (Chrome on Android, over https). The person chooses the contacts in the browser's
/// own dialog; the page never reads the whole address book. iPhone Safari has no picker, so there the names are typed.
Future<List<PickedContact>> loadContacts() async {
  final navigator = globalContext.getProperty<JSObject>('navigator'.toJS);
  if (!navigator.hasProperty('contacts'.toJS).toDart) {
    throw const ContactsException(
      'This browser cannot pick contacts. On Android, use Chrome. On iPhone, type the names here, or use the MONOVA phone app.',
    );
  }
  final manager = navigator.getProperty<JSObject>('contacts'.toJS);
  final JSArray<JSObject> chosen;
  try {
    final promise = manager.callMethod<JSPromise<JSArray<JSObject>>>(
      'select'.toJS,
      ['name'.toJS, 'tel'.toJS].toJS,
      {'multiple': true}.jsify(),
    );
    chosen = await promise.toDart;
  } catch (e) {
    // Closing the picker without choosing anyone is not an error.
    if (e.toString().contains('AbortError')) return [];
    throw const ContactsException(
      'The contacts picker could not open. Check that Chrome is allowed to use contacts, then try again.',
    );
  }
  final picked = <PickedContact>[];
  for (final contact in chosen.toDart) {
    final names =
        contact.getProperty<JSArray<JSString>?>('name'.toJS)?.toDart ??
        const <JSString>[];
    if (names.isEmpty) continue;
    final phones =
        contact.getProperty<JSArray<JSString>?>('tel'.toJS)?.toDart ??
        const <JSString>[];
    picked.add(
      PickedContact(
        name: names.first.toDart.trim(),
        phone: phones.isEmpty ? '' : phones.first.toDart,
      ),
    );
  }
  picked.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return picked;
}

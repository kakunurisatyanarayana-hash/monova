import 'local_store.dart';

/// Saved birthdays. Only the day and month are kept; each one comes back every year.
const birthdaysKey = 'birthdays';

class Birthday {
  const Birthday({required this.id, required this.name, required this.month, required this.day});

  final String id;
  final String name;
  final int month;
  final int day;

  bool isOn(DateTime d) => d.month == month && d.day == day;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'month': month, 'day': day};

  static Birthday fromJson(Map<String, dynamic> j) => Birthday(
        id: '${j['id']}',
        name: '${j['name']}',
        month: (j['month'] as num).toInt(),
        day: (j['day'] as num).toInt(),
      );
}

Future<List<Birthday>> loadBirthdays() async {
  final store = await LocalStore.open();
  final out = <Birthday>[];
  for (final row in store.readList(birthdaysKey)) {
    try {
      out.add(Birthday.fromJson(row));
    } catch (_) {
      // A damaged row is skipped rather than breaking the list.
    }
  }
  return out;
}

Future<void> saveBirthdays(List<Birthday> items) async {
  final store = await LocalStore.open();
  await store.writeList(birthdaysKey, [for (final b in items) b.toJson()]);
}

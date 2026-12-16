import 'package:flutter_test/flutter_test.dart';
import 'package:monova_app/core/agri/agri_store.dart';
import 'package:monova_app/core/agri/farm_store_json.dart';
import 'package:monova_app/core/property_store.dart';
import 'package:monova_app/core/voice/voice_actions.dart';
import 'package:monova_app/core/voice/voice_parser.dart';

void main() {
  final today = DateTime(2026, 12, 1);
  final book = PropertyBook(
    properties: const [Property(id: 'h', name: 'Sunrise Hotel', category: 'Hotel')],
    rooms: const [
      Room(id: 'r3', propertyId: 'h', number: '3', beds: 2),
      Room(id: 'r4', propertyId: 'h', number: '4', beds: 2),
    ],
    tenancies: [
      Tenancy(
        id: 't1',
        propertyId: 'h',
        roomId: 'r3',
        bed: 1,
        name: 'Asha',
        personId: 'a',
        checkIn: DateTime(2026, 11, 1),
      ),
    ],
  );

  test('"who is in room 3" is a room occupants question with the number', () {
    final c = parseVoice('who is in room 3', today: today);
    expect(c.action, VoiceAction.roomOccupants);
    expect(c.roomNumber, '3');
  });

  test('a room name with a letter, such as G2, is matched as said', () async {
    final c = parseVoice('who is in room g2', today: today);
    expect(c.roomNumber, 'g2');
    final rooms = PropertyBook(
      properties: const [Property(id: 'h', name: 'Sunrise Hotel', category: 'Hotel')],
      rooms: const [Room(id: 'g2', propertyId: 'h', number: 'G2', beds: 1)],
    );
    final plan = await planVoice(c, farm: FarmStore(MemoryAgriStorage()), book: rooms, today: today);
    expect(plan.answer, 'Sunrise Hotel, room G2: empty, 1 bed free');
  });

  test('a room with a tenant names the tenant and the bed', () async {
    final farm = FarmStore(MemoryAgriStorage());
    final plan = await planVoice(
      parseVoice('who is in room 3', today: today),
      farm: farm,
      book: book,
      today: today,
    );
    expect(plan.problem, isNull);
    expect(plan.answer, 'Sunrise Hotel, room 3: Asha (bed 1)');
  });

  test('an empty room says how many beds are free', () async {
    final farm = FarmStore(MemoryAgriStorage());
    final plan = await planVoice(
      parseVoice('who is in room 4', today: today),
      farm: farm,
      book: book,
      today: today,
    );
    expect(plan.answer, 'Sunrise Hotel, room 4: empty, 2 beds free');
  });

  test('a room that is not saved says so', () async {
    final farm = FarmStore(MemoryAgriStorage());
    final plan = await planVoice(
      parseVoice('who is in room 9', today: today),
      farm: farm,
      book: book,
      today: today,
    );
    expect(plan.problem, 'No room 9 is saved.');
  });

  test('without a room number it asks for one', () async {
    final farm = FarmStore(MemoryAgriStorage());
    final command = parseVoice('who lives in the room', today: today);
    expect(command.action, VoiceAction.roomOccupants);
    final plan = await planVoice(command, farm: farm, book: book, today: today);
    expect(plan.followUps, isNotEmpty);
  });
}

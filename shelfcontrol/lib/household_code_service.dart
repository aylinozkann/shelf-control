
import 'dart:math';

class HouseholdCodeService {
  static String generateHouseholdCode() {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();

    final code = List.generate(
      10,
      (_) => characters[random.nextInt(characters.length)],
    ).join();

    return '#H$code';
  }
}

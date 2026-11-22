import 'dart:math';

class UserCodeService {
  static String generateUserCode() {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();

    final code = List.generate(
      10,
      (_) => characters[random.nextInt(characters.length)],
    ).join();

    return '#U$code';
  }
}

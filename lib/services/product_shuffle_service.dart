import 'dart:math';

class ProductShuffleService {
  ProductShuffleService({Random? random}) : _random = random ?? Random();

  final Random _random;

  List<T> shuffle<T>(
    Iterable<T> items, {
    List<T>? previousOrder,
  }) {
    final shuffled = items.toList()..shuffle(_random);
    if (shuffled.length < 2 || previousOrder == null) return shuffled;

    final firstMatchesPrevious =
        previousOrder.isNotEmpty && shuffled.first == previousOrder.first;
    final isUnchanged = shuffled.length == previousOrder.length &&
        List.generate(shuffled.length, (index) => index)
            .every((index) => shuffled[index] == previousOrder[index]);

    if (firstMatchesPrevious || isUnchanged) {
      final swapIndex = 1 + _random.nextInt(shuffled.length - 1);
      final first = shuffled[0];
      shuffled[0] = shuffled[swapIndex];
      shuffled[swapIndex] = first;
    }

    return shuffled;
  }
}

/// Единицы измерения и приведение к базовым единицам.
///
/// Внутри приложения всё считается в граммах и миллилитрах:
/// 1 кг = 1000 г, 1 л = 1000 мл. Штуки не переводятся.
library;

const unitOptions = <String, String>{
  'g': 'г',
  'kg': 'кг',
  'ml': 'мл',
  'l': 'л',
  'piece': 'шт',
  'tbsp': 'ст. л.',
  'tsp': 'ч. л.',
};

String unitLabel(String unit) => unitOptions[unit] ?? unit;

/// Базовая единица для хранения и сравнения.
/// Ложки не приводятся ни к чему: они несоизмеримы и в поиске
/// участвуют только по факту наличия продукта.
String baseUnit(String unit) => switch (unit) {
      'kg' => 'g',
      'l' => 'ml',
      _ => unit,
    };

/// Переводит количество в базовую единицу (г, мл или шт).
double toBase(double qty, String unit) => switch (unit) {
      'kg' => qty * 1000,
      'l' => qty * 1000,
      _ => qty,
    };

/// Красиво печатает количество: 1000 г показываем как 1 кг.
String formatQty(double qty, String unit) {
  if (unit == 'g' && qty >= 1000 && qty % 1000 == 0) {
    return '${(qty / 1000).toInt()} кг';
  }
  if (unit == 'ml' && qty >= 1000 && qty % 1000 == 0) {
    return '${(qty / 1000).toInt()} л';
  }
  final value = qty == qty.roundToDouble()
      ? qty.toInt().toString()
      : qty.toString();
  return '$value ${unitLabel(unit)}';
}

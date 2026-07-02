import 'package:intl/intl.dart';

final currencyFormat = NumberFormat('#,##0.00');
final currencyFormatWhole = NumberFormat('#,##0');

String formatCurrency(num amount) => '\u20B1${currencyFormat.format(amount)}';
String formatCurrencyWhole(num amount) => '\u20B1${currencyFormatWhole.format(amount)}';

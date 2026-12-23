import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

const String kSaudiRiyalSymbol = 'ر.س';
const String kSaudiRiyalSymbolAsset = 'assets/riyal_symbol.svg';

String formatCurrency(double value) {
  final NumberFormat format = NumberFormat.currency(
    locale: 'ar',
    symbol: '$kSaudiRiyalSymbol ',
    decimalDigits: 2,
  );
  return format.format(value);
}

String formatCurrencyInt(double value) {
  final NumberFormat format = NumberFormat.currency(
    locale: 'ar',
    symbol: '$kSaudiRiyalSymbol ',
    decimalDigits: 0,
  );
  return format.format(value);
}

String formatCurrencyCompact(double value) {
  return '${formatCurrencyCompactNumber(value)} $kSaudiRiyalSymbol';
}

String formatCurrencyIntNumber(double value) {
  final NumberFormat format = NumberFormat.decimalPattern('ar');
  return format.format(value.round());
}

String formatCurrencyCompactNumber(double value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1)}K';
  }
  return formatCurrencyIntNumber(value);
}

InlineSpan currencyInlineSpan(
  double value, {
  TextStyle? style,
  bool compact = false,
  double symbolSize = 14,
  Color? symbolColor,
}) {
  final String amount = compact
      ? formatCurrencyCompactNumber(value)
      : formatCurrencyIntNumber(value);
  return TextSpan(
    style: style,
    children: <InlineSpan>[
      TextSpan(text: '$amount '),
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: SvgPicture.asset(
          kSaudiRiyalSymbolAsset,
          width: symbolSize,
          height: symbolSize,
          colorFilter: symbolColor == null
              ? null
              : ColorFilter.mode(symbolColor, BlendMode.srcIn),
        ),
      ),
    ],
  );
}

Widget currencyText(
  double value, {
  TextStyle? style,
  bool compact = false,
  double symbolSize = 14,
  Color? symbolColor,
  TextAlign? textAlign,
}) {
  return Text.rich(
    currencyInlineSpan(
      value,
      style: style,
      compact: compact,
      symbolSize: symbolSize,
      symbolColor: symbolColor,
    ),
    textAlign: textAlign,
  );
}

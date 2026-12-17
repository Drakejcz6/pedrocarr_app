import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../utils/currency_formatter.dart';

/// Píldora de precio con el formato de moneda actual.
class PriceTag extends StatelessWidget {
  const PriceTag({
    super.key,
    required this.amount,
    required this.currency,
    this.large = false,
  });

  final double amount;
  final String currency;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final text = CurrencyFormatter.format(amount, currency);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? AppSpacing.lg : AppSpacing.md,
        vertical: large ? AppSpacing.sm : AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.primary.withOpacity(0.35)),
      ),
      child: Text(
        text,
        style: (large
                ? Theme.of(context).textTheme.titleLarge
                : Theme.of(context).textTheme.titleSmall)
            ?.copyWith(
              color: AppColors.link,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

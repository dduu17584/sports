import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../state/app_providers.dart';

class LocaleSwitcher extends ConsumerWidget {
  const LocaleSwitcher({super.key, this.width = 168, this.dense = false});

  final double width;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(localeControllerProvider);
    final current = _LocaleOption.fromLocale(controller.locale);
    final strings = AppStrings.of(context);
    return SizedBox(
      width: width,
      child: PopupMenuButton<String>(
        tooltip: strings.language,
        initialValue: current.code,
        position: PopupMenuPosition.under,
        color: AppTheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.border),
        ),
        onSelected: (value) {
          ref.read(localeControllerProvider).setLocale(value);
        },
        itemBuilder: (context) {
          return _LocaleOption.values
              .map(
                (option) => PopupMenuItem<String>(
                  value: option.code,
                  child: Row(
                    children: [
                      Expanded(child: Text(option.label)),
                      if (option == current)
                        const Icon(
                          Icons.check,
                          size: 18,
                          color: AppTheme.brand,
                        ),
                    ],
                  ),
                ),
              )
              .toList(growable: false);
        },
        child: Container(
          height: dense ? 36 : 44,
          padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              Icon(
                Icons.language,
                size: dense ? 16 : 18,
                color: AppTheme.brand,
              ),
              SizedBox(width: dense ? 5 : 8),
              Expanded(
                child: Text(
                  dense ? current.shortLabel : current.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: dense ? 12 : 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down,
                size: dense ? 16 : 18,
                color: Theme.of(context).colorScheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _LocaleOption {
  simplifiedChinese(code: 'zh', label: '简体中文', shortLabel: '简中'),
  traditionalChinese(code: 'zh-TW', label: '繁體中文', shortLabel: '繁中'),
  english(code: 'en', label: 'English', shortLabel: 'EN');

  const _LocaleOption({
    required this.code,
    required this.label,
    required this.shortLabel,
  });

  final String code;
  final String label;
  final String shortLabel;

  static _LocaleOption fromLocale(Locale locale) {
    if (locale.languageCode == 'en') return english;
    if (locale.languageCode == 'zh' && locale.countryCode == 'TW') {
      return traditionalChinese;
    }
    return simplifiedChinese;
  }
}

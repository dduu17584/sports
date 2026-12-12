import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../core/app_localizations.dart';
import '../core/app_update.dart';
import '../state/app_providers.dart';

Future<void> checkForAppUpdate(
  BuildContext context,
  WidgetRef ref, {
  bool manual = true,
}) async {
  final strings = AppStrings.of(context);
  final service = ref.read(appUpdateServiceProvider);
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  var progressShown = false;
  if (manual) {
    progressShown = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 18),
              Expanded(child: Text(strings.checkingUpdate)),
            ],
          ),
        );
      },
    );
  }

  try {
    final info = await service.checkForUpdate();
    if (progressShown && rootNavigator.mounted) {
      rootNavigator.pop();
      progressShown = false;
    }
    if (!context.mounted) return;
    if (info == null) {
      if (manual) {
        _showMessage(context, strings.alreadyLatest);
      }
      return;
    }
    final shouldUpdate = await _showUpdatePrompt(
      context,
      info,
      forceUpdate: info.requiresForceUpdate(service.currentBuild),
      updateInStore: service.isIOS,
    );
    if (shouldUpdate && context.mounted) {
      if (service.isIOS) {
        await service.openAppStore(info);
      } else {
        await _downloadAndInstall(context, service, info);
      }
    }
  } catch (error) {
    if (progressShown && rootNavigator.mounted) {
      rootNavigator.pop();
      progressShown = false;
    }
    if (!context.mounted) return;
    if (manual) {
      _showMessage(
        context,
        '${strings.updateFailed}: ${_errorMessage(error)}',
        error: true,
      );
    }
  }
}

Future<bool> _showUpdatePrompt(
  BuildContext context,
  AppUpdateInfo info, {
  required bool forceUpdate,
  required bool updateInStore,
}) async {
  final strings = AppStrings.of(context);
  final notes = info.notesFor(_localeCode(Localizations.localeOf(context)));
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: !forceUpdate,
    builder: (dialogContext) {
      return PopScope(
        canPop: !forceUpdate,
        child: AlertDialog(
          icon: const Icon(Icons.system_update_alt),
          title: Text('${strings.updateAvailable} ${info.latestVersion}'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (notes.isNotEmpty) ...[
                  Text(
                    strings.updateNotes,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 7),
                  Text(notes, style: const TextStyle(height: 1.55)),
                  const SizedBox(height: 12),
                ],
                Text(
                  '${info.latestVersion} (${info.latestBuild})'
                  '${info.size > 0 ? ' · ${_formatBytes(info.size)}' : ''}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                if (updateInStore) ...[
                  const SizedBox(height: 8),
                  Text(
                    strings.appStoreUpdateHint,
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ],
                if (forceUpdate) ...[
                  const SizedBox(height: 12),
                  Text(
                    strings.forceUpdateHint,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (!forceUpdate)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(strings.updateLater),
              ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                updateInStore ? strings.openAppStore : strings.updateNow,
              ),
            ),
          ],
        ),
      );
    },
  );
  return result == true;
}

Future<void> _downloadAndInstall(
  BuildContext context,
  AppUpdateService service,
  AppUpdateInfo info,
) async {
  final strings = AppStrings.of(context);
  final progress = ValueNotifier<double>(0);
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(strings.downloadingUpdate),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (context, value, _) {
                  return LinearProgressIndicator(
                    value: value <= 0 ? null : value,
                  );
                },
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<double>(
                valueListenable: progress,
                builder: (context, value, _) {
                  return Text('${(value * 100).round()}%');
                },
              ),
            ],
          ),
        ),
      );
    },
  );

  try {
    final file = await service.downloadUpdate(
      info,
      onProgress: (value) => progress.value = value,
    );
    if (rootNavigator.mounted) rootNavigator.pop();
    if (!context.mounted) return;
    _showMessage(context, strings.updateReady);
    await service.installUpdate(file);
  } catch (error) {
    if (rootNavigator.mounted) rootNavigator.pop();
    if (!context.mounted) return;
    _showMessage(
      context,
      '${strings.updateFailed}: ${_errorMessage(error)}',
      error: true,
    );
  } finally {
    progress.dispose();
  }
}

void _showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : null,
      ),
    );
}

String _errorMessage(Object error) {
  if (error is AppUpdateException) return error.message;
  if (error is PlatformException) {
    return error.message ?? error.code;
  }
  return '$error';
}

LocaleCode _localeCode(Locale locale) {
  if (locale.languageCode == 'en') return LocaleCode.english;
  if (locale.languageCode == 'zh' && locale.countryCode == 'TW') {
    return LocaleCode.traditionalChinese;
  }
  return LocaleCode.simplifiedChinese;
}

String _formatBytes(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '$bytes B';
}

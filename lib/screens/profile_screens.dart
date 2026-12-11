import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api_client.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../core/app_update.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/common_widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final auth = ref.watch(authControllerProvider);
    final theme = ref.watch(themeControllerProvider);
    final user = auth.user;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: AppTheme.brand.withValues(alpha: 0.18),
              child: Text(
                (user?.nickname.isNotEmpty == true
                        ? user!.nickname
                        : user?.account ?? 'G')
                    .substring(0, 1)
                    .toUpperCase(),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.brand,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user?.nickname ?? strings.guest,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    user?.account.isNotEmpty == true
                        ? user!.account
                        : strings.guest,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SectionCard(
          child: Row(
            children: [
              Expanded(
                child: _Metric(
                  label: strings.balance,
                  value:
                      '${formatMoney(user?.amountValue ?? 0)} '
                      '${user?.isCredit == true ? strings.amount : user?.currency ?? ''}',
                ),
              ),
              Container(width: 1, height: 42, color: AppTheme.border),
              Expanded(
                child: _Metric(
                  label: strings.accountType,
                  value: user?.isCredit == true
                      ? strings.creditAccount
                      : strings.cashAccount,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (user?.isGuest ?? true) ...[
          SectionCard(
            child: Column(
              children: [
                const Icon(Icons.person_add_alt_1_outlined, size: 32),
                const SizedBox(height: 8),
                Text(
                  strings.guestLimit,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => context.go('/login'),
                  child: Text(strings.login),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        if ((user?.playLimits ?? const []).isNotEmpty) ...[
          _PlayLimitsPanel(limits: user!.playLimits),
          const SizedBox(height: 18),
        ],
        _MenuTile(
          icon: Icons.receipt_long_outlined,
          title: strings.betRecords,
          onTap: () => context.go('/records'),
        ),
        _MenuTile(
          icon: Icons.notifications_none,
          title: strings.notices,
          onTap: () => context.push('/notices'),
        ),
        if (!(user?.isGuest ?? true))
          _MenuTile(
            icon: Icons.password_outlined,
            title: strings.changePassword,
            onTap: () => context.push('/change-password'),
          ),
        _MenuTile(
          icon: Icons.language,
          title: strings.language,
          trailing: _localeName(Localizations.localeOf(context)),
          onTap: () => _showLanguageSheet(context, ref),
        ),
        _MenuTile(
          icon: Icons.palette_outlined,
          title: strings.theme,
          trailing: _themeName(strings, theme.themeId),
          onTap: () => _showThemeSheet(context, ref),
        ),
        _MenuTile(
          icon: Icons.system_update_alt,
          title: strings.checkUpdate,
          trailing: 'v$defaultAppVersion ($defaultAppBuild)',
          onTap: () => checkForAppUpdate(context, ref),
        ),
        _MenuTile(
          icon: Icons.info_outline,
          title: strings.about,
          trailing: defaultAppVersion,
          onTap: () => showAboutDialog(
            context: context,
            applicationName: 'SportsPrediction',
            applicationVersion: defaultAppVersion,
            children: [Text(strings.aboutDescription)],
          ),
        ),
        if (user != null)
          _MenuTile(
            icon: Icons.logout,
            title: user.isGuest ? strings.exitGuest : strings.logout,
            danger: true,
            onTap: () async {
              await ref.read(authControllerProvider).logout();
              ref.read(betSlipControllerProvider).clear();
              if (context.mounted) context.go('/login');
            },
          ),
      ],
    );
  }

  String _localeName(Locale locale) {
    if (locale.languageCode == 'en') return 'English';
    if (locale.countryCode == 'TW') return '繁體中文';
    return '简体中文';
  }

  String _themeName(AppStrings strings, AppThemeId id) {
    return switch (id) {
      AppThemeId.light => strings.themeLight,
      AppThemeId.mist => strings.themeMist,
      AppThemeId.warm => strings.themeWarm,
      AppThemeId.dark => strings.themeDark,
    };
  }

  void _showThemeSheet(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final controller = ref.read(themeControllerProvider);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    strings.theme,
                    style: Theme.of(sheetContext).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              for (final id in AppThemeId.values)
                ListTile(
                  leading: _ThemeSwatch(id: id),
                  title: Text(_themeName(strings, id)),
                  trailing: controller.themeId == id
                      ? const Icon(Icons.check_circle, color: AppTheme.brand)
                      : const Icon(Icons.circle_outlined),
                  onTap: () async {
                    await controller.setTheme(id);
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _showLanguageSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('简体中文'),
                trailing: const Text('zh-CN'),
                onTap: () {
                  ref.read(localeControllerProvider).setLocale('zh');
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                title: const Text('繁體中文'),
                trailing: const Text('zh-TW'),
                onTap: () {
                  ref.read(localeControllerProvider).setLocale('zh-TW');
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                title: const Text('English'),
                trailing: const Text('en'),
                onTap: () {
                  ref.read(localeControllerProvider).setLocale('en');
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({required this.id});

  final AppThemeId id;

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.paletteFor(id);
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: palette.background,
        shape: BoxShape.circle,
        border: Border.all(color: palette.border),
      ),
      child: Center(
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: palette.surface,
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.brand),
          ),
        ),
      ),
    );
  }
}

class _PlayLimitsPanel extends StatelessWidget {
  const _PlayLimitsPanel({required this.limits});

  final List<MemberPlayLimit> limits;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: const PageStorageKey('member-play-limits'),
          initiallyExpanded: false,
          maintainState: false,
          iconColor: AppTheme.brand,
          collapsedIconColor: Theme.of(context).colorScheme.outline,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: EdgeInsets.zero,
          leading: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.brand.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.tune, size: 19, color: AppTheme.brand),
          ),
          title: Text(
            strings.playLimitsTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            strings.playGroupsCount(limits.length),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          children: [
            Divider(height: 1, color: AppTheme.border),
            for (var index = 0; index < limits.length; index++) ...[
              _PlayLimitRow(limit: limits[index]),
              if (index < limits.length - 1)
                Divider(
                  height: 1,
                  indent: 14,
                  endIndent: 14,
                  color: AppTheme.border,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlayLimitRow extends StatelessWidget {
  const _PlayLimitRow({required this.limit});

  final MemberPlayLimit limit;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  limit.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (limit.playGroupName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '#${limit.playGroupId}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: Text(
              strings.limitSummary(
                formatMoney(limit.singleBetLimit),
                formatMoney(limit.singleRoundLimit),
              ),
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  bool _loading = true;
  String? _error;
  List<MemberNotice> _notices = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final notices = await ref.read(memberRepositoryProvider).getNotices();
      if (mounted) setState(() => _notices = notices);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.notices)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : _notices.isEmpty
          ? EmptyState(title: strings.noNotices, icon: Icons.notifications_none)
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _notices.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final notice = _notices[index];
                return ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  collapsedBackgroundColor: AppTheme.surface,
                  backgroundColor: AppTheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  collapsedShape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  title: Text(
                    notice.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(formatTime(notice.sendTime)),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        stripHtml(notice.content),
                        style: const TextStyle(height: 1.6),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 5),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.trailing = '',
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        tileColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(
          icon,
          color: danger
              ? AppTheme.brand
              : Theme.of(context).colorScheme.primary,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: danger ? AppTheme.brand : null,
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing.isNotEmpty)
              Text(trailing, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}

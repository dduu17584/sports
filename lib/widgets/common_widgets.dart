import 'package:cached_network_image/cached_network_image.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_theme.dart';
import '../models/app_models.dart';

final NumberFormat _moneyFormat = NumberFormat('#,##0.##');

String formatMoney(num value) => _moneyFormat.format(value);

String formatOdds(double value) => value.toStringAsFixed(2);

String formatTime(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  return DateFormat('MM-dd HH:mm').format(parsed.toLocal());
}

String sentenceCase(String value) {
  if (value.isEmpty) return value;
  return value[0].toUpperCase() + value.substring(1);
}

String stripHtml(String value) {
  return value
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .trim();
}

String resolveImageUrl(String value) {
  if (value.isEmpty) return '';
  if (value.startsWith('http://') || value.startsWith('https://')) return value;
  const imageBaseUrl = String.fromEnvironment(
    'IMAGE_BASE_URL',
    defaultValue: 'https://image.lfangshuo.com',
  );
  return '$imageBaseUrl/${value.replaceFirst(RegExp(r'^/+'), '')}';
}

String resolveSportsImageUrl(String value) {
  if (value.isEmpty) return '';
  if (value.startsWith('http://') || value.startsWith('https://')) return value;
  const configuredBase = String.fromEnvironment(
    'IMAGE_BASE_URL',
    defaultValue: '',
  );
  if (configuredBase.isNotEmpty) {
    final base = configuredBase.replaceFirst(RegExp(r'/+$'), '');
    return '$base/${value.replaceFirst(RegExp(r'^/+'), '')}';
  }
  const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://210.56.48.107/api',
  );
  final apiUri = Uri.tryParse(apiBaseUrl);
  final origin = apiUri != null && apiUri.hasAuthority
      ? '${apiUri.scheme}://${apiUri.authority}'
      : 'https://210.56.48.107';
  return '$origin/sport-images/${value.replaceFirst(RegExp(r'^/+'), '')}';
}

class TeamBadge extends StatelessWidget {
  const TeamBadge({super.key, required this.team, this.size = 32});

  final TeamBrief team;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget fallbackContent() => Center(
      child: Text(
        team.name.isEmpty ? '?' : team.name.substring(0, 1),
        style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w700),
      ),
    );
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: fallbackContent(),
    );
    if (team.logo.isEmpty) return fallback;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(size / 3),
      ),
      child: CachedNetworkImage(
        imageUrl: resolveSportsImageUrl(team.logo),
        fit: BoxFit.contain,
        errorWidget: (_, _, _) => fallbackContent(),
      ),
    );
  }
}

class LeagueBadge extends StatelessWidget {
  const LeagueBadge({super.key, required this.logo, this.size = 20});

  final String logo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.emoji_events_outlined,
      size: size,
      color: AppTheme.warning,
    );
    if (logo.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: CachedNetworkImage(
        imageUrl: resolveSportsImageUrl(logo),
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorWidget: (_, _, _) => fallback,
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.sports_soccer_outlined,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 44,
              color: AppTheme.warning,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('重新加载')),
          ],
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: child,
    );
  }
}

enum _OddsFlashDirection { up, down }

class OddsButton extends StatefulWidget {
  const OddsButton({
    super.key,
    required this.option,
    required this.onTap,
    this.selected = false,
    this.label,
    this.lightStyle = false,
  });

  final OddsOption option;
  final VoidCallback? onTap;
  final bool selected;
  final String? label;
  final bool lightStyle;

  @override
  State<OddsButton> createState() => _OddsButtonState();
}

class _OddsButtonState extends State<OddsButton> {
  static const _flashDuration = Duration(seconds: 2);

  _OddsFlashDirection? _flash;
  Timer? _flashTimer;

  @override
  void didUpdateWidget(covariant OddsButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.option.odds > oldWidget.option.odds) {
      _startFlash(_OddsFlashDirection.up);
    } else if (widget.option.odds < oldWidget.option.odds) {
      _startFlash(_OddsFlashDirection.down);
    }
  }

  void _startFlash(_OddsFlashDirection direction) {
    _flashTimer?.cancel();
    setState(() => _flash = direction);
    _flashTimer = Timer(_flashDuration, () {
      if (mounted) setState(() => _flash = null);
    });
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.option.status != 0 && widget.option.odds > 0;
    final light = widget.lightStyle;
    final flashColor = switch (_flash) {
      _OddsFlashDirection.up => AppTheme.brand,
      _OddsFlashDirection.down => AppTheme.positive,
      null => null,
    };
    final backgroundColor = light
        ? (widget.selected ? const Color(0xFFBED5F7) : const Color(0xFFDCE5F5))
        : (widget.selected
              ? AppTheme.brand.withValues(alpha: 0.18)
              : AppTheme.surfaceHigh);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(light ? 7 : 10),
        border: Border.all(
          color:
              flashColor ??
              (light
                  ? (widget.selected
                        ? const Color(0xFF4F8EF7)
                        : const Color(0xFFC4D1E8))
                  : (widget.selected ? AppTheme.brand : AppTheme.border)),
          width: flashColor != null || (light && widget.selected) ? 1.5 : 1,
        ),
        boxShadow: light && widget.selected
            ? [
                BoxShadow(
                  color: const Color(0xFF4F8EF7).withValues(alpha: 0.2),
                  blurRadius: 7,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? widget.onTap : null,
          borderRadius: BorderRadius.circular(light ? 7 : 10),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (widget.selected) ...[
                      const Icon(
                        Icons.check_circle,
                        size: 15,
                        color: Color(0xFF347CE6),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        widget.label ?? widget.option.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: light ? const Color(0xFF557FD8) : null,
                              fontWeight: light
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      enabled ? formatOdds(widget.option.odds) : '停',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: enabled
                            ? (light
                                  ? (widget.selected
                                        ? AppTheme.brand
                                        : const Color(0xFF111318))
                                  : (widget.selected
                                        ? AppTheme.brand
                                        : AppTheme.positive))
                            : Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
              if (_flash != null && flashColor != null)
                Positioned(
                  key: ValueKey(
                    'odds-flash-${_flash == _OddsFlashDirection.up ? 'up' : 'down'}-${widget.option.code}',
                  ),
                  top: _flash == _OddsFlashDirection.up ? 0 : null,
                  right: 0,
                  bottom: _flash == _OddsFlashDirection.down ? 0 : null,
                  child: CustomPaint(
                    size: const Size(9, 9),
                    painter: _OddsFlashCaretPainter(
                      color: flashColor,
                      pointsUp: _flash == _OddsFlashDirection.up,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OddsFlashCaretPainter extends CustomPainter {
  const _OddsFlashCaretPainter({required this.color, required this.pointsUp});

  final Color color;
  final bool pointsUp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = pointsUp
        ? (Path()
            ..moveTo(size.width, 0)
            ..lineTo(0, 0)
            ..lineTo(size.width, size.height))
        : (Path()
            ..moveTo(size.width, size.height)
            ..lineTo(0, size.height)
            ..lineTo(size.width, 0));
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _OddsFlashCaretPainter oldDelegate) {
    return color != oldDelegate.color || pointsUp != oldDelegate.pointsUp;
  }
}

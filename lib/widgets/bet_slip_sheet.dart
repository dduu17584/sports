import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../state/bet_slip_controller.dart';
import 'common_widgets.dart';

class BetSlipSheet extends ConsumerStatefulWidget {
  const BetSlipSheet({super.key});

  @override
  ConsumerState<BetSlipSheet> createState() => _BetSlipSheetState();
}

class _BetSlipSheetState extends ConsumerState<BetSlipSheet> {
  final Map<String, TextEditingController> _controllers = {};
  final TextEditingController _parlayController = TextEditingController();

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _parlayController.dispose();
    super.dispose();
  }

  TextEditingController _stakeController(BetSelection selection) {
    return _controllers.putIfAbsent(
      selection.key,
      () => TextEditingController(
        text: _formatInput(
          ref.read(betSlipControllerProvider).stakeOf(selection.key),
        ),
      ),
    );
  }

  String _formatInput(double value) {
    if (value <= 0) return '';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
  }

  String _limitMessage(BuildContext context, StakeLimitIssue issue) {
    final strings = AppStrings.of(context);
    final limit = formatMoney(issue.limit);
    return switch (issue.type) {
      StakeLimitIssueType.single => strings.singleStakeExceeded(limit),
      StakeLimitIssueType.round => strings.roundStakeExceeded(limit),
      StakeLimitIssueType.parlay => strings.parlayStakeExceeded(limit),
    };
  }

  void _setStake(BetSelection selection, double value) {
    ref.read(betSlipControllerProvider).setSingleStake(selection.key, value);
  }

  void _addStake(BetSelection selection, double delta) {
    final controller = ref.read(betSlipControllerProvider);
    final requested = controller.stakeOf(selection.key) + delta;
    final issue = controller.validateValue(selection, requested);
    if (issue != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_limitMessage(context, issue))));
      return;
    }
    if (requested > (ref.read(authControllerProvider).user?.amountValue ?? 0)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('可用竞猜豆不足')));
      return;
    }
    _stakeController(selection).text = _formatInput(requested);
    _setStake(selection, requested);
  }

  void _setMax(BetSelection selection) {
    final value = ref
        .read(betSlipControllerProvider)
        .maxStakeFor(selection)
        .floorToDouble();
    _stakeController(selection).text = _formatInput(value);
    _setStake(selection, value);
  }

  Future<void> _submit() async {
    final controller = ref.read(betSlipControllerProvider);
    FocusScope.of(context).unfocus();
    final ok = await controller.submit();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('投注成功')));
      Navigator.of(context).pop();
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(controller.lastError ?? '投注失败')));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final controller = ref.watch(betSlipControllerProvider);
    final auth = ref.watch(authControllerProvider);
    if (_parlayController.text.isEmpty) {
      _parlayController.text = _formatInput(controller.parlayStake);
    }
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${strings.betSlip} (${controller.selections.length})',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: controller.selections.isEmpty
                      ? null
                      : controller.clear,
                  child: Text(strings.clear),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'single', label: Text(strings.single)),
                ButtonSegment(value: 'parlay', label: Text(strings.parlay)),
              ],
              selected: {controller.mode},
              onSelectionChanged: (value) {
                controller.setMode(value.first);
                _parlayController.text = _formatInput(controller.parlayStake);
              },
            ),
          ),
          const SizedBox(height: 8),
          if (controller.lastError != null && !controller.submitting)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.brand.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                controller.lastError!,
                style: const TextStyle(
                  color: AppTheme.brand,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: controller.selections.isEmpty
                ? EmptyState(
                    title: strings.noSelection,
                    subtitle: '返回赛事页选择赔率后可在这里投注',
                    icon: Icons.receipt_long_outlined,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: controller.selections.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final selection = controller.selections[index];
                      final issue = controller.stakeIssues[selection.key];
                      final limit = controller.effectiveLimit(selection);
                      final stake = controller.stakeOf(selection.key);
                      return SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        selection.matchText,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text.rich(
                                          TextSpan(
                                            children: [
                                              TextSpan(
                                                text:
                                                    '${selection.marketText} · ${selection.displayOption} ',
                                              ),
                                              const TextSpan(
                                                text: '@ ',
                                                style: TextStyle(
                                                  color: AppTheme.brand,
                                                ),
                                              ),
                                              TextSpan(
                                                text: formatOdds(
                                                  selection.odds,
                                                ),
                                                style: const TextStyle(
                                                  color: AppTheme.brand,
                                                ),
                                              ),
                                            ],
                                          ),
                                          maxLines: 1,
                                          softWrap: false,
                                          style: const TextStyle(
                                            color: Color(0xFF2F74D0),
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                      if (selection.liveScore.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          '${strings.scoreAtBet}：${selection.liveScore}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.warning,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      controller.remove(selection.key),
                                  icon: const Icon(Icons.close, size: 18),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _stakeController(selection),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d*\.?\d{0,2}'),
                                      ),
                                    ],
                                    decoration: InputDecoration(
                                      labelText: strings.amount,
                                      isDense: true,
                                      errorText: issue == null
                                          ? null
                                          : _limitMessage(context, issue),
                                    ),
                                    onChanged: (value) {
                                      _setStake(
                                        selection,
                                        double.tryParse(value) ?? 0,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton(
                                  onPressed: () => _setMax(selection),
                                  child: const Text('最大'),
                                ),
                              ],
                            ),
                            if (limit.singleBetLimit.isFinite) ...[
                              const SizedBox(height: 6),
                              Text(
                                strings.singleStakeLimit(
                                  formatMoney(limit.singleBetLimit),
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: issue == null
                                      ? Theme.of(context).colorScheme.outline
                                      : AppTheme.brand,
                                ),
                              ),
                            ],
                            if (controller.mode == 'single') ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [100, 500, 1000]
                                    .map((delta) {
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: OutlinedButton(
                                          onPressed: () => _addStake(
                                            selection,
                                            delta.toDouble(),
                                          ),
                                          child: Text('+$delta'),
                                        ),
                                      );
                                    })
                                    .toList(growable: false),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              '${strings.potentialWin}: ${formatMoney(stake * selection.odds)}',
                              style: const TextStyle(
                                color: AppTheme.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              border: Border(top: BorderSide(color: AppTheme.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controller.mode == 'parlay')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(
                      controller: _parlayController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: '串关竞猜豆',
                        isDense: true,
                        errorText: controller.parlayIssue == null
                            ? null
                            : _limitMessage(context, controller.parlayIssue!),
                      ),
                      onChanged: (value) => controller.setParlayStake(
                        double.tryParse(value) ?? 0,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${strings.amount}: ${formatMoney(controller.totalStake)}',
                          ),
                          Text(
                            '${strings.potentialWin}: ${formatMoney(controller.totalPotentialWin)}',
                            style: const TextStyle(
                              color: AppTheme.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed:
                          controller.selections.isEmpty ||
                              controller.hasLimitIssues ||
                              controller.submitting ||
                              (auth.user?.isGuest ?? true)
                          ? null
                          : _submit,
                      child: Text(
                        controller.submitting
                            ? strings.submitting
                            : strings.placeBet,
                      ),
                    ),
                  ],
                ),
                if (auth.user?.isGuest ?? true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      strings.guestLimit,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

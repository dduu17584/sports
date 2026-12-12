import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/api_client.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/locale_switcher.dart';

class MallScreen extends ConsumerStatefulWidget {
  const MallScreen({super.key});

  @override
  ConsumerState<MallScreen> createState() => _MallScreenState();
}

class _MallScreenState extends ConsumerState<MallScreen> {
  int? _categoryId;
  bool _loading = true;
  String? _error;
  MallHome? _home;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int? categoryId}) async {
    if (categoryId != null) _categoryId = categoryId;
    setState(() {
      _loading = true;
      _error = null;
    });
    final profileFuture = ref.read(authControllerProvider).refreshProfile();
    try {
      final home = await ref
          .read(memberRepositoryProvider)
          .getMallHome(categoryId: _categoryId);
      if (mounted) setState(() => _home = home);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      await profileFuture;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = ref.watch(authControllerProvider);
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.mall,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const LocaleSwitcher(width: 84, dense: true),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${formatMoney(auth.user?.amountValue ?? _home?.beans ?? 0)} ${strings.amount}',
                      style: const TextStyle(
                        color: AppTheme.warning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loading && _home == null)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null && _home == null)
            SliverFillRemaining(
              child: ErrorState(message: _error!, onRetry: _load),
            )
          else if (_home != null) ...[
            if (_home!.banners.isNotEmpty)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 138,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: _home!.banners.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final banner = _home!.banners[index];
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          width: 300,
                          child: CachedNetworkImage(
                            imageUrl: resolveImageUrl(banner.imageUrl),
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Container(
                              color: AppTheme.surface,
                              alignment: Alignment.center,
                              child: Text(banner.title),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 56,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(strings.all),
                        selected: _categoryId == null,
                        onSelected: (_) {
                          _categoryId = null;
                          _load();
                        },
                      ),
                    ),
                    ..._home!.categories.map(
                      (category) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(category.name),
                          selected: _categoryId == category.id,
                          onSelected: (_) => _load(categoryId: category.id),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_home!.products.isEmpty)
              SliverFillRemaining(
                child: EmptyState(
                  title: strings.noProducts,
                  icon: Icons.card_giftcard_outlined,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                sliver: SliverGrid.builder(
                  itemCount: _home!.products.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.72,
                  ),
                  itemBuilder: (context, index) {
                    final product = _home!.products[index];
                    return _ProductCard(
                      product: product,
                      onTap: () => context.push(
                        '/mall/product/${product.id}',
                        extra: product,
                      ),
                    );
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class MallProductScreen extends ConsumerStatefulWidget {
  const MallProductScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  final int productId;
  final MallProduct? initialProduct;

  @override
  ConsumerState<MallProductScreen> createState() => _MallProductScreenState();
}

class _MallProductScreenState extends ConsumerState<MallProductScreen> {
  MallProduct? _product;
  MallSku? _sku;
  int _quantity = 1;
  bool _loading = false;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _remarkController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _product = widget.initialProduct;
    if (_product != null && _product!.skus.length == 1) {
      _sku = _product!.skus.first;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  int get _maxQuantity {
    final stock = _sku?.stock ?? _product?.stock ?? 0;
    final limit = _product?.limitPerOrder ?? 0;
    if (stock <= 0) return 0;
    return limit > 0 && limit < stock ? limit : stock;
  }

  Future<void> _redeem() async {
    final product = _product;
    if (product == null) return;
    if (product.skus.isNotEmpty && _sku == null) {
      _toast('请选择商品规格');
      return;
    }
    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _addressController.text.trim().isEmpty) {
      _toast('请填写收货信息');
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await ref
          .read(memberRepositoryProvider)
          .redeemMallProduct(
            product: product,
            sku: _sku,
            quantity: _quantity,
            receiverName: _nameController.text.trim(),
            receiverPhone: _phoneController.text.trim(),
            receiverAddress: _addressController.text.trim(),
            remark: _remarkController.text.trim(),
          );
      if (!mounted) return;
      await ref.read(authControllerProvider).refreshProfile();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppStrings.of(context).redeemSuccessTitle),
          content: Text(
            AppStrings.of(context)
                .redeemSuccess(result.orderNo, formatMoney(result.beans)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppStrings.of(context).confirm),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (error) {
      _toast(error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    if (product == null) {
      return const Scaffold(body: Center(child: Text('商品不存在，请返回商城重新选择')));
    }
    final image = _sku?.imageUrl.isNotEmpty == true
        ? _sku!.imageUrl
        : product.imageUrl;
    final detail = _sku?.detail.isNotEmpty == true
        ? _sku!.detail
        : product.description;
    return Scaffold(
      appBar: AppBar(title: const Text('商品详情')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _loading || _maxQuantity == 0 ? null : _redeem,
            child: Text(_loading ? '提交中…' : '确认兑换'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 1.2,
              child: CachedNetworkImage(
                imageUrl: resolveImageUrl(image),
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  color: AppTheme.surfaceHigh,
                  alignment: Alignment.center,
                  child: const Icon(Icons.image_not_supported_outlined),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            product.name,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (product.subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(product.subtitle),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '${formatMoney(_sku?.beanPrice ?? product.beanPrice)} '
                '${AppStrings.of(context).amount}',
                style: const TextStyle(
                  color: AppTheme.warning,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if ((_sku?.originalBeanPrice ?? product.originalBeanPrice) >
                  0) ...[
                const SizedBox(width: 8),
                Text(
                  formatMoney(
                    _sku?.originalBeanPrice ?? product.originalBeanPrice,
                  ),
                  style: const TextStyle(
                    decoration: TextDecoration.lineThrough,
                    color: Colors.grey,
                  ),
                ),
              ],
            ],
          ),
          if (product.skus.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('选择规格', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: product.skus
                  .map((sku) {
                    return ChoiceChip(
                      label: Text(
                        sku.specsText.isEmpty ? sku.skuCode : sku.specsText,
                      ),
                      selected: _sku?.id == sku.id,
                      onSelected: sku.stock <= 0
                          ? null
                          : (_) => setState(() {
                              _sku = sku;
                              _quantity = 1;
                            }),
                    );
                  })
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Text('兑换数量', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              IconButton(
                onPressed: _quantity <= 1
                    ? null
                    : () => setState(() => _quantity -= 1),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('$_quantity'),
              IconButton(
                onPressed: _quantity >= _maxQuantity
                    ? null
                    : () => setState(() => _quantity += 1),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          if (_maxQuantity == 0)
            const Text(
              '当前商品暂时无库存或未选择规格',
              style: TextStyle(color: AppTheme.brand),
            ),
          const SizedBox(height: 18),
          Text('收货信息', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: '收货人'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: '联系电话'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _addressController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: '收货地址'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _remarkController,
            decoration: const InputDecoration(labelText: '备注（选填）'),
          ),
          if (stripHtml(detail).isNotEmpty) ...[
            const SizedBox(height: 22),
            Text('商品详情', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              stripHtml(detail),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.65),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final MallProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CachedNetworkImage(
                imageUrl: resolveImageUrl(product.imageUrl),
                width: double.infinity,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => Container(
                  color: AppTheme.surfaceHigh,
                  alignment: Alignment.center,
                  child: const Icon(Icons.card_giftcard_outlined),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${formatMoney(product.beanPrice)} '
                    '${AppStrings.of(context).amount}',
                    style: const TextStyle(
                      color: AppTheme.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../legal/models/legal_document.dart';

/// Opened from the avatar at the top left of Home. A grid of shortcuts
/// grouped like the reference (Products & Subscriptions, Orders & Billing,
/// Rewards), then account rows and Log out. Shortcuts with no feature
/// behind them yet say so instead of doing nothing.
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  static const _background = Color(0xFFF1F4F3);

  void _comingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$feature is coming soon')));
  }

  void _back(BuildContext context) => context.canPop() ? context.pop() : context.go('/home');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        centerTitle: true,
        leading: BackButton(onPressed: () => _back(context)),
        title: const Text('Menu', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          _ShortcutSection(
            title: 'Products and Subscriptions',
            items: [
              _Shortcut('menu-products', Icons.inventory_2_outlined, 'Products',
                  () => context.push('/catalog')),
              _Shortcut('menu-subscriptions', Icons.event_repeat_outlined, 'My Subscriptions',
                  () => context.go('/subscriptions')),
              _Shortcut('menu-vacation', Icons.beach_access_outlined, 'Set Vacation',
                  () => context.go('/subscriptions')),
            ],
          ),
          _ShortcutSection(
            title: 'Orders and Billing',
            items: [
              _Shortcut('menu-orders', Icons.shopping_basket_outlined, 'My Orders',
                  () => context.push('/orders')),
              _Shortcut('menu-transactions', Icons.swap_horiz_outlined, 'Transactions',
                  () => context.push('/wallet/transactions')),
              _Shortcut('menu-monthly-bill', Icons.receipt_long_outlined, 'Monthly Bill',
                  () => _comingSoon(context, 'Monthly Bill')),
            ],
          ),
          _ShortcutSection(
            title: 'Rewards',
            items: [
              _Shortcut('menu-refer', Icons.group_add_outlined, 'Refer',
                  () => _comingSoon(context, 'Refer & earn')),
              _Shortcut('menu-offers', Icons.local_offer_outlined, 'Offer Zone',
                  () => _comingSoon(context, 'Offer Zone')),
            ],
          ),
          const SizedBox(height: 8),
          _RowGroup(
            rows: [
              _MenuRow(
                rowKey: const Key('menu-account'),
                icon: Icons.manage_accounts_outlined,
                title: 'Account & Preferences',
                subtitle: 'Address, delivery preferences',
                onTap: () => context.push('/account'),
              ),
              _MenuRow(
                rowKey: const Key('menu-wallet'),
                icon: Icons.account_balance_wallet_outlined,
                title: 'Wallet & Payments',
                subtitle: 'Add money, view balance',
                onTap: () => context.go('/wallet'),
              ),
              _MenuRow(
                rowKey: const Key('menu-legal'),
                icon: Icons.gavel_outlined,
                title: 'Legal',
                subtitle: 'Privacy, Terms & Conditions',
                onTap: () => _openLegal(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _RowGroup(
            rows: [
              _MenuRow(
                rowKey: const Key('logout-action'),
                icon: Icons.logout,
                title: 'Log out',
                destructive: true,
                onTap: () => confirmAndLogOut(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openLegal(BuildContext context) async {
    final type = await showModalBottomSheet<LegalDocumentType>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('menu-legal-terms'),
              leading: const Icon(Icons.description_outlined),
              title: const Text('Terms & Conditions'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(sheetContext).pop(LegalDocumentType.terms),
            ),
            ListTile(
              key: const Key('menu-legal-privacy'),
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy Policy'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(sheetContext).pop(LegalDocumentType.privacy),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (type != null && context.mounted) context.push('/legal/${type.slug}');
  }
}

/// "Log out?" confirmation, then [LogoutRequested]. The router's auth guard
/// takes the user back to Welcome.
Future<void> confirmAndLogOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text("You'll need to verify your number again to sign back in."),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Log out')),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    context.read<AuthBloc>().add(const LogoutRequested());
  }
}

class _Shortcut {
  const _Shortcut(this.key, this.icon, this.label, this.onTap);

  final String key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _ShortcutSection extends StatelessWidget {
  const _ShortcutSection({required this.title, required this.items});

  final String title;
  final List<_Shortcut> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: i < items.length ? _ShortcutTile(item: items[i]) : const SizedBox.shrink(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.item});

  final _Shortcut item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: Key(item.key),
      borderRadius: BorderRadius.circular(16),
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Icon(item.icon, color: theme.colorScheme.primary, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              item.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF374151),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowGroup extends StatelessWidget {
  const _RowGroup({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.rowKey,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final Key rowKey;
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive ? theme.colorScheme.error : const Color(0xFF1F2A2E);
    return InkWell(
      key: rowKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: destructive ? color : theme.colorScheme.primary, size: 26),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                    ),
                ],
              ),
            ),
            if (!destructive) Icon(Icons.chevron_right, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}

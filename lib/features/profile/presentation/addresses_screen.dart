import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/profile_repository.dart';
import '../../auth/models/delivery_address.dart';
import 'profile_refresh.dart';

/// `/profile/addresses` — the customer's saved addresses, default first.
/// Add, edit, make default, or delete (not the default: another address
/// has to become the default first, so there's always somewhere to
/// deliver).
class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  List<DeliveryAddress>? _addresses;
  bool _loadFailed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final profile = await context.read<ProfileRepository>().getMe();
      if (mounted) setState(() => _addresses = profile.addresses);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _openForm([DeliveryAddress? existing]) async {
    final changed = await context.push<bool>(
      existing == null
          ? '/profile/addresses/new'
          : '/profile/addresses/${existing.id}/edit',
      extra: existing,
    );
    if (changed == true && mounted) await _load();
  }

  Future<void> _run(
    Future<void> Function(ProfileRepository repo) action,
    String done,
  ) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action(context.read<ProfileRepository>());
      if (!mounted) return;
      refreshSignedInProfile(context);
      messenger.showSnackBar(SnackBar(content: Text(done)));
      await _load();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete(DeliveryAddress address) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete address?'),
        content: Text(address.street),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('addresses.confirmDelete'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _run((repo) => repo.deleteAddress(address.id), 'Address deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final addresses = _addresses;
    return Scaffold(
      appBar: AppBar(title: const Text('My Addresses')),
      floatingActionButton: addresses == null
          ? null
          : FloatingActionButton.extended(
              key: const Key('addresses.add'),
              onPressed: _busy ? null : () => _openForm(),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Add address'),
            ),
      body: _loadFailed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Couldn't load your addresses"),
                  TextButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            )
          : addresses == null
          ? const Center(child: CircularProgressIndicator())
          : addresses.isEmpty
          ? const Center(child: Text('No saved addresses yet'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: addresses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _AddressCard(
                address: addresses[i],
                enabled: !_busy,
                onEdit: () => _openForm(addresses[i]),
                onMakeDefault: () => _run(
                  (repo) => repo.setDefaultAddress(addresses[i].id),
                  'Default address updated',
                ),
                onDelete: () => _confirmDelete(addresses[i]),
              ),
            ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.enabled,
    required this.onEdit,
    required this.onMakeDefault,
    required this.onDelete,
  });

  final DeliveryAddress address;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onMakeDefault;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: Key('addresses.card.${address.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (address.isDefault)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Chip(
                        label: const Text('Default'),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: theme.colorScheme.primaryContainer,
                      ),
                    ),
                  Text(address.street, style: theme.textTheme.titleMedium),
                  if (address.landmark != null && address.landmark!.isNotEmpty)
                    Text(
                      'Landmark: ${address.landmark}',
                      style: theme.textTheme.bodySmall,
                    ),
                  Text(
                    address.cityStatePincode,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              key: Key('addresses.menu.${address.id}'),
              enabled: enabled,
              onSelected: (choice) => switch (choice) {
                'edit' => onEdit(),
                'default' => onMakeDefault(),
                'delete' => onDelete(),
                _ => null,
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                if (!address.isDefault)
                  const PopupMenuItem(
                    value: 'default',
                    child: Text('Make default'),
                  ),
                if (!address.isDefault)
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

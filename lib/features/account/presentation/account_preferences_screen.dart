import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../auth/data/profile_repository.dart';
import '../../auth/models/delivery_address.dart';
import '../../onboarding/data/registration_repository.dart';
import '../../profile/presentation/mobile_format.dart';
import '../bloc/account_preferences_cubit.dart';
import '../data/delivery_preferences_repository.dart';

/// Menu → Account & Preferences: profile, address, delivery slot, doorstep
/// preferences (call before delivery, ring the bell, instructions) and a
/// photo of the door for the delivery partner.
///
/// Known gap: User Service has no endpoint for delivery preferences or the
/// door photo yet, so both are kept on this device
/// ([DeliveryPreferencesRepository], [DoorPhotoStore]) and aren't yet
/// visible to delivery partners.
class AccountPreferencesScreen extends StatelessWidget {
  const AccountPreferencesScreen({this.preferencesRepository, this.photoStore, super.key});

  /// Injectable for tests; defaults to on-device storage.
  final DeliveryPreferencesRepository? preferencesRepository;
  final DoorPhotoStore? photoStore;

  static const _background = Color(0xFFF1F4F3);

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AccountPreferencesCubit(
        profiles: context.read<ProfileRepository>(),
        registration: context.read<RegistrationRepository>(),
        preferences: preferencesRepository ?? const SharedPreferencesDeliveryPreferencesRepository(),
        photos: photoStore ?? DeviceDoorPhotoStore(),
      )..load(),
      child: Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          leading: BackButton(
            onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
          title: const Text('Account & Preferences', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: BlocBuilder<AccountPreferencesCubit, AccountPreferencesState>(
          builder: (context, state) {
            switch (state.status) {
              case AccountStatus.loading:
                return const Center(child: CircularProgressIndicator());
              case AccountStatus.error:
                return _LoadError(onRetry: () => context.read<AccountPreferencesCubit>().load());
              case AccountStatus.loaded:
                return _AccountBody(state: state);
            }
          },
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Couldn't load your account"),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('account-retry'),
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _AccountBody extends StatelessWidget {
  const _AccountBody({required this.state});

  final AccountPreferencesState state;

  String _address(DeliveryAddress? a) {
    if (a == null) return 'No delivery address yet';
    return [
      a.street,
      if (a.landmark != null && a.landmark!.trim().isNotEmpty) a.landmark!,
      a.city,
      '${a.state} ${a.pincode}'.trim(),
    ].where((s) => s.trim().isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final profile = state.profile!;
    final cubit = context.read<AccountPreferencesCubit>();
    final prefs = state.preferences;
    final window = state.slot?.timeWindow ?? '6-8 AM';
    final mobile = formatIndianMobile(profile.mobile) ?? profile.mobile;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        _Card(
          children: [
            _InfoRow(
              rowKey: const Key('account-profile'),
              title: 'My Profile',
              subtitle: mobile,
              onTap: () => context.push('/profile'),
            ),
            _InfoRow(
              rowKey: const Key('account-address'),
              title: 'Address',
              subtitle: _address(profile.defaultAddress),
            ),
            _InfoRow(
              rowKey: const Key('account-slot'),
              title: 'Delivery time slot',
              subtitle: 'Morning ($window)',
            ),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Delivery Preferences'),
        const SizedBox(height: 10),
        const _PreferencesBanner(),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _PreferenceTile(
                    tileKey: const Key('pref-call-before'),
                    icon: Icons.phone_disabled_outlined,
                    activeIcon: Icons.phone_in_talk_outlined,
                    label: 'Call before delivery',
                    value: prefs.callBeforeDelivery,
                    onChanged: cubit.setCallBeforeDelivery,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _PreferenceTile(
                    tileKey: const Key('pref-ring-bell'),
                    icon: Icons.notifications_off_outlined,
                    activeIcon: Icons.notifications_active_outlined,
                    label: 'Ring the bell',
                    value: prefs.ringBell,
                    onChanged: cubit.setRingBell,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _InstructionsTile(
                    instructions: prefs.instructions,
                    onEdit: () => _editInstructions(context, prefs.instructions),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const _SectionTitle('Door Image'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _cardDecoration(),
          child: Row(
            children: [
              const Expanded(child: _SampleDoorImage()),
              const SizedBox(width: 12),
              Expanded(
                child: _DoorPhotoSlot(
                  path: prefs.doorPhotoPath,
                  busy: state.photoBusy,
                  onAdd: () => _pickPhoto(context),
                  onRemove: cubit.removeDoorPhoto,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Your delivery preferences and door photo are saved on this phone.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Future<void> _editInstructions(BuildContext context, String current) async {
    final cubit = context.read<AccountPreferencesCubit>();
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (_) => _InstructionsSheet(initial: current),
    );
    if (result != null) await cubit.setInstructions(result);
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final cubit = context.read<AccountPreferencesCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final source = await showModalBottomSheet<DoorPhotoSource>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('door-photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(sheetContext).pop(DoorPhotoSource.camera),
            ),
            ListTile(
              key: const Key('door-photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(sheetContext).pop(DoorPhotoSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;
    final ok = await cubit.pickDoorPhoto(source);
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't add the photo. Please try again.")));
    }
  }
}

BoxDecoration _cardDecoration() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.grey.shade200),
    );

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.rowKey, required this.title, required this.subtitle, this.onTap});

  final Key rowKey;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      key: rowKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600)),
                ],
              ),
            ),
            if (onTap != null) Icon(Icons.chevron_right, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      );
}

class _PreferencesBanner extends StatelessWidget {
  const _PreferencesBanner();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(colors: [Color(0xFFFFF3D6), Color(0xFFFFFFFF)]),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Help our delivery partners get your order to you smoothly.',
              style: TextStyle(fontWeight: FontWeight.w500, height: 1.35),
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.delivery_dining, size: 48, color: primary),
        ],
      ),
    );
  }
}

class _PreferenceTile extends StatelessWidget {
  const _PreferenceTile({
    required this.tileKey,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key tileKey;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return _TileFrame(
      onTap: () => onChanged(!value),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(value ? activeIcon : icon, color: value ? primary : Colors.grey.shade600, size: 22),
              const Spacer(),
              SizedBox(
                height: 28,
                child: FittedBox(
                  child: Switch(key: tileKey, value: value, onChanged: onChanged),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 13, height: 1.25)),
        ],
      ),
    );
  }
}

class _InstructionsTile extends StatelessWidget {
  const _InstructionsTile({required this.instructions, required this.onEdit});

  final String instructions;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final has = instructions.isNotEmpty;
    return _TileFrame(
      tileKey: const Key('pref-instructions'),
      onTap: onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 28,
            child: Icon(has ? Icons.sticky_note_2 : Icons.edit_note, color: has ? primary : Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          Text(
            has ? instructions : 'Add delivery instructions',
            key: const Key('pref-instructions-text'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: has ? const Color(0xFF1F2A2E) : Colors.grey.shade700,
              fontSize: 13,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _TileFrame extends StatelessWidget {
  const _TileFrame({required this.child, required this.onTap, this.tileKey});

  final Widget child;
  final VoidCallback onTap;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: tileKey,
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 6, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: child,
      ),
    );
  }
}

class _InstructionsSheet extends StatefulWidget {
  const _InstructionsSheet({required this.initial});

  final String initial;

  @override
  State<_InstructionsSheet> createState() => _InstructionsSheetState();
}

class _InstructionsSheetState extends State<_InstructionsSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  static const _suggestions = ['Leave at the door', 'Hang the bag on the door', 'Hand it to the security'];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Delivery instructions',
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('instructions-field'),
            controller: _controller,
            maxLength: 200,
            maxLines: 3,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'E.g. Leave at the door, don’t ring after 6 AM',
              border: OutlineInputBorder(),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _suggestions)
                ActionChip(
                  label: Text(s),
                  onPressed: () => setState(() {
                    _controller.text = s;
                    _controller.selection = TextSelection.collapsed(offset: s.length);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('instructions-save'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _SampleDoorImage extends StatelessWidget {
  const _SampleDoorImage();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: const Color(0xFF2B3335),
              child: const Text(
                'Sample Door Image',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFEDE7DF), Color(0xFFD9CFC2)],
                  ),
                ),
                child: const Icon(Icons.door_front_door, size: 72, color: Color(0xFF8A5A2B)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoorPhotoSlot extends StatelessWidget {
  const _DoorPhotoSlot({
    required this.path,
    required this.busy,
    required this.onAdd,
    required this.onRemove,
  });

  final String? path;
  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final photo = path;
    return AspectRatio(
      aspectRatio: 1,
      child: busy
          ? const Center(child: CircularProgressIndicator())
          : photo != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(photo),
                        key: const Key('door-photo-image'),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const ColoredBox(color: Color(0xFFEFEFEF), child: Icon(Icons.broken_image)),
                      ),
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: _PhotoAction(
                        actionKey: const Key('door-photo-change'),
                        icon: Icons.edit,
                        label: 'Change',
                        onTap: onAdd,
                      ),
                    ),
                    Positioned(
                      right: 6,
                      top: 6,
                      child: _PhotoAction(
                        actionKey: const Key('door-photo-remove'),
                        icon: Icons.delete_outline,
                        onTap: onRemove,
                      ),
                    ),
                  ],
                )
              : InkWell(
                  key: const Key('door-photo-add'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: onAdd,
                  child: CustomPaint(
                    painter: _DashedBorderPainter(color: primary.withValues(alpha: 0.6)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, color: Colors.grey.shade600, size: 28),
                          const SizedBox(height: 8),
                          // Flexible: the square is only ~120dp on a small phone.
                          Flexible(
                            child: Text(
                              'Tap to add picture of your door',
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction({required this.actionKey, required this.icon, required this.onTap, this.label});

  final Key actionKey;
  final IconData icon;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.6),
      shape: const StadiumBorder(),
      child: InkWell(
        key: actionKey,
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: label == null ? 6 : 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: Colors.white),
              if (label != null) ...[
                const SizedBox(width: 4),
                Text(label!, style: const TextStyle(color: Colors.white, fontSize: 12)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)));
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + 6, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + 4;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => oldDelegate.color != color;
}

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';

/// After a profile edit, ask AuthBloc to re-read `GET /users/me` so anything
/// reading the signed-in profile (name, default address) sees the change.
/// Best-effort: screens shown on their own (e.g. in tests) have no AuthBloc
/// above them, and that's fine.
void refreshSignedInProfile(BuildContext context) {
  try {
    context.read<AuthBloc>().add(const ProfileRefreshRequested());
  } catch (_) {
    // No AuthBloc in this tree.
  }
}

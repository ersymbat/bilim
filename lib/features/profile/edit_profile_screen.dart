import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/validators.dart';
import '../../core/theme/theme_store.dart';
import '../../repositories/account_repository.dart';
import '../../services/auth_session.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/profile_avatar.dart';
import '../../shared/widgets/state_views.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _accounts = AccountRepository();
  late final TextEditingController _name = TextEditingController(
    text: AuthSession.current?.fullName ?? '',
  );

  /// Таңдалған, бірақ әлі сақталмаған фото. «Сақтау» басылмаса, профиль өзгермейді.
  String? _pickedPath;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 88,
      );
      if (photo != null && mounted) {
        setState(() => _pickedPath = photo.path);
      }
    } catch (error) {
      if (mounted) {
        showMessage(
          context,
          'Фотоны таңдау мүмкін болмады. Галереяға рұқсатты тексеріңіз.',
        );
      }
      debugPrint('$error');
    }
  }

  Future<void> _save() async {
    final user = AuthSession.current;
    final name = _name.text.trim();
    if (user == null) return;
    if (name.isEmpty) {
      showMessage(context, 'Аты-жөнін толтырыңыз.');
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = await _accounts.saveProfile(
        user: user,
        fullName: name,
        pickedPhotoPath: _pickedPath,
      );
      // Профиль, басты бет және басқа экрандар осы мәнді тыңдайды.
      AuthSession.setUser(updated);
      if (mounted) {
        showMessage(context, 'Профиль сақталды.');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (changed == true && mounted) {
      showMessage(context, 'Құпия сөз өзгертілді.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSizes.screenPadding),
        children: [
          const AppHeader(title: 'Профильді өңдеу'),
          const SizedBox(height: 24),
          Center(
            child: Stack(
              children: [
                _pickedPath != null
                    ? CircleAvatar(
                        radius: 52,
                        backgroundImage: FileImage(File(_pickedPath!)),
                      )
                    : ProfileAvatar(
                        path: AuthSession.current?.avatarPath,
                        radius: 52,
                      ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: IconButton.filled(
                    tooltip: 'Фотоны таңдау',
                    onPressed: _saving ? null : _pickPhoto,
                    icon: const Icon(Icons.camera_alt_outlined),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Аты-жөні',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 16),
          Consumer<ThemeStore>(
            builder: (context, themeStore, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Қараңғы тақырып'),
              value: themeStore.isDark,
              onChanged: themeStore.toggleDark,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Сақталуда...' : 'Сақтау'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _saving ? null : _changePassword,
            icon: const Icon(Icons.lock_reset),
            label: const Text('Құпия сөзді өзгерту'),
          ),
        ],
      ),
    ),
  );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();
  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AccountRepository().changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Құпия сөзді өзгерту'),
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _current,
            obscureText: true,
            validator: Validators.password,
            decoration: const InputDecoration(labelText: 'Ағымдағы құпия сөз'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _next,
            obscureText: true,
            validator: Validators.newPassword,
            decoration: const InputDecoration(labelText: 'Жаңа құпия сөз'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Бас тарту'),
      ),
      FilledButton(
        onPressed: _saving ? null : _submit,
        child: const Text('Сақтау'),
      ),
    ],
  );
}

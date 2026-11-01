import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/config/app_config.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/state_views.dart';

/// Сақталған кіру бар, бірақ сервер қолжетімсіз. Кіруді өшірмей, қайталауды ұсынады.
class ReconnectScreen extends StatefulWidget {
  const ReconnectScreen({this.error, super.key});

  final Object? error;

  @override
  State<ReconnectScreen> createState() => _ReconnectScreenState();
}

class _ReconnectScreenState extends State<ReconnectScreen> {
  late Object? _error = widget.error;
  bool _isLoading = false;

  Future<void> _retry() async {
    setState(() => _isLoading = true);
    try {
      final user = await AuthService().restoreSession();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        user == null ? AppRoutes.welcome : AppRoutes.shell,
        (_) => false,
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: _isLoading
          ? const LoadingView()
          : ErrorView(
              error: _error,
              onRetry: AppConfig.problem == null ? _retry : null,
            ),
    ),
  );
}

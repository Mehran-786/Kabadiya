import 'dart:async';
import 'package:flutter/material.dart';
import '../services/realtime_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';

// The three states every list screen needs: loading, error, empty.

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(child: CircularProgressIndicator(color: AppColors.green700));
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: AppColors.red),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: AppColors.red)),
            const SizedBox(height: 16),
            OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyView({super.key, required this.text, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

// Shows loading / error / content for any Future (a plain FutureBuilder inside).
// It reloads itself (calls onRetry) the moment the database reports a change (see RealtimeService),
// so new bids, payments and status changes appear at once. The old content stays on screen while it
// reloads, so nothing blinks, and a failed reload keeps the last good data.
class FutureView<T> extends StatefulWidget {
  final Future<T> future;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;
  final bool live; // false = do not follow live changes
  const FutureView({super.key, required this.future, required this.builder, required this.onRetry, this.live = true});

  @override
  State<FutureView<T>> createState() => _FutureViewState<T>();
}

class _FutureViewState<T> extends State<FutureView<T>> {
  Timer? _debounce;
  T? _lastData;
  bool _hasData = false;
  bool _visible = true; // false while another screen covers this one
  bool _missedChange = false; // a change arrived while this screen was covered

  @override
  void initState() {
    super.initState();
    if (widget.live) RealtimeService.changes.addListener(_onChange);
  }

  @override
  void dispose() {
    RealtimeService.changes.removeListener(_onChange);
    _debounce?.cancel();
    super.dispose();
  }

  // Several changes often come together (one action writes to many tables): reload once.
  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      if (_visible) {
        widget.onRetry();
      } else {
        _missedChange = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _visible = TickerMode.valuesOf(context).enabled;
    if (_visible && _missedChange) {
      _missedChange = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onRetry();
      });
    }
    return FutureBuilder<T>(
      future: widget.future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done && !snapshot.hasError) {
          _lastData = snapshot.data as T;
          _hasData = true;
        }
        if (_hasData) return widget.builder(context, _lastData as T);
        if (snapshot.connectionState != ConnectionState.done) return const LoadingView();
        return ErrorView(message: errorText(snapshot.error!), onRetry: widget.onRetry);
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/bhasha_config.dart';
import 'bhasha_provider.dart';

/// Top-level Provider wrapper that initializes [BhashaProvider] and rebuilds
/// your subtree (typically `MaterialApp`) whenever the language or dictionary changes.
class BhashaScope extends StatefulWidget {
  final BhashaConfig? config;
  final BhashaProvider? provider;
  final Widget Function(BuildContext context, BhashaProvider bhasha) builder;

  const BhashaScope({
    super.key,
    this.config,
    this.provider,
    required this.builder,
  });

  @override
  State<BhashaScope> createState() => _BhashaScopeState();
}

class _BhashaScopeState extends State<BhashaScope> {
  BhashaProvider? _ownedProvider;

  BhashaProvider get _activeProvider {
    if (widget.provider != null) return widget.provider!;
    return _ownedProvider ??= BhashaProvider(config: widget.config);
  }

  @override
  void didUpdateWidget(covariant BhashaScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.provider == null && oldWidget.provider != null) {
      _ownedProvider = BhashaProvider(config: widget.config);
    } else if (widget.provider != null && _ownedProvider != null) {
      _ownedProvider!.dispose();
      _ownedProvider = null;
    } else if (widget.provider == null &&
        _ownedProvider != null &&
        widget.config != null &&
        !identical(widget.config, oldWidget.config)) {
      _ownedProvider!.updateConfig(widget.config!);
    }
  }

  @override
  void dispose() {
    _ownedProvider?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<BhashaProvider>.value(
      value: _activeProvider,
      child: Consumer<BhashaProvider>(
        builder: (ctx, bhasha, _) => widget.builder(ctx, bhasha),
      ),
    );
  }
}

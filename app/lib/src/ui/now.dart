import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app/services.dart';

/// Rebuilds [builder] with the current time at the top of every minute, so countdowns and
/// "now" highlights stay right without a per-second timer.
class NowBuilder extends StatefulWidget {
  const NowBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<NowBuilder> createState() => _NowBuilderState();
}

class _NowBuilderState extends State<NowBuilder> {
  Timer? _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = context.services.now();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final wait = Duration(seconds: 61 - _now.second);
    _timer = Timer(wait, () {
      if (!mounted) return;
      setState(() => _now = context.services.now());
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

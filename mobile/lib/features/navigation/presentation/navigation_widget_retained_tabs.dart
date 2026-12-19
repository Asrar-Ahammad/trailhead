import 'package:flutter/material.dart';

/// Mount each tab on first selection and preserve its navigation and scroll
/// state. Background workout recording belongs to the app-scoped tracker.
class RetainedTabs extends StatefulWidget {
  const RetainedTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<RetainedTabs> createState() => _RetainedTabsState();
}

class _RetainedTabsState extends State<RetainedTabs> {
  final _visited = <int>{};

  @override
  Widget build(BuildContext context) {
    _visited.add(widget.index);
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          TickerMode(
            enabled: i == widget.index,
            child: _visited.contains(i)
                ? widget.children[i]
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Pide la página siguiente antes de llegar al final de la lista vertical que envuelve.
class LoadMoreOnScroll extends StatelessWidget {
  const LoadMoreOnScroll({
    required this.onLoadMore,
    required this.child,
    this.distance = 600,
    super.key,
  });

  final VoidCallback onLoadMore;
  final Widget child;

  /// Píxeles que faltan para el final al pedir más.
  final double distance;

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
    onNotification: (n) {
      if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < distance) onLoadMore();
      return false;
    },
    child: child,
  );
}

/// Último elemento de una lista con más páginas. También pide la siguiente al aparecer: si lo
/// cargado no llena la pantalla no hay scroll que avise y la lista se quedaría a medias.
class LoadMoreFooter extends StatefulWidget {
  const LoadMoreFooter({required this.onLoadMore, super.key});

  final VoidCallback onLoadMore;

  @override
  State<LoadMoreFooter> createState() => _LoadMoreFooterState();
}

class _LoadMoreFooterState extends State<LoadMoreFooter> {
  void _ask() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.onLoadMore();
  });

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(LoadMoreFooter oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ask();
  }

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(24), child: LoadingView());
}

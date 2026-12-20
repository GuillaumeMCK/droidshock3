import '/common/common.dart';

/// Fades instead of building: the home page is in a [LayoutBuilder], which
/// would lay it all out on each frame.
class PulsingIcon extends HookWidget {
  const PulsingIcon(
    this.icon, {
    super.key,
    required this.from,
    required this.to,
    required this.duration,
  });

  final IconData icon;
  final Color from;
  final Color to;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final controller = useAnimationController(duration: duration);
    useEffect(() {
      controller.repeat(reverse: true);
      return null;
    }, [controller]);

    return RepaintBoundary(
      child: Stack(
        children: [
          Icon(icon, color: from, size: 21),
          FadeTransition(
            opacity: controller,
            child: Icon(icon, color: to, size: 21),
          ),
        ],
      ),
    );
  }
}

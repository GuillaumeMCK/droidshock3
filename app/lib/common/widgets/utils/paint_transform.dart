import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// An [AnimatedBuilder] that only repaints: a build inside a [LayoutBuilder]
/// lays out the page again.
class PaintTransform extends SingleChildRenderObjectWidget {
  const PaintTransform({
    super.key,
    required this.listenable,
    required this.transform,
    super.child,
  });

  final Listenable listenable;
  final Matrix4 Function() transform;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPaintTransform(listenable, transform);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderPaintTransform renderObject,
  ) => renderObject.update(listenable, transform);
}

class RenderPaintTransform extends RenderTransform {
  RenderPaintTransform(this._listenable, this._transform)
    : super(transform: _transform(), alignment: .center);

  Listenable _listenable;
  Matrix4 Function() _transform;

  void update(Listenable listenable, Matrix4 Function() transform) {
    if (attached) _listenable.removeListener(_onChange);
    _listenable = listenable;
    _transform = transform;
    if (attached) _listenable.addListener(_onChange);
    _onChange();
  }

  void _onChange() => transform = _transform();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listenable.addListener(_onChange);
    _onChange();
  }

  @override
  void detach() {
    _listenable.removeListener(_onChange);
    super.detach();
  }
}

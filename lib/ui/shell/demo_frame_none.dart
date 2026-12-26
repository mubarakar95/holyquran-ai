import 'package:flutter/widgets.dart';

/// What the device covers of the window.
EdgeInsets deviceInsets(BuildContext context) => MediaQueryData.fromView(View.of(context)).viewPadding;

class DemoFrame extends StatelessWidget {
  final GlobalKey<NavigatorState> navigator;
  final Widget child;
  const DemoFrame({super.key, required this.navigator, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

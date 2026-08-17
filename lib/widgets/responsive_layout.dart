// lib/widgets/responsive_layout.dart
import 'package:flutter/material.dart';

class ResponsiveLayout extends StatelessWidget {
  final Widget mobileBody;
  final Widget desktopBody;

  const ResponsiveLayout({
    super.key,
    required this.mobileBody,
    required this.desktopBody,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Si el ancho es mayor a 900px, cargamos el diseño de PC
        if (constraints.maxWidth > 900) {
          return desktopBody;
        } else {
          // Si es menor, cargamos el diseño original de iPhone
          return mobileBody;
        }
      },
    );
  }
}
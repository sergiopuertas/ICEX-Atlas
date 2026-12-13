import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';

/// Reserva el hueco de los botones del sistema en Android.
///
/// Desde Android 15 las apps se dibujan detrás de la barra de navegación del sistema
/// («edge-to-edge»). En los móviles con los tres botones (◁ ○ □) tapaban la parte de abajo de
/// las pantallas que no son las pestañas principales: el botón de publicar, el teclado del
/// crucigrama, el final de las listas... Aquí se reserva ese hueco para toda la app, con el
/// color de la barra de pestañas para que no se note. En iOS no hace falta: la barra de inicio
/// no tapa nada interactivo y cada pantalla ya respeta su margen.
class SystemNavInset extends StatelessWidget {
  const SystemNavInset({required this.child, this.platform, super.key});

  final Widget child;

  /// Solo para tests; por defecto, la plataforma real.
  final TargetPlatform? platform;

  @override
  Widget build(BuildContext context) {
    if ((platform ?? defaultTargetPlatform) != TargetPlatform.android) return child;
    return ColoredBox(
      color: IcexColors.card,
      child: SafeArea(top: false, child: child),
    );
  }
}

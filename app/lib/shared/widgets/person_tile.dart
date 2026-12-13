import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';

/// Fila de una persona (avatar, nombre y titular) que abre su perfil. Para listas cortas:
/// inscritos de un evento, solicitudes y miembros de un club.
class PersonTile extends StatelessWidget {
  const PersonTile(this.person, {this.subtitle, this.trailing, super.key});

  final ProfileCard person;

  /// Sustituye al titular (p. ej. el mensaje de una solicitud).
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle ?? person.headline;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Avatar.of(person),
      title: Text(person.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: sub.isEmpty ? null : Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: trailing,
      onTap: () => context.push(Routes.profile(person.slug)),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/links.dart';

/// «Información de contacto» del perfil: email, teléfono, LinkedIn y web. Tocar abre la app
/// que toca (correo, teléfono, navegador); mantener pulsado copia el dato.
class ContactSection extends StatelessWidget {
  const ContactSection({required this.contact, this.isSelf = false, super.key});

  final ContactInfo contact;
  final bool isSelf;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    if (contact.isEmpty) {
      return Text(isSelf ? l.contactEmptySelf : l.contactEmpty, style: t.bodySmall);
    }
    return Column(
      children: [
        if (contact.email case final v?)
          _ContactTile(
            key: const Key('contact-email'),
            icon: Icons.mail_outline_rounded,
            label: l.contactEmail,
            value: v,
            uri: Uri(scheme: 'mailto', path: v),
          ),
        if (contact.telefono case final v?)
          _ContactTile(
            key: const Key('contact-phone'),
            icon: Icons.phone_outlined,
            label: l.contactPhone,
            value: v,
            uri: Uri(scheme: 'tel', path: v.replaceAll(RegExp('[^0-9+]'), '')),
          ),
        if (contact.linkedin case final v?)
          _ContactTile(
            key: const Key('contact-linkedin'),
            icon: Icons.business_center_outlined,
            label: 'LinkedIn',
            value: _short(v),
            uri: Uri.tryParse(v),
          ),
        if (contact.web case final v?)
          _ContactTile(
            key: const Key('contact-web'),
            icon: Icons.language_rounded,
            label: l.contactWeb,
            value: _short(v),
            uri: Uri.tryParse(v),
          ),
      ],
    );
  }

  /// Sin «https://» ni «www.» delante: se lee mejor.
  static String _short(String url) =>
      url.replaceFirst(RegExp('^https?://', caseSensitive: false), '').replaceFirst('www.', '');
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.uri,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final Uri? uri;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(icon, color: IcexColors.primary),
      title: Text(label, style: t.labelMedium?.copyWith(color: IcexColors.mutedForeground)),
      subtitle: Text(value, style: t.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: uri == null ? null : () => unawaited(openExternalUrl(context, uri.toString())),
      onLongPress: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) showSnack(context, l.copied);
      },
    );
  }
}

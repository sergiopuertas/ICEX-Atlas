import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:share_plus/share_plus.dart';

/// Abre el menú del sistema para compartir [link] (WhatsApp, LinkedIn, Mail…). Se manda una
/// línea con [title] y el enlace: las apps pintan la vista previa a partir del enlace.
///
/// En iPad el menú sale anclado al widget de [context].
Future<void> shareLink(BuildContext context, {required Uri link, required String title}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  await SharePlus.instance.share(
    ShareParams(text: '$title\n$link', subject: title, sharePositionOrigin: origin),
  );
}

/// Copia [link] al portapapeles y lo confirma.
Future<void> copyLink(BuildContext context, Uri link) async {
  final l = AppLocalizations.of(context);
  await Clipboard.setData(ClipboardData(text: link.toString()));
  if (context.mounted) showSnack(context, l.linkCopied);
}

/// Botón de compartir para barras de título (clubs, perfiles): enlace y «Copiar enlace».
class ShareLinkButton extends StatelessWidget {
  const ShareLinkButton({required this.link, required this.title, super.key});

  final Uri link;
  final String title;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return IconButton(
      key: const Key('share-link'),
      tooltip: l.share,
      icon: const Icon(Icons.ios_share),
      onPressed: () => unawaited(showLinkShareSheet(context, link: link, title: title)),
    );
  }
}

/// Hoja con «Compartir enlace» y «Copiar enlace».
Future<void> showLinkShareSheet(
  BuildContext context, {
  required Uri link,
  required String title,
}) async {
  final l = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: Text(l.shareExternal),
            subtitle: Text(l.shareExternalHint),
            onTap: () => Navigator.pop(c, 'fuera'),
          ),
          ListTile(
            leading: const Icon(Icons.link_rounded),
            title: Text(l.copyLink),
            onTap: () => Navigator.pop(c, 'copiar'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  switch (choice) {
    case 'fuera':
      await shareLink(context, link: link, title: title);
    case 'copiar':
      await copyLink(context, link);
  }
}

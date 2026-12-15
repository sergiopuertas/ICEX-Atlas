import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/share/share_links.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/core/utils/time_ago.dart';
import 'package:icex_atlas/features/map/application/map_controller.dart';
import 'package:icex_atlas/features/map/domain/map_models.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/share_link.dart';

/// Club local: descripción, unirse/salir y próximos eventos con inscripción (aforo y lista de espera).
class ClubPage extends ConsumerWidget {
  const ClubPage({required this.clubId, super.key});

  final String clubId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final club = ref.watch(clubControllerProvider(clubId));
    final c = ref.read(clubControllerProvider(clubId).notifier);
    Future<void> guard(Future<void> f) async {
      try {
        await f;
      } on Object catch (e) {
        if (context.mounted) showSnack(context, ErrorView.messageFor(l, e));
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(club.value?.nombre ?? ''),
        actions: [
          if (club.value case final shown? when ref.watch(shareLinksProvider).enabled)
            ShareLinkButton(
              link: ref.watch(shareLinksProvider).club(shown.id),
              title: l.shareTitleClub(shown.nombre),
            ),
        ],
      ),
      body: switch (club) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            IcexCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(value.nombre, style: t.headlineSmall)),
                  Text(
                    '${value.ciudad}, ${value.pais} · ${l.clubMembers(value.miembrosCount)}',
                    style: t.bodySmall,
                  ),
                  if (value.descripcion != null) ...[
                    const SizedBox(height: 8),
                    Text(value.descripcion!, style: t.bodyLarge),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      _Pill(
                        icon: value.requiereAprobacion ? Icons.lock_outline : Icons.lock_open,
                        label: value.requiereAprobacion ? l.clubApprovalBadge : l.clubOpenBadge,
                      ),
                      if (value.isAdmin)
                        _Pill(icon: Icons.shield_outlined, label: l.clubYouAreAdmin),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _MembershipButton(club: value, onToggle: c.toggleMembership, guard: guard),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (value.isAdmin) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('club-requests'),
                      onPressed: () => context.push(Routes.clubRequests(value.id)),
                      icon: Badge.count(
                        count: value.solicitudesCount ?? 0,
                        isLabelVisible: (value.solicitudesCount ?? 0) > 0,
                        child: const Icon(Icons.person_add_alt_1_outlined),
                      ),
                      label: Text(l.clubRequests),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    key: const Key('club-edit'),
                    tooltip: l.clubEdit,
                    onPressed: () => _editClub(context, value, c, guard),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            ListTile(
              key: const Key('club-members'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.groups_outlined, color: IcexColors.primary),
              title: Text(l.clubMembersTitle),
              subtitle: value.organizadores.isEmpty
                  ? null
                  : Text(
                      '${l.clubAdmins}: ${value.organizadores.map((o) => o.nombre).join(', ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.clubMembers(value.id)),
            ),
            const SizedBox(height: 16),
            Semantics(header: true, child: Text(l.clubUpcoming, style: t.titleMedium)),
            const SizedBox(height: 8),
            if (value.proximosEventos.isEmpty) Text(l.clubNoEvents, style: t.bodyMedium),
            for (final e in value.proximosEventos)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: EventCard(event: e, onToggle: () => guard(c.toggleRegistration(e))),
              ),
          ],
        ),
        AsyncError(:final error) => ErrorView(error: error),
        _ => const LoadingView(),
      },
    );
  }
}

Future<void> _editClub(
  BuildContext context,
  Club club,
  ClubController c,
  Future<void> Function(Future<void>) guard,
) async {
  final l = AppLocalizations.of(context);
  final desc = TextEditingController(text: club.descripcion);
  var approval = club.requiereAprobacion;
  final save = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.clubEdit, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              controller: desc,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              decoration: InputDecoration(labelText: l.clubDescription),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.clubApproval),
              subtitle: Text(l.clubApprovalHelp),
              value: approval,
              onChanged: (v) => setState(() => approval = v),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.save)),
          ],
        ),
      ),
    ),
  );
  final text = desc.text;
  desc.dispose();
  if (save ?? false) await guard(c.edit(descripcion: text, requiereAprobacion: approval));
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Chip(
    visualDensity: VisualDensity.compact,
    avatar: Icon(icon, size: 16, color: IcexColors.primary),
    label: Text(label),
  );
}

/// Unirme / Solicitar unirme / Solicitud enviada (retirar) / Salir.
class _MembershipButton extends StatelessWidget {
  const _MembershipButton({required this.club, required this.onToggle, required this.guard});

  final Club club;
  final Future<void> Function({String? mensaje}) onToggle;
  final Future<void> Function(Future<void>) guard;

  Future<void> _request(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final msg = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.clubRequestDialogTitle(club.nombre)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.clubRequestDialogBody),
            const SizedBox(height: 12),
            TextField(
              key: const Key('club-request-message'),
              controller: msg,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: l.clubRequestMessage),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('club-request-send'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.clubSendRequest),
          ),
        ],
      ),
    );
    final text = msg.text.trim();
    // Se libera tras la animación de cierre del diálogo (ver dialogs.dart).
    WidgetsBinding.instance.addPostFrameCallback((_) => msg.dispose());
    if (send ?? false) await guard(onToggle(mensaje: text.isEmpty ? null : text));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (club.isMember) {
      return OutlinedButton(
        key: const Key('club-leave'),
        onPressed: () => guard(onToggle()),
        child: Text(l.clubLeave),
      );
    }
    if (club.solicitudPendiente) {
      return Row(
        children: [
          Expanded(
            child: Chip(
              avatar: const Icon(Icons.hourglass_top, size: 16),
              label: Text(l.clubRequestSent),
            ),
          ),
          TextButton(
            key: const Key('club-request-cancel'),
            onPressed: () => guard(onToggle()),
            child: Text(l.clubRequestCancel),
          ),
        ],
      );
    }
    final needsApproval = club.requiereAprobacion && club.organizadores.isNotEmpty;
    return FilledButton(
      key: const Key('club-join'),
      onPressed: needsApproval ? () => _request(context) : () => guard(onToggle()),
      child: Text(needsApproval ? l.clubRequestJoin : l.clubJoin),
    );
  }
}

class EventCard extends StatelessWidget {
  const EventCard({required this.event, required this.onToggle, super.key});

  final ClubEvent event;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final e = event;
    return IcexCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month_outlined, size: 16, color: IcexColors.primary),
              const SizedBox(width: 6),
              Text(
                eventDate(e.inicio),
                style: const TextStyle(color: IcexColors.primary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(e.titulo, style: t.titleMedium),
          if (e.lugar != null)
            Text(e.lugar == 'Online' ? l.eventOnline : e.lugar!, style: t.bodySmall),
          if (e.aforo != null) Text(l.eventSeats(e.inscritosCount, e.aforo!), style: t.bodySmall),
          const SizedBox(height: 10),
          switch (e.inscripcion) {
            Inscripcion.ninguna => FilledButton(onPressed: onToggle, child: Text(l.eventRegister)),
            Inscripcion.inscrito => Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(avatar: const Icon(Icons.check, size: 16), label: Text(l.eventRegistered)),
                TextButton(onPressed: onToggle, child: Text(l.eventCancel)),
              ],
            ),
            Inscripcion.listaEspera => Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  avatar: const Icon(Icons.hourglass_top, size: 16),
                  label: Text(l.eventWaitlist),
                ),
                TextButton(onPressed: onToggle, child: Text(l.eventCancel)),
              ],
            ),
          },
        ],
      ),
    );
  }
}

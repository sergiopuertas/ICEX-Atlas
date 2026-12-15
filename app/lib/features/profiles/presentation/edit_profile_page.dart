import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/profiles/application/profile_controller.dart';
import 'package:icex_atlas/features/profiles/data/profiles_repository.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/features/profiles/presentation/experience_widgets.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/media/avatar_cropper.dart';
import 'package:icex_atlas/shared/media/image_processing.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:image_picker/image_picker.dart';

/// Edición del perfil propio (datos, foto y trayectoria).
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  Fase _fase = Fase.activo;
  bool _saving = false;
  ProfileDetail? _me;

  /// Cuentas de la beta: pueden declarar su promoción (0 = sin promoción).
  bool _beta = false;
  int _promo = 0;
  int _initialPromo = 0;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionControllerProvider);
    _me = s is SignedIn ? s.me.profile : null;
    _beta = s is SignedIn && s.me.isBetaAccount;
    final p = _me?.card;
    _c = {
      'nombre': TextEditingController(text: p?.nombre),
      'cargo': TextEditingController(text: p?.cargo),
      'empresa': TextEditingController(text: p?.empresa),
      'pais': TextEditingController(text: p?.pais),
      'ciudad': TextEditingController(text: p?.ciudad),
      'sector': TextEditingController(text: p?.sector),
      'bio': TextEditingController(text: _me?.bio),
      'email': TextEditingController(text: _me?.contacto.email),
      'telefono': TextEditingController(text: _me?.contacto.telefono),
      'linkedin': TextEditingController(text: _me?.contacto.linkedin),
      'web': TextEditingController(text: _me?.contacto.web),
    };
    _fase = p?.fase ?? Fase.activo;
    _initialFase = _fase;
    _promo = p?.promocion ?? 0;
    _initialPromo = _promo;
    _initial = {for (final e in _c.entries) e.key: e.value.text};
    // Reconstruir solo cuando cambia «hay cambios sin guardar» (para PopScope).
    for (final c in _c.values) {
      c.addListener(_onEdit);
    }
    unawaited(_loadExperiences());
  }

  /// `me()` no trae la trayectoria: se pide el perfil completo para que aparezcan los puestos
  /// ya guardados (antes solo salían al añadir uno nuevo).
  Future<void> _loadExperiences() async {
    final me = _me;
    if (me == null) return;
    try {
      final full = await ref.read(profilesRepositoryProvider).getProfile(userId: me.card.userId);
      if (mounted) setState(() => _me = me.withExperiences(full.experiences));
    } on Object {
      // Sin red se queda la lista que hubiera; al guardar un puesto llega la completa.
    }
  }

  /// La página del perfil propio sigue en la pila: que muestre los cambios al volver.
  void _profileChanged() {
    final me = _me;
    if (me != null) ref.invalidate(profileControllerProvider(me.card.slug));
    unawaited(ref.read(sessionControllerProvider.notifier).refreshMe());
  }

  bool _wasDirty = false;

  void _onEdit() {
    final d = _dirty;
    if (d != _wasDirty) setState(() => _wasDirty = d);
  }

  late final Map<String, String> _initial;
  late final Fase _initialFase;

  bool get _dirty =>
      _fase != _initialFase ||
      _promo != _initialPromo ||
      _c.entries.any((e) => e.value.text != _initial[e.key]);

  Future<void> _confirmLeave() async {
    final l = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.unsavedChangesTitle),
        content: Text(l.unsavedChangesBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.keepEditing)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.discard)),
        ],
      ),
    );
    if ((discard ?? false) && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final l = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      await ref
          .read(profilesRepositoryProvider)
          .updateMyProfile(
            ProfileUpdate(
              nombre: _c['nombre']!.text,
              cargo: _c['cargo']!.text,
              empresa: _c['empresa']!.text,
              fase: _fase,
              pais: _c['pais']!.text,
              ciudad: _c['ciudad']!.text,
              sector: _c['sector']!.text,
              bio: _c['bio']!.text,
            ),
          );
      if (ContactInfo.fields.any((k) => _c[k]!.text != _initial[k])) {
        await ref
            .read(profilesRepositoryProvider)
            .setMyContact(
              email: _c['email']!.text,
              telefono: _c['telefono']!.text,
              linkedin: _c['linkedin']!.text,
              web: _c['web']!.text,
            );
      }
      if (_beta && _promo != _initialPromo) {
        await ref.read(profilesRepositoryProvider).setMyPromocion(_promo);
      }
      await ref.read(sessionControllerProvider.notifier).refreshMe();
      if (mounted) {
        showSnack(context, l.saved);
        context.pop();
      }
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePhoto() async {
    final l = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l.photoFromGallery),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l.photoFromCamera),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    // Sin maxWidth: el selector de Android conserva el EXIF al reducir y la foto salía girada.
    final f = await ImagePicker().pickImage(source: source, requestFullMetadata: false);
    if (f == null || !mounted) return;
    try {
      final normalized = await normalizeImage(await f.readAsBytes());
      if (!mounted) return;
      final cropped = await showAvatarCropper(context, normalized);
      if (cropped == null || !mounted) return;
      final p = await ref.read(profilesRepositoryProvider).uploadAvatar(cropped);
      if (mounted) setState(() => _me = _me?.copyWith(card: p.card) ?? p);
      _profileChanged();
    } on ImageDecodeException {
      if (mounted) showSnack(context, l.imageUnreadable);
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, e));
    }
  }

  /// Añade un puesto o edita [initial].
  Future<void> _editExperience([Experience? initial]) async {
    final l = AppLocalizations.of(context);
    final e = await showExperienceEditor(
      context,
      initial: initial,
      onDelete: initial == null ? null : () => unawaited(_deleteExperience(initial)),
    );
    if (e == null || !mounted) return;
    try {
      final p = await ref
          .read(profilesRepositoryProvider)
          .upsertExperience(
            id: initial?.id ?? ref.read(idGeneratorProvider).next(),
            empresa: e.empresa,
            cargo: e.cargo,
            desde: e.desde,
            hasta: e.hasta,
          );
      if (mounted) setState(() => _me = _me?.withExperiences(p.experiences) ?? p);
      _profileChanged();
    } on Object catch (err) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, err));
    }
  }

  Future<void> _deleteExperience(Experience e) async {
    final l = AppLocalizations.of(context);
    final me = _me;
    if (me == null) return;
    // Optimista: desaparece al momento; si falla, se restaura.
    setState(() => _me = me.withExperiences(me.experiences.where((x) => x.id != e.id).toList()));
    try {
      await ref.read(profilesRepositoryProvider).deleteExperience(e.id);
      _profileChanged();
    } on Object catch (err) {
      if (!mounted) return;
      setState(() => _me = me);
      showSnack(context, ErrorView.messageFor(l, err));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final me = _me;
    if (me == null) return const Scaffold(body: LoadingView());
    final scaffold = _buildScaffold(context, l, me);
    return PopScope(
      canPop: _saving || !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeave());
      },
      child: scaffold,
    );
  }

  Widget _buildScaffold(BuildContext context, AppLocalizations l, ProfileDetail me) {
    // Lo más reciente primero, como en el perfil.
    final experiences = [...me.experiences]..sort((a, b) => b.desde.compareTo(a.desde));
    String? required(String? v) => (v ?? '').trim().isEmpty ? l.requiredField : null;
    Widget field(
      String key,
      String label, {
      int lines = 1,
      String? Function(String?)? validator,
      TextInputType? keyboard,
      IconData? icon,
      String? helper,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: Key('edit-$key'),
        controller: _c[key],
        minLines: lines,
        maxLines: lines == 1 ? 1 : 8,
        validator: validator,
        keyboardType: keyboard,
        autocorrect: keyboard == null,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          prefixIcon: icon == null ? null : Icon(icon),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.profileEdit),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white60,
            ),
            onPressed: _saving ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  Avatar.of(me.card, size: 96, ring: true),
                  TextButton.icon(
                    onPressed: _changePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(l.changePhoto),
                  ),
                ],
              ),
            ),
            field('nombre', l.fieldName, validator: required),
            field('cargo', l.fieldRole),
            field('empresa', l.fieldCompany),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<Fase>(
                initialValue: _fase,
                decoration: InputDecoration(labelText: l.fieldPhase),
                items: [
                  for (final f in Fase.values) DropdownMenuItem(value: f, child: Text(f.label)),
                ],
                onChanged: (f) => setState(() => _fase = f ?? _fase),
              ),
            ),
            if (_beta)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<int>(
                  key: const Key('edit-promo'),
                  initialValue: _promo,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l.editPromo, helperText: l.editPromoHelp),
                  items: [
                    DropdownMenuItem(value: 0, child: Text(l.authPromoNone)),
                    for (var p = currentPromocion(); p >= 1; p--)
                      DropdownMenuItem(value: p, child: Text('$pª promoción')),
                  ],
                  onChanged: (v) => setState(() => _promo = v ?? 0),
                ),
              ),
            field('pais', l.fieldCountry),
            field('ciudad', l.fieldCity),
            field('sector', l.fieldSector),
            field('bio', l.fieldBio, lines: 4),
            const SizedBox(height: 8),
            Text(l.contactTitle, style: Theme.of(context).textTheme.titleMedium),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 12),
              child: Text(l.contactPrivacyHint, style: Theme.of(context).textTheme.bodySmall),
            ),
            field(
              'email',
              l.contactEmail,
              keyboard: TextInputType.emailAddress,
              icon: Icons.mail_outline_rounded,
              validator: (v) => ContactValidators.email(v) ? null : l.contactInvalidEmail,
            ),
            field(
              'telefono',
              l.contactPhone,
              keyboard: TextInputType.phone,
              icon: Icons.phone_outlined,
              validator: (v) => ContactValidators.phone(v) ? null : l.contactInvalidPhone,
            ),
            field(
              'linkedin',
              'LinkedIn',
              keyboard: TextInputType.url,
              icon: Icons.business_center_outlined,
              helper: l.contactLinkedinHint,
              validator: (v) => ContactValidators.linkedin(v) ? null : l.contactInvalidLinkedin,
            ),
            field(
              'web',
              l.contactWeb,
              keyboard: TextInputType.url,
              icon: Icons.language_rounded,
              validator: (v) => ContactValidators.web(v) ? null : l.contactInvalidWeb,
            ),
            const SizedBox(height: 8),
            Text(l.profileTrajectory, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (experiences.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(l.experienceEmpty, style: Theme.of(context).textTheme.bodySmall),
              ),
            for (final (i, e) in experiences.indexed)
              ExperienceTile(
                e,
                key: ValueKey(e.id),
                last: i == experiences.length - 1,
                onTap: () => _editExperience(e),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('exp-edit-${e.id}'),
                      tooltip: l.editExperience,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _editExperience(e),
                    ),
                    IconButton(
                      tooltip: l.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deleteExperience(e),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('exp-add'),
              onPressed: _editExperience,
              icon: const Icon(Icons.add),
              label: Text(l.addExperience),
            ),
          ],
        ),
      ),
    );
  }
}

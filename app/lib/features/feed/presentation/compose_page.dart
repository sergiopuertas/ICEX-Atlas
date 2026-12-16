import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/sound/ui_sounds.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/feed/application/feed_controller.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/feed/presentation/mention_field.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/media/image_processing.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/badges.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/mention_text.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

/// Cómo se abre el compositor (tipo preseleccionado, abrir la galería, publicación citada).
class ComposeArgs {
  const ComposeArgs({this.tipo, this.pickImage = false, this.shared, this.text});

  final PostTipo? tipo;
  final bool pickImage;
  final SharedPost? shared;

  /// Texto inicial (p. ej. el resultado de un pasatiempo, que se puede editar antes de publicar).
  final String? text;
}

/// Crear publicación a pantalla completa (como LinkedIn o Instagram).
///
/// Sustituye al campo de texto incrustado en el feed: allí el teclado tapaba el contenido,
/// el texto largo quedaba en una caja de pocas líneas y era fácil perder lo escrito al hacer
/// scroll. Aquí hay espacio, una barra de herramientas sobre el teclado y aviso al descartar.
class ComposePage extends ConsumerStatefulWidget {
  // ignore: prefer_const_constructors_in_immutables (recibe `extra` del router, no constante)
  ComposePage({Object? initial, super.key})
    : args = initial is ComposeArgs ? initial : const ComposeArgs();

  final ComposeArgs args;

  @override
  ConsumerState<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends ConsumerState<ComposePage> {
  static const _maxLength = 5000;

  late final _text = MentionTextController(text: widget.args.text);
  late PostTipo _tipo = widget.args.tipo ?? PostTipo.general;
  Uint8List? _image;

  // Eventos, ofertas y novedades de la asociación.
  final _titulo = TextEditingController();
  final _lugar = TextEditingController();
  final _plazas = TextEditingController();
  DateTime? _fecha;
  bool _signup = true;
  bool _busy = false;
  String? _pendingId; // reutilizado en reintentos → idempotencia

  @override
  void initState() {
    super.initState();
    _text.addListener(_onText);
    _titulo.addListener(_onText);
    // La cuenta de la asociación publica novedades por defecto (salen a todo el mundo).
    if (widget.args.tipo == null && !_isShare && _isAssociation) _tipo = PostTipo.novedadOficial;
    if (widget.args.pickImage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickImage());
    }
  }

  void _onText() => setState(() {});

  @override
  void dispose() {
    _text.dispose();
    _titulo.dispose();
    _lugar.dispose();
    _plazas.dispose();
    super.dispose();
  }

  bool get _isShare => widget.args.shared != null;

  bool get _dirty =>
      _text.text.trim().isNotEmpty || _titulo.text.trim().isNotEmpty || _image != null;

  /// Eventos, ofertas y novedades llevan título.
  bool get _needsTitle => !_isShare && (_tipo.isActivity || _tipo == PostTipo.novedadOficial);

  bool get _canPublish {
    if (_busy) return false;
    if (_isShare) return true;
    if (_text.text.trim().isEmpty) return false;
    if (_needsTitle && _titulo.text.trim().isEmpty) return false;
    return _tipo != PostTipo.evento || _fecha != null;
  }

  ActivityDetails? get _activity {
    if (!_needsTitle) return null;
    final activity = _tipo.isActivity;
    return (
      titulo: _titulo.text.trim(),
      fechaInicio: activity ? _fecha : null,
      lugar: activity ? _lugar.text.trim() : null,
      plazas: activity && _signup ? int.tryParse(_plazas.text.trim()) : null,
      inscripcion: activity && _signup,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _fecha ?? DateTime(now.year, now.month, now.day + 7, 19);
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (!mounted) return;
    setState(() => _fecha = DateTime(d.year, d.month, d.day, t?.hour ?? 19, t?.minute ?? 0));
  }

  Future<void> _pickImage() async {
    // Giramos según el EXIF, reducimos y recomprimimos en el dispositivo: el servidor quita
    // el EXIF (ubicación) y con él la orientación, y la foto salía de lado.
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (file == null) return;
    try {
      final bytes = await normalizeImage(await file.readAsBytes());
      if (mounted) setState(() => _image = bytes);
    } on ImageDecodeException {
      if (mounted) showSnack(context, AppLocalizations.of(context).imageUnreadable);
    }
  }

  Future<void> _publish() async {
    final l = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      _pendingId ??= ref.read(idGeneratorProvider).next();
      final texto = _text.encodedText(_text.text.trim());
      await ref
          .read(feedControllerProvider(ref.read(feedScopeSelectionProvider)).notifier)
          .publish(
            texto: texto.isEmpty && _isShare ? l.shareDefaultText : texto,
            tipo: _tipo,
            image: _image,
            id: _pendingId,
            compartidoDe: widget.args.shared?.id,
            activity: _activity,
          );
      ref.read(uiSoundsProvider).play(UiSound.success);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, ErrorView.messageFor(l, e));
      }
    }
  }

  Future<bool> _confirmDiscard() async {
    final l = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.composeDiscardTitle),
        content: Text(l.composeDiscardBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.keepEditing)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.discard)),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _pickType() async {
    final t = await showModalBottomSheet<PostTipo>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final tipo in [
              if (_isAssociation) PostTipo.novedadOficial,
              ...PostTipo.publicables,
            ])
              ListTile(
                leading: Icon(PostTypeBadge.describe(tipo).$1, color: IcexColors.primary),
                title: Text(PostTypeBadge.describe(tipo).$2),
                trailing: tipo == _tipo ? const Icon(Icons.check, color: IcexColors.primary) : null,
                onTap: () => Navigator.pop(c, tipo),
              ),
          ],
        ),
      ),
    );
    if (t != null && mounted) setState(() => _tipo = t);
  }

  List<Widget> _activityFields(AppLocalizations l, TextTheme t) {
    final activity = _tipo.isActivity;
    final f = DateFormat("EEE d 'de' MMMM · HH:mm", 'es');
    return [
      const SizedBox(height: 12),
      TextField(
        key: const Key('composer-title'),
        controller: _titulo,
        maxLength: 160,
        textCapitalization: TextCapitalization.sentences,
        style: t.titleMedium,
        decoration: InputDecoration(
          labelText: switch (_tipo) {
            PostTipo.evento => l.composeEventTitle,
            PostTipo.oportunidadLaboral => l.composeOfferTitle,
            _ => l.composeNewsTitle,
          },
        ),
      ),
      if (activity) ...[
        if (_tipo == PostTipo.evento) ...[
          OutlinedButton.icon(
            key: const Key('composer-date'),
            onPressed: _busy ? null : _pickDate,
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.event_outlined),
            label: Text(_fecha == null ? l.composeEventDate : f.format(_fecha!)),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          key: const Key('composer-place'),
          controller: _lugar,
          maxLength: 200,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _tipo == PostTipo.evento ? l.composeEventPlace : l.composeOfferPlace,
            prefixIcon: const Icon(Icons.place_outlined),
          ),
        ),
        SwitchListTile(
          key: const Key('composer-signup'),
          contentPadding: EdgeInsets.zero,
          title: Text(l.composeAllowSignup),
          subtitle: Text(
            _tipo == PostTipo.evento ? l.composeAllowSignupEvent : l.composeAllowSignupOffer,
          ),
          value: _signup,
          onChanged: _busy ? null : (v) => setState(() => _signup = v),
        ),
        if (_signup)
          TextField(
            key: const Key('composer-seats'),
            controller: _plazas,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: l.composeSeats,
              helperText: l.composeSeatsHelp,
              prefixIcon: const Icon(Icons.event_seat_outlined),
            ),
          ),
      ],
    ];
  }

  /// La cuenta de la asociación (rol admin) puede publicar novedades oficiales.
  bool get _isAssociation {
    final s = ref.read(sessionControllerProvider);
    return s is SignedIn && s.me.isAdmin;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final session = ref.watch(sessionControllerProvider);
    final me = session is SignedIn ? session.me.profile.card : null;
    final remaining = _maxLength - _text.text.length;

    return PopScope(
      canPop: !_dirty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) Navigator.of(context).pop(false);
      },
      child: Scaffold(
        backgroundColor: IcexColors.card,
        appBar: AppBar(
          leading: IconButton(
            tooltip: l.close,
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(_isShare ? l.shareInNetwork : l.composeTitle),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                key: const Key('composer-publish'),
                onPressed: _canPublish ? _publish : null,
                // Sobre la barra roja: botón blanco con texto rojo.
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  backgroundColor: Colors.white,
                  foregroundColor: IcexColors.primary,
                  disabledBackgroundColor: Colors.white.withValues(alpha: 0.35),
                  disabledForegroundColor: Colors.white,
                ),
                child: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: IcexColors.primary),
                      )
                    : Text(l.composerPublish),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  if (me != null)
                    Row(
                      children: [
                        Avatar.of(me, ring: true),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(me.nombre, style: t.titleSmall),
                              const SizedBox(height: 4),
                              if (!_isShare)
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _busy ? null : _pickType,
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(color: IcexColors.border),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          PostTypeBadge.describe(_tipo).$1,
                                          size: 16,
                                          color: IcexColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          PostTypeBadge.describe(_tipo).$2,
                                          style: t.labelLarge?.copyWith(fontSize: 13),
                                        ),
                                        const Icon(Icons.arrow_drop_down, size: 20),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  if (_needsTitle) ..._activityFields(l, t),
                  TextField(
                    key: const Key('composer-text'),
                    controller: _text,
                    autofocus: !widget.args.pickImage,
                    minLines: 5,
                    maxLines: null,
                    maxLength: _maxLength,
                    buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                        null,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    style: t.bodyLarge?.copyWith(fontSize: 17),
                    decoration: InputDecoration(
                      hintText: _isShare
                          ? l.shareInNetworkHint
                          : switch (_tipo) {
                              PostTipo.evento => l.composeEventHint,
                              PostTipo.oportunidadLaboral => l.composeOfferHint,
                              PostTipo.novedadOficial => l.composeNewsHint,
                              _ => l.composeHint,
                            },
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                  if (widget.args.shared case final s?)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: IcexColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Avatar.of(s.autor, size: 24),
                              const SizedBox(width: 8),
                              Expanded(child: Text(s.autor.nombre, style: t.titleSmall)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          MentionText(s.texto, maxLines: 5, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  if (_image != null)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(_image!, width: double.infinity, fit: BoxFit.cover),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black54,
                              foregroundColor: Colors.white,
                            ),
                            tooltip: l.removePhoto,
                            onPressed: _busy ? null : () => setState(() => _image = null),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            // «@»: socios y clubs para mencionar, encima de la barra.
            if (_text.activeQuery case final q?)
              MentionSuggestionsPanel(query: q.query, onPick: _text.insertMention),
            // Barra de herramientas pegada al teclado.
            DecoratedBox(
              decoration: const BoxDecoration(
                color: IcexColors.card,
                border: Border(top: BorderSide(color: IcexColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        key: const Key('composer-mention'),
                        tooltip: l.mentionSomeone,
                        onPressed: _busy ? null : _text.startMention,
                        icon: const Icon(Icons.alternate_email_rounded, color: IcexColors.primary),
                      ),
                      if (!_isShare) ...[
                        IconButton(
                          tooltip: l.composerPhoto,
                          onPressed: _busy ? null : _pickImage,
                          icon: const Icon(Icons.image_outlined, color: IcexColors.primary),
                        ),
                        IconButton(
                          tooltip: l.composerOffer,
                          isSelected: _tipo == PostTipo.oportunidadLaboral,
                          onPressed: _busy
                              ? null
                              : () => setState(() => _tipo = PostTipo.oportunidadLaboral),
                          icon: const Icon(Icons.work_outline),
                        ),
                        IconButton(
                          tooltip: PostTypeBadge.describe(PostTipo.evento).$2,
                          isSelected: _tipo == PostTipo.evento,
                          onPressed: _busy ? null : () => setState(() => _tipo = PostTipo.evento),
                          icon: const Icon(Icons.calendar_month_outlined),
                        ),
                        IconButton(
                          tooltip: PostTypeBadge.describe(PostTipo.logro).$2,
                          isSelected: _tipo == PostTipo.logro,
                          onPressed: _busy ? null : () => setState(() => _tipo = PostTipo.logro),
                          icon: const Icon(Icons.emoji_events_outlined),
                        ),
                      ],
                      const Spacer(),
                      if (remaining < 500)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '$remaining',
                            style: t.bodySmall?.copyWith(
                              color: remaining < 100
                                  ? IcexColors.destructive
                                  : IcexColors.mutedForeground,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

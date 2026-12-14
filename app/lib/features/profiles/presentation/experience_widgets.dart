import 'package:flutter/material.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:intl/intl.dart';

/// Trayectoria: la línea de tiempo del perfil y el formulario para añadir o editar un puesto.

/// Duración legible de un puesto («2 años y 3 meses», «8 meses»). Cuenta el mes de inicio,
/// como LinkedIn: de enero a marzo son 3 meses.
String experienceDuration(AppLocalizations l, DateTime desde, DateTime? hasta, {DateTime? now}) {
  final end = hasta ?? now ?? DateTime.now();
  final months = (end.year - desde.year) * 12 + end.month - desde.month + 1;
  if (months <= 0) return '';
  final y = months ~/ 12;
  final m = months % 12;
  if (y == 0) return l.durationMonths(m);
  if (m == 0) return l.durationYears(y);
  return l.durationYearsMonths(y, m);
}

/// Puesto en la línea de tiempo (icono + línea vertical que une los puestos).
class ExperienceTile extends StatelessWidget {
  const ExperienceTile(this.e, {required this.last, this.trailing, this.onTap, super.key});

  final Experience e;
  final bool last;

  /// Acciones (p. ej. borrar) a la derecha, en la edición del perfil.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = DateFormat('MMM y', 'es');
    final t = Theme.of(context).textTheme;
    final duration = experienceDuration(l, e.desde, e.hasta);
    final dates =
        '${f.format(e.desde)} – ${e.hasta == null ? l.profileCurrent : f.format(e.hasta!)}'
        '${duration.isEmpty ? '' : ' · $duration'}';
    final row = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: e.isCurrent
                      ? IcexColors.primary.withValues(alpha: 0.08)
                      : IcexColors.muted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.business_center_outlined,
                  size: 20,
                  color: e.isCurrent ? IcexColors.primary : IcexColors.mutedForeground,
                ),
              ),
              if (!last)
                const Expanded(
                  child: VerticalDivider(width: 40, thickness: 1, color: IcexColors.border),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.cargo, style: t.titleSmall),
                  Text(e.empresa, style: t.bodyMedium),
                  const SizedBox(height: 2),
                  Text(dates, style: t.bodySmall),
                ],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: row);
  }
}

/// Datos de un puesto introducidos en [showExperienceEditor].
typedef ExperienceDraft = ({String cargo, String empresa, DateTime desde, DateTime? hasta});

/// Hoja para añadir un puesto o editar [initial]. Devuelve `null` si se cancela.
///
/// Con [onDelete] (solo al editar) aparece «Eliminar puesto»: cierra la hoja y lo llama.
Future<ExperienceDraft?> showExperienceEditor(
  BuildContext context, {
  Experience? initial,
  VoidCallback? onDelete,
}) => showModalBottomSheet<ExperienceDraft>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _ExperienceEditor(initial: initial, onDelete: initial == null ? null : onDelete),
);

class _ExperienceEditor extends StatefulWidget {
  const _ExperienceEditor({this.initial, this.onDelete});

  final Experience? initial;
  final VoidCallback? onDelete;

  @override
  State<_ExperienceEditor> createState() => _ExperienceEditorState();
}

class _ExperienceEditorState extends State<_ExperienceEditor> {
  late final _cargo = TextEditingController(text: widget.initial?.cargo);
  late final _empresa = TextEditingController(text: widget.initial?.empresa);
  late DateTime _desde = widget.initial?.desde ?? DateTime(DateTime.now().year);
  late DateTime? _hasta = widget.initial?.hasta;
  late bool _current = widget.initial?.isCurrent ?? true;

  @override
  void initState() {
    super.initState();
    // Reconstruye para habilitar «Guardar» solo con los campos obligatorios.
    _cargo.addListener(_changed);
    _empresa.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _cargo.dispose();
    _empresa.dispose();
    super.dispose();
  }

  bool get _datesOk => _current || (_hasta != null && !_hasta!.isBefore(_desde));

  bool get _valid => _cargo.text.trim().isNotEmpty && _empresa.text.trim().isNotEmpty && _datesOk;

  Future<DateTime?> _pick(DateTime initial, {DateTime? first}) => showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first ?? DateTime(1970),
    lastDate: DateTime.now(),
    initialDatePickerMode: DatePickerMode.year,
  );

  Future<void> _pickDesde() async {
    final d = await _pick(_desde);
    if (d == null || !mounted) return;
    setState(() {
      _desde = DateTime(d.year, d.month);
      if (_hasta != null && _hasta!.isBefore(_desde)) _hasta = null;
    });
  }

  Future<void> _pickHasta() async {
    final d = await _pick(_hasta ?? DateTime.now(), first: _desde);
    if (d != null && mounted) setState(() => _hasta = DateTime(d.year, d.month));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = DateFormat('MMMM y', 'es');
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.initial == null ? l.addExperience : l.editExperience, style: t.titleLarge),
          const SizedBox(height: 16),
          TextField(
            key: const Key('exp-cargo'),
            controller: _cargo,
            autofocus: widget.initial == null,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: l.fieldRole),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('exp-empresa'),
            controller: _empresa,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l.fieldCompany),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('exp-current'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.experienceCurrent),
            value: _current,
            onChanged: (v) => setState(() => _current = v),
          ),
          Row(
            children: [
              Expanded(
                child: _DateButton(
                  label: l.fieldFrom,
                  value: f.format(_desde),
                  onPressed: _pickDesde,
                ),
              ),
              if (!_current) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: _DateButton(
                    key: const Key('exp-hasta'),
                    label: l.fieldTo,
                    value: _hasta == null ? l.choose : f.format(_hasta!),
                    onPressed: _pickHasta,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('exp-save'),
            onPressed: _valid
                ? () => Navigator.of(context).pop<ExperienceDraft>((
                    cargo: _cargo.text.trim(),
                    empresa: _empresa.text.trim(),
                    desde: _desde,
                    hasta: _current ? null : _hasta,
                  ))
                : null,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(l.save),
          ),
          if (widget.onDelete case final onDelete?) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              key: const Key('exp-delete'),
              style: TextButton.styleFrom(foregroundColor: IcexColors.destructive),
              onPressed: () {
                Navigator.of(context).pop();
                onDelete();
              },
              icon: const Icon(Icons.delete_outline),
              label: Text(l.deleteExperience),
            ),
          ],
        ],
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({required this.label, required this.value, required this.onPressed, super.key});

  final String label;
  final String value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        Text(value, overflow: TextOverflow.ellipsis),
      ],
    ),
  );
}

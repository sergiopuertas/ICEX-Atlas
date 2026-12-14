import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/map/application/map_controller.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:latlong2/latlong.dart';

/// Crear un club: nombre, ciudad, país, descripción, si pide aprobación y su punto en el mapa.
/// Quien lo crea queda como admin.
class CreateClubPage extends ConsumerStatefulWidget {
  const CreateClubPage({super.key});

  @override
  ConsumerState<CreateClubPage> createState() => _CreateClubPageState();
}

class _CreateClubPageState extends ConsumerState<CreateClubPage> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _ciudad = TextEditingController();
  final _pais = TextEditingController();
  final _descripcion = TextEditingController();
  bool _approval = true;
  LatLng? _point;
  bool _busy = false;
  String? _pendingId; // mismo id en los reintentos → no se duplica el club

  @override
  void dispose() {
    for (final c in [_nombre, _ciudad, _pais, _descripcion]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    final l = AppLocalizations.of(context);
    if (!(_form.currentState?.validate() ?? false)) return;
    final point = _point;
    if (point == null) {
      showSnack(context, l.clubLocationMissing);
      return;
    }
    setState(() => _busy = true);
    try {
      _pendingId ??= ref.read(idGeneratorProvider).next();
      final club = await ref.read(clubsRepositoryProvider).create(_pendingId!, (
        nombre: _nombre.text.trim(),
        ciudad: _ciudad.text.trim(),
        pais: _pais.text.trim(),
        lat: point.latitude,
        lng: point.longitude,
        descripcion: _descripcion.text.trim(),
        requiereAprobacion: _approval,
      ));
      ref.invalidate(clubsListProvider);
      if (mounted) context.pushReplacement(Routes.club(club.id));
    } on Object catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, ErrorView.messageFor(l, e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final env = ref.watch(appEnvProvider);
    String? required(String? v) => (v ?? '').trim().isEmpty ? l.requiredField : null;
    String? name(String? v) => (v ?? '').trim().length < 3 ? l.requiredField : null;
    Widget field(
      String key,
      TextEditingController c,
      String label, {
      String? Function(String?)? validator,
      int lines = 1,
      int? max,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: Key(key),
        controller: c,
        validator: validator,
        minLines: lines,
        maxLines: lines == 1 ? 1 : 6,
        maxLength: max,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.clubCreate)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l.clubCreateHelp, style: t.bodyMedium),
            const SizedBox(height: 16),
            field('club-name', _nombre, l.clubName, validator: name, max: 120),
            field('club-city', _ciudad, l.clubCity, validator: required),
            field('club-country', _pais, l.clubCountry, validator: required),
            field('club-description', _descripcion, l.clubDescription, lines: 3, max: 2000),
            SwitchListTile(
              key: const Key('club-approval'),
              contentPadding: EdgeInsets.zero,
              title: Text(l.clubApproval),
              subtitle: Text(l.clubApprovalHelp),
              value: _approval,
              onChanged: (v) => setState(() => _approval = v),
            ),
            const SizedBox(height: 8),
            Text(l.clubLocation, style: t.titleSmall),
            Text(l.clubLocationHelp, style: t.bodySmall),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 240,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: const LatLng(40.4168, -3.7038),
                    initialZoom: 3,
                    onTap: (_, p) => setState(() => _point = p),
                  ),
                  children: [
                    if (env.mapTileUrl.isNotEmpty)
                      TileLayer(
                        urlTemplate: env.mapTileUrl,
                        userAgentPackageName: 'es.icexalumni.atlas',
                      ),
                    if (_point != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _point!,
                            width: 40,
                            height: 40,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_on,
                              size: 40,
                              color: IcexColors.primary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('club-create-submit'),
              onPressed: _busy ? null : _create,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(l.clubCreate),
            ),
          ],
        ),
      ),
    );
  }
}

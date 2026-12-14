import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/map/application/map_controller.dart';
import 'package:icex_atlas/features/map/data/map_repository.dart';
import 'package:icex_atlas/features/map/domain/map_models.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/avatar.dart';
import 'package:icex_atlas/shared/widgets/badges.dart';
import 'package:icex_atlas/shared/widgets/brand.dart';
import 'package:icex_atlas/shared/widgets/common.dart';
import 'package:icex_atlas/shared/widgets/links.dart';
import 'package:latlong2/latlong.dart';

/// Mapa mundial con alumni y clubs agrupados por zoom (clusters con número calculados en SQL).
/// Teselas OpenStreetMap por defecto, configurables con MAP_TILE_URL (ver docs/runbook.md).
class MapPage extends ConsumerStatefulWidget {
  const MapPage({super.key});

  @override
  ConsumerState<MapPage> createState() => _MapPageState();
}

class _MapPageState extends ConsumerState<MapPage> {
  final _map = MapController();

  void _onCamera(MapCamera c) {
    final b = c.visibleBounds;
    ref
        .read(mapViewControllerProvider.notifier)
        .onCamera(
          c.zoom.round(),
          Bounds(west: b.west, south: b.south, east: b.east, north: b.north),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final env = ref.watch(appEnvProvider);
    final s = ref.watch(mapViewControllerProvider);
    final maxCount = s.data.clusters.fold<int>(1, (m, c) => c.count > m ? c.count : m);
    final me = s.data.me;
    // A zoom de mundo los grupos salen de una rejilla precalculada: tu ficha no se repite.
    final clusters = [
      for (final c in s.data.clusters)
        if (!(c.isSingle && me != null && c.alumni!.userId == me.card.userId)) c,
    ];

    // Fondo rojo oscuro detrás del mapa: sus esquinas redondeadas continúan la cabecera.
    return ColoredBox(
      color: const Color(0xFF8A0311),
      child: Column(
        children: [
          HeroHeader(
            title: l.mapTitle,
            subtitle: l.mapSubtitle(s.data.total, s.data.clubs.length),
            showSheetEdge: false,
            // Una sola fila que se desliza: con texto grande en móviles pequeños, envolver en
            // varias líneas dejaba sin sitio al mapa.
            bottom: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  // Toda la comunidad o solo tu red (a quien sigues y quien te sigue).
                  SegmentedButton<bool>(
                    key: const Key('map-scope'),
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      selectedBackgroundColor: Colors.white,
                      selectedForegroundColor: IcexColors.primary,
                      side: const BorderSide(color: Colors.white70),
                    ),
                    segments: [
                      ButtonSegment(
                        value: false,
                        icon: const Icon(Icons.public),
                        label: Text(l.mapScopeAll),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: const Icon(Icons.people_outline),
                        label: Text(l.mapScopeNetwork),
                      ),
                    ],
                    selected: {s.filters.soloRed},
                    onSelectionChanged: (v) => ref
                        .read(mapViewControllerProvider.notifier)
                        .setFilters(s.filters.withRed(value: v.first)),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: IcexColors.primary,
                    ),
                    onPressed: () => _showFilters(context),
                    icon: const Icon(Icons.tune),
                    label: Text(l.mapFilters),
                  ),
                  // Clubes: lista, unirse y crear (antes solo se llegaba tocando un club del mapa).
                  OutlinedButton.icon(
                    key: const Key('map-clubs'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                    ),
                    onPressed: () => context.push(Routes.clubs),
                    icon: const Icon(Icons.groups_outlined),
                    label: Text(l.clubsTitle),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Semantics(
                label: '${l.mapTitle}. ${l.mapSubtitle(s.data.total, s.data.clubs.length)}',
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: const LatLng(30, 5),
                    initialZoom: 2,
                    minZoom: 1,
                    maxZoom: 14, // ubicación a nivel de ciudad: no tiene sentido acercar más
                    onMapReady: () => _onCamera(_map.camera),
                    onPositionChanged: (camera, _) => _onCamera(camera),
                  ),
                  children: [
                    // Sin URL de teselas (tests) no se carga la capa base.
                    if (env.mapTileUrl.isNotEmpty)
                      TileLayer(
                        urlTemplate: env.mapTileUrl,
                        userAgentPackageName: 'es.icexalumni.atlas',
                      ),
                    MarkerLayer(
                      markers: [
                        for (final c in clusters)
                          Marker(
                            point: LatLng(c.lat, c.lng),
                            width: c.isSingle ? 40 : _size(c.count, maxCount),
                            height: c.isSingle ? 40 : _size(c.count, maxCount),
                            child: c.isSingle
                                ? GestureDetector(
                                    onTap: () => context.push(Routes.profile(c.alumni!.slug)),
                                    child: Avatar.of(c.alumni!, size: 40, ring: true),
                                  )
                                : _ClusterBubble(
                                    count: c.count,
                                    onTap: () => _openCluster(context, c),
                                  ),
                          ),
                        if (s.filters.showClubs)
                          for (final club in s.data.clubs)
                            Marker(
                              point: LatLng(club.lat, club.lng),
                              width: 36,
                              height: 36,
                              child: Semantics(
                                button: true,
                                label: club.nombre,
                                child: GestureDetector(
                                  onTap: () => context.push(Routes.club(club.id)),
                                  child: const DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: IcexColors.accent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.flag, size: 20, color: IcexColors.onAccent),
                                  ),
                                ),
                              ),
                            ),
                        if (me != null)
                          Marker(
                            key: const Key('map-me'),
                            point: LatLng(me.lat, me.lng),
                            width: 64,
                            height: 64,
                            child: _MeMarker(
                              me: me,
                              onTap: () => context.push(Routes.profile(me.card.slug)),
                            ),
                          ),
                      ],
                    ),
                    // «Mi red» sin nadie en la zona: que no parezca que el mapa ha fallado.
                    if (!s.loading && s.error == null && s.filters.soloRed && clusters.isEmpty)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 32,
                        child: Card(
                          key: const Key('map-network-empty'),
                          child: ListTile(
                            leading: const Icon(Icons.people_outline),
                            title: Text(l.mapNetworkEmpty),
                          ),
                        ),
                      ),
                    if (!s.loading && s.error == null && me == null)
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 12,
                        child: Card(
                          key: const Key('map-add-city'),
                          child: ListTile(
                            leading: const Icon(Icons.location_off_outlined),
                            title: Text(l.mapAddCity),
                            trailing: TextButton(
                              onPressed: () => context.push(Routes.editProfile),
                              child: Text(l.mapAddCityAction),
                            ),
                          ),
                        ),
                      ),
                    SafeArea(
                      child: ExpandableAttributionLayer(
                        // Igual que el antiguo RichAttributionWidget: empieza plegado.
                        initialExpansionDuration: Duration.zero,
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        foregroundColor: Theme.of(context).colorScheme.onSurface,
                        customButtonTooltipTextBuilder: (expanded) =>
                            expanded ? l.mapAttributionHide : l.mapAttributionShow,
                        // Botón y enlace con zona táctil mínima de 48 dp (WCAG / Material).
                        customButtonIconBuilder: (context, expanded) => SizedBox.square(
                          dimension: 40,
                          child: Icon(
                            expanded ? Icons.info_outline : Icons.info,
                            size: 22,
                            color: DefaultTextStyle.of(context).style.color,
                          ),
                        ),
                        expandedBuilder: (context) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              openExternalUrl(context, 'https://www.openstreetmap.org/copyright'),
                          child: SizedBox(
                            height: 48,
                            child: Center(
                              widthFactor: 1,
                              child: Text(
                                env.mapTileAttribution,
                                style: const TextStyle(decoration: TextDecoration.underline),
                              ),
                            ),
                          ),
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
    );
  }

  static double _size(int n, int max) => 34 + 26 * (n / max).clamp(0, 1);

  Future<void> _openCluster(BuildContext context, MapCluster c) async {
    // Cluster grande y zoom bajo → acercar; si no, listar alumni de la zona.
    if (_map.camera.zoom < 9 && c.count > 8) {
      _map.move(LatLng(c.lat, c.lng), (_map.camera.zoom + 3).clamp(1, 14));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => _ClusterSheet(cluster: c),
    );
  }

  Future<void> _showFilters(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final l = AppLocalizations.of(context);
        final f = ref.watch(mapViewControllerProvider).filters;
        final c = ref.read(mapViewControllerProvider.notifier);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: Text(l.mapShowClubs),
                value: f.showClubs,
                onChanged: (v) => c.setFilters(f.withClubs(value: v)),
              ),
              ListTile(title: Text(l.mapPhases, style: Theme.of(context).textTheme.titleSmall)),
              for (final fase in Fase.values)
                CheckboxListTile(
                  title: Text(fase.label),
                  value: f.fases.contains(fase),
                  onChanged: (_) => c.setFilters(f.toggle(fase)),
                ),
            ],
          ),
        );
      },
    ),
  );
}

/// Tú en el mapa: tu foto con el borde dorado y la etiqueta «Tú».
class _MeMarker extends StatelessWidget {
  const _MeMarker({required this.me, required this.onTap});

  final MyMapPoint me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: l.mapYou,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: IcexColors.accent, width: 3),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
              ),
              child: Avatar.of(me.card, size: 42),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: IcexColors.accent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                l.mapYou,
                style: const TextStyle(
                  color: IcexColors.onAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: AppLocalizations.of(context).mapClusterTitle(count),
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: IcexColors.primary.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
        ),
        alignment: Alignment.center,
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(
              '$count',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ClusterSheet extends ConsumerWidget {
  const _ClusterSheet({required this.cluster});

  final MapCluster cluster;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final people = ref.watch(alumniNearProvider(cluster.lat, cluster.lng));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scroll) => Column(
        children: [
          Text(l.mapClusterTitle(cluster.count), style: Theme.of(context).textTheme.titleMedium),
          Expanded(
            child: people.when(
              data: (list) => ListView(
                controller: scroll,
                children: [
                  for (final p in list)
                    ListTile(
                      leading: Avatar.of(p, ring: true),
                      title: Text(p.nombre),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (p.headline.isNotEmpty) Text(p.headline),
                          const SizedBox(height: 4),
                          PhasePromoRow(fase: p.fase, promocion: p.promocion),
                        ],
                      ),
                      onTap: () => context.push(Routes.profile(p.slug)),
                    ),
                ],
              ),
              error: (e, _) => ErrorView(error: e),
              loading: LoadingView.new,
            ),
          ),
        ],
      ),
    );
  }
}

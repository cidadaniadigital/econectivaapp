import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisinos_usp_app/models/environmental_layer_model.dart';
import 'package:unisinos_usp_app/webclients/environmental_layer_webclient.dart';
import 'package:widgets_spo/widgets_spo.dart';

class EnvironmentalLayersController extends GetxController {
  static const maxSelectedLayers = 2;
  static const limitMessage =
      'Você pode visualizar até 2 camadas por vez. Desative uma para selecionar outra.';
  final faunaSelected = false.obs;
  final RxnString selectionNotice = RxnString();
  int get selectedCount => activeLayers.length + (faunaSelected.value ? 1 : 0);
  String get selectionLabel =>
      'Camadas selecionadas: $selectedCount de $maxSelectedLayers';
  String? get pausedMessage {
    final names =
        activeLayers.where(isBelowMinimumZoom).map((l) => l.name).toList();
    if (faunaSelected.value && mapZoom.value < 8) names.add('Fauna');
    if (names.isEmpty) return null;
    return '${names.join(', ')}: ${names.length == 1 ? 'camada pausada' : 'camadas pausadas'}. Aproxime o mapa para visualizar.';
  }

  bool trySelectFauna(bool enabled) {
    if (enabled && !faunaSelected.value && selectedCount >= maxSelectedLayers) {
      selectionNotice.value = limitMessage;
      return false;
    }
    faunaSelected.value = enabled;
    selectionNotice.value = null;
    return true;
  }

  static const _enabledKey = 'environmental_map_enabled_layers';
  static const _opacityPrefix = 'environmental_map_opacity_';
  static const _baseMapKey = 'environmental_map_base_map';
  final EnvironmentalLayerWebclient webclient = EnvironmentalLayerWebclient();
  final failedTileIds = <String>{}.obs;
  final tileRevision = 0.obs;
  void retryTiles() {
    failedTileIds.clear();
    tileRevision.value++;
  }

  final layers = <EnvironmentalLayerModel>[].obs;
  final enabledIds = <String>{}.obs;
  final opacities = <String, double>{}.obs;
  final selectedBaseMapId = 'osm'.obs;
  final mapZoom = 13.0.obs;

  void updateZoom(double zoom) {
    if (mapZoom.value.floor() != zoom.floor()) mapZoom.value = zoom;
  }

  bool isBelowMinimumZoom(EnvironmentalLayerModel layer) =>
      mapZoom.value < layer.minZoom;

  List<EnvironmentalLayerModel> get visibleLayers =>
      activeLayers.where((layer) => !isBelowMinimumZoom(layer)).toList();

  String layerDescription(EnvironmentalLayerModel layer) =>
      isBelowMinimumZoom(layer)
          ? 'Aproxime o mapa para visualizar (zoom mínimo ${layer.minZoom}).'
          : layer.description;

  final isLoading = false.obs;
  final RxnString errorMessage = RxnString();

  List<EnvironmentalLayerModel> get baseMaps =>
      layers.where((layer) => layer.mapRole == 'basemap').toList();

  List<EnvironmentalLayerModel> get overlayLayers =>
      layers.where((layer) => layer.mapRole != 'basemap').toList();

  EnvironmentalLayerModel? get selectedExternalBaseMap {
    if (selectedBaseMapId.value == 'osm') return null;
    return baseMaps.firstWhereOrNull(
      (layer) => layer.id == selectedBaseMapId.value && layer.available,
    );
  }

  String get baseMapAttribution {
    final attribution = selectedExternalBaseMap?.attribution;
    return attribution != null && attribution.isNotEmpty
        ? attribution
        : '© OpenStreetMap contributors';
  }

  List<EnvironmentalLayerModel> get activeLayers => overlayLayers
      .where((layer) => layer.available && enabledIds.contains(layer.id))
      .toList();

  Future<void> load({bool force = false}) async {
    if (isLoading.value || (!force && layers.isNotEmpty)) return;
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final preferences = await SharedPreferences.getInstance();
      final loaded = await webclient.fetch();
      layers.assignAll(loaded);
      final savedBaseMap = preferences.getString(_baseMapKey) ?? 'osm';
      selectedBaseMapId.value = savedBaseMap == 'osm' ||
              loaded.any(
                (layer) =>
                    layer.id == savedBaseMap &&
                    layer.mapRole == 'basemap' &&
                    layer.available,
              )
          ? savedBaseMap
          : 'osm';
      final saved = (preferences.getStringList(_enabledKey) ?? const <String>[])
          .where((id) => loaded.any((layer) =>
              layer.id == id && layer.available && layer.mapRole != 'basemap'))
          .toSet()
          .toList();
      final allowed = maxSelectedLayers - (faunaSelected.value ? 1 : 0);
      enabledIds.assignAll(saved.take(allowed));
      if (saved.length > allowed) {
        selectionNotice.value =
            'Sua seleção anterior foi ajustada ao limite de 2 camadas. Você pode trocar as camadas no painel.';
      }
      await preferences.setStringList(_enabledKey, enabledIds.toList());
      for (final layer in loaded) {
        opacities[layer.id] =
            (preferences.getDouble('$_opacityPrefix${layer.id}') ??
                    layer.defaultOpacity)
                .clamp(0.0, 1.0);
      }
    } catch (error, stackTrace) {
      Util.debug(exception: error, stackTrace: stackTrace);
      errorMessage.value = 'Não foi possível carregar as camadas ambientais.';
    } finally {
      isLoading.value = false;
    }
  }

  /// Each new map visit starts in orbital imagery when the provider is available.
  Future<void> openWithSatellite() async {
    await load();
    selectedBaseMapId.value =
        baseMaps.any((layer) => layer.id == 'satellite' && layer.available)
            ? 'satellite'
            : 'osm';
  }

  Future<void> toggle(String id, bool enabled) async {
    if (!overlayLayers.any((layer) => layer.id == id && layer.available))
      return;
    if (enabled &&
        !enabledIds.contains(id) &&
        selectedCount >= maxSelectedLayers) {
      selectionNotice.value = limitMessage;
      return;
    }
    enabled ? enabledIds.add(id) : enabledIds.remove(id);
    selectionNotice.value = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_enabledKey, enabledIds.toList());
  }

  Future<void> selectBaseMap(String id) async {
    if (id != 'osm' &&
        !baseMaps.any((layer) => layer.id == id && layer.available)) {
      return;
    }
    selectedBaseMapId.value = id;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_baseMapKey, id);
  }

  Future<void> setOpacity(String id, double opacity) async {
    if (!opacity.isFinite || !overlayLayers.any((layer) => layer.id == id)) {
      return;
    }
    final bounded = opacity.clamp(0.0, 1.0);
    opacities[id] = bounded;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble('$_opacityPrefix$id', bounded);
  }

  Future<void> disableAll() async {
    enabledIds.clear();
    selectionNotice.value = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_enabledKey, const []);
  }
}

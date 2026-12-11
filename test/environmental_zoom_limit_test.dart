import 'package:get/get.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unisinos_usp_app/controllers/living_clue/environmental_layers_controller.dart';
import 'package:unisinos_usp_app/models/environmental_layer_model.dart';

void main() {
  test(
      'selected layers pause below minimum zoom and resume without losing selection',
      () {
    final controller = EnvironmentalLayersController();
    controller.layers.assignAll([
      for (final id in [
        'hydrography',
        'population-density',
        'biomes',
        'elevation'
      ])
        EnvironmentalLayerModel.fromJson({
          'id': id,
          'name': id,
          'available': true,
          'min_zoom':
              ['hydrography', 'population-density'].contains(id) ? 10 : 7,
          'max_zoom': 16,
          'description': 'Descrição',
        }),
    ]);
    controller.enabledIds.addAll(controller.layers.map((l) => l.id));
    controller.updateZoom(9.99);
    expect(controller.visibleLayers.map((l) => l.id), ['biomes', 'elevation']);
    expect(controller.activeLayers, hasLength(4));
    expect(controller.layerDescription(controller.layers.first),
        contains('Aproxime o mapa'));
    controller.updateZoom(10);
    expect(controller.visibleLayers, hasLength(4));
    expect(controller.layerDescription(controller.layers.first), 'Descrição');
    controller.updateZoom(8);
    controller.updateZoom(10.1);
    expect(controller.visibleLayers, hasLength(4));
    controller.enabledIds.remove('hydrography');
    expect(controller.visibleLayers.map((l) => l.id),
        isNot(contains('hydrography')));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisinos_usp_app/controllers/living_clue/environmental_layers_controller.dart';
import 'package:unisinos_usp_app/controllers/living_clue/living_clue_map_controller.dart';
import 'package:unisinos_usp_app/models/environmental_layer_model.dart';
import 'package:unisinos_usp_app/screens/living_clue/living_clue_map_screen.dart';
import 'package:unisinos_usp_app/services/ai_assistant_context_service.dart';
import 'fauna_map_integration_test.dart' show TestMap, TestLayers, OfflineTiles;
import 'fauna_test.dart' show FaunaFake, faunaResult;

void main() {
  for (final width in [390.0, 1280.0]) {
    testWidgets(
        'third fauna layer sends no request until a slot is released at $width',
        (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Get.testMode = true;
      SharedPreferences.setMockInitialValues({
        'living_clue_map_tutorial_seen': true,
        'atopos_map_tutorial_v1': true
      });
      Get.put(AiAssistantContextService());
      Get.put<LivingClueMapController>(TestMap());
      final c = Get.put<EnvironmentalLayersController>(TestLayers());

      c.layers.addAll([
        for (final id in ['hydrography', 'population-density'])
          EnvironmentalLayerModel.fromJson({
            'id': id,
            'name': id,
            'available': true,
            'min_zoom': 10,
            'max_zoom': 18,
            'tile_url': '/api/environmental_tiles/$id/{z}/{x}/{y}.png'
          })
      ]);
      await c.toggle('hydrography', true);
      await c.toggle('population-density', true);
      final source = FaunaFake();
      await tester.pumpWidget(GetMaterialApp(
          home: LivingClueMapScreen(
              tileProvider: OfflineTiles(), faunaSource: source)));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Camadas ('));
      await tester.pumpAndSettle();
      final toggle = find.descendant(
          of: find.widgetWithText(
              SwitchListTile, 'Fauna observada · iNaturalist'),
          matching: find.byType(Switch));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(source.mapResponses, isEmpty);
      expect(c.selectedCount, 2);
      expect(
          find.text(EnvironmentalLayersController.limitMessage), findsWidgets);
      await c.toggle('hydrography', false);
      await tester.pumpAndSettle();
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump(const Duration(milliseconds: 1));
      expect(source.mapResponses, hasLength(1));
      expect(c.selectedCount, 2);
      source.mapResponses.single.complete(faunaResult(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();
    });
  }
}

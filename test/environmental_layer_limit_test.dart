import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unisinos_usp_app/controllers/living_clue/environmental_layers_controller.dart';
import 'package:unisinos_usp_app/models/environmental_layer_model.dart';
import 'package:unisinos_usp_app/webclients/webclient.dart';
import 'package:unisinos_usp_app/widgets/environmental_layer_notice.dart';

Map<String, dynamic> row(String id, {String role = 'overlay'}) => {
      'id': id,
      'name': id,
      'available': true,
      'map_role': role,
      'min_zoom': id == 'biomes' ? 3 : 10,
      'max_zoom': 18,
    };
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late http.Client original;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    original = WebClient.instance.client;
    WebClient.instance.client = MockClient((_) async => http.Response(
        jsonEncode([
          row('hydrography'),
          row('population-density'),
          row('deter-amazonia'),
          row('biomes'),
          row('satellite', role: 'basemap'),
        ]),
        200));
  });
  tearDown(() {
    WebClient.instance.client = original;
    Get.reset();
  });

  test('third selection is refused, paused layers count, base map does not',
      () async {
    final c = EnvironmentalLayersController();
    await c.load();
    await c.selectBaseMap('satellite');
    await c.toggle('hydrography', true);
    await c.toggle('population-density', true);
    c.updateZoom(7);
    expect(c.selectedCount, 2);
    expect(c.visibleLayers, isEmpty);
    await c.toggle('deter-amazonia', true);
    expect(c.enabledIds, {'hydrography', 'population-density'});
    expect(c.selectionNotice.value, EnvironmentalLayersController.limitMessage);
    expect(c.trySelectFauna(true), false);
    expect(c.faunaSelected.value, false);
    await c.toggle('hydrography', false);
    expect(c.trySelectFauna(true), true);
    expect(c.selectedCount, 2);
    await c.toggle('deter-amazonia', true);
    expect(c.enabledIds.contains('deter-amazonia'), false);
    expect(c.trySelectFauna(false), true);
    await c.toggle('deter-amazonia', true);
    expect(c.enabledIds.contains('deter-amazonia'), true);
    expect(c.selectionNotice.value, isNull);
  });

  test('rapid selections preserve the budget and persist only accepted layers',
      () async {
    final c = EnvironmentalLayersController();
    await c.load();
    await Future.wait(['hydrography', 'population-density', 'deter-amazonia']
        .map((id) => c.toggle(id, true)));
    expect(c.selectedCount, 2);
    final restored = EnvironmentalLayersController();
    await restored.load();
    expect(restored.enabledIds, c.enabledIds);
    await c.disableAll();
    c.trySelectFauna(false);
    expect(c.selectedCount, 0);
    expect(c.pausedMessage, isNull);
  });

  test('legacy selection is trimmed and the migration is persisted once',
      () async {
    SharedPreferences.setMockInitialValues({
      'environmental_map_enabled_layers': [
        'hydrography',
        'satellite',
        'population-density',
        'deter-amazonia',
        'removed',
        'hydrography'
      ]
    });
    final c = EnvironmentalLayersController();
    await c.load();
    expect(c.enabledIds, {'hydrography', 'population-density'});
    expect(c.selectionNotice.value, contains('seleção anterior'));
    final restored = EnvironmentalLayersController();
    await restored.load();
    expect(restored.selectedCount, 2);
    expect(restored.selectionNotice.value, isNull);
  });

  testWidgets('notices fit narrow screen, can dismiss and zoom resumes',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = EnvironmentalLayersController();
    c.layers.addAll([
      EnvironmentalLayerModel.fromJson(row('hydrography')),
      EnvironmentalLayerModel.fromJson(row('population-density'))
    ]);
    c.enabledIds.addAll(['hydrography', 'population-density']);
    c.updateZoom(7);
    c.trySelectFauna(true);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: EnvironmentalLayerNotice(controller: c))));
    expect(find.text('Camadas selecionadas: 2 de 2'), findsOneWidget);
    expect(
        find.text(EnvironmentalLayersController.limitMessage), findsOneWidget);
    expect(find.textContaining('Aproxime o mapa'), findsOneWidget);
    await tester.tap(find.byTooltip('Dispensar aviso'));
    await tester.pump();
    expect(find.text(EnvironmentalLayersController.limitMessage), findsNothing);
    c.updateZoom(10);
    await tester.pump();
    expect(find.textContaining('Aproxime o mapa'), findsNothing);
    expect(c.visibleLayers, hasLength(2));
    expect(tester.takeException(), isNull);
  });
}

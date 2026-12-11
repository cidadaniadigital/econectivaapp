import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:unisinos_usp_app/controllers/living_clue/environmental_layers_controller.dart';

class EnvironmentalLayerNotice extends StatelessWidget {
  const EnvironmentalLayerNotice(
      {super.key, required this.controller, this.showCount = true});
  final EnvironmentalLayersController controller;
  final bool showCount;

  @override
  Widget build(BuildContext context) => Obx(() {
        final notice = controller.selectionNotice.value;
        final paused = controller.pausedMessage;
        if (!showCount && notice == null && paused == null)
          return const SizedBox.shrink();
        return Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showCount)
                    Text(controller.selectionLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (notice != null)
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: Semantics(
                                  liveRegion: true, child: Text(notice))),
                          IconButton(
                              tooltip: 'Dispensar aviso',
                              onPressed: () =>
                                  controller.selectionNotice.value = null,
                              icon: const Icon(Icons.close, size: 18),
                              visualDensity: VisualDensity.compact),
                        ]),
                  if (paused != null)
                    Semantics(liveRegion: true, child: Text(paused)),
                ]),
          ),
        );
      });
}

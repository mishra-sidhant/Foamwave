# Foamwave

**A live ocean for Godot that can look like a photographic storm or a Hiroshige woodblock print.** Drop a buoy into the swell. Switch the art direction while it rolls. The hull, breaking wave, lingering foam and spray carry on through the switch.

[![Celadon on the left and Vermilion on the right, rendering the same seven seconds of moving ocean](docs/media/print-presets.webp)](https://github.com/mishra-sidhant/Foamwave/releases/download/v0.2.0/Print-preset-comparison.mp4)

**Celadon** draws fine teal lines and short lace crests. **Vermilion** draws broad red bands and hooked foam on the same swell. Start with Hiroshige, edit the inks and crest shapes in the Godot Inspector, and save your own print. [Watch the full-resolution comparison](https://github.com/mishra-sidhant/Foamwave/releases/download/v0.2.0/Print-preset-comparison.mp4) · [Make a print preset](#make-and-save-a-print-preset)

**[Download the runtime addon](https://github.com/mishra-sidhant/Foamwave/releases/latest/download/foamwave-addon.zip)** · [Original photographic ocean film](https://github.com/mishra-sidhant/Foamwave/releases/download/v0.1.0/original-ocean.mp4) · [Hiroshige in a gale](https://github.com/mishra-sidhant/Foamwave/releases/download/v0.1.0/hiroshige-gale.mp4) · [Hiroshige under four lights](https://github.com/mishra-sidhant/Foamwave/releases/download/v0.1.0/hiroshige-lighting.mp4)

By **Sidhant Mishra (@mishra-sidhant)**. Foamwave builds on Ethan Truong's MIT-licensed **GodotOceanWaves**. The woodblock treatment follows live slopes and breaking ridges with carved foam geometry, curved lines and paper-colored spray. [Credits and licenses](CREDITS.md) · [Upstream ocean](https://github.com/2Retr0/GodotOceanWaves)

## Try the ocean

[![One buoy riding one swell, drawn in photographic storm water and a Japanese woodblock sea](docs/media/one-swell.webp)](https://github.com/mishra-sidhant/Foamwave/releases/download/v0.1.0/one-swell.mp4)

Open this repository's [project.godot](project.godot) in **Godot 4.7.2**, using **Forward+ and Vulkan**, and press **F5**. Press **B** to drop the buoy, then **F3** and **F2** to see the same swell in both looks. The simulations and tests ran on Windows with an RTX 5070 Ti.

| Controls | What changes |
| --- | --- |
| F1 / F2 / F3 | Hokusai / Hiroshige / photographic storm |
| 4 / 5 / 6 | Quiet / original / gale, with a four-second transition |
| 7 / 8 / 9 / 0 | Dawn / midday / late sun / moonlight in Hiroshige |
| P / Space | Original paper lighting / pause or resume |
| 1 / 2 / 3 / V | Three closer shots / wide view |
| Right mouse + WASD, mouse wheel | Look and move, raise or lower the viewpoint |
| Left click / B | Strike the surface / deploy or recover a buoy |

## Add it to a game

1. Extract the addon ZIP beside your game's `project.godot`, or copy [addons/foamwave](addons/foamwave) to the same path in your project. It needs a desktop RenderingDevice with compute support.
2. Drag [ocean.tscn](addons/foamwave/ocean.tscn) into a 3D level at the **world origin with identity rotation and scale**. Sea level is world Y = 0. Give the level a current camera. For a first look, place it about six metres above the surface and aim at the horizon. The photographic material picks up the level's lights and sky.
3. In the inspector choose **Appearance**, **Weather** and **Quality**. **Full** is the default. **Economy** is a startup setting for games that can trade some fine breaking detail for time and memory. The ocean follows the active camera. Assign **Follow Target** to center the surface queries on a boat instead.

The drop-in leaves the host camera, input, sky, audio and viewport settings under your control. **Print Light** sets the inks and reflection direction on the water. The [showcase scene](demo/sea.tscn) demonstrates the matching sky, sun and camera contour pass.

## Make and save a print preset

The runtime addon includes all three print resources. For the live Print Studio scene, open the [full Godot project](https://github.com/mishra-sidhant/Foamwave/archive/refs/tags/v0.2.0.zip).

1. In Godot's **FileSystem** dock, duplicate [hiroshige.tres](addons/foamwave/print/presets/hiroshige.tres) and give the copy a name. Double-click your copy to open it in the **Inspector**.
2. Under **Palette**, pick the inks for deep water, mid water, pale wash, paper and outlines. **Linework → Line Weight** sets the width of the wave hatching and foam outlines. Under **Foam Crests**, choose **Fine Lace** or **Hooked**, then adjust the height, spacing and amount of foam. Save the resource using the Inspector's disk icon.
3. To see your print in motion, open [print_studio.tscn](demo/print_studio.tscn), select its root and drag your file onto **Studio Preset**. Press **F6**. You can keep editing the file in the Local Inspector while the scene runs. Each save updates the moving water. Press **Space** to hold a crest while comparing changes.
4. To use the print in a level, select the ocean instance, set **Appearance** to **Hiroshige** and drag the same file onto **Print Preset**. Several oceans can share one resource.

In the studio, **[** selects [Celadon](addons/foamwave/print/presets/celadon.tres), with fine teal hatching and short lace crests. **]** selects [Vermilion](addons/foamwave/print/presets/vermilion.tres), with plum troughs, broad red bands and hooked foam. Press **backslash** to return to your assigned print. The camera, swell and accumulated foam continue through each switch.

## Float your own prop

Add several **FoamwaveFloat3D** markers directly under a **RigidBody3D** with a collision shape. Place the markers around the submerged hull, assign the same ocean to each marker, and divide its waterplane area among them. Each point samples the live water and applies lift and drag at its position. For a 400 kg prop, try four points at 0.25 m² each, with at least 0.6 m of available immersion. In still water that area supports the weight at roughly 0.39 m of immersion. [Float point](addons/foamwave/float_point.gd) · [Six-point buoy example](addons/foamwave/water/wave_buoy.gd)

For flotation effects, splashes or gameplay triggers, query the water directly. The argument is a **world X/Z position in metres**.

```gdscript
@onready var ocean: FoamwaveOcean3D = $Foamwave

func splash_at(world_position: Vector3) -> void:
    var xz := Vector2(world_position.x, world_position.z)
    var surface := ocean.sample_surface(xz)
    if not surface.is_empty() and world_position.y <= surface.height:
        ocean.strike_water(xz, 1.0)
```

The result contains height, normal, vertical velocity, foam and sample age. The asynchronous 64 × 64 probe grid covers about **126 × 126 m** around the tracking point. Queries outside it or before the first readback return an empty dictionary. Impacts add a short local wave to the rendered surface and to queries. Overturning fluid volumes, boat wakes, near-shore shoaling and underwater rendering are outside this release.

## Performance

Measurements below are from **v0.1.0** on Godot 4.7.2 Forward+, Vulkan, Windows, RTX 5070 Ti, **1920 × 1080**. Each cell is the median across three uncapped runs of 3,600 frames on the same camera path, with a fixed simulation step and active probes. Wall time includes simulation and offscreen rendering. The viewport GPU timer measures rendering separately. A complete game and display presentation add their own costs.

| Treatment | Quality | Wall median | Wall p95 | Viewport GPU median |
| --- | --- | ---: | ---: | ---: |
| Hiroshige, late sun | Full | 1.190 ms | 1.315 ms | 0.432 ms |
| Hiroshige, late sun | Economy | 1.006 ms | 1.131 ms | 0.409 ms |
| Photographic storm | Full | 1.644 ms | 1.911 ms | 0.869 ms |
| Photographic storm | Economy | 1.436 ms | 1.642 ms | 0.829 ms |

Both tiers simulate four wave bands. Economy uses **256² samples per band** in place of **512²** and keeps the phase seed for the frequencies they share. The main FFT work buffer drops from **64 MiB to 16 MiB**. The finer grid better resolves tight foam edges and short chop. At the tested phase, all four full-resolution displacement maps and all four slope/foam maps matched the original project's GPU readbacks byte for byte.

Measured significant wave heights for quiet / original / gale were **0.47 / 6.32 / 13.04 m** on Full and **0.47 / 6.28 / 13.00 m** on Economy. At 308 probe locations in one recorded phase, the 95th-percentile difference between a probe and the rendered surface was about **0.10 m** in either tier. [Sea-state test](tests/sea_states.gd) · [Probe comparison](tests/field_check.gd)

To repeat the Hiroshige benchmark from the repository root, run the command below after importing the project. Append `--economy` for the smaller grid. Omit `--hiroshige --late-sun` for the photographic storm.

```sh
godot --resolution 1920x1080 --disable-vsync --fixed-fps 60 --script res://tests/benchmark.gd -- --replay --wide --hiroshige --late-sun
```

The [paired recorder](tests/record_comparison.gd) checks that both exposures have identical wave time, camera transform and buoy transform. The [installation test](tests/addon_smoke.gd) runs in a fresh host project with the ZIP, its own camera and a weighted prop. To rebuild the runtime ZIP from source, run `python tools/package.py`.

Foamwave is MIT-licensed. Keep the included project and upstream notices when redistributing it. [License](LICENSE) · [Credits](CREDITS.md)

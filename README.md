<img src="Source/Assets/Studio.png" width="100" alt="Buds Studio icon">

# Buds Studio 2.2

A native macOS controller for Galaxy Buds4 Pro. This independent app uses a Bluetooth control driver inside the app. It needs no administrator privileges, separate driver installation, login item or online service. Your Mac continues to handle Bluetooth audio and microphone routing.

## Quick start

Requires macOS 14.2 or newer, a paired Galaxy Buds4 Pro and Xcode with a recent macOS SDK. Tested on Apple silicon. From the repository root, run

```sh
cd Source
./test.sh
./build.sh
open "../Buds Studio.app"
```

## Capabilities

| Feature | Support |
| --- | --- |
| Noise control | ANC, Ambient, Adaptive and Off with separate five-step levels |
| Equalizer | Six presets, custom nine-band EQ with readback, three local slots |
| Earbud controls | Six gesture switches and left/right noise cycles |
| Listening | Voice and siren detection, balance, adaptive volume, auto-pause and sidetone |
| Bluetooth | Battery, wear and charging status, seamless connection, automatic reconnect |
| 360 audio | System-wide spatial stereo, live motion and local binaural playback |
| SSC UHQ | Unavailable on the tested Mac |

## 360 audio and head tracking

Open **360 audio** and enable **360 audio on earbuds**, **Head tracking** and **System-wide audio**. Allow macOS system audio recording when prompted. Face forward and click **Recenter**. If the motion indicator is missing, put in both earbuds and check that tracking is enabled.

The [Core Audio global tap](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) excludes Buds Studio. During playback the original tapped signal is muted and processed through a private aggregate device targeting the stereo Buds output. The app keeps a short in-memory delay line and does not save audio. This affects other apps including calls and alerts. Protected or exclusive streams may bypass capture. If audio stops, turn off system-wide audio and check permissions and stereo availability. Apps using the Buds microphone may force a mono route.

The system renderer models two virtual speakers at ±35° with head-relative delay, level and frequency changes. It uses yaw only. Without live motion the sound field stays fixed. Closing this panel keeps system-wide routing active. Switch it off in the panel or choose **Stop system-wide audio** in the menu bar. Quitting releases the tap. The default device is never rewritten.

With the system switch off, the optional local file player uses Apple's HRTF renderer on the default output and collapses stereo to a single movable point source. Closing the panel stops local playback. Neither mode decodes Atmos or uses Samsung’s One UI renderer.

Live testing on Buds4 Pro detected nonzero system audio output buffers and motion during routing. Offline tests confirmed that turning in opposite directions reverses the channel energy bias. These tests do not establish perceptual accuracy or end-to-end latency.

### Protocol findings

On the tested revision, extended status (97) carries separate 360 and tracking bytes at zero-based offsets 35 and 42. Command 124 writes both flags. The Buds acknowledged both enabled and subsequently confirmed the original state of 360 on and tracking off. Command 195 attaches (0), keeps alive (4) and detaches (1). Event 194 subtype 32 supplied 38-byte payloads. The driver validates the norm of the four signed little-endian components before using them. See [Samsung protocol research](https://github.com/timschneeb/GalaxyBudsClient/blob/591e7243a676065677c948d85ba343ebeaeeb2a6/GalaxyBudsClient/Message/SpatialSensorManager.cs).

### Why no UHQ switch?

[Samsung’s specifications](https://news.samsung.com/global/samsung-unveils-all-new-galaxy-buds4-series-with-ultimate-sound) identify SSC UHQ as a proprietary codec for supported Galaxy devices. On the tested Mac, Core Audio listed 44.1 kHz stereo and 16 kHz mono for the Buds. These are host formats, not a capture of the negotiated Bluetooth codec. No SSC UHQ encoder or 96 kHz route was available. Changing the control flags or upsampling a file would not supply that encoder.

### SSC implementation research

The [native SSC rebuild](https://github.com/ashenzar/ssc-uhq/tree/f69f0dfdc3280a62df6779ca1742a22cd4cf9ae5/codec) describes a fixed-point CELT variant with custom band boundaries, bit allocation, dynamics processing and framing. Its build still needs firmware-derived data. [OpenSSC](https://github.com/sachk/openssc) documents a Linux PipeWire and BlueZ path. Neither provides a drop-in transport for macOS.

An independent implementation needs compatible mode tables, packetization and test vectors for the 96 kHz profile. Even a verified encoder needs a Bluetooth source that negotiates SSC over AVDTP and transmits media packets. No public codec insertion point was identified in the Mac audio route. The RFCOMM control socket is separate from the media transport. A separately controlled Bluetooth transmitter with a custom A2DP source is a possible research path. No encoder, firmware or external research code is bundled here.

## Use it

1. Connect the Buds to your Mac and open **Buds Studio.app**. If prompted by macOS, allow Bluetooth access.
2. With the earbuds in, choose **Off**, **Ambient**, **Adaptive** or **ANC**. Tap any segment to set ANC strength or ambient level from 1 to 5. The two levels are separate from the active mode.
3. **Equalizer** offers Balanced, Bass boost, Soft, Dynamic, Clear and Treble boost. Choosing a preset changes the sound immediately. The nine-band editor is described below.
4. **Earbud controls** lets you configure gestures and choose the noise modes each earbud cycles through when held.
5. **Earbud settings** includes voice detect with 5, 10 or 15 second return time, siren detect, single-earbud noise controls, auto-pause, adaptive volume, seamless connection, ambient sound during calls and stereo balance.
6. The earbud icon in the Mac menu bar gives quick access to noise modes, EQ presets and battery readings. Close the window to keep the menu available. Quit with Command-Q to release the control connection.

## Create and save a custom EQ

Open **Equalizer** and drag a slider or use the plus and minus buttons to adjust a band by 1 dB. The nine bands run from 63 Hz to 16 kHz, with ±10 dB of gain available on each. **Flat** starts a draft with all gains at zero. **Revert** discards your draft.

Use **Curves → Load from earbuds** to start with the custom curve reported at connection. **Curves → Save to slot** stores the displayed curve in one of three local slots on this Mac, replacing its previous contents. Load a slot to edit or use it again. Save important curves locally as firmware may clear the custom table when the Buds power down.

A draft changes the preview only. **Apply custom** replaces the single custom curve stored on the earbuds and selects it. The app requests the EQ table again and checks all nine gains against the draft. It displays a confirmation only if the active preset and each gain match. **Done** closes the panel and discards any unapplied draft.

## Gestures

Switch single, double and triple pinch, swipe volume, answer/end and hold-to-reject individually. In the lower section, select Left or Right and choose at least two modes. Add a mode before removing one if only two are selected. Each tap updates the Buds. A saved cycle only takes effect if pinch-and-hold is assigned to noise control on that side. The tested pair had a different shortcut on the left. To reassign the shortcut itself, use the phone settings. The firmware kept the media hold switch enabled and did not confirm a shortcut reassignment, so these two changes are unavailable here.

The app only selects a new setting when the Buds report it. A dash means a charge reading is unavailable. The case may need to be open near the earbuds before it reports its charge. Settings written to the Buds may also affect listening on other devices.

## If the connection drops

Keep the earbuds awake and connect them under **System Settings → Bluetooth**. The app retries while the Mac sees the connected headset. **Refresh** reopens the control channel and reads a new snapshot. **Connect** attempts a manual connection. Close other Buds control apps if no status arrives. If Bluetooth access was denied, check **System Settings → Privacy & Security → Bluetooth**. The paired name needs to contain “Buds4 Pro” or “Buds4Pro”. The driver picks the first active match if multiple pairs are connected.

## What was verified

On the connected black Galaxy Buds4 Pro the Mac exposed the GEARMANAGER service on RFCOMM channel 27. The driver discovers the channel at runtime and checks the incoming extended status for model 13 and protocol revision 4. A different layout is rejected until tested. The older Buds3 pairing is excluded. No Bluetooth address is embedded.

The hardware acknowledged switching from ANC to Off and back while both earbuds were worn. A fresh connection confirmed ANC. With both earbuds out, the firmware instead reported Off for an ANC request. Battery, wear, EQ curves and reconnect were checked live. Version 2 testing confirmed signed gain writes, preset 7 selection and all nine gains read back from the device. All six gesture masks and the right cycle were changed and checked on reconnect. The app restored the original flat custom curve, Bass boost, gesture flags and noise cycle. The test verified device configuration, without placing calls, triggering real-world detection or measuring the acoustic response. The seamless connection command was acknowledged with its existing value. Switching between devices was not tested. Adaptive EQ did not return a confirmation and has no switch.

## Design

The SwiftUI views adapt the grouped settings, pill controls, switches and sliders seen in Josh Skinner’s [One UI Design Kit](https://www.figma.com/community/file/1456035621603784201/one-ui-design-kit) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). The Community kit mixes versions. Buds Studio uses its own native layout, system typography and symbols. The custom icon is drawn by Source/Assets/Icon.swift. The mode highlight, sound rings, earbud hover, sliders and switches respond to interaction. Enable Reduce Motion in macOS Accessibility settings for less movement.

## Source and build

The locally built app is an ad hoc signed Apple silicon build for local use, without Apple notarization. With Xcode and the macOS SDK, run the following in the Source folder. Quit Buds Studio before rebuilding, since the script replaces the adjacent app bundle.

```sh
./test.sh
./build.sh
open "../Buds Studio.app"
```

The offline tests cover frame boundaries, CRC, corrupted data, status checks, mode events, battery and wear updates, EQ curves, all gesture bit masks, per-side cycles, custom curve validation and acknowledgment values. The test script also type-checks the app. The driver lives in Source/Driver and the SwiftUI views in Source/App. The app has no third-party runtime dependencies. The earbud render was created with the built-in image generation tool using the black Buds4 Pro images from GalaxyBudsClient as shape references. Source/Assets/Prompt.txt contains the generation prompt.

## Protocol references

The Bluetooth framing and field mappings were cross-checked against [GalaxyBudsClient](https://github.com/timschneeb/GalaxyBudsClient/tree/591e7243a676065677c948d85ba343ebeaeeb2a6/GalaxyBudsClient/Message) and the [Buds4 Pro device profile](https://github.com/timschneeb/GalaxyBudsClient/blob/591e7243a676065677c948d85ba343ebeaeeb2a6/GalaxyBudsClient/Model/Specifications/Buds4ProDeviceSpec.cs). [Budsy](https://github.com/vedatkilic/budsy/tree/c2b4ebb50638daa320a05261831a57be6744d37e/Sources) provided additional macOS interoperability and level range references. Samsung lists the model's features in its [device compatibility guide](https://image-us.samsung.com/us/mobile-audio/buds4/Buds4F_Available_Features_by_Device_As_of_2026.03.03.pdf).

## License

[MIT](LICENSE) for the original software and documentation. Samsung and Galaxy Buds are trademarks of their respective owner. This independent project is unaffiliated with Samsung. External references and third-party assets retain their own licenses.

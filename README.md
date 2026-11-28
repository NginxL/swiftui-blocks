<div align="center">

<img src=".github/readme/logo.svg" alt="" width="160" height="160">

# SwiftUI Blocks

*Copy-paste SwiftUI components, animations and transitions for iOS 18 through iOS 27.*

<a href="https://swiftuiblocks.dev/"><img src=".github/readme/browse-catalog.svg" alt="Browse the catalog" width="440"></a>

[![Components](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Fmagnoscg%2Fswiftui-blocks%2FHEAD%2Fcatalog.json&query=%24.count&label=components&color=5856d6)](https://swiftuiblocks.dev/)
[![Release](https://img.shields.io/github/v/release/magnoscg/swiftui-blocks)](https://github.com/magnoscg/swiftui-blocks/releases/latest)
[![CI](https://github.com/magnoscg/swiftui-blocks/actions/workflows/ci.yml/badge.svg)](https://github.com/magnoscg/swiftui-blocks/actions/workflows/ci.yml)
[![Stars](https://img.shields.io/github/stars/magnoscg/swiftui-blocks)](https://github.com/magnoscg/swiftui-blocks/stargazers)
[![License: MIT](https://img.shields.io/github/license/magnoscg/swiftui-blocks)](LICENSE)

From a one-line button style to a view drawn by a Metal shader. There is no
package to install: find a component, copy its file into your project and it
is your code. Swift 6, nothing deprecated, and a preview of every one.

</div>

<div align="center">

<a href="Components/Cards/HolographicCard"><img src="Components/Cards/HolographicCard/HolographicCard.webp" width="150" alt="Holographic Card, a foil that shifts as the card tilts"></a>
<a href="Components/Effects/VoiceOrb"><img src="Components/Effects/VoiceOrb/VoiceOrb.webp" width="150" alt="Voice Orb, a glowing orb that swells with the voice"></a>
<a href="Components/Effects/IntelligenceGlowBorder"><img src="Components/Effects/IntelligenceGlowBorder/IntelligenceGlowBorder.webp" width="150" alt="Intelligence Glow Border, a band of color around a view"></a>
<a href="Components/Cards/WalletCardStack"><img src="Components/Cards/WalletCardStack/WalletCardStack.webp" width="150" alt="Wallet Card Stack, cards that rise from a pile"></a>
<a href="Components/Transitions/DissolveShaderTransition"><img src="Components/Transitions/DissolveShaderTransition/DissolveShaderTransition.webp" width="150" alt="Dissolve Shader Transition, a view that burns away"></a>

<a href="Components/Menus/GooeyFloatingMenu"><img src="Components/Menus/GooeyFloatingMenu/GooeyFloatingMenu.webp" width="150" alt="Gooey Floating Menu, buttons that split like drops"></a>
<a href="Components/Progress/ActivityRings"><img src="Components/Progress/ActivityRings/ActivityRings.webp" width="150" alt="Activity Rings, three rings that fill"></a>
<a href="Components/Text/KaraokeLyricsText"><img src="Components/Text/KaraokeLyricsText/KaraokeLyricsText.webp" width="150" alt="Karaoke Lyrics Text, lyrics that light up as they are sung"></a>
<a href="Components/Playful/SpinWheelRoulette"><img src="Components/Playful/SpinWheelRoulette/SpinWheelRoulette.webp" width="150" alt="Spin Wheel Roulette, a prize wheel"></a>
<a href="Components/Backgrounds/SynthwaveGridBackground"><img src="Components/Backgrounds/SynthwaveGridBackground/SynthwaveGridBackground.webp" width="150" alt="Synthwave Grid Background, a neon grid under a sun"></a>

<sub>Ten of them, playing. Every component has a preview like these.</sub>

</div>

## At a glance

| | |
|---|---|
| Install | None. Copy one Swift file into your project, and its Metal shader if it has one |
| Platforms | iOS 18 to iOS 27. Each component states its own minimum |
| Language | Swift 6, with complete concurrency checking, with or without the main actor as the default isolation |
| Technologies | The current Apple API for each iOS version, and nothing deprecated |
| Accessibility | Reduce Motion, Dynamic Type, VoiceOver and right-to-left layouts |
| Texts | What you pass to a component is a `LocalizedStringResource`, so it lands in your String Catalog |
| Search | Keywords on every component, in English and Spanish, for people and for AI agents |
| For agents | A short `llms.txt`, a search index for `grep` and a skill, so finding a component costs an agent a few thousand tokens |
| License | MIT. Every file carries its notice |

## Contents

- [For AI agents](#for-ai-agents)
- [Use a component](#use-a-component)
- [Catalog](#catalog)
- [How the catalog is organized](#how-the-catalog-is-organized)
- [The rules every component keeps](#the-rules-every-component-keeps)
- [Development](#development)
- [Contributing](#contributing)
- [Credits](#credits)
- [License](#license)

## For AI agents

Ask your coding agent for what you need. Change the first line of this prompt:

```text
Add a SwiftUI component for: a like button that bursts into hearts.
Find it in https://swiftuiblocks.dev/llms.txt and check its minimum iOS against
my deployment target. Download its file into my project with curl (and its
.metal file if it has one), keep the license header and show me how to use it.
Ask me before replacing a file or changing anything else.
```

If you use the catalog often, install the [skill](skills/swiftui-blocks/SKILL.md)
and just ask: *add a SwiftUI like button*.

```sh
npx skills add magnoscg/swiftui-blocks-skill
```

In Claude Code it is also a plugin:

```sh
claude plugin marketplace add magnoscg/swiftui-blocks-skill
claude plugin install swiftui-blocks@swiftuiblocks
```

[Install for your agent](https://swiftuiblocks.dev/install/) has every option.

| File | What it is for |
|---|---|
| [llms.txt](llms.txt) | The short index: how to add a component, and every name by category |
| [components.tsv](components.tsv) | One line per component, for `grep`: `Category/Name`, minimum iOS, shader, title, summary and keywords in English and Spanish |
| [catalog.json](catalog.json) | Every component as data, for tools |
| [llms-full.txt](llms-full.txt) | Every component with its source inline. Large: an agent does not need it |

- Compare the minimum iOS of a component with the deployment target before you copy it.
- A component with a shader is two files. Copy both into the same target: it draws nothing without its shader.
- Keep the two lines at the top of each file. They are the license notice.

To change the catalog itself, read [AGENTS.md](AGENTS.md).

## Use a component

1. **Find it.** [Search the catalog](https://swiftuiblocks.dev/)
   by name, category, iOS version, level or the Apple API it uses, or look in
   [the table below](#catalog).
2. **Copy its file.** One `.swift` file holds the component, a demo and a
   preview. The few drawn by a shader have a `.metal` file to copy too.
3. **Use it.** It is your code now: no package, no version to track.

```swift
PulseRingButton(systemImage: "mic.fill", label: "Record") {
    startRecording()
}
```

The `Demo` view and the `#Preview` at the end of each file show how to use
it, and you can delete them afterwards.

### Try every component

The Showcase app has the demo of every component. Clone the repository, then
open `Showcase/Showcase.xcodeproj` and run it in the simulator:

```sh
git clone --depth 1 https://github.com/magnoscg/swiftui-blocks
cd swiftui-blocks
```

It needs:

- **Xcode 27.2 or later.** With Xcode 26.6, the one CI uses, run
  `node scripts/catalog.mjs prune 26` first, with Node 24 or later. It removes
  the components that need iOS 27 from your copy. `git restore .` brings them
  back, and also undoes any other change in your copy.
- **The Metal toolchain**, a separate download that the shaders need:
  `xcodebuild -downloadComponent MetalToolchain`.
- **Your own team on an iPhone.** The project sets none, and a bundle
  identifier belongs to one account only. Choose your team under Signing &
  Capabilities, change the bundle identifier to one of yours, and keep both
  changes out of your commits.

Your agent can do it for you: [Running the Showcase](AGENTS.md#running-the-showcase)
has the commands.

## Catalog

<!-- catalog:start -->

**421 components.** Open a category to see every preview.

| Preview | Category | Count | Components |
|---|---|---|---|
| <img src="Components/Animations/AnalogClockFace/AnalogClockFace.webp" width="120" alt="Analog Clock Face preview"> | [Animations](catalog/Animations.md) | 9 | [Analog Clock Face](Components/Animations/AnalogClockFace/AnalogClockFace.swift) · [Breathing Guide Circle](Components/Animations/BreathingGuideCircle/BreathingGuideCircle.swift) · [Keyframe Timeline Showcase](Components/Animations/KeyframeTimelineShowcase/KeyframeTimelineShowcase.swift) · [Pendulum Wave](Components/Animations/PendulumWave/PendulumWave.swift) · [Phase Animator Cycle](Components/Animations/PhaseAnimatorCycle/PhaseAnimatorCycle.swift) · [Sorting Visualizer](Components/Animations/SortingVisualizer/SortingVisualizer.swift) · [Split Flap Counter](Components/Animations/SplitFlapCounter/SplitFlapCounter.swift) · [Spring Study Playground](Components/Animations/SpringStudyPlayground/SpringStudyPlayground.swift) · [Symbol Effect Gallery](Components/Animations/SymbolEffectGallery/SymbolEffectGallery.swift) |
| <img src="Components/Backgrounds/AnimatedGradientBackground/AnimatedGradientBackground.webp" width="120" alt="Animated Gradient Background preview"> | [Backgrounds](catalog/Backgrounds.md) | 15 | [Animated Gradient Background](Components/Backgrounds/AnimatedGradientBackground/AnimatedGradientBackground.swift) · [Aurora Mesh Background](Components/Backgrounds/AuroraMeshBackground/AuroraMeshBackground.swift) · [Bubbles Background](Components/Backgrounds/BubblesBackground/BubblesBackground.swift) · [Color Orbs Background](Components/Backgrounds/ColorOrbsBackground/ColorOrbsBackground.swift) · [Grid Pulse Background](Components/Backgrounds/GridPulseBackground/GridPulseBackground.swift) · [Image Derived Gradient Background](Components/Backgrounds/ImageDerivedGradientBackground/ImageDerivedGradientBackground.swift) · [Interactive Dot Grid Background](Components/Backgrounds/InteractiveDotGridBackground/InteractiveDotGridBackground.swift) · [Meteor Shower Background](Components/Backgrounds/MeteorShowerBackground/MeteorShowerBackground.swift) · [Particle Field Background](Components/Backgrounds/ParticleFieldBackground/ParticleFieldBackground.swift) · [Plasma Shader Background](Components/Backgrounds/PlasmaShaderBackground/PlasmaShaderBackground.swift) · [Snowfall Background](Components/Backgrounds/SnowfallBackground/SnowfallBackground.swift) · [Starfield Background](Components/Backgrounds/StarfieldBackground/StarfieldBackground.swift) · [Synthwave Grid Background](Components/Backgrounds/SynthwaveGridBackground/SynthwaveGridBackground.swift) · [Waves Background](Components/Backgrounds/WavesBackground/WavesBackground.swift) · [Weather Effects Background](Components/Backgrounds/WeatherEffectsBackground/WeatherEffectsBackground.swift) |
| <img src="Components/Buttons/AsyncActionButton/AsyncActionButton.webp" width="120" alt="Async Action Button preview"> | [Buttons](catalog/Buttons.md) | 22 | [Async Action Button](Components/Buttons/AsyncActionButton/AsyncActionButton.swift) · [Badged Icon Button](Components/Buttons/BadgedIconButton/BadgedIconButton.swift) · [Button Variant Style](Components/Buttons/ButtonVariantStyle/ButtonVariantStyle.swift) · [Copy Feedback Button](Components/Buttons/CopyFeedbackButton/CopyFeedbackButton.swift) · [Countdown Resend Button](Components/Buttons/CountdownResendButton/CountdownResendButton.swift) · [Depth Push Button Style](Components/Buttons/DepthPushButtonStyle/DepthPushButtonStyle.swift) · [Elastic Drag Button](Components/Buttons/ElasticDragButton/ElasticDragButton.swift) · [Emoji Reaction Picker](Components/Buttons/EmojiReactionPicker/EmojiReactionPicker.swift) · [Expanding Search Button](Components/Buttons/ExpandingSearchButton/ExpandingSearchButton.swift) · [Floating Action Menu](Components/Buttons/FloatingActionMenu/FloatingActionMenu.swift) · [Gradient Border Button](Components/Buttons/GradientBorderButton/GradientBorderButton.swift) · [Hamburger Menu Button](Components/Buttons/HamburgerMenuButton/HamburgerMenuButton.swift) · [Hold To Confirm Button](Components/Buttons/HoldToConfirmButton/HoldToConfirmButton.swift) · [Like Burst Button](Components/Buttons/LikeBurstButton/LikeBurstButton.swift) · [Morphing Submit Button](Components/Buttons/MorphingSubmitButton/MorphingSubmitButton.swift) · [Play Pause Morph Button](Components/Buttons/PlayPauseMorphButton/PlayPauseMorphButton.swift) · [Pressable Button Style](Components/Buttons/PressableButtonStyle/PressableButtonStyle.swift) · [Provider Sign In Button Stack](Components/Buttons/ProviderSignInButtonStack/ProviderSignInButtonStack.swift) · [Pulse Ring Button](Components/Buttons/PulseRingButton/PulseRingButton.swift) · [Shimmer Button](Components/Buttons/ShimmerButton/ShimmerButton.swift) · [Shrinking Extended Button](Components/Buttons/ShrinkingExtendedButton/ShrinkingExtendedButton.swift) · [Split Action Button](Components/Buttons/SplitActionButton/SplitActionButton.swift) |
| <img src="Components/Calendars/CalendarMonthGrid/CalendarMonthGrid.webp" width="120" alt="Calendar Month Grid preview"> | [Calendars](catalog/Calendars.md) | 7 | [Calendar Month Grid](Components/Calendars/CalendarMonthGrid/CalendarMonthGrid.swift) · [Calendar Range Selector](Components/Calendars/CalendarRangeSelector/CalendarRangeSelector.swift) · [Date Strip Picker](Components/Calendars/DateStripPicker/DateStripPicker.swift) · [Day Schedule Timeline](Components/Calendars/DayScheduleTimeline/DayScheduleTimeline.swift) · [Streak Calendar](Components/Calendars/StreakCalendar/StreakCalendar.swift) · [Week Schedule Grid](Components/Calendars/WeekScheduleGrid/WeekScheduleGrid.swift) · [Year Overview Calendar](Components/Calendars/YearOverviewCalendar/YearOverviewCalendar.swift) |
| <img src="Components/Cards/AvatarStack/AvatarStack.webp" width="120" alt="Avatar Stack preview"> | [Cards](catalog/Cards.md) | 9 | [Avatar Stack](Components/Cards/AvatarStack/AvatarStack.swift) · [Expandable Info Card](Components/Cards/ExpandableInfoCard/ExpandableInfoCard.swift) · [Folder Open Card](Components/Cards/FolderOpenCard/FolderOpenCard.swift) · [Glassmorphism Card](Components/Cards/GlassmorphismCard/GlassmorphismCard.swift) · [Holographic Card](Components/Cards/HolographicCard/HolographicCard.swift) · [Swipeable Card Stack](Components/Cards/SwipeableCardStack/SwipeableCardStack.swift) · [Tear Off Ticket Card](Components/Cards/TearOffTicketCard/TearOffTicketCard.swift) · [Tilt Card](Components/Cards/TiltCard/TiltCard.swift) · [Wallet Card Stack](Components/Cards/WalletCardStack/WalletCardStack.swift) |
| <img src="Components/Charts/AnimatedBarChart/AnimatedBarChart.webp" width="120" alt="Animated Bar Chart preview"> | [Charts](catalog/Charts.md) | 19 | [Animated Bar Chart](Components/Charts/AnimatedBarChart/AnimatedBarChart.swift) · [Animated Donut Chart](Components/Charts/AnimatedDonutChart/AnimatedDonutChart.swift) · [Candlestick Chart](Components/Charts/CandlestickChart/CandlestickChart.swift) · [Contribution Heatmap](Components/Charts/ContributionHeatmap/ContributionHeatmap.swift) · [Funnel Chart](Components/Charts/FunnelChart/FunnelChart.swift) · [Gauge Chart](Components/Charts/GaugeChart/GaugeChart.swift) · [Interactive Line Chart](Components/Charts/InteractiveLineChart/InteractiveLineChart.swift) · [Line Chart Draw In](Components/Charts/LineChartDrawIn/LineChartDrawIn.swift) · [Radar Chart](Components/Charts/RadarChart/RadarChart.swift) · [Range Bar Chart](Components/Charts/RangeBarChart/RangeBarChart.swift) · [Realtime Line Chart](Components/Charts/RealtimeLineChart/RealtimeLineChart.swift) · [Scrollable Bar Chart](Components/Charts/ScrollableBarChart/ScrollableBarChart.swift) · [Sleep Stages Chart](Components/Charts/SleepStagesChart/SleepStagesChart.swift) · [Sparkline Stat Tile](Components/Charts/SparklineStatTile/SparklineStatTile.swift) · [Storage Usage Bar](Components/Charts/StorageUsageBar/StorageUsageBar.swift) · [Sun Arc Tracker](Components/Charts/SunArcTracker/SunArcTracker.swift) · [Surface 3D Chart](Components/Charts/Surface3DChart/Surface3DChart.swift) · [Treemap Chart](Components/Charts/TreemapChart/TreemapChart.swift) · [Waterfall Chart](Components/Charts/WaterfallChart/WaterfallChart.swift) |
| <img src="Components/Chat/ChatAutoScrollList/ChatAutoScrollList.webp" width="120" alt="Chat Auto Scroll List preview"> | [Chat](catalog/Chat.md) | 9 | [Chat Auto Scroll List](Components/Chat/ChatAutoScrollList/ChatAutoScrollList.swift) · [Chat Bubble Shape](Components/Chat/ChatBubbleShape/ChatBubbleShape.swift) · [Keyboard Tracking Input Bar](Components/Chat/KeyboardTrackingInputBar/KeyboardTrackingInputBar.swift) · [Nested Comment Thread](Components/Chat/NestedCommentThread/NestedCommentThread.swift) · [Prompt Composer Bar](Components/Chat/PromptComposerBar/PromptComposerBar.swift) · [Swipe To Reply Bubble](Components/Chat/SwipeToReplyBubble/SwipeToReplyBubble.swift) · [Tapback Reaction Bubble](Components/Chat/TapbackReactionBubble/TapbackReactionBubble.swift) · [Typing Indicator Bubble](Components/Chat/TypingIndicatorBubble/TypingIndicatorBubble.swift) · [Voice Message Recorder](Components/Chat/VoiceMessageRecorder/VoiceMessageRecorder.swift) |
| <img src="Components/Commerce/AddToCartFlyButton/AddToCartFlyButton.webp" width="120" alt="Add To Cart Fly Button preview"> | [Commerce](catalog/Commerce.md) | 10 | [Add To Cart Fly Button](Components/Commerce/AddToCartFlyButton/AddToCartFlyButton.swift) · [Add To Cart Stepper](Components/Commerce/AddToCartStepper/AddToCartStepper.swift) · [Billing Period Toggle](Components/Commerce/BillingPeriodToggle/BillingPeriodToggle.swift) · [Delivery Tracker Card](Components/Commerce/DeliveryTrackerCard/DeliveryTrackerCard.swift) · [Feature Comparison Table](Components/Commerce/FeatureComparisonTable/FeatureComparisonTable.swift) · [Pricing Tier Cards](Components/Commerce/PricingTierCards/PricingTierCards.swift) · [Product Variant Picker](Components/Commerce/ProductVariantPicker/ProductVariantPicker.swift) · [Promo Code Field](Components/Commerce/PromoCodeField/PromoCodeField.swift) · [Seat Selection Map](Components/Commerce/SeatSelectionMap/SeatSelectionMap.swift) · [Trial Timeline Paywall](Components/Commerce/TrialTimelinePaywall/TrialTimelinePaywall.swift) |
| <img src="Components/Controls/AnimatedRadioButton/AnimatedRadioButton.webp" width="120" alt="Animated Radio Button preview"> | [Controls](catalog/Controls.md) | 21 | [Animated Radio Button](Components/Controls/AnimatedRadioButton/AnimatedRadioButton.swift) · [Checkmark Box Toggle Style](Components/Controls/CheckmarkBoxToggleStyle/CheckmarkBoxToggleStyle.swift) · [Circular Range Slider](Components/Controls/CircularRangeSlider/CircularRangeSlider.swift) · [Counter Stepper](Components/Controls/CounterStepper/CounterStepper.swift) · [Day Night Toggle](Components/Controls/DayNightToggle/DayNightToggle.swift) · [Filter Chip Group](Components/Controls/FilterChipGroup/FilterChipGroup.swift) · [Histogram Range Slider](Components/Controls/HistogramRangeSlider/HistogramRangeSlider.swift) · [Icon Switch Toggle Style](Components/Controls/IconSwitchToggleStyle/IconSwitchToggleStyle.swift) · [Neumorphic Controls](Components/Controls/NeumorphicControls/NeumorphicControls.swift) · [Range Slider](Components/Controls/RangeSlider/RangeSlider.swift) · [Rotary Knob](Components/Controls/RotaryKnob/RotaryKnob.swift) · [Ruler Scroll Picker](Components/Controls/RulerScrollPicker/RulerScrollPicker.swift) · [Select All Checklist](Components/Controls/SelectAllChecklist/SelectAllChecklist.swift) · [Settings Toggle Row](Components/Controls/SettingsToggleRow/SettingsToggleRow.swift) · [Sliding Segmented Picker](Components/Controls/SlidingSegmentedPicker/SlidingSegmentedPicker.swift) · [Spring Toggle Style](Components/Controls/SpringToggleStyle/SpringToggleStyle.swift) · [Swipe To Confirm Slider](Components/Controls/SwipeToConfirmSlider/SwipeToConfirmSlider.swift) · [Thermostat Dial](Components/Controls/ThermostatDial/ThermostatDial.swift) · [Tick Mark Slider](Components/Controls/TickMarkSlider/TickMarkSlider.swift) · [Vertical Fill Slider](Components/Controls/VerticalFillSlider/VerticalFillSlider.swift) · [Weekday Segmented Picker](Components/Controls/WeekdaySegmentedPicker/WeekdaySegmentedPicker.swift) |
| <img src="Components/Drawing/DrawingPadSpeedBrush/DrawingPadSpeedBrush.webp" width="120" alt="Drawing Pad Speed Brush preview"> | [Drawing](catalog/Drawing.md) | 7 | [Drawing Pad Speed Brush](Components/Drawing/DrawingPadSpeedBrush/DrawingPadSpeedBrush.swift) · [Drawing Pad Undo Redo](Components/Drawing/DrawingPadUndoRedo/DrawingPadUndoRedo.swift) · [Node Connector Canvas](Components/Drawing/NodeConnectorCanvas/NodeConnectorCanvas.swift) · [Path Trim Draw On](Components/Drawing/PathTrimDrawOn/PathTrimDrawOn.swift) · [Pixel Art Canvas](Components/Drawing/PixelArtCanvas/PixelArtCanvas.swift) · [Polygon Morph Shape](Components/Drawing/PolygonMorphShape/PolygonMorphShape.swift) · [Signature Pad](Components/Drawing/SignaturePad/SignaturePad.swift) |
| <img src="Components/Effects/AnimatedBeamConnector/AnimatedBeamConnector.webp" width="120" alt="Animated Beam Connector preview"> | [Effects](catalog/Effects.md) | 26 | [Animated Beam Connector](Components/Effects/AnimatedBeamConnector/AnimatedBeamConnector.swift) · [Blurred Image Backdrop](Components/Effects/BlurredImageBackdrop/BlurredImageBackdrop.swift) · [Border Beam Modifier](Components/Effects/BorderBeamModifier/BorderBeamModifier.swift) · [CRT Screen Shader](Components/Effects/CRTScreenShader/CRTScreenShader.swift) · [Chromatic Glitch Shader](Components/Effects/ChromaticGlitchShader/ChromaticGlitchShader.swift) · [Coin Flip View](Components/Effects/CoinFlipView/CoinFlipView.swift) · [Color Reveal Image](Components/Effects/ColorRevealImage/ColorRevealImage.swift) · [Confetti Burst](Components/Effects/ConfettiBurst/ConfettiBurst.swift) · [Dither Shader Effect](Components/Effects/DitherShaderEffect/DitherShaderEffect.swift) · [Fireworks Burst](Components/Effects/FireworksBurst/FireworksBurst.swift) · [Floating Reactions Emitter](Components/Effects/FloatingReactionsEmitter/FloatingReactionsEmitter.swift) · [Flow Field Particles](Components/Effects/FlowFieldParticles/FlowFieldParticles.swift) · [Globe 3D Wireframe](Components/Effects/Globe3DWireframe/Globe3DWireframe.swift) · [Icon Cloud Sphere](Components/Effects/IconCloudSphere/IconCloudSphere.swift) · [Intelligence Glow Border](Components/Effects/IntelligenceGlowBorder/IntelligenceGlowBorder.swift) · [Jiggle Edit Modifier](Components/Effects/JiggleEditModifier/JiggleEditModifier.swift) · [Magnifier Loupe Shader](Components/Effects/MagnifierLoupeShader/MagnifierLoupeShader.swift) · [Metaball Lava Lamp](Components/Effects/MetaballLavaLamp/MetaballLavaLamp.swift) · [Noise Grain Overlay](Components/Effects/NoiseGrainOverlay/NoiseGrainOverlay.swift) · [Pixelate Shader Effect](Components/Effects/PixelateShaderEffect/PixelateShaderEffect.swift) · [Progressive Blur Header](Components/Effects/ProgressiveBlurHeader/ProgressiveBlurHeader.swift) · [Ripple Shader Effect](Components/Effects/RippleShaderEffect/RippleShaderEffect.swift) · [Ripple Tap Effect](Components/Effects/RippleTapEffect/RippleTapEffect.swift) · [Spotlight Overlay](Components/Effects/SpotlightOverlay/SpotlightOverlay.swift) · [Touch Particle Trail](Components/Effects/TouchParticleTrail/TouchParticleTrail.swift) · [Voice Orb](Components/Effects/VoiceOrb/VoiceOrb.swift) |
| <img src="Components/Feedback/AchievementBadgeUnlock/AchievementBadgeUnlock.webp" width="120" alt="Achievement Badge Unlock preview"> | [Feedback](catalog/Feedback.md) | 18 | [Achievement Badge Unlock](Components/Feedback/AchievementBadgeUnlock/AchievementBadgeUnlock.swift) · [Alert Dialog Card](Components/Feedback/AlertDialogCard/AlertDialogCard.swift) · [Animated Badge Count](Components/Feedback/AnimatedBadgeCount/AnimatedBadgeCount.swift) · [Animated Checkmark Badge](Components/Feedback/AnimatedCheckmarkBadge/AnimatedCheckmarkBadge.swift) · [Dynamic Island Pill](Components/Feedback/DynamicIslandPill/DynamicIslandPill.swift) · [Empty State Placeholder](Components/Feedback/EmptyStatePlaceholder/EmptyStatePlaceholder.swift) · [Inline Banner Alert](Components/Feedback/InlineBannerAlert/InlineBannerAlert.swift) · [Loading State Container](Components/Feedback/LoadingStateContainer/LoadingStateContainer.swift) · [Notification Stack](Components/Feedback/NotificationStack/NotificationStack.swift) · [Poll Voting Card](Components/Feedback/PollVotingCard/PollVotingCard.swift) · [Rating Breakdown Summary](Components/Feedback/RatingBreakdownSummary/RatingBreakdownSummary.swift) · [Rating Stars](Components/Feedback/RatingStars/RatingStars.swift) · [Shake Error Modifier](Components/Feedback/ShakeErrorModifier/ShakeErrorModifier.swift) · [Streak Flame Counter](Components/Feedback/StreakFlameCounter/StreakFlameCounter.swift) · [Toast Banner](Components/Feedback/ToastBanner/ToastBanner.swift) · [Toast Host](Components/Feedback/ToastHost/ToastHost.swift) · [Tooltip Popover](Components/Feedback/TooltipPopover/TooltipPopover.swift) · [Undo Snackbar](Components/Feedback/UndoSnackbar/UndoSnackbar.swift) |
| <img src="Components/Gestures/CompletionSwipeRow/CompletionSwipeRow.webp" width="120" alt="Completion Swipe Row preview"> | [Gestures](catalog/Gestures.md) | 12 | [Completion Swipe Row](Components/Gestures/CompletionSwipeRow/CompletionSwipeRow.swift) · [Corner Peel Reveal](Components/Gestures/CornerPeelReveal/CornerPeelReveal.swift) · [Double Tap Heart Overlay](Components/Gestures/DoubleTapHeartOverlay/DoubleTapHeartOverlay.swift) · [Drag Select Grid](Components/Gestures/DragSelectGrid/DragSelectGrid.swift) · [Drop Zone Highlight](Components/Gestures/DropZoneHighlight/DropZoneHighlight.swift) · [Long Press Radial Menu](Components/Gestures/LongPressRadialMenu/LongPressRadialMenu.swift) · [Multi Item Drag Grid](Components/Gestures/MultiItemDragGrid/MultiItemDragGrid.swift) · [Pinch Zoom View](Components/Gestures/PinchZoomView/PinchZoomView.swift) · [Scratch To Reveal](Components/Gestures/ScratchToReveal/ScratchToReveal.swift) · [Snap Corner Draggable](Components/Gestures/SnapCornerDraggable/SnapCornerDraggable.swift) · [Swipe Action Row](Components/Gestures/SwipeActionRow/SwipeActionRow.swift) · [Transformable Sticker Board](Components/Gestures/TransformableStickerBoard/TransformableStickerBoard.swift) |
| <img src="Components/Glass/GlassActionMenu/GlassActionMenu.webp" width="120" alt="Glass Action Menu preview"> | [Glass](catalog/Glass.md) | 7 | [Glass Action Menu](Components/Glass/GlassActionMenu/GlassActionMenu.swift) · [Glass Button Gallery](Components/Glass/GlassButtonGallery/GlassButtonGallery.swift) · [Glass Morph Transition](Components/Glass/GlassMorphTransition/GlassMorphTransition.swift) · [Glass Segmented Control](Components/Glass/GlassSegmentedControl/GlassSegmentedControl.swift) · [Glass Tab Accessory](Components/Glass/GlassTabAccessory/GlassTabAccessory.swift) · [Glass Tag Cloud](Components/Glass/GlassTagCloud/GlassTagCloud.swift) · [Glass Tool Strip](Components/Glass/GlassToolStrip/GlassToolStrip.swift) |
| <img src="Components/Images/BeforeAfterSlider/BeforeAfterSlider.webp" width="120" alt="Before After Slider preview"> | [Images](catalog/Images.md) | 14 | [Before After Slider](Components/Images/BeforeAfterSlider/BeforeAfterSlider.swift) · [Blur Up Image](Components/Images/BlurUpImage/BlurUpImage.swift) · [Circular Avatar Cropper](Components/Images/CircularAvatarCropper/CircularAvatarCropper.swift) · [Crop Rectangle Overlay](Components/Images/CropRectangleOverlay/CropRectangleOverlay.swift) · [Double Tap Zoom Image](Components/Images/DoubleTapZoomImage/DoubleTapZoomImage.swift) · [Ken Burns Image](Components/Images/KenBurnsImage/KenBurnsImage.swift) · [Photo Adjustment Sliders](Components/Images/PhotoAdjustmentSliders/PhotoAdjustmentSliders.swift) · [Photo Collage Grid](Components/Images/PhotoCollageGrid/PhotoCollageGrid.swift) · [Photo Filter Presets](Components/Images/PhotoFilterPresets/PhotoFilterPresets.swift) · [Photo Lightbox](Components/Images/PhotoLightbox/PhotoLightbox.swift) · [Photo Multi Select Grid](Components/Images/PhotoMultiSelectGrid/PhotoMultiSelectGrid.swift) · [QR Code Card](Components/Images/QRCodeCard/QRCodeCard.swift) · [Scattered Photo Board](Components/Images/ScatteredPhotoBoard/ScatteredPhotoBoard.swift) · [Thumbnail Strip Gallery](Components/Images/ThumbnailStripGallery/ThumbnailStripGallery.swift) |
| <img src="Components/Inputs/AmountEntryKeypad/AmountEntryKeypad.webp" width="120" alt="Amount Entry Keypad preview"> | [Inputs](catalog/Inputs.md) | 18 | [Amount Entry Keypad](Components/Inputs/AmountEntryKeypad/AmountEntryKeypad.swift) · [Character Count Text Editor](Components/Inputs/CharacterCountTextEditor/CharacterCountTextEditor.swift) · [Clearable Text Field](Components/Inputs/ClearableTextField/ClearableTextField.swift) · [Color Swatch Picker](Components/Inputs/ColorSwatchPicker/ColorSwatchPicker.swift) · [Credit Card Form](Components/Inputs/CreditCardForm/CreditCardForm.swift) · [Floating Label Text Field](Components/Inputs/FloatingLabelTextField/FloatingLabelTextField.swift) · [Masked Text Field](Components/Inputs/MaskedTextField/MaskedTextField.swift) · [Multi Step Form](Components/Inputs/MultiStepForm/MultiStepForm.swift) · [OTP Code Field](Components/Inputs/OTPCodeField/OTPCodeField.swift) · [Passcode Keypad](Components/Inputs/PasscodeKeypad/PasscodeKeypad.swift) · [Password Strength Field](Components/Inputs/PasswordStrengthField/PasswordStrengthField.swift) · [Pattern Lock Grid](Components/Inputs/PatternLockGrid/PatternLockGrid.swift) · [Phone Number Field](Components/Inputs/PhoneNumberField/PhoneNumberField.swift) · [Rich Text Editor](Components/Inputs/RichTextEditor/RichTextEditor.swift) · [Search Field With Suggestions](Components/Inputs/SearchFieldWithSuggestions/SearchFieldWithSuggestions.swift) · [Tag Input Field](Components/Inputs/TagInputField/TagInputField.swift) · [Username Availability Field](Components/Inputs/UsernameAvailabilityField/UsernameAvailabilityField.swift) · [Validated Text Field](Components/Inputs/ValidatedTextField/ValidatedTextField.swift) |
| <img src="Components/Intelligence/ModelAvailabilityGate/ModelAvailabilityGate.webp" width="120" alt="Model Availability Gate preview"> | [Intelligence](catalog/Intelligence.md) | 3 | [Model Availability Gate](Components/Intelligence/ModelAvailabilityGate/ModelAvailabilityGate.swift) · [On Device Streaming Answer](Components/Intelligence/OnDeviceStreamingAnswer/OnDeviceStreamingAnswer.swift) · [Structured Output Form](Components/Intelligence/StructuredOutputForm/StructuredOutputForm.swift) |
| <img src="Components/Layouts/AdaptiveColumnsGrid/AdaptiveColumnsGrid.webp" width="120" alt="Adaptive Columns Grid preview"> | [Layouts](catalog/Layouts.md) | 13 | [Adaptive Columns Grid](Components/Layouts/AdaptiveColumnsGrid/AdaptiveColumnsGrid.swift) · [Any Layout Adaptive Switch](Components/Layouts/AnyLayoutAdaptiveSwitch/AnyLayoutAdaptiveSwitch.swift) · [Bento Grid Layout](Components/Layouts/BentoGridLayout/BentoGridLayout.swift) · [Card Fan Hand](Components/Layouts/CardFanHand/CardFanHand.swift) · [Flow Tags Layout](Components/Layouts/FlowTagsLayout/FlowTagsLayout.swift) · [Honeycomb Layout](Components/Layouts/HoneycombLayout/HoneycombLayout.swift) · [Justified Photo Grid](Components/Layouts/JustifiedPhotoGrid/JustifiedPhotoGrid.swift) · [Kanban Board](Components/Layouts/KanbanBoard/KanbanBoard.swift) · [Masonry Layout](Components/Layouts/MasonryLayout/MasonryLayout.swift) · [Morphing Layout Switch](Components/Layouts/MorphingLayoutSwitch/MorphingLayoutSwitch.swift) · [Radial Layout](Components/Layouts/RadialLayout/RadialLayout.swift) · [Readable Width Container](Components/Layouts/ReadableWidthContainer/ReadableWidthContainer.swift) · [Subview Card Container](Components/Layouts/SubviewCardContainer/SubviewCardContainer.swift) |
| <img src="Components/Lists/AccordionSection/AccordionSection.webp" width="120" alt="Accordion Section preview"> | [Lists](catalog/Lists.md) | 13 | [Accordion Section](Components/Lists/AccordionSection/AccordionSection.swift) · [Alphabet Indexed List](Components/Lists/AlphabetIndexedList/AlphabetIndexedList.swift) · [Disclosure Tree View](Components/Lists/DisclosureTreeView/DisclosureTreeView.swift) · [Edit Mode Multi Select](Components/Lists/EditModeMultiSelect/EditModeMultiSelect.swift) · [Load More Footer](Components/Lists/LoadMoreFooter/LoadMoreFooter.swift) · [Podium Leaderboard](Components/Lists/PodiumLeaderboard/PodiumLeaderboard.swift) · [Reorderable Card List](Components/Lists/ReorderableCardList/ReorderableCardList.swift) · [Reorderable Grid](Components/Lists/ReorderableGrid/ReorderableGrid.swift) · [Sortable Data Table](Components/Lists/SortableDataTable/SortableDataTable.swift) · [Sticky Section Headers](Components/Lists/StickySectionHeaders/StickySectionHeaders.swift) · [Swipe Action Cards](Components/Lists/SwipeActionCards/SwipeActionCards.swift) · [TOTP Code Row](Components/Lists/TOTPCodeRow/TOTPCodeRow.swift) · [Todo Checklist](Components/Lists/TodoChecklist/TodoChecklist.swift) |
| <img src="Components/Loaders/ArcSegmentsLoader/ArcSegmentsLoader.webp" width="120" alt="Arc Segments Loader preview"> | [Loaders](catalog/Loaders.md) | 10 | [Arc Segments Loader](Components/Loaders/ArcSegmentsLoader/ArcSegmentsLoader.swift) · [Blob Morph Loader](Components/Loaders/BlobMorphLoader/BlobMorphLoader.swift) · [Dots Pulse Loader](Components/Loaders/DotsPulseLoader/DotsPulseLoader.swift) · [Hourglass Loader](Components/Loaders/HourglassLoader/HourglassLoader.swift) · [Image Resolve Loader](Components/Loaders/ImageResolveLoader/ImageResolveLoader.swift) · [Multi Step Loader](Components/Loaders/MultiStepLoader/MultiStepLoader.swift) · [Orbit Loader](Components/Loaders/OrbitLoader/OrbitLoader.swift) · [Skeleton Shimmer Modifier](Components/Loaders/SkeletonShimmerModifier/SkeletonShimmerModifier.swift) · [Symbol Breathe Loader](Components/Loaders/SymbolBreatheLoader/SymbolBreatheLoader.swift) · [Wave Bars Loader](Components/Loaders/WaveBarsLoader/WaveBarsLoader.swift) |
| <img src="Components/Maps/MapAnnotationCallout/MapAnnotationCallout.webp" width="120" alt="Map Annotation Callout preview"> | [Maps](catalog/Maps.md) | 6 | [Map Annotation Callout](Components/Maps/MapAnnotationCallout/MapAnnotationCallout.swift) · [Map Cards Carousel](Components/Maps/MapCardsCarousel/MapCardsCarousel.swift) · [Map Cluster Annotations](Components/Maps/MapClusterAnnotations/MapClusterAnnotations.swift) · [Map Pin Location Picker](Components/Maps/MapPinLocationPicker/MapPinLocationPicker.swift) · [Map Route Tracker](Components/Maps/MapRouteTracker/MapRouteTracker.swift) · [Map Search Sheet](Components/Maps/MapSearchSheet/MapSearchSheet.swift) |
| <img src="Components/Media/AudioPlayerCard/AudioPlayerCard.webp" width="120" alt="Audio Player Card preview"> | [Media](catalog/Media.md) | 11 | [Audio Player Card](Components/Media/AudioPlayerCard/AudioPlayerCard.swift) · [Camera Zoom Dial](Components/Media/CameraZoomDial/CameraZoomDial.swift) · [Chaptered Seek Bar](Components/Media/ChapteredSeekBar/ChapteredSeekBar.swift) · [Double Tap Seek Overlay](Components/Media/DoubleTapSeekOverlay/DoubleTapSeekOverlay.swift) · [Expanding Mini Player](Components/Media/ExpandingMiniPlayer/ExpandingMiniPlayer.swift) · [Now Playing Bars](Components/Media/NowPlayingBars/NowPlayingBars.swift) · [Shutter Capture Button](Components/Media/ShutterCaptureButton/ShutterCaptureButton.swift) · [Spinning Vinyl Art](Components/Media/SpinningVinylArt/SpinningVinylArt.swift) · [Video Player Chrome](Components/Media/VideoPlayerChrome/VideoPlayerChrome.swift) · [Video Poster To Player](Components/Media/VideoPosterToPlayer/VideoPosterToPlayer.swift) · [Waveform Scrubber](Components/Media/WaveformScrubber/WaveformScrubber.swift) |
| <img src="Components/Menus/CoachMarkTour/CoachMarkTour.webp" width="120" alt="Coach Mark Tour preview"> | [Menus](catalog/Menus.md) | 6 | [Coach Mark Tour](Components/Menus/CoachMarkTour/CoachMarkTour.swift) · [Command Palette](Components/Menus/CommandPalette/CommandPalette.swift) · [Context Menu Preview Card](Components/Menus/ContextMenuPreviewCard/ContextMenuPreviewCard.swift) · [Dropdown Select Menu](Components/Menus/DropdownSelectMenu/DropdownSelectMenu.swift) · [Gooey Floating Menu](Components/Menus/GooeyFloatingMenu/GooeyFloatingMenu.swift) · [Morphing Dock Panel](Components/Menus/MorphingDockPanel/MorphingDockPanel.swift) |
| <img src="Components/Modern/AnimatableRing/AnimatableRing.webp" width="120" alt="Animatable Ring preview"> | [Modern](catalog/Modern.md) | 7 | [Animatable Ring](Components/Modern/AnimatableRing/AnimatableRing.swift) · [Background Extension Hero](Components/Modern/BackgroundExtensionHero/BackgroundExtensionHero.swift) · [Concentric Card](Components/Modern/ConcentricCard/ConcentricCard.swift) · [Prominent Tab Bar](Components/Modern/ProminentTabBar/ProminentTabBar.swift) · [Scroll Edge Header](Components/Modern/ScrollEdgeHeader/ScrollEdgeHeader.swift) · [Symbol Draw On](Components/Modern/SymbolDrawOn/SymbolDrawOn.swift) · [Toolbar Overflow Demo](Components/Modern/ToolbarOverflowDemo/ToolbarOverflowDemo.swift) |
| <img src="Components/Navigation/AdaptiveSidebarLayout/AdaptiveSidebarLayout.webp" width="120" alt="Adaptive Sidebar Layout preview"> | [Navigation](catalog/Navigation.md) | 17 | [Adaptive Sidebar Layout](Components/Navigation/AdaptiveSidebarLayout/AdaptiveSidebarLayout.swift) · [Animated Tab Bar](Components/Navigation/AnimatedTabBar/AnimatedTabBar.swift) · [Bottom Drawer](Components/Navigation/BottomDrawer/BottomDrawer.swift) · [Breadcrumb Trail](Components/Navigation/BreadcrumbTrail/BreadcrumbTrail.swift) · [Drag To Dismiss Screen](Components/Navigation/DragToDismissScreen/DragToDismissScreen.swift) · [Embedded Web Browser](Components/Navigation/EmbeddedWebBrowser/EmbeddedWebBrowser.swift) · [Full Screen Menu Overlay](Components/Navigation/FullScreenMenuOverlay/FullScreenMenuOverlay.swift) · [Navigation Path Router](Components/Navigation/NavigationPathRouter/NavigationPathRouter.swift) · [Page Dots Indicator](Components/Navigation/PageDotsIndicator/PageDotsIndicator.swift) · [Scroll Spy Header](Components/Navigation/ScrollSpyHeader/ScrollSpyHeader.swift) · [Scroll To Top Button](Components/Navigation/ScrollToTopButton/ScrollToTopButton.swift) · [Search Scopes And Suggestions](Components/Navigation/SearchScopesAndSuggestions/SearchScopesAndSuggestions.swift) · [Side Drawer](Components/Navigation/SideDrawer/SideDrawer.swift) · [Sidebar Adaptive Tabs](Components/Navigation/SidebarAdaptiveTabs/SidebarAdaptiveTabs.swift) · [Tab Navigation State Preserve](Components/Navigation/TabNavigationStatePreserve/TabNavigationStatePreserve.swift) · [Two Pane Split Layout](Components/Navigation/TwoPaneSplitLayout/TwoPaneSplitLayout.swift) · [Winding Level Path](Components/Navigation/WindingLevelPath/WindingLevelPath.swift) |
| <img src="Components/Patterns/CalculatorPad/CalculatorPad.webp" width="120" alt="Calculator Pad preview"> | [Patterns](catalog/Patterns.md) | 8 | [Calculator Pad](Components/Patterns/CalculatorPad/CalculatorPad.swift) · [Login Sign Up Card](Components/Patterns/LoginSignUpCard/LoginSignUpCard.swift) · [Payment Success Screen](Components/Patterns/PaymentSuccessScreen/PaymentSuccessScreen.swift) · [Permission Primer Screen](Components/Patterns/PermissionPrimerScreen/PermissionPrimerScreen.swift) · [Settings Screen Grouped](Components/Patterns/SettingsScreenGrouped/SettingsScreenGrouped.swift) · [Terminal Window](Components/Patterns/TerminalWindow/TerminalWindow.swift) · [Vertical Timeline](Components/Patterns/VerticalTimeline/VerticalTimeline.swift) · [Weather Forecast Screen](Components/Patterns/WeatherForecastScreen/WeatherForecastScreen.swift) |
| <img src="Components/Pickers/AnalogClockTimePicker/AnalogClockTimePicker.webp" width="120" alt="Analog Clock Time Picker preview"> | [Pickers](catalog/Pickers.md) | 11 | [Analog Clock Time Picker](Components/Pickers/AnalogClockTimePicker/AnalogClockTimePicker.swift) · [Color Wheel Picker](Components/Pickers/ColorWheelPicker/ColorWheelPicker.swift) · [Country Picker](Components/Pickers/CountryPicker/CountryPicker.swift) · [Emoji Picker](Components/Pickers/EmojiPicker/EmojiPicker.swift) · [Floating Bubble Picker](Components/Pickers/FloatingBubblePicker/FloatingBubblePicker.swift) · [Inline Date Picker Disclosure](Components/Pickers/InlineDatePickerDisclosure/InlineDatePickerDisclosure.swift) · [Month Year Picker](Components/Pickers/MonthYearPicker/MonthYearPicker.swift) · [Mood Flower Picker](Components/Pickers/MoodFlowerPicker/MoodFlowerPicker.swift) · [Multi Photo Picker Tray](Components/Pickers/MultiPhotoPickerTray/MultiPhotoPickerTray.swift) · [Time Slot Grid Picker](Components/Pickers/TimeSlotGridPicker/TimeSlotGridPicker.swift) · [Wheel Picker](Components/Pickers/WheelPicker/WheelPicker.swift) |
| <img src="Components/Playful/BubbleWrapPop/BubbleWrapPop.webp" width="120" alt="Bubble Wrap Pop preview"> | [Playful](catalog/Playful.md) | 9 | [Bubble Wrap Pop](Components/Playful/BubbleWrapPop/BubbleWrapPop.swift) · [Dice Roller](Components/Playful/DiceRoller/DiceRoller.swift) · [Game Of Life Grid](Components/Playful/GameOfLifeGrid/GameOfLifeGrid.swift) · [Memory Match Game](Components/Playful/MemoryMatchGame/MemoryMatchGame.swift) · [Quiz Question Flow](Components/Playful/QuizQuestionFlow/QuizQuestionFlow.swift) · [Sliding Tile Puzzle](Components/Playful/SlidingTilePuzzle/SlidingTilePuzzle.swift) · [Slot Machine Reels](Components/Playful/SlotMachineReels/SlotMachineReels.swift) · [Spin Wheel Roulette](Components/Playful/SpinWheelRoulette/SpinWheelRoulette.swift) · [Tic Tac Toe Board](Components/Playful/TicTacToeBoard/TicTacToeBoard.swift) |
| <img src="Components/Profiles/FollowToggleButton/FollowToggleButton.webp" width="120" alt="Follow Toggle Button preview"> | [Profiles](catalog/Profiles.md) | 6 | [Follow Toggle Button](Components/Profiles/FollowToggleButton/FollowToggleButton.swift) · [Generated Avatar](Components/Profiles/GeneratedAvatar/GeneratedAvatar.swift) · [Presence Status Avatar](Components/Profiles/PresenceStatusAvatar/PresenceStatusAvatar.swift) · [Profile Header Stretchy](Components/Profiles/ProfileHeaderStretchy/ProfileHeaderStretchy.swift) · [Stories Viewer](Components/Profiles/StoriesViewer/StoriesViewer.swift) · [Story Ring Avatar](Components/Profiles/StoryRingAvatar/StoryRingAvatar.swift) |
| <img src="Components/Progress/ActivityRings/ActivityRings.webp" width="120" alt="Activity Rings preview"> | [Progress](catalog/Progress.md) | 8 | [Activity Rings](Components/Progress/ActivityRings/ActivityRings.swift) · [Circular Progress Ring](Components/Progress/CircularProgressRing/CircularProgressRing.swift) · [Countdown Ring](Components/Progress/CountdownRing/CountdownRing.swift) · [Download Pill Progress](Components/Progress/DownloadPillProgress/DownloadPillProgress.swift) · [Gradient Progress Bar](Components/Progress/GradientProgressBar/GradientProgressBar.swift) · [Liquid Fill Progress](Components/Progress/LiquidFillProgress/LiquidFillProgress.swift) · [Step Progress Indicator](Components/Progress/StepProgressIndicator/StepProgressIndicator.swift) · [Stopwatch With Laps](Components/Progress/StopwatchWithLaps/StopwatchWithLaps.swift) |
| <img src="Components/Scrolling/AutoAdvanceCarousel/AutoAdvanceCarousel.webp" width="120" alt="Auto Advance Carousel preview"> | [Scrolling](catalog/Scrolling.md) | 17 | [Auto Advance Carousel](Components/Scrolling/AutoAdvanceCarousel/AutoAdvanceCarousel.swift) · [Cover Flow Carousel](Components/Scrolling/CoverFlowCarousel/CoverFlowCarousel.swift) · [Hide On Scroll Bar](Components/Scrolling/HideOnScrollBar/HideOnScrollBar.swift) · [Infinite Marquee Row](Components/Scrolling/InfiniteMarqueeRow/InfiniteMarqueeRow.swift) · [Liquid Pull To Refresh](Components/Scrolling/LiquidPullToRefresh/LiquidPullToRefresh.swift) · [Netflix Rows Scroller](Components/Scrolling/NetflixRowsScroller/NetflixRowsScroller.swift) · [Onboarding Pager](Components/Scrolling/OnboardingPager/OnboardingPager.swift) · [Paged Grid Launcher](Components/Scrolling/PagedGridLauncher/PagedGridLauncher.swift) · [Parallax Cards Row](Components/Scrolling/ParallaxCardsRow/ParallaxCardsRow.swift) · [Peek Carousel](Components/Scrolling/PeekCarousel/PeekCarousel.swift) · [Pull Progress Refresh](Components/Scrolling/PullProgressRefresh/PullProgressRefresh.swift) · [Scroll Fade Cards](Components/Scrolling/ScrollFadeCards/ScrollFadeCards.swift) · [Scroll Progress Bar](Components/Scrolling/ScrollProgressBar/ScrollProgressBar.swift) · [Scroll Visibility Reveal](Components/Scrolling/ScrollVisibilityReveal/ScrollVisibilityReveal.swift) · [Sticky Parallax Header](Components/Scrolling/StickyParallaxHeader/StickyParallaxHeader.swift) · [Sticky Stacked Cards](Components/Scrolling/StickyStackedCards/StickyStackedCards.swift) · [Vertical Full Screen Feed](Components/Scrolling/VerticalFullScreenFeed/VerticalFullScreenFeed.swift) |
| <img src="Components/Sheets/ActionSheetMenu/ActionSheetMenu.webp" width="120" alt="Action Sheet Menu preview"> | [Sheets](catalog/Sheets.md) | 7 | [Action Sheet Menu](Components/Sheets/ActionSheetMenu/ActionSheetMenu.swift) · [Custom Detent Sheet](Components/Sheets/CustomDetentSheet/CustomDetentSheet.swift) · [Dynamic Height Tray](Components/Sheets/DynamicHeightTray/DynamicHeightTray.swift) · [Filter Options Sheet](Components/Sheets/FilterOptionsSheet/FilterOptionsSheet.swift) · [Floating Card Sheet](Components/Sheets/FloatingCardSheet/FloatingCardSheet.swift) · [Unsaved Changes Sheet](Components/Sheets/UnsavedChangesSheet/UnsavedChangesSheet.swift) · [What's New Sheet](Components/Sheets/WhatsNewSheet/WhatsNewSheet.swift) |
| <img src="Components/Tabs/MinimizingTabBar/MinimizingTabBar.webp" width="120" alt="Minimizing Tab Bar preview"> | [Tabs](catalog/Tabs.md) | 5 | [Minimizing Tab Bar](Components/Tabs/MinimizingTabBar/MinimizingTabBar.swift) · [Notched Tab Bar](Components/Tabs/NotchedTabBar/NotchedTabBar.swift) · [Scrolling Tab Strip](Components/Tabs/ScrollingTabStrip/ScrollingTabStrip.swift) · [Search Tab Screen](Components/Tabs/SearchTabScreen/SearchTabScreen.swift) · [Tabs Picker Pages](Components/Tabs/TabsPickerPages/TabsPickerPages.swift) |
| <img src="Components/Text/AnimatedGradientText/AnimatedGradientText.webp" width="120" alt="Animated Gradient Text preview"> | [Text](catalog/Text.md) | 22 | [Animated Gradient Text](Components/Text/AnimatedGradientText/AnimatedGradientText.swift) · [Bouncy Letters Text](Components/Text/BouncyLettersText/BouncyLettersText.swift) · [Circular Text](Components/Text/CircularText/CircularText.swift) · [Code Block View](Components/Text/CodeBlockView/CodeBlockView.swift) · [Counting Number Text](Components/Text/CountingNumberText/CountingNumberText.swift) · [Dot Matrix Ticker](Components/Text/DotMatrixTicker/DotMatrixTicker.swift) · [Glitch Text](Components/Text/GlitchText/GlitchText.swift) · [Glyph Wave Text](Components/Text/GlyphWaveText/GlyphWaveText.swift) · [Hand Drawn Highlight Text](Components/Text/HandDrawnHighlightText/HandDrawnHighlightText.swift) · [Highlighted Search Text](Components/Text/HighlightedSearchText/HighlightedSearchText.swift) · [Karaoke Lyrics Text](Components/Text/KaraokeLyricsText/KaraokeLyricsText.swift) · [Linkified Text](Components/Text/LinkifiedText/LinkifiedText.swift) · [Markdown Blocks View](Components/Text/MarkdownBlocksView/MarkdownBlocksView.swift) · [Marquee Text](Components/Text/MarqueeText/MarqueeText.swift) · [Read More Text](Components/Text/ReadMoreText/ReadMoreText.swift) · [Rotating Words Text](Components/Text/RotatingWordsText/RotatingWordsText.swift) · [Scramble Text](Components/Text/ScrambleText/ScrambleText.swift) · [Shimmer Text](Components/Text/ShimmerText/ShimmerText.swift) · [Spoiler Dust Text](Components/Text/SpoilerDustText/SpoilerDustText.swift) · [Streaming Text](Components/Text/StreamingText/StreamingText.swift) · [Text Blur Reveal](Components/Text/TextBlurReveal/TextBlurReveal.swift) · [Typewriter Text](Components/Text/TypewriterText/TypewriterText.swift) |
| <img src="Components/Toolbars/CollapsingBottomBar/CollapsingBottomBar.webp" width="120" alt="Collapsing Bottom Bar preview"> | [Toolbars](catalog/Toolbars.md) | 4 | [Collapsing Bottom Bar](Components/Toolbars/CollapsingBottomBar/CollapsingBottomBar.swift) · [Floating Dock Bar](Components/Toolbars/FloatingDockBar/FloatingDockBar.swift) · [Minimizing Navigation Bar](Components/Toolbars/MinimizingNavigationBar/MinimizingNavigationBar.swift) · [Toolbar Spacer Groups](Components/Toolbars/ToolbarSpacerGroups/ToolbarSpacerGroups.swift) |
| <img src="Components/Transitions/BlurFadeTransition/BlurFadeTransition.webp" width="120" alt="Blur Fade Transition preview"> | [Transitions](catalog/Transitions.md) | 15 | [Blur Fade Transition](Components/Transitions/BlurFadeTransition/BlurFadeTransition.swift) · [Circle Reveal Transition](Components/Transitions/CircleRevealTransition/CircleRevealTransition.swift) · [Content Swap Transition](Components/Transitions/ContentSwapTransition/ContentSwapTransition.swift) · [Cross Fade Navigation](Components/Transitions/CrossFadeNavigation/CrossFadeNavigation.swift) · [Dissolve Shader Transition](Components/Transitions/DissolveShaderTransition/DissolveShaderTransition.swift) · [Flip Card Transition](Components/Transitions/FlipCardTransition/FlipCardTransition.swift) · [Interactive Pager Transition](Components/Transitions/InteractivePagerTransition/InteractivePagerTransition.swift) · [Liquid Swipe Pager](Components/Transitions/LiquidSwipePager/LiquidSwipePager.swift) · [Matched Hero Card](Components/Transitions/MatchedHeroCard/MatchedHeroCard.swift) · [Parallax Push Transition](Components/Transitions/ParallaxPushTransition/ParallaxPushTransition.swift) · [Shatter Transition](Components/Transitions/ShatterTransition/ShatterTransition.swift) · [Slide Scale Transition](Components/Transitions/SlideScaleTransition/SlideScaleTransition.swift) · [Staggered Appear List](Components/Transitions/StaggeredAppearList/StaggeredAppearList.swift) · [Symbol Morph Toggle](Components/Transitions/SymbolMorphToggle/SymbolMorphToggle.swift) · [Zoom Hero Transition](Components/Transitions/ZoomHeroTransition/ZoomHeroTransition.swift) |

<!-- catalog:end -->

## How the catalog is organized

Each component lives in its own folder, under its category:

```text
Components/
  <Category>/
    <Name>/
      <Name>.swift       The component, a demo and a preview, in one file
      <Name>.meta.json   Keywords, minimum iOS, APIs used, difficulty, origin
      <Name>.webp        An animated preview of what it looks like
      <Name>.metal       Its Metal shader, in the few components that have one
```

## The rules every component keeps

- **Self-contained.** One file wherever possible, with no dependency on
  another component, a package or an asset you would have to bring along. The
  one exception is a component drawn by a Metal shader: it has a second file to
  copy, `<Name>.metal`, and its documentation says so.
- **Current.** Swift 6, Observation and Swift Testing. Nothing deprecated.
- **Honest about versions.** A component that needs a newer iOS says so with
  `@available` and in its metadata. It adds a fallback only where one is
  natural.
- **Accessible.** It respects Reduce Motion, Dynamic Type and VoiceOver, and it
  works in right-to-left layouts.
- **Visible.** Every component has an animated preview, here and on the site.
- **Clean origin.** Original work, or code under a compatible license with its
  notice kept. See [where code may come from](CONTRIBUTING.md#where-code-may-come-from).

## Development

Node 24 or later and Xcode 27.2 or later. The scripts have no dependencies.

```sh
make catalog         # rewrite the generated files after changing a component
make check           # fail if a component breaks a rule or a generated file is stale
make test            # the tests of the catalog tooling and of the skill build
make record          # record the preview of a component in the simulator
make docs            # build the site into docs/dist
make showcase-test   # run the Swift Testing suite in the simulator
make verify          # check, test, the main-actor build and the Showcase tests
```

CI runs the checks, the site and the Showcase tests on iOS 26 and iOS 18 for
every pull request. A change is done when `make verify` passes.
[AGENTS.md](AGENTS.md) has every command and the rules.

## Contributing

Ideas, components and fixes are welcome. Start with
[CONTRIBUTING.md](CONTRIBUTING.md). Everyone involved follows the
[code of conduct](CODE_OF_CONDUCT.md), and vulnerabilities go through
[SECURITY.md](SECURITY.md).

## Credits

Most components are original. The ones that take an idea from somewhere say
so in their metadata, with a link: nine from the tutorials of
[Kavsoft](https://www.youtube.com/@Kavsoft), and others from Apple's own apps,
two WWDC sessions, Blinkist, Family and Magic UI. No code was taken from any
of them: each is an implementation written from scratch.

## License

[MIT](LICENSE) © 2026 Oscar Canton and contributors. Each Swift and Metal file
carries a short copyright header, so the notice travels with the code when you
copy it. Code imported from other projects keeps its original license and
notice.

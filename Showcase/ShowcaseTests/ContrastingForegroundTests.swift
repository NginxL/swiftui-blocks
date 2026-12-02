// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI
import Testing
@testable import Showcase

/// Every component that draws over a color it is given carries its own copy of
/// the style, because a component is one file. This runs the same cases on each.
struct ContrastingForegroundTests {
    private static let styles: [(String, @Sendable (Color) -> Color)] = [
        ("AchievementBadgeUnlock", { AchievementBadgeUnlockContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("AddToCartStepper", { AddToCartStepperContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("AnalogClockTimePicker", { AnalogClockTimePickerContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("AnimatedBadgeCount", { AnimatedBadgeCountContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("BadgedIconButton", { BadgedIconButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("ButtonVariantStyle", { ButtonVariantStyleContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("CalculatorPad", { CalculatorPadContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("CheckmarkBoxToggleStyle", { CheckmarkBoxToggleStyleContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("CircleExpandOnboarding", { CircleExpandOnboardingContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("CompletionSwipeRow", { CompletionSwipeRowContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("DayScheduleTimeline", { DayScheduleTimelineContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("DeliveryTrackerCard", { DeliveryTrackerCardContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("DepthPushButtonStyle", { DepthPushButtonStyleContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("DiceRoller", { DiceRollerContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("DownloadPillProgress", { DownloadPillProgressContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("ElasticDragButton", { ElasticDragButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("ExpandableInfoCard", { ExpandableInfoCardContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FeatureComparisonTable", { FeatureComparisonTableContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FilterChipGroup", { FilterChipGroupContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FloatingActionMenu", { FloatingActionMenuContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FloatingBubblePicker", { FloatingBubblePickerContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FolderOpenCard", { FolderOpenCardContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FollowToggleButton", { FollowToggleButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("FunnelChart", { FunnelChartContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("GeneratedAvatar", { GeneratedAvatarContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("GooeyFloatingMenu", { GooeyFloatingMenuContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("HoldToConfirmButton", { HoldToConfirmButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("KeyboardTrackingInputBar", { KeyboardTrackingInputBarContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("LiquidFillProgress", { LiquidFillProgressContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("LogoMaskReveal", { LogoMaskRevealContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("MapCardsCarousel", { MapCardsCarouselContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("MapClusterAnnotations", { MapClusterAnnotationsContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("MapPinLocationPicker", { MapPinLocationPickerContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("MonthYearPicker", { MonthYearPickerContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("MorphingSubmitButton", { MorphingSubmitButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("NestedCommentThread", { NestedCommentThreadContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("NeumorphicControls", { NeumorphicControlsContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("PermissionPrimerScreen", { PermissionPrimerScreenContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("PodiumLeaderboard", { PodiumLeaderboardContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("PomodoroTimerCard", { PomodoroTimerCardContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("PromptComposerBar", { PromptComposerBarContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("PulseRingButton", { PulseRingButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("ScrollToTopButton", { ScrollToTopButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SeatSelectionMap", { SeatSelectionMapContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SettingsScreenGrouped", { SettingsScreenGroupedContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SlidingTilePuzzle", { SlidingTilePuzzleContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SlotMachineReels", { SlotMachineReelsContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SelectAllChecklist", { SelectAllChecklistContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SettingsToggleRow", { SettingsToggleRowContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("ShrinkingExtendedButton", { ShrinkingExtendedButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SplitActionButton", { SplitActionButtonContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("StreakCalendar", { StreakCalendarContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("SwipeActionRow", { SwipeActionRowContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("TearOffTicketCard", { TearOffTicketCardContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("TooltipPopover", { TooltipPopoverContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("TreemapChart", { TreemapChartContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("VerticalFillSlider", { VerticalFillSliderContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("VerticalTimeline", { VerticalTimelineContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("VoiceMessageRecorder", { VoiceMessageRecorderContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("WeekScheduleGrid", { WeekScheduleGridContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("WeekdaySegmentedPicker", { WeekdaySegmentedPickerContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("WindingLevelPath", { WindingLevelPathContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
        ("YearOverviewCalendar", { YearOverviewCalendarContrastingForeground(background: $0).resolve(in: EnvironmentValues()) }),
    ]

    @Test(arguments: styles.indices)
    func aLightColorGetsBlack(index: Int) {
        let foreground = Self.styles[index].1

        #expect(foreground(.white) == .black)
        #expect(foreground(.yellow) == .black)
        #expect(foreground(Color(red: 0.8, green: 0.9, blue: 1)) == .black)
    }

    @Test(arguments: styles.indices)
    func aDarkOrSaturatedColorKeepsWhite(index: Int) {
        let foreground = Self.styles[index].1

        #expect(foreground(.black) == .white)
        #expect(foreground(.blue) == .white)
        #expect(foreground(.indigo) == .white)
        #expect(foreground(.red) == .white)
        #expect(foreground(.green) == .white)
        #expect(foreground(.orange) == .white)
    }
}

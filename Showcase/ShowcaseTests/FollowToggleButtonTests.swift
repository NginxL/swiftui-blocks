// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct FollowToggleButtonTests {
    @Test func followingStartsALoadThatEndsFollowing() throws {
        let phase = FollowToggleButtonPhase(isFollowing: false, isLoading: false)

        let loading = try #require(phase.afterTap)

        #expect(loading == .loading(wasFollowing: false))
        #expect(loading.isFollowing(afterSucceeded: true) == true)
    }

    @Test func unfollowingStartsALoadThatEndsNotFollowing() throws {
        let phase = FollowToggleButtonPhase(isFollowing: true, isLoading: false)

        let loading = try #require(phase.afterTap)

        #expect(loading == .loading(wasFollowing: true))
        #expect(loading.isFollowing(afterSucceeded: true) == false)
    }

    @Test func aFailedRequestLeavesTheBindingAsItIs() {
        #expect(FollowToggleButtonPhase.loading(wasFollowing: false).isFollowing(afterSucceeded: false) == nil)
        #expect(FollowToggleButtonPhase.loading(wasFollowing: true).isFollowing(afterSucceeded: false) == nil)
    }

    @Test func aLateFailureKeepsAFollowAnotherButtonSaved() throws {
        let loading = try #require(FollowToggleButtonPhase(isFollowing: false, isLoading: false).afterTap)
        var isFollowing = true

        if let value = loading.isFollowing(afterSucceeded: false) {
            isFollowing = value
        }

        #expect(isFollowing)
        #expect(FollowToggleButtonPhase(isFollowing: isFollowing, isLoading: false) == .following)
    }

    @Test func aFailedRequestReturnsToThePreviousState() throws {
        let loading = try #require(FollowToggleButtonPhase(isFollowing: false, isLoading: false).afterTap)
        var isFollowing = false

        if let value = loading.isFollowing(afterSucceeded: false) {
            isFollowing = value
        }

        #expect(FollowToggleButtonPhase(isFollowing: isFollowing, isLoading: false) == .notFollowing)
    }

    @Test func theBadgeIgnoresTapsOnceFollowing() {
        #expect(!FollowToggleButtonPhase.following.acceptsTap(on: .badge))
        #expect(FollowToggleButtonPhase.notFollowing.acceptsTap(on: .badge))
        #expect(FollowToggleButtonPhase.following.acceptsTap(on: .capsule))
    }

    @Test func tapsWhileLoadingAreIgnored() {
        #expect(FollowToggleButtonPhase.loading(wasFollowing: false).afterTap == nil)
        #expect(FollowToggleButtonPhase.loading(wasFollowing: true).afterTap == nil)
    }

    @Test func onlyUnfollowingAsksForConfirmation() {
        #expect(FollowToggleButtonPhase.following.asksToConfirm)
        #expect(!FollowToggleButtonPhase.notFollowing.asksToConfirm)
        #expect(!FollowToggleButtonPhase.loading(wasFollowing: true).asksToConfirm)
    }

    @Test func aLoadKeepsShowingThePreviousState() {
        #expect(FollowToggleButtonPhase(isFollowing: true, isLoading: true) == .loading(wasFollowing: true))
        #expect(FollowToggleButtonPhase.loading(wasFollowing: true).showsFollowing)
        #expect(!FollowToggleButtonPhase.loading(wasFollowing: false).showsFollowing)
    }
}

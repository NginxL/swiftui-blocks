// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import Testing
@testable import Showcase

struct LoginSignUpCardTests {
    private let complete = LoginSignUpCardForm(
        name: "Alex Rivera",
        email: "alex@example.com",
        password: "correct horse",
        confirmPassword: "correct horse"
    )

    @Test func logInShowsOnlyEmailAndPassword() {
        #expect(LoginSignUpCardLogic.fields(in: .logIn) == [.email, .password])
    }

    @Test func signUpAddsNameAndConfirmation() {
        #expect(LoginSignUpCardLogic.fields(in: .signUp) == [.name, .email, .password, .confirmPassword])
    }

    @Test func nextFieldFollowsTheOrderOfTheMode() {
        #expect(LoginSignUpCardLogic.field(after: .email, in: .logIn) == .password)
        #expect(LoginSignUpCardLogic.field(after: .password, in: .logIn) == nil)
        #expect(LoginSignUpCardLogic.field(after: .name, in: .signUp) == .email)
        #expect(LoginSignUpCardLogic.field(after: .password, in: .signUp) == .confirmPassword)
        #expect(LoginSignUpCardLogic.field(after: .confirmPassword, in: .signUp) == nil)
    }

    @Test(arguments: ["alex@example.com", " alex.r+news@mail.example.org ", "a@b.co"])
    func acceptsEmailsWithALocalPartAndADottedDomain(email: String) {
        #expect(LoginSignUpCardLogic.isEmail(email))
    }

    @Test(arguments: ["", "alex", "alex@", "@example.com", "alex@example", "alex@.com", "alex@example.", "al ex@example.com", "alex@@example.com"])
    func rejectsTextThatIsNotShapedLikeAnEmail(email: String) {
        #expect(!LoginSignUpCardLogic.isEmail(email))
    }

    @Test func aCompleteFormHasNoIssueInEitherMode() {
        #expect(LoginSignUpCardLogic.issues(in: complete, mode: .logIn, minimumPasswordLength: 8).isEmpty)
        #expect(LoginSignUpCardLogic.issues(in: complete, mode: .signUp, minimumPasswordLength: 8).isEmpty)
    }

    @Test func emptyFieldsAskToBeFilledInTheOrderTheyAreShown() {
        let issues = LoginSignUpCardLogic.issues(in: LoginSignUpCardForm(), mode: .signUp, minimumPasswordLength: 8)

        #expect(issues.map { $0.field } == [.name, .email, .password, .confirmPassword])
        #expect(issues.map { $0.issue } == [.nameMissing, .emailMissing, .passwordMissing, .confirmationMissing])
    }

    @Test func aBlankNameIsMissing() {
        var form = complete
        form.name = "   "

        #expect(LoginSignUpCardLogic.issue(for: .name, in: form, mode: .signUp, minimumPasswordLength: 8) == .nameMissing)
    }

    @Test func aMalformedEmailIsInvalid() {
        var form = complete
        form.email = "alex@example"

        #expect(LoginSignUpCardLogic.issue(for: .email, in: form, mode: .logIn, minimumPasswordLength: 8) == .emailInvalid)
    }

    @Test func aShortPasswordIsRefusedOnlyWhenSigningUp() {
        var form = complete
        form.password = "1234567"
        form.confirmPassword = "1234567"

        #expect(LoginSignUpCardLogic.issue(for: .password, in: form, mode: .signUp, minimumPasswordLength: 8) == .passwordTooShort(8))
        #expect(LoginSignUpCardLogic.issue(for: .password, in: form, mode: .logIn, minimumPasswordLength: 8) == nil)
    }

    @Test func aPasswordOfExactlyTheMinimumLengthIsAccepted() {
        var form = complete
        form.password = "12345678"
        form.confirmPassword = "12345678"

        #expect(LoginSignUpCardLogic.issue(for: .password, in: form, mode: .signUp, minimumPasswordLength: 8) == nil)
    }

    @Test func aConfirmationThatDiffersIsRefused() {
        var form = complete
        form.confirmPassword = "correct horse!"

        #expect(LoginSignUpCardLogic.issue(for: .confirmPassword, in: form, mode: .signUp, minimumPasswordLength: 8) == .passwordsDiffer)
    }

    @Test func logInIgnoresTheFieldsItDoesNotShow() {
        let form = LoginSignUpCardForm(email: "alex@example.com", password: "pw")

        #expect(LoginSignUpCardLogic.issues(in: form, mode: .logIn, minimumPasswordLength: 8).isEmpty)
    }

    @Test func submittedFormTrimsTheNameAndTheEmailButNotThePassword() {
        let form = LoginSignUpCardForm(name: "  Alex ", email: " alex@example.com\n", password: " pw ", confirmPassword: " pw ")

        let submitted = LoginSignUpCardLogic.submitted(form)

        #expect(submitted.name == "Alex")
        #expect(submitted.email == "alex@example.com")
        #expect(submitted.password == " pw ")
    }
}

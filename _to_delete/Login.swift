//
//  Login.swift
//  loop
//
//  "How Loop works" + Get started. Get started opens the sign-in drawer.
//
import SwiftUI
import ComposableArchitecture

struct LoginView: View {
    let store: StoreOf<AuthProvider>

    @State private var showProviders = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let steps: [(number: String, text: String)] = [
        ("01", "Your alarm rings.\nApps you pick lock."),
        ("02", "Do one Wake-up Task:\nwalk, stretch, a puzzle."),
        ("03", "Apps unlock. Your\nLoop Index moves."),
    ]

    /// The step shown highlighted (black row). Fixed on the last step, as in the design.
    private let highlightedStep = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("How Loop works")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(DesignSystem.Semantic.textPrimary)
                .padding(.horizontal, DesignSystem.Spacing.XXL)
                .padding(.top, DesignSystem.Spacing.lg)
                .padding(.bottom, DesignSystem.Spacing.XXL)

            Divider()

            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                StepRow(
                    number: step.number,
                    text: step.text,
                    isHighlighted: index == highlightedStep
                )
                if index < steps.count - 1, index != highlightedStep, index + 1 != highlightedStep {
                    Divider()
                }
            }

            Spacer()

            VStack(spacing: DesignSystem.Spacing.md) {
                AppButton("Get started") {
                    showProviders = true
                }

                Text("By continuing you agree to our \(Text("Terms").underline()) and \(Text("Privacy Policy").underline())")
                    .font(.caption2)
                    .foregroundStyle(DesignSystem.Semantic.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, DesignSystem.Spacing.lg)
            .padding(.bottom, DesignSystem.Spacing.lg)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(DesignSystem.Semantic.backgroundPrimary.ignoresSafeArea())
        .sheet(isPresented: $showProviders) {
            providersSheet
        }
    }

    // MARK: - Sign-in drawer

    private var providersSheet: some View {
        NavigationStack {
            VStack(spacing: DesignSystem.Spacing.lg) {
                AppButton(
                    backgroundColor: DesignSystem.Semantic.foregroundPrimary,
                    foregroundColor: DesignSystem.Semantic.foregroundInverse,
                    action: {
                        showProviders = false
                        store.send(.loginTapped(.apple))
                    }
                ) {
                    Label("Continue with Apple", systemImage: "apple.logo")
                }

                AppButton(
                    variant: .secondary,
                    action: {
                        showProviders = false
                        store.send(.loginTapped(.google))
                    }
                ) {
                    HStack(spacing: DesignSystem.Spacing.sm) {
                        Image("GoogleIcon")
                        Text("Continue with Google")
                    }
                }
            }
            .padding(DesignSystem.Spacing.lg)
            .navigationTitle("Get started")
            .navigationBarTitleDisplayMode(.inline)
        }
        .tint(DesignSystem.Semantic.textPrimary)
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(200)])
        .presentationDragIndicator(.visible)
    }
}

private struct StepRow: View {
    let number: String
    let text: String
    let isHighlighted: Bool

    var body: some View {
        HStack(spacing: DesignSystem.Spacing.XXL) {
            Text(number)
                .font(.system(size: 64, weight: .light))
                .monospacedDigit()
                .frame(minWidth: 72, alignment: .leading)

            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .foregroundStyle(isHighlighted ? DesignSystem.Semantic.foregroundInverse : DesignSystem.Semantic.textPrimary)
        .padding(.horizontal, DesignSystem.Spacing.XXL)
        .padding(.vertical, DesignSystem.Spacing.XXL)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isHighlighted ? DesignSystem.Semantic.foregroundPrimary : .clear)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        LoginView(store: Store(initialState: AuthProvider.State()) {
            AuthProvider()
        })
    }
}

//
//  NotchOnboardingView.swift
//  Horizon
//

import AppKit
import AVFoundation
import Defaults
import SwiftUI

private let calendarService = CalendarService()

struct NotchOnboardingView: View {
    @State private var step: OnboardingStep
    let onFinish: () -> Void
    let onOpenSettings: () -> Void

    init(
        step: OnboardingStep = .welcome,
        onFinish: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        _step = State(initialValue: step)
        self.onFinish = onFinish
        self.onOpenSettings = onOpenSettings
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch step {
                case .welcome:
                    NotchWelcomeStepView {
                        advance(to: .cameraPermission)
                    }
                    .transition(notchTransition)

                case .cameraPermission:
                    NotchPermissionStepView(
                        icon: "camera.fill",
                        title: "Enable Camera Access",
                        description: "Show a live mirror preview from the notch. You can disable this anytime.",
                        onAllow: {
                            Task {
                                await AVCaptureDevice.requestAccess(for: .video)
                                advance(to: .calendarPermission)
                            }
                        },
                        onSkip: { advance(to: .calendarPermission) }
                    )
                    .transition(notchTransition)

                case .calendarPermission:
                    NotchPermissionStepView(
                        icon: "calendar",
                        title: "Enable Calendar Access",
                        description: "See upcoming events directly in Horizon.",
                        onAllow: {
                            Task {
                                _ = try? await calendarService.requestAccess(to: .event)
                                advance(to: .remindersPermission)
                            }
                        },
                        onSkip: { advance(to: .remindersPermission) }
                    )
                    .transition(notchTransition)

                case .remindersPermission:
                    NotchPermissionStepView(
                        icon: "checklist",
                        title: "Enable Reminders Access",
                        description: "Show scheduled reminders alongside your calendar.",
                        onAllow: {
                            Task {
                                _ = try? await calendarService.requestAccess(to: .reminder)
                                advance(to: .accessibilityPermission)
                            }
                        },
                        onSkip: { advance(to: .accessibilityPermission) }
                    )
                    .transition(notchTransition)

                case .accessibilityPermission:
                    NotchPermissionStepView(
                        icon: "hand.raised.fill",
                        title: "Enable Accessibility Access",
                        description: "Required to replace system HUD with Horizon overlays.",
                        onAllow: {
                            Task {
                                await XPCHelperClient.shared.ensureAccessibilityAuthorization(promptIfNeeded: true)
                                advance(to: .musicPermission)
                            }
                        },
                        onSkip: { advance(to: .musicPermission) }
                    )
                    .transition(notchTransition)

                case .musicPermission:
                    NotchMusicStepView {
                        HorizonViewCoordinator.shared.firstLaunch = false
                        advance(to: .finished)
                    }
                    .transition(notchTransition)

                case .finished:
                    NotchFinishStepView(onFinish: onFinish, onOpenSettings: onOpenSettings)
                        .transition(notchTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("Quit")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.38))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 10)
        }
        .animation(.easeInOut(duration: 0.75), value: step)
    }

    private var notchTransition: AnyTransition {
        .opacity.combined(with: .blurTransition(radius: 8))
    }

    private func advance(to next: OnboardingStep) {
        withAnimation(.easeInOut(duration: 0.75)) {
            step = next
        }
    }
}

// MARK: - Welcome

private struct NotchWelcomeStepView: View {
    let onContinue: () -> Void

    @State private var wordIndex = 0
    @State private var opacity: Double = 0
    @State private var blur: CGFloat = 14
    @State private var showAction = false

    private let words = ["Horizon", "Hello"]

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)

            Text(LocalizedStringKey(words[wordIndex]))
                .font(.system(size: 30, weight: .medium, design: .default))
                .foregroundStyle(.white.opacity(0.92))
                .opacity(opacity)
                .blur(radius: blur)
                .frame(height: 36)
                .animation(.easeInOut(duration: 0.55), value: wordIndex)

            if showAction {
                Button(action: onContinue) {
                    Text("Get started")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .blurTransition(radius: 6)))
            }

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 28)
        .task { await playWordSequence() }
    }

    private func playWordSequence() async {
        for index in words.indices {
            wordIndex = index
            blur = 14
            opacity = 0

            withAnimation(.easeOut(duration: 0.9)) {
                opacity = 1
                blur = 0
            }

            try? await Task.sleep(for: .seconds(2.8))

            withAnimation(.easeIn(duration: 0.7)) {
                opacity = 0
                blur = 10
            }

            try? await Task.sleep(for: .seconds(0.55))
        }

        withAnimation(.easeOut(duration: 0.65)) {
            showAction = true
        }
    }
}

// MARK: - Permissions

private struct NotchPermissionStepView: View {
    let icon: String
    let title: LocalizedStringKey
    let description: LocalizedStringKey
    let onAllow: () -> Void
    let onSkip: () -> Void

    @State private var appeared = false

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 4)

            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .opacity(appeared ? 1 : 0)
                .blur(radius: appeared ? 0 : 8)

            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white.opacity(0.95))
                .opacity(appeared ? 1 : 0)
                .blur(radius: appeared ? 0 : 6)

            Text(description)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.45))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 12)
                .opacity(appeared ? 1 : 0)
                .blur(radius: appeared ? 0 : 6)

            HStack(spacing: 28) {
                Button("Not Now", action: onSkip)
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.35))

                Button("Allow Access", action: onAllow)
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.top, 6)
            .opacity(appeared ? 1 : 0)

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 24)
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) {
                appeared = true
            }
        }
    }
}

// MARK: - Music

private struct NotchMusicStepView: View {
    let onContinue: () -> Void

    @Default(.mediaController) private var mediaController
    @State private var selected: MediaControllerType = Defaults[.mediaController]

    private var options: [MediaControllerType] {
        if MusicManager.shared.isNowPlayingDeprecated {
            return MediaControllerType.allCases.filter { $0 != .nowPlaying }
        }
        return MediaControllerType.allCases
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("Choose a Music Source")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.top, 4)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(options) { controller in
                        Button {
                            selected = controller
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: selected == controller ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected == controller ? .white.opacity(0.9) : .white.opacity(0.25))
                                Text(controller.rawValue)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.85))
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected == controller ? .white.opacity(0.08) : .clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(.white.opacity(selected == controller ? 0.22 : 0.08), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 160)

            Button {
                mediaController = selected
                NotificationCenter.default.post(name: Notification.Name.mediaControllerChanged, object: nil)
                onContinue()
            } label: {
                Text("Continue")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 4)
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Finish

private struct NotchFinishStepView: View {
    let onFinish: () -> Void
    let onOpenSettings: () -> Void

    @State private var appeared = false

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 4)

            Text("You're All Set")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .opacity(appeared ? 1 : 0)
                .blur(radius: appeared ? 0 : 8)

            Text("Enjoy Horizon. Customize everything in Settings anytime.")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.42))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .opacity(appeared ? 1 : 0)
                .blur(radius: appeared ? 0 : 6)

            VStack(spacing: 10) {
                Button(action: onFinish) {
                    Text("Finish")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 8)
                        .background(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button(action: onOpenSettings) {
                    Text("Open Settings")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.38))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
            .opacity(appeared ? 1 : 0)

            Spacer(minLength: 4)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.65)) {
                appeared = true
            }
        }
    }
}

private struct BlurTransitionModifier: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.blur(radius: radius)
    }
}

private extension AnyTransition {
    static func blurTransition(radius: CGFloat) -> AnyTransition {
        .modifier(
            active: BlurTransitionModifier(radius: radius),
            identity: BlurTransitionModifier(radius: 0)
        )
    }
}

#Preview {
    NotchOnboardingView(onFinish: {}, onOpenSettings: {})
        .frame(width: 720, height: 340)
        .background(.black)
}

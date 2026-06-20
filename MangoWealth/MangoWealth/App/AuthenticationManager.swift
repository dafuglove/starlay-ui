import Foundation
import LocalAuthentication
import UIKit

@MainActor
final class AuthenticationManager: ObservableObject {
    @Published var isUnlocked    = false
    @Published var failedAttempts = 0
    @Published var isLockedOut   = false
    @Published var lockoutEndTime: Date?

    private var backgroundEnteredAt: Date?

    var isFaceIDEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: UDKeys.faceIDEnabled) }
        set { UserDefaults.standard.set(newValue, forKey: UDKeys.faceIDEnabled) }
    }

    var hasPasscode: Bool { KeychainService.shared.hasPasscode() }

    var canUseBiometrics: Bool {
        let ctx = LAContext()
        var err: NSError?
        return ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
    }

    init() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(onBackground),
            name: UIApplication.didEnterBackgroundNotification, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(onForeground),
            name: UIApplication.willEnterForegroundNotification, object: nil
        )
    }

    @objc private func onBackground() {
        backgroundEnteredAt = Date()
    }

    @objc private func onForeground() {
        defer { backgroundEnteredAt = nil }
        guard let bg = backgroundEnteredAt else { return }
        if Date().timeIntervalSince(bg) >= AppConstants.backgroundLockDelay {
            isUnlocked = false
        }
    }

    // MARK: - Passcode

    func verifyPasscode(_ passcode: String) -> Bool {
        guard !isLockedOut else { return false }
        if KeychainService.shared.verifyPasscode(passcode) {
            isUnlocked     = true
            failedAttempts = 0
            return true
        }
        failedAttempts += 1
        if failedAttempts >= AppConstants.maxFailedAttempts { startLockout() }
        return false
    }

    func changePasscode(old: String, new: String) -> Bool {
        guard KeychainService.shared.verifyPasscode(old) else { return false }
        return KeychainService.shared.savePasscode(new)
    }

    private func startLockout() {
        isLockedOut    = true
        lockoutEndTime = Date().addingTimeInterval(AppConstants.lockoutDuration)
        Task {
            try? await Task.sleep(for: .seconds(AppConstants.lockoutDuration))
            isLockedOut    = false
            failedAttempts = 0
            lockoutEndTime = nil
        }
    }

    // MARK: - Biometrics

    func authenticateWithBiometrics() async {
        guard isFaceIDEnabled, canUseBiometrics else { return }
        let ctx = LAContext()
        do {
            let ok = try await ctx.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Xác thực để mở Mango Wealth"
            )
            if ok {
                isUnlocked     = true
                failedAttempts = 0
            }
        } catch {}
    }

    func lock() { isUnlocked = false }
}

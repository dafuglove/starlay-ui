import SwiftUI

struct LockView: View {
    @EnvironmentObject var authManager: AuthenticationManager
    @State private var passcode      = ""
    @State private var confirmCode   = ""
    @State private var shakeAmount: CGFloat = 0
    @State private var showError     = false
    @State private var setupStep: SetupStep = .enter

    enum SetupStep { case enter, confirm }

    var isFirstLaunch: Bool { !authManager.hasPasscode }
    var promptText: String {
        if authManager.isLockedOut { return "Tài khoản bị khoá tạm thời" }
        if isFirstLaunch { return setupStep == .enter ? "Tạo mã PIN 6 số" : "Nhập lại để xác nhận" }
        return "Nhập mã PIN"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                logoSection
                Spacer().frame(height: 48)
                statusSection
                Spacer().frame(height: 32)
                pinDots
                    .offset(x: shakeAmount)
                Spacer().frame(height: 48)
                numpad
                Spacer().frame(height: 24)
                biometricsButton
                Spacer()
            }
        }
        .onAppear {
            if !isFirstLaunch && authManager.isFaceIDEnabled {
                Task { await authManager.authenticateWithBiometrics() }
            }
        }
    }

    // MARK: - Subviews

    private var logoSection: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.mangoOrange.opacity(0.15))
                    .frame(width: 88, height: 88)
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Color.mangoOrange)
            }
            Text("Mango Wealth")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.white)
        }
    }

    private var statusSection: some View {
        VStack(spacing: 6) {
            Text(promptText)
                .font(.subheadline)
                .foregroundColor(.secondary)

            if authManager.isLockedOut, let end = authManager.lockoutEndTime {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let secs = max(0, Int(end.timeIntervalSinceNow))
                    Text("Thử lại sau \(secs) giây")
                        .font(.caption)
                        .foregroundColor(.mangoRed)
                }
            }

            if showError && !authManager.isLockedOut {
                Text("Mã PIN không đúng · \(authManager.failedAttempts)/\(AppConstants.maxFailedAttempts) lần")
                    .font(.caption)
                    .foregroundColor(.mangoRed)
                    .transition(.opacity)
            }
        }
    }

    private var pinDots: some View {
        HStack(spacing: 18) {
            ForEach(0..<6, id: \.self) { i in
                Circle()
                    .fill(i < passcode.count ? Color.mangoOrange : Color.white.opacity(0.2))
                    .frame(width: 13, height: 13)
                    .animation(.easeInOut(duration: 0.1), value: passcode.count)
            }
        }
    }

    private var numpad: some View {
        VStack(spacing: 14) {
            ForEach([[1,2,3],[4,5,6],[7,8,9]], id: \.self) { row in
                HStack(spacing: 20) {
                    ForEach(row, id: \.self) { n in
                        numpadKey(label: "\(n)")
                    }
                }
            }
            HStack(spacing: 20) {
                // Empty placeholder
                Color.clear.frame(width: 74, height: 74)
                numpadKey(label: "0")
                Button { deleteLastDigit() } label: {
                    Image(systemName: "delete.left.fill")
                        .font(.title2)
                        .frame(width: 74, height: 74)
                        .foregroundColor(.white.opacity(0.7))
                }
            }
        }
    }

    private func numpadKey(label: String) -> some View {
        Button { appendDigit(label) } label: {
            Text(label)
                .font(.system(size: 28, weight: .regular, design: .rounded))
                .frame(width: 74, height: 74)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
                .foregroundColor(.white)
        }
        .disabled(authManager.isLockedOut || passcode.count >= 6)
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var biometricsButton: some View {
        if authManager.isFaceIDEnabled && !isFirstLaunch && !authManager.isLockedOut {
            Button {
                Task { await authManager.authenticateWithBiometrics() }
            } label: {
                Label("Dùng Face ID", systemImage: "faceid")
                    .font(.subheadline)
                    .foregroundColor(.mangoOrange)
            }
        }
    }

    // MARK: - Logic

    private func appendDigit(_ digit: String) {
        guard passcode.count < 6, !authManager.isLockedOut else { return }
        passcode += digit
        showError = false
        if passcode.count == 6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                submitPasscode()
            }
        }
    }

    private func deleteLastDigit() {
        guard !passcode.isEmpty else { return }
        passcode.removeLast()
        showError = false
    }

    private func submitPasscode() {
        if isFirstLaunch {
            handleSetup()
        } else {
            handleVerify()
        }
    }

    private func handleSetup() {
        if setupStep == .enter {
            confirmCode = passcode
            passcode    = ""
            setupStep   = .confirm
        } else {
            if passcode == confirmCode {
                _ = KeychainService.shared.savePasscode(passcode)
                authManager.isUnlocked = true
            } else {
                shake()
                passcode    = ""
                confirmCode = ""
                setupStep   = .enter
            }
        }
    }

    private func handleVerify() {
        if authManager.verifyPasscode(passcode) {
            passcode = ""
        } else {
            shake()
            showError = true
            passcode  = ""
        }
    }

    private func shake() {
        let values: [CGFloat] = [10, -10, 8, -8, 4, 0]
        for (i, v) in values.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.07) {
                withAnimation(.easeInOut(duration: 0.06)) { shakeAmount = v }
            }
        }
    }
}

// MARK: - Previews

#Preview("Lần đầu — tạo PIN") {
    LockView()
        .environmentObject(AuthenticationManager())
        .preferredColorScheme(.dark)
}

#Preview("Mở khoá bằng PIN") {
    let auth = AuthenticationManager()
    _ = KeychainService.shared.savePasscode("123456")
    return LockView()
        .environmentObject(auth)
        .preferredColorScheme(.dark)
}

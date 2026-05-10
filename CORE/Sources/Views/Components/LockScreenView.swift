import SwiftUI
import CORECore

/// Lock screen view shown when app is locked
struct LockScreenView: View {
    @State private var passcode = ""
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var isVerifying = false
    @State private var showingBiometricPrompt = false
    @State private var remainingLockoutTime: TimeInterval = 0
    
    let onUnlock: () -> Void
    
    private var isLocked: Bool {
        remainingLockoutTime > 0
    }
    
    var body: some View {
        VStack(spacing: 30) {
            Spacer()
            
            // Lock icon
            Image(systemName: "lock.fill")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
            
            Text("CORE is Locked")
                .font(.title)
                .fontWeight(.bold)
            
            if isLocked {
                // Show lockout message
                Text("Too many failed attempts. Try again in \(Int(remainingLockoutTime)) seconds.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            } else {
                // Passcode input
                SecureField("Enter Passcode", text: $passcode)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                    .multilineTextAlignment(.center)
                    .onSubmit {
                        verifyPasscode()
                    }
                
                if showingError {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
                
                // Unlock button
                Button {
                    verifyPasscode()
                } label: {
                    if isVerifying {
                        ProgressView()
                            .frame(width: 100)
                    } else {
                        Text("Unlock")
                    }
                }
                .buttonStyle(.borderedProminent)
                .frame(width: 100)
                .disabled(passcode.isEmpty || isVerifying)
                
                // Biometric button if available
                if Task { await AppLockService.shared.isBiometricEnabled() } != nil {
                    Button {
                        attemptBiometric()
                    } label: {
                        Label("Use Touch ID", systemImage: "touchid")
                    }
                    .buttonStyle(.bordered)
                }
            }
            
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            attemptBiometric()
        }
    }
    
    private func verifyPasscode() {
        guard !passcode.isEmpty else { return }
        
        isVerifying = true
        showingError = false
        
        Task {
            do {
                let success = try await AppLockService.shared.verify(passcode)
                if success {
                    await MainActor.run {
                        onUnlock()
                    }
                }
            } catch AppLockError.lockout(let duration) {
                await MainActor.run {
                    remainingLockoutTime = duration
                    errorMessage = "Too many attempts. Wait \(Int(duration)) seconds."
                    showingError = true
                    startLockoutTimer()
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Invalid passcode"
                    showingError = true
                    passcode = ""
                }
            }
            
            await MainActor.run {
                isVerifying = false
            }
        }
    }
    
    private func attemptBiometric() {
        Task {
            do {
                let success = try await AppLockService.shared.verify(nil)
                if success {
                    await MainActor.run {
                        onUnlock()
                    }
                }
            } catch AppLockError.biometricFallback {
                // User wants to use passcode
            } catch {
                // Biometric failed, let user try passcode
            }
        }
    }
    
    private func startLockoutTimer() {
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { timer in
            if remainingLockoutTime > 0 {
                remainingLockoutTime -= 1
                if remainingLockoutTime <= 0 {
                    timer.invalidate()
                    showingError = false
                    passcode = ""
                }
            } else {
                timer.invalidate()
            }
        }
    }
}

#Preview {
    LockScreenView(onUnlock: {})
}
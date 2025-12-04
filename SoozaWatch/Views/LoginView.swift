//
//  LoginView.swift
//  SoozaWatch
//
//  Login screen for entering member ID
//

import SwiftUI

struct LoginView: View {
    @EnvironmentObject var authManager: AuthManager
    
    @State private var memberId = ""
    @State private var isLoading = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Logo
                Image(systemName: "figure.strengthtraining.traditional")
                    .font(.system(size: 40))
                    .foregroundColor(.accentColor)
                
                Text("Sooza")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Enter your Member ID")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                // Member ID input
                TextField("Member ID", text: $memberId)
                    .textContentType(.username)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                
                // Error message
                if case .error(let message) = authManager.authState {
                    Text(message)
                        .font(.caption2)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                }
                
                // Login button
                Button(action: login) {
                    if isLoading {
                        ProgressView()
                    } else {
                        Text("Login")
                            .fontWeight(.semibold)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(memberId.isEmpty || isLoading)
                
                // Help text
                Text("Find your Member ID in the Sooza mobile app under Settings > Profile")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }
            .padding()
        }
    }
    
    private func login() {
        isLoading = true
        Task {
            await authManager.login(memberId: memberId)
            isLoading = false
        }
    }
}

#Preview {
    LoginView()
        .environmentObject(AuthManager.shared)
}

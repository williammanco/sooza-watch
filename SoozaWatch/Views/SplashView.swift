//
//  SplashView.swift
//  SoozaWatch
//
//  Loading screen with Sooza logo during authentication
//

import SwiftUI

struct SplashView: View {
    var showError: Bool = false
    
    @State private var isAnimating = false
    @State private var scale: CGFloat = 0.8
    
    var body: some View {
        VStack(spacing: 16) {
            // Logo
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 80, height: 80)
                    .scaleEffect(scale)
                
                Image(systemName: "figure.run")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.white)
            }
            
            // App name
            Text("Sooza")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.accentColor, Color.purple],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            
            // Loading indicator or error
            if showError {
                VStack(spacing: 8) {
                    Image(systemName: "wifi.slash")
                        .font(.title3)
                        .foregroundStyle(.red)
                    
                    Text("Connection Error")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.accentColor)
            }
        }
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.0)
                .repeatForever(autoreverses: true)
            ) {
                scale = 1.0
            }
        }
    }
}

#Preview {
    SplashView()
}

#Preview("Error") {
    SplashView(showError: true)
}

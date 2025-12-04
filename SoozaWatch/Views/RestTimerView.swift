//
//  RestTimerView.swift
//  SoozaWatch
//
//  Countdown rest timer with haptic feedback at completion
//

import SwiftUI
import WatchKit

struct RestTimerView: View {
    let duration: Int  // in seconds
    let onComplete: () -> Void
    
    @State private var remainingTime: Int
    @State private var isRunning = true
    @State private var timer: Timer?
    
    @Environment(\.dismiss) private var dismiss
    
    init(duration: Int, onComplete: @escaping () -> Void) {
        self.duration = duration
        self.onComplete = onComplete
        self._remainingTime = State(initialValue: duration)
    }
    
    var body: some View {
        VStack(spacing: 16) {
            // Timer display
            ZStack {
                // Background circle
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 8)
                
                // Progress circle
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        timerColor,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: progress)
                
                // Time text
                VStack(spacing: 4) {
                    Text(timeString)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    
                    Text("REST")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 120, height: 120)
            
            // Control buttons
            HStack(spacing: 20) {
                // Skip button
                Button {
                    skipTimer()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                        .frame(width: 50, height: 50)
                        .background(Color.gray.opacity(0.3))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                
                // Play/Pause button
                Button {
                    toggleTimer()
                } label: {
                    Image(systemName: isRunning ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 50, height: 50)
                        .background(Color.accentColor.opacity(0.3))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                
                // Add time button
                Button {
                    addTime()
                } label: {
                    Image(systemName: "plus")
                        .font(.title3)
                        .frame(width: 50, height: 50)
                        .background(Color.gray.opacity(0.3))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .onAppear {
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
    }
    
    // MARK: - Computed Properties
    
    private var progress: Double {
        guard duration > 0 else { return 0 }
        return Double(remainingTime) / Double(duration)
    }
    
    private var timeString: String {
        let minutes = remainingTime / 60
        let seconds = remainingTime % 60
        
        if minutes > 0 {
            return String(format: "%d:%02d", minutes, seconds)
        } else {
            return "\(seconds)"
        }
    }
    
    private var timerColor: Color {
        if remainingTime <= 5 {
            return .red
        } else if remainingTime <= 15 {
            return .orange
        } else {
            return Color.accentColor
        }
    }
    
    // MARK: - Timer Methods
    
    private func startTimer() {
        stopTimer()
        
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if isRunning && remainingTime > 0 {
                remainingTime -= 1
                
                // Haptic feedback at key moments
                if remainingTime == 10 || remainingTime == 5 || remainingTime == 3 {
                    WKInterfaceDevice.current().play(.click)
                }
                
                // Timer complete
                if remainingTime == 0 {
                    timerComplete()
                }
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    private func toggleTimer() {
        isRunning.toggle()
        WKInterfaceDevice.current().play(.click)
    }
    
    private func skipTimer() {
        stopTimer()
        WKInterfaceDevice.current().play(.click)
        onComplete()
        dismiss()
    }
    
    private func addTime() {
        remainingTime += 30
        WKInterfaceDevice.current().play(.click)
    }
    
    private func timerComplete() {
        stopTimer()
        
        // Strong haptic feedback
        WKInterfaceDevice.current().play(.notification)
        
        // Delay before dismissing to let user see completion
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            onComplete()
            dismiss()
        }
    }
}

#Preview("60 seconds") {
    RestTimerView(duration: 60) {
        print("Timer complete")
    }
}

#Preview("10 seconds") {
    RestTimerView(duration: 10) {
        print("Timer complete")
    }
}

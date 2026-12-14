import SwiftUI

/// "Preparing 212 of 500" with a progress bar, a time estimate and Cancel.
struct PreparingView: View {
    @EnvironmentObject private var model: AppModel
    let progress: PrepareProgress

    var body: some View {
        ZStack {
            Color(nsColor: .underPageBackgroundColor).opacity(0.94)
            VStack(spacing: 14) {
                Text("Preparing \(progress.done) of \(progress.total)")
                    .font(.title2.weight(.medium))
                    .monospacedDigit()
                ProgressView(value: Double(progress.done), total: Double(max(1, progress.total)))
                    .frame(width: 320)
                Text(progress.estimate ?? " ")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Cancel") { model.cancelPreparing() }
                    .help("Stop preparing (Esc). Already prepared photos are kept.")
                Text("Preparing makes full-screen browsing instant.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(28)
        }
    }
}

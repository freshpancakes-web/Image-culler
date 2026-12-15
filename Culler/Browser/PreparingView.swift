import SwiftUI

/// Toolbar: "Preparing 212 of 500" with a thin bar and ✕ to stop (Esc does the same).
struct PreparingStatus: View {
    @EnvironmentObject private var model: AppModel
    let progress: PrepareProgress

    var body: some View {
        HStack(spacing: 8) {
            Group {
                Text("Preparing \(progress.done) of \(progress.total)")
                    .font(.callout)
                    .monospacedDigit()
                    .fixedSize()
                ProgressView(value: Double(progress.done), total: Double(max(1, progress.total)))
                    .progressViewStyle(.linear)
                    .frame(width: 90)
            }
            .help(progress.estimate ?? "Making previews in the background")
            Button {
                model.cancelPreparing()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Stop preparing (Esc). Prepared photos are kept; opening the folder again carries on.")
        }
        .padding(.horizontal, 6)
    }
}

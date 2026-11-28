import SwiftUI

// Shown at the top of the Plan and Group Talk screens when the group backend fails,
// so a failed check-in or post never disappears silently. Expects GroupStore in the environment.

struct GroupStatusBanner: View {
    @Environment(GroupStore.self) private var group
    let lang: AppLang

    @State private var isRetrying = false

    var body: some View {
        if let error = group.lastError {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(PlanStrings.t(.cantReachGroup, lang))
                        .font(.subheadline.weight(.semibold))
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                Button {
                    isRetrying = true
                    Task {
                        await group.retryFailed()
                        isRetrying = false
                    }
                } label: {
                    if isRetrying {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(PlanStrings.t(.retry, lang))
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isRetrying)
            }
            .padding(12)
            .background(Color.orange.opacity(0.12), in: .rect(cornerRadius: 12))
            .transition(.move(edge: .top).combined(with: .opacity))
            .accessibilityElement(children: .combine)
        }
    }
}

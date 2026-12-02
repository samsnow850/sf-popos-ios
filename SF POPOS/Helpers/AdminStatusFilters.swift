import SwiftUI

struct AdminStatusFilters<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        Text(title(option))
                            .font(.subheadline.weight(.medium))
                            .fixedSize()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(selection == option ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12),
                                        in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == option ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

struct AdminStatusBadge: View {
    let title: String
    let tint: Color

    var body: some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.15), in: Capsule())
    }
}

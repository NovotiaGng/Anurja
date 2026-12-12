import SwiftUI

struct ScaledFontModifier: ViewModifier {
    var weight: Font.Weight
    var design: Font.Design
    @ScaledMetric private var size: CGFloat

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo: Font.TextStyle) {
        self.weight = weight
        self.design = design
        _size = ScaledMetric(wrappedValue: size, relativeTo: relativeTo)
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func scaledFont(
        size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default,
        relativeTo: Font.TextStyle = .body
    ) -> some View {
        modifier(ScaledFontModifier(size: size, weight: weight, design: design, relativeTo: relativeTo))
    }

    /// A card on the grouped background, like an inset-grouped list row.
    func anurjaCard(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let rows = rows(for: subviews, maxWidth: width)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(for: subviews, maxWidth: bounds.width)
        var top = bounds.minY
        for row in rows {
            var left = bounds.minX
            for item in row.items {
                item.view.place(at: CGPoint(x: left, y: top), proposal: ProposedViewSize(item.size))
                left += item.size.width + spacing
            }
            top += row.height + spacing
        }
    }

    private struct Item {
        var view: LayoutSubview
        var size: CGSize
    }

    private struct Row {
        var items: [Item]
        var height: CGFloat
    }

    private func rows(for subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current: [Item] = []
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let needed = current.isEmpty ? size.width : rowWidth + spacing + size.width
            if needed > maxWidth, !current.isEmpty {
                rows.append(Row(items: current, height: rowHeight))
                current = [Item(view: view, size: size)]
                rowWidth = size.width
                rowHeight = size.height
            } else {
                current.append(Item(view: view, size: size))
                rowWidth = needed
                rowHeight = max(rowHeight, size.height)
            }
        }
        if !current.isEmpty {
            rows.append(Row(items: current, height: rowHeight))
        }
        return rows
    }
}

/// The one main action on a screen: a full-width filled capsule.
struct PrimaryButton: View {
    var title: LocalizedStringKey
    var enabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(enabled ? Color.white : Color(uiColor: .secondaryLabel))
                .background(enabled ? Color.terracotta : Color(uiColor: .systemGray4), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// A secondary action: an outlined capsule in the accent colour.
struct OutlineButton: View {
    var title: LocalizedStringKey
    var minHeight: CGFloat = 44
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .foregroundStyle(Color.terracottaText)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .overlay(Capsule().stroke(Color.terracottaText, lineWidth: 1.5))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// A row with a radio button (one choice) or a checkbox (several).
struct ChoiceRow<Label: View>: View {
    enum Kind { case radio, checkbox }
    var kind: Kind = .radio
    var selected: Bool
    var action: () -> Void
    @ViewBuilder var label: Label

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                label
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                indicator
            }
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var indicator: some View {
        switch kind {
        case .radio:
            ZStack {
                Circle().stroke(selected ? Color.terracotta : Color(uiColor: .systemGray3), lineWidth: 2)
                if selected { Circle().fill(Color.terracotta).padding(6) }
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
        case .checkbox:
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? Color.terracotta : Color.clear)
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(selected ? Color.terracotta : Color(uiColor: .systemGray3), lineWidth: 2)
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                }
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
        }
    }
}

extension ChoiceRow where Label == Text {
    init(_ title: String, kind: Kind = .radio, selected: Bool, action: @escaping () -> Void) {
        self.init(kind: kind, selected: selected, action: action) { Text(verbatim: title) }
    }
}

/// Rows stacked in one rounded card, like an inset-grouped list section,
/// for use inside a scroll view. Put a `RowDivider()` between rows.
struct CardRows<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.leading, 16)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// A row inside `CardRows`: at least 52 points tall, with trailing padding.
struct CardRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 12) { content }
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            .frame(minHeight: 52)
    }
}

struct RowDivider: View {
    var body: some View { Divider() }
}

/// A small upper-case caption above a section of cards.
struct SectionCaption: View {
    var text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.footnote)
            .textCase(.uppercase)
            .foregroundStyle(Color.muted)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A tab's header: a small caption above the large title, with buttons on
/// the right, as in the App Store's Today tab.
struct TabHeader<Caption: View, Trailing: View>: View {
    var title: LocalizedStringKey
    @ViewBuilder var caption: Caption
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                caption
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(Color.muted)
                Text(title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            trailing
                .font(.headline)
                .tint(Color.terracottaText)
                .padding(.bottom, 6)
        }
        .padding(.top, 8)
    }
}

extension TabHeader where Caption == Text {
    init(caption: Text, title: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing) {
        self.init(title: title, caption: { caption }, trailing: trailing)
    }
}

extension TabHeader where Caption == Text, Trailing == EmptyView {
    init(caption: Text, title: LocalizedStringKey) {
        self.init(title: title, caption: { caption }, trailing: { EmptyView() })
    }
}

import SwiftUI
import TuttofareCore

struct FirmaHomeHeader: View {
    @EnvironmentObject private var store: WorkspaceStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            #if os(macOS)
            HStack(spacing: 26) {
                logo
                Rectangle().fill(Brand.line).frame(width: 1, height: 50)
                greeting
                Spacer(minLength: 16)
                actions
            }
            #else
            HStack(alignment: .center) {
                logo
                Spacer(minLength: 12)
                actions
            }
            greeting
            #endif
        }
        .padding(.horizontal, 22).padding(.vertical, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.surface)
        .overlay(alignment: .bottomLeading) {
            Rectangle().fill(Brand.red).frame(width: 56, height: 3).padding(.leading, 22)
        }
        .buttonStyle(.plain)
    }

    private var logo: some View {
        Image("BrandLogo").resizable().scaledToFit().frame(width: 146, height: 56)
            .accessibilityLabel("Tuttofare Bergamo")
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(Date(), format: .dateTime.weekday(.wide).day().month(.wide))
                .font(BrandFont.caption.weight(.medium)).foregroundStyle(.secondary)
            (Text("Ciao, \(Person.label(store.person.rawValue))") + Text(".").foregroundColor(Brand.red))
                .font(BrandFont.sized(28, relativeTo: .title).weight(.bold)).tracking(-1)
                .foregroundStyle(Brand.ink).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            NavigationLink(value: Destination.search) {
                Image(systemName: "magnifyingglass").frame(width: 44, height: 44)
                    .background(Brand.background, in: RoundedRectangle(cornerRadius: 14))
            }.accessibilityLabel("Cerca in tutto")
            NavigationLink(value: Destination.alerts) {
                Image(systemName: store.workspace.alerts.contains { $0.read_at == nil } ? "bell.badge" : "bell")
                    .frame(width: 44, height: 44)
                    .background(Brand.background, in: RoundedRectangle(cornerRadius: 14))
            }.accessibilityLabel("Avvisi")
        }.font(.system(size: 19, weight: .medium)).foregroundStyle(Brand.ink)
    }
}

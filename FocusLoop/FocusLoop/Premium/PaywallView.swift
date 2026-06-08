import SwiftUI
import StoreKit

/// The FocusLoop Plus upgrade sheet. Presented when a free user hits the AI limit, or from
/// Settings. Honest framing: the core loop and crisis support stay free forever.
struct PaywallView: View {
    @Environment(PremiumStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private struct Benefit: Identifiable {
        let id = UUID()
        let symbol: String
        let title: String
        let detail: String
    }

    private let benefits: [Benefit] = [
        .init(symbol: "infinity", title: "Unlimited AI",
              detail: "Break down and organize as much as you need — no daily cap."),
        .init(symbol: "chart.line.uptrend.xyaxis", title: "Premium insights",
              detail: "Deeper patterns and a warm weekly reflection."),
        .init(symbol: "paintpalette", title: "Themes & app icons",
              detail: "Personalize the look, including a low-stimulation mode."),
        .init(symbol: "sparkles", title: "New focus tools first",
              detail: "Early access to features as they land."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Spacing.xl) {
                    header

                    VStack(spacing: Theme.Spacing.m) {
                        ForEach(benefits) { benefitRow($0) }
                    }

                    if store.isPremium {
                        memberState
                    } else {
                        purchaseOptions
                    }

                    if let message = store.statusMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    footer
                }
                .padding(Theme.Spacing.xl)
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Restore") { Task { await store.restore() } }
                        .font(.subheadline)
                }
            }
            .task { if store.products.isEmpty { await store.load() } }
            .onChange(of: store.isPremium) { _, isNow in
                if isNow { dismiss() }
            }
        }
    }

    private var header: some View {
        VStack(spacing: Theme.Spacing.m) {
            Image(systemName: "bolt.heart.fill")
                .font(.system(size: 52))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text("FocusLoop Plus")
                .font(.largeTitle.weight(.bold))
            Text("More room to get unstuck — gently.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func benefitRow(_ b: Benefit) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: b.symbol)
                .font(.title3)
                .foregroundStyle(Theme.accent)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(b.title).font(.headline)
                Text(b.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var purchaseOptions: some View {
        if store.products.isEmpty {
            VStack(spacing: Theme.Spacing.s) {
                ProgressView()
                Text("Subscription options will appear here once configured in App Store Connect.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Spacing.l)
        } else {
            VStack(spacing: Theme.Spacing.m) {
                ForEach(store.products, id: \.id) { product in
                    productButton(product)
                }
            }
        }
    }

    private func productButton(_ product: Product) -> some View {
        let isAnnual = product.id == PremiumStore.annualID
        return Button {
            Task { await store.purchase(product) }
        } label: {
            HStack(spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: Theme.Spacing.s) {
                        Text(product.displayName)
                            .font(.headline)
                        if isAnnual {
                            Text("Best value")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Theme.accent.opacity(0.18), in: Capsule())
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    Text("\(product.displayPrice) \(periodText(product))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if store.purchasingID == product.id {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "chevron.right").font(.subheadline.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, Theme.Spacing.l)
            .contentShape(Rectangle())
        }
        .buttonStyle(.glassProminent)
        .tint(isAnnual ? Theme.accent : Color.secondary)
        .disabled(store.purchasingID != nil)
        .accessibilityLabel("\(product.displayName), \(product.displayPrice) \(periodText(product))")
    }

    private var memberState: some View {
        VStack(spacing: Theme.Spacing.s) {
            Label("You're a Plus member", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(Theme.accent)
            Text("Thank you for supporting FocusLoop.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            GlassPrimaryButton("Done") { dismiss() }
                .padding(.top, Theme.Spacing.s)
        }
    }

    private var footer: some View {
        Text("Cancel anytime. The daily “one next action” loop and crisis support are always free. Subscriptions renew automatically until cancelled in Settings.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func periodText(_ product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return "" }
        let unit: String
        switch period.unit {
        case .day: unit = "day"
        case .week: unit = "week"
        case .month: unit = "month"
        case .year: unit = "year"
        @unknown default: unit = "period"
        }
        return period.value == 1 ? "per \(unit)" : "per \(period.value) \(unit)s"
    }
}

#Preview("Paywall") {
    PaywallView()
        .environment(PremiumStore())
}

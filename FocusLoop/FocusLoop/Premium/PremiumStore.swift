import StoreKit
import SwiftUI

/// StoreKit 2 wrapper for the "FocusLoop Plus" subscription. Owns product loading, purchase,
/// restore, and the `isPremium` entitlement (the single source of truth for gating).
@MainActor
@Observable
final class PremiumStore {
    static let monthlyID = "com.prashantsingh.focusloop.plus.monthly"
    static let annualID = "com.prashantsingh.focusloop.plus.annual"
    static let productIDs = [monthlyID, annualID]

    private(set) var products: [Product] = []
    private(set) var isPremium = false
    /// The signed transaction (JWS) for the active entitlement, sent to the backend for
    /// server-side verification (so premium can't be spoofed by a client flag).
    private(set) var entitlementJWS: String?
    /// The product id currently being purchased (drives per-button spinners).
    private(set) var purchasingID: String?
    var statusMessage: String?

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoPremium") {
            isPremium = true
        }
        #endif
        // Listen for transactions that arrive outside an explicit purchase (renewals, etc.).
        // The store lives for the app's lifetime, so this listener intentionally runs throughout.
        Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }

    var monthly: Product? { products.first { $0.id == Self.monthlyID } }
    var annual: Product? { products.first { $0.id == Self.annualID } }

    func load() async {
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { $0.price < $1.price }
            statusMessage = nil
        } catch {
            statusMessage = "Couldn't load subscription options right now."
        }
        await refreshEntitlements()
    }

    func purchase(_ product: Product) async {
        purchasingID = product.id
        defer { purchasingID = nil }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                } else {
                    statusMessage = "We couldn't verify that purchase."
                }
            case .userCancelled:
                break
            case .pending:
                statusMessage = "Your purchase is pending approval."
            @unknown default:
                break
            }
        } catch {
            statusMessage = "That purchase didn't go through. Please try again."
        }
    }

    func restore() async {
        statusMessage = nil
        try? await AppStore.sync()
        await refreshEntitlements()
        if !isPremium {
            statusMessage = "No active subscription found to restore."
        }
    }

    func refreshEntitlements() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoPremium") {
            isPremium = true
            return
        }
        #endif
        var active = false
        var jws: String?
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                active = true
                jws = result.jwsRepresentation
            }
        }
        isPremium = active
        entitlementJWS = jws
    }
}

import Foundation
import StoreKit

@MainActor
@Observable
final class StoreManager {

    // MARK: - Product IDs

    static let creditID    = "com.ThomasChung.MessagesWrapped.credit"
    static let allAccessID = "com.ThomasChung.MessagesWrapped.allaccess"

    // MARK: - Published State

    var creditProduct: Product?
    var allAccessProduct: Product?
    var isAllAccess = false
    var credits: Int = 0
    var isPurchasing = false
    /// Set when a purchase can't start or fails, so the paywall can tell the user.
    var purchaseError: String?
    /// The first chat anyone wraps is free; later ones need a credit or All Access.
    private(set) var freeChatUsed = false
    var hasFreeChat: Bool { !isAllAccess && !freeChatUsed }

    // MARK: - Private

    private var updateTask: Task<Void, Never>?
    private static let creditsKey = "com.MessagesWrapped.credits"
    private static let unlockedContactsKey = "com.MessagesWrapped.unlockedContacts"
    private static let freeChatUsedKey = "com.MessagesWrapped.freeChatUsed"
    private var unlockedContactIDs: Set<Int64>

    // MARK: - Init

    init() {
        credits = UserDefaults.standard.integer(forKey: Self.creditsKey)
        let saved = UserDefaults.standard.array(forKey: Self.unlockedContactsKey) as? [Int64] ?? []
        unlockedContactIDs = Set(saved)
        // Anyone who already unlocked a chat has used their free one.
        freeChatUsed = UserDefaults.standard.bool(forKey: Self.freeChatUsedKey) || !saved.isEmpty
        updateTask = listenForTransactions()
        Task { await loadProducts() }
        Task { await checkEntitlements() }
    }

    func cancelUpdates() {
        updateTask?.cancel()
    }

    // MARK: - Load Products

    func loadProducts() async {
        do {
            let ids = [Self.creditID, Self.allAccessID]
            let products = try await Product.products(for: ids)
            for product in products {
                switch product.id {
                case Self.creditID:
                    creditProduct = product
                case Self.allAccessID:
                    allAccessProduct = product
                default:
                    break
                }
            }
        } catch {
            #if DEBUG
            print("[StoreManager] Failed to load products: \(error)")
            #endif
        }
    }

    // MARK: - Access Check

    func hasAccess(for contactID: Int64) -> Bool {
        isAllAccess || unlockedContactIDs.contains(contactID) || !freeChatUsed || credits > 0
    }

    func isContactUnlocked(_ contactID: Int64) -> Bool {
        isAllAccess || unlockedContactIDs.contains(contactID)
    }

    // MARK: - Unlock Contact

    func unlockContact(_ contactID: Int64) {
        guard !isAllAccess else { return }
        if unlockedContactIDs.contains(contactID) { return }
        if !freeChatUsed {
            freeChatUsed = true
            UserDefaults.standard.set(true, forKey: Self.freeChatUsedKey)
        } else {
            guard credits > 0 else { return }
            credits -= 1
            UserDefaults.standard.set(credits, forKey: Self.creditsKey)
        }
        unlockedContactIDs.insert(contactID)
        UserDefaults.standard.set(Array(unlockedContactIDs), forKey: Self.unlockedContactsKey)
    }

    // MARK: - Purchase Credit

    @discardableResult
    func purchaseCredit() async -> Bool {
        if creditProduct == nil { await loadProducts() }
        guard let product = creditProduct else {
            purchaseError = "Couldn't reach the App Store. Check your connection and try again."
            return false
        }
        return await purchase(product, isConsumable: true)
    }

    // MARK: - Purchase All Access

    @discardableResult
    func purchaseAllAccess() async -> Bool {
        if allAccessProduct == nil { await loadProducts() }
        guard let product = allAccessProduct else {
            purchaseError = "Couldn't reach the App Store. Check your connection and try again."
            return false
        }
        return await purchase(product, isConsumable: false)
    }

    // MARK: - Restore Purchases

    func restorePurchases() async {
        try? await AppStore.sync()
        await checkEntitlements()
    }

    // MARK: - Private Helpers

    private func purchase(_ product: Product, isConsumable: Bool) async -> Bool {
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()

            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                if isConsumable {
                    credits += 1
                    UserDefaults.standard.set(credits, forKey: Self.creditsKey)
                } else {
                    isAllAccess = true
                }
                await transaction.finish()
                return true

            case .userCancelled:
                return false

            case .pending:
                purchaseError = "Your purchase is pending approval. It will unlock as soon as it's approved."
                return false

            @unknown default:
                return false
            }
        } catch {
            #if DEBUG
            print("Purchase failed: \(error)")
            #endif
            purchaseError = "The purchase didn't go through: \(error.localizedDescription)"
            return false
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }

    private func checkEntitlements() async {
        var foundAllAccess = false

        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result) {
                if transaction.productID == Self.allAccessID {
                    foundAllAccess = true
                }
            }
        }

        isAllAccess = foundAllAccess
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task {
            for await result in Transaction.updates {
                if let transaction = try? checkVerified(result) {
                    if transaction.productID == Self.allAccessID {
                        isAllAccess = true
                    } else if transaction.productID == Self.creditID {
                        credits += 1
                        UserDefaults.standard.set(credits, forKey: Self.creditsKey)
                    }
                    await transaction.finish()
                }
            }
        }
    }
}

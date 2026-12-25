import SwiftUI
import StoreKit

struct PaywallView: View {
    let contactName: String
    let contactID: Int64
    var storeManager: StoreManager
    var onPurchaseComplete: () -> Void
    var onDismiss: () -> Void

    @State private var isRestoring = false
    @State private var isRedeemingCode = false

    var body: some View {
        ZStack {
            WrappedColors.background.ignoresSafeArea()

            VStack(spacing: 24) {
                // Cancel button
                HStack {
                    Spacer()
                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(WrappedColors.textTertiary)
                    }
                }
                .padding(.top, 8)

                Spacer()

                // Lock icon + title
                ZStack {
                    Starburst(points: 12, innerRatio: 0.7)
                        .fill(WrappedColors.lime)
                        .frame(width: 110, height: 110)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 36, weight: .black))
                        .foregroundStyle(Color(hex: "101010"))
                }

                Text("Unlock \(contactName)")
                    .font(.display(40))
                    .foregroundColor(WrappedColors.textPrimary)
                    .multilineTextAlignment(.center)

                if storeManager.credits == 0 && !storeManager.isAllAccess {
                    Text("You've used your free chat. Wrap one more for \(storeManager.creditProduct?.displayPrice ?? "$0.99"), or every chat forever for \(storeManager.allAccessProduct?.displayPrice ?? "$2.99").")
                        .font(.bodyBold(15))
                        .foregroundColor(WrappedColors.textSecondary)
                        .multilineTextAlignment(.center)
                }

                // Credit count
                if storeManager.credits > 0 && !storeManager.isAllAccess {
                    Text("You have \(storeManager.credits) chat\(storeManager.credits == 1 ? "" : "s") left to wrap")
                        .font(.bodyBold(14))
                        .foregroundColor(WrappedColors.textSecondary)
                }

                Spacer()

                // Purchase buttons
                VStack(spacing: 12) {
                    // Credit button
                    Button {
                        Task {
                            let success = await storeManager.purchaseCredit()
                            if success { onPurchaseComplete() }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "circle.fill")
                                .font(.caption2)
                                .foregroundColor(WrappedColors.pink)
                            Text("1 Chat")
                                .font(.bodyBold(16))
                            Spacer()
                            Text(storeManager.creditProduct?.displayPrice ?? "$0.99")
                                .font(.bodyBold(16))
                        }
                        .foregroundColor(WrappedColors.textPrimary)
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.white.opacity(0.06))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                        )
                    }

                    // All Access button (highlighted)
                    Button {
                        Task {
                            let success = await storeManager.purchaseAllAccess()
                            if success { onPurchaseComplete() }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "star.fill")
                                .font(.caption)
                                .foregroundColor(WrappedColors.lime)
                            Text("All Access")
                                .font(.bodyBold(16))
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(storeManager.allAccessProduct?.displayPrice ?? "$2.99")
                                    .font(.bodyBold(16))
                                Text("Unlimited")
                                    .font(.bodyBold(11))
                                    .foregroundColor(WrappedColors.textSecondary)
                            }
                        }
                        .foregroundColor(WrappedColors.textPrimary)
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(WrappedColors.lime.opacity(0.12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(WrappedColors.lime, lineWidth: 2)
                                )
                        )
                    }
                }

                // Restore Purchases
                Button {
                    isRestoring = true
                    Task {
                        await storeManager.restorePurchases()
                        isRestoring = false
                        if storeManager.hasAccess(for: contactID) {
                            onPurchaseComplete()
                        }
                    }
                } label: {
                    if isRestoring {
                        ProgressView()
                            .tint(WrappedColors.textSecondary)
                    } else {
                        Text("Restore Purchases")
                            .font(.bodyBold(14))
                            .foregroundColor(WrappedColors.textSecondary)
                    }
                }
                .padding(.top, 4)

                // Promo codes go through Apple's offer-code sheet (App Store rule 3.1.1).
                Button {
                    isRedeemingCode = true
                } label: {
                    Text("Have a promo code?")
                        .font(.bodyBold(14))
                        .foregroundColor(WrappedColors.lime)
                }
                .padding(.bottom, 16)
                .offerCodeRedemption(isPresented: $isRedeemingCode) { _ in
                    Task {
                        await storeManager.restorePurchases()
                        if storeManager.hasAccess(for: contactID) {
                            onPurchaseComplete()
                        }
                    }
                }
            }
            .padding(.horizontal, 24)

            // Loading overlay during purchase
            if storeManager.isPurchasing {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.5)
            }
        }
        .alert("Purchase unavailable", isPresented: Binding(
            get: { storeManager.purchaseError != nil },
            set: { if !$0 { storeManager.purchaseError = nil } }
        )) {
            Button("OK", role: .cancel) { storeManager.purchaseError = nil }
        } message: {
            Text(storeManager.purchaseError ?? "")
        }
    }
}

import UIKit

/// The four tabs, matching the web app's own navigation (which the layout hides
/// inside the app). Each is a web view rooted at its path.
enum ShellSection: Int, CaseIterable {
    case recipes, plan, shop, chat

    var title: String {
        switch self {
        case .recipes: return "Recipes"
        case .plan: return "Plan"
        case .shop: return "Shop"
        case .chat: return "Chat"
        }
    }

    var path: String {
        switch self {
        case .recipes: return "/recipes"
        case .plan: return "/plan"
        case .shop: return "/shopping_lists"
        case .chat: return "/chat"
        }
    }

    var symbol: String {
        switch self {
        case .recipes: return "book.closed"
        case .plan: return "calendar"
        case .shop: return "cart"
        case .chat: return "bubble.left.and.bubble.right"
        }
    }

    /// There's no `calendar.fill`; the plan keeps its outline when selected.
    var selectedSymbol: String {
        switch self {
        case .recipes: return "book.closed.fill"
        case .plan: return "calendar"
        case .shop: return "cart.fill"
        case .chat: return "bubble.left.and.bubble.right.fill"
        }
    }

    var tabBarItem: UITabBarItem {
        UITabBarItem(
            title: title,
            image: UIImage(systemName: symbol),
            selectedImage: UIImage(systemName: selectedSymbol)
        )
    }

    func url(on server: URL) -> URL {
        URL(string: path, relativeTo: server)!.absoluteURL
    }
}

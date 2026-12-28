import SwiftUI

struct RootView: View {
    @Environment(Session.self) private var session

    var body: some View {
        @Bindable var session = session
        if session.isSignedIn {
            TabView(selection: $session.tab) {
                stack(.recipes) { RecipesView() }
                    .tabItem { Label("Recipes", systemImage: "book") }
                stack(.plan) { PlanView() }
                    .tabItem { Label("Plan", systemImage: "calendar") }
                stack(.shop) { ShoppingListsView() }
                    .tabItem { Label("Shop", systemImage: "cart") }
                stack(.chat) { ChatView(context: .freeform) }
                    .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right") }
            }
            .task { await session.loadMe() }
            .onOpenURL { url in Task { await session.open(link: url) } }
        } else {
            WelcomeView()
        }
    }

    /// A tab's own navigation, reaching every screen.
    private func stack(_ tab: Tab, @ViewBuilder root: () -> some View) -> some View {
        NavigationStack(path: Binding(get: { session.paths[tab] ?? [] }, set: { session.paths[tab] = $0 })) {
            root().navigationDestination(for: Route.self) { route in
                switch route {
                case .recipe(let id): RecipeView(id: id)
                case .cook(let ids): CookView(ids: ids)
                case .list(let id): ShoppingListView(id: id)
                case .chat(let context): ChatView(context: context)
                case .chatArchives: ChatArchivesView()
                case .chatArchive(let id): ChatArchiveView(id: id)
                }
            }
        }
        .tag(tab)
    }
}

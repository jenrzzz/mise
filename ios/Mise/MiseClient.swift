import Foundation

extension Error {
    /// The screen moved on before the answer came: nothing went wrong.
    var isCancellation: Bool { self is CancellationError || (self as? URLError)?.code == .cancelled }
}

/// mise's JSON API with this phone's key (docs/API.md on the server). Errors
/// carry mise's own `error` message.
struct MiseClient: Sendable {
    let baseURL: URL
    let key: String

    struct Failure: LocalizedError {
        let status: Int
        let message: String
        /// The key no longer works: revoked, or replaced by a newer sign-in.
        var signedOut: Bool { status == 401 }
        var errorDescription: String? { message }
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return encoder
    }()

    // MARK: Signing in

    /// Trade the one-time code from the browser sign-in for a key. Needs no
    /// key of its own (the client's is ignored).
    func appSession(code: String, verifier: String) async throws -> AppSession {
        try await post("/api/v1/app_sessions", body: ["code": code, "code_verifier": verifier])
    }

    func me() async throws -> Me {
        try await get("/api/v1/session")
    }

    func signOut() async throws {
        _ = try await data(for: build("/api/v1/session", method: "DELETE"))
    }

    // MARK: Recipes

    func recipes(search: String = "", tag: Int? = nil, quick: Bool = false, page: Int = 1) async throws -> RecipePage {
        var query = [URLQueryItem(name: "page", value: String(page))]
        if !search.isEmpty { query.append(URLQueryItem(name: "q", value: search)) }
        if let tag { query.append(URLQueryItem(name: "tag", value: String(tag))) }
        if quick { query.append(URLQueryItem(name: "quick", value: "1")) }
        return try await get("/api/v1/recipes", query: query)
    }

    func recipe(_ id: Int) async throws -> Recipe {
        try await get("/api/v1/recipes/\(id)")
    }

    func delete(recipe id: Int) async throws {
        _ = try await data(for: build("/api/v1/recipes/\(id)", method: "DELETE"))
    }

    /// Several recipes to cook at once, and when to start each.
    func cook(_ ids: [Int]) async throws -> Cook {
        try await get("/api/v1/cook", query: [URLQueryItem(name: "recipes", value: ids.map(String.init).joined(separator: ","))])
    }

    /// Hand a link, a pasted recipe, or a description to the chefs.
    func capture(_ input: String) async throws -> Capture {
        try await post("/api/v1/recipes/capture", body: ["input": input])
    }

    func captures() async throws -> [Capture] {
        let answer: Captures = try await get("/api/v1/recipe_captures")
        return answer.captures
    }

    /// "Make it dairy-free": the chefs rewrite the recipe, which can take a minute.
    func refine(recipe id: Int, _ instruction: String) async throws -> Refinement {
        try await post("/api/v1/recipes/\(id)/refine", body: ["instruction": instruction], timeout: 180)
    }

    /// Onto this week's next open dinner.
    func plan(recipe id: Int) async throws -> Planned {
        try await post("/api/v1/recipes/\(id)/plan", body: ["today": Day.today])
    }

    // MARK: Plan

    func plan(week: String) async throws -> Plan {
        try await get("/api/v1/plan/\(week)")
    }

    struct MealDraft: Encodable {
        var recipeId: Int?
        var date: String
        var mealType: String
        var notes: String?
    }

    func add(_ meal: MealDraft, to plan: Int) async throws -> Plan {
        try await post("/api/v1/meal_plans/\(plan)/planned_meals", body: meal)
    }

    func remove(meal id: Int, from plan: Int) async throws -> Plan {
        try await send(build("/api/v1/meal_plans/\(plan)/planned_meals/\(id)", method: "DELETE"))
    }

    /// Build (or rebuild) the week's shopping list from what is planned.
    func shoppingList(for plan: Int) async throws -> ShoppingList {
        try await post("/api/v1/meal_plans/\(plan)/shopping_list", body: [String: String]())
    }

    // MARK: Shopping

    func shoppingLists() async throws -> ShoppingLists {
        try await get("/api/v1/shopping_lists")
    }

    func shoppingList(_ id: Int) async throws -> ShoppingList {
        try await get("/api/v1/shopping_lists/\(id)")
    }

    func set(list id: Int, status: String) async throws -> ShoppingList {
        try await send(posting("/api/v1/shopping_lists/\(id)", ["status": status], method: "PATCH"))
    }

    func add(item name: String, to list: Int) async throws -> ShoppingList {
        try await post("/api/v1/shopping_lists/\(list)/items", body: ["name": name])
    }

    func set(item id: Int, in list: Int, checked: Bool) async throws -> ShoppingList {
        try await send(posting("/api/v1/shopping_lists/\(list)/items/\(id)", ["checked": checked], method: "PATCH"))
    }

    func remove(item id: Int, from list: Int) async throws -> ShoppingList {
        try await send(build("/api/v1/shopping_lists/\(list)/items/\(id)", method: "DELETE"))
    }

    // MARK: Chat

    func chat(_ context: ChatContext) async throws -> Chat {
        try await get("/api/v1/chat", query: context.query)
    }

    func say(_ content: String, in context: ChatContext) async throws -> Chat {
        var request = try posting("/api/v1/chat/messages", ["content": content])
        request.url = url("/api/v1/chat/messages", query: context.query)
        return try await send(request)
    }

    /// Put away; asking for its context's chat again starts a new one.
    func archive(chat id: Int) async throws {
        _ = try await data(for: build("/api/v1/chats/\(id)/archive", method: "POST"))
    }

    /// An archived conversation, current again.
    func restore(chat id: Int) async throws -> Chat {
        try await send(build("/api/v1/chats/\(id)/restore", method: "POST"))
    }

    /// Gone for good, archived or not.
    func delete(chat id: Int) async throws {
        _ = try await data(for: build("/api/v1/chats/\(id)", method: "DELETE"))
    }

    func chatArchives() async throws -> [ChatArchives.Summary] {
        let answer: ChatArchives = try await get("/api/v1/chat_archives")
        return answer.archives
    }

    func chatArchive(_ id: Int) async throws -> Chat {
        try await get("/api/v1/chat_archives/\(id)")
    }

    // MARK: HTTP

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        try await send(build(path, query: query))
    }

    private func post<T: Decodable, B: Encodable>(_ path: String, body: B, timeout: TimeInterval = 30) async throws -> T {
        try await send(posting(path, body, timeout: timeout))
    }

    private func posting<B: Encodable>(_ path: String, _ body: B, timeout: TimeInterval = 30, method: String = "POST") throws -> URLRequest {
        var request = build(path, method: method)
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try Self.encoder.encode(body)
        return request
    }

    private func url(_ path: String, query: [URLQueryItem]) -> URL {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        return components.url!
    }

    private func build(_ path: String, query: [URLQueryItem] = [], method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url(path, query: query))
        request.httpMethod = method
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 30
        return request
    }

    private struct ErrorBody: Decodable { var error: String? }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        try Self.decoder.decode(T.self, from: try await data(for: request))
    }

    private func data(for request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let body = try? JSONDecoder().decode(ErrorBody.self, from: data)
            throw Failure(status: status, message: body?.error ?? "Mise answered HTTP \(status)")
        }
        return data
    }
}

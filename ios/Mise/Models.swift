import Foundation

// What `/api/v1` answers with (Api::V1 and Sentinel::Serialize on the server),
// decoded from snake_case.

struct AppSession: Decodable {
    let key: String
    let name: String
    let surface: String
}

struct Me: Decodable {
    struct User: Decodable { let name: String; let email: String? }
    let user: User
    let household: String
    let surface: String
    /// Whether the server has an AI key: without one the chefs are out.
    let ai: Bool
    let companions: [Companion]
}

struct Companion: Decodable, Identifiable {
    let key: String
    let name: String
    let emoji: String
    let tagline: String
    var id: String { key }
}

// MARK: Recipes

struct RecipeSummary: Decodable, Identifiable, Hashable {
    let id: Int
    let title: String
    let description: String?
    let servings: Int
    let totalMinutes: Int?
    let tags: [String]
}

struct Recipe: Decodable, Identifiable {
    struct Ingredient: Decodable {
        let name: String
        let quantity: Double?
        let unit: String?
        let preparation: String?
        let optional: Bool
    }

    struct Step: Decodable {
        let position: Int
        let instruction: String
        let durationMinutes: Int?
    }

    let id: Int
    let title: String
    let description: String?
    let servings: Int
    let totalMinutes: Int?
    let prepMinutes: Int?
    let cookMinutes: Int?
    let tags: [String]
    let sourceUrl: String?
    let sourceNotes: String?
    let ingredients: [Ingredient]
    let steps: [Step]
}

/// Several recipes to cook at once (CookView), in the order asked for.
struct Cook: Decodable {
    struct Dish: Decodable, Identifiable {
        let recipe: Recipe
        /// How long it takes, start to table; 0 when the recipe doesn't say.
        let minutes: Int
        /// How long after the longest dish to start this one, for them all to
        /// be ready together; nil when the recipe doesn't say how long it takes.
        let startAfterMinutes: Int?
        var id: Int { recipe.id }
    }

    let dishes: [Dish]
    let longestMinutes: Int
}

struct RecipeTag: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let category: String
}

struct RecipePage: Decodable {
    let recipes: [RecipeSummary]
    let total: Int
    let nextPage: Int?
    let tags: [RecipeTag]
}

struct Refinement: Decodable {
    let summary: String
    let recipe: Recipe
}

/// Something handed to the chefs to turn into a recipe, and how far they got.
struct Capture: Decodable, Identifiable {
    let id: Int
    let status: String
    let input: String
    let error: String?
    let recipe: RecipeSummary?
    var pending: Bool { status == "pending" }
}

struct Captures: Decodable {
    let captures: [Capture]
}

// MARK: Plan

struct Plan: Decodable {
    struct Day: Decodable, Identifiable {
        let date: String
        let day: String
        let meals: [Meal]
        var id: String { date }
    }

    struct Meal: Decodable, Identifiable {
        struct Recipe: Decodable { let id: Int; let title: String }
        let id: Int
        let mealType: String
        let recipe: Recipe?
        let note: String?
        var title: String { recipe?.title ?? note ?? "Unplanned" }
    }

    struct List: Decodable {
        let id: Int
        let items: Int
        let unchecked: Int
    }

    let id: Int
    let weekStarting: String
    let days: [Day]
    let shoppingList: List?

    var hasRecipes: Bool { days.contains { $0.meals.contains { $0.recipe != nil } } }
}

struct Planned: Decodable {
    let day: String
    let plan: Plan
}

// MARK: Shopping

struct ShoppingLists: Decodable {
    struct Summary: Decodable, Identifiable {
        let id: Int
        let name: String
        let count: Int
        let unchecked: Int
    }

    let inProgress: [Summary]
    let completed: [Summary]
}

struct ShoppingList: Decodable {
    struct Item: Decodable, Identifiable {
        let id: Int
        let name: String
        let quantity: Double?
        let unit: String?
        let section: String
        var checked: Bool
        let notes: String?
    }

    let id: Int
    let name: String
    let status: String
    var items: [Item]
    /// The order the store's sections go in.
    let sections: [String]
    var completed: Bool { status == "completed" }
}

// MARK: Chat

/// Which conversation with the chefs: the kitchen's, or the one about a
/// recipe or a week's plan.
enum ChatContext: Hashable {
    case freeform
    case recipe(Int)
    case mealPlan(Int)

    var query: [URLQueryItem] {
        switch self {
        case .freeform: return []
        case .recipe(let id): return [URLQueryItem(name: "context_type", value: "recipe"), URLQueryItem(name: "context_id", value: String(id))]
        case .mealPlan(let id): return [URLQueryItem(name: "context_type", value: "meal_plan"), URLQueryItem(name: "context_id", value: String(id))]
        }
    }
}

/// The conversations put away.
struct ChatArchives: Decodable {
    struct Summary: Decodable, Identifiable {
        let id: Int
        let title: String
        /// The first thing said, which tells one kitchen chat from another.
        let opening: String?
        let messageCount: Int
        let archivedAt: String

        var archived: String {
            (try? Date(archivedAt, strategy: .iso8601))?.formatted(date: .abbreviated, time: .omitted) ?? ""
        }
    }

    let archives: [Summary]
}

struct Chat: Decodable {
    struct Message: Decodable, Identifiable {
        let id: Int
        let role: String
        let speaker: String?
        let emoji: String?
        let content: String
    }

    let id: Int
    let title: String
    let contextType: String
    let contextId: Int?
    /// It can be picked back up: archived, and what it is about still exists.
    let restorable: Bool
    /// The chefs are writing; `draft` is what they have so far.
    let replying: Bool
    let draft: String?
    let prompts: [String]
    let messages: [Message]

    var context: ChatContext {
        switch (contextType, contextId) {
        case ("recipe", let id?): .recipe(id)
        case ("meal_plan", let id?): .mealPlan(id)
        default: .freeform
        }
    }
}

// MARK: Formatting

enum Amount {
    private static let fractions: [(Double, String)] = [
        (0.125, "⅛"), (0.25, "¼"), (1.0 / 3, "⅓"), (0.375, "⅜"), (0.5, "½"),
        (0.625, "⅝"), (2.0 / 3, "⅔"), (0.75, "¾"), (0.875, "⅞"),
    ]

    /// 1.5 → "1½", 2 → "2", 0.4 → "0.4": the way a recipe card writes it.
    static func text(_ quantity: Double?) -> String? {
        guard let quantity else { return nil }
        let whole = quantity.rounded(.down)
        let part = quantity - whole
        if part < 0.005, whole > 0 { return String(Int(whole)) }
        if let fraction = fractions.first(where: { abs($0.0 - part) < 0.005 }) {
            return whole == 0 ? fraction.1 : "\(Int(whole))\(fraction.1)"
        }
        return String(format: "%g", (quantity * 100).rounded() / 100)
    }

    static func text(_ quantity: Double?, _ unit: String?) -> String? {
        let parts = [text(quantity), unit].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    static func minutes(_ minutes: Int?) -> String? {
        guard let minutes, minutes > 0 else { return nil }
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) hr" : "\(minutes / 60) hr \(minutes % 60) min"
    }
}

/// The API's calendar days ("2026-07-13"), in the phone's own calendar.
enum Day {
    private static let wire: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func string(_ date: Date) -> String { wire.string(from: date) }
    static func date(_ string: String) -> Date? { wire.date(from: string) }
    static var today: String { string(Date()) }

    /// "Dec 21"
    static func short(_ string: String) -> String {
        date(string)?.formatted(.dateTime.month(.abbreviated).day()) ?? string
    }

    /// "Dec 21 – 27", "Dec 28 – Jan 3": the week starting that day.
    static func week(_ start: String) -> String {
        guard let first = date(start), let last = date(shifted(start, by: 6)) else { return start }
        return (first..<last).formatted(.interval.month(.abbreviated).day())
    }

    static func shifted(_ string: String, by days: Int) -> String {
        guard let date = date(string), let moved = Calendar.current.date(byAdding: .day, value: days, to: date) else { return string }
        return self.string(moved)
    }
}

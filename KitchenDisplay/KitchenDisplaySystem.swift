import SwiftUI
import Combine
#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Cross-Platform Helpers
extension Color {
    static var platformControlBackground: Color {
        #if canImport(AppKit)
        return Color(NSColor.controlBackgroundColor)
        #else
        return Color(UIColor.secondarySystemBackground)
        #endif
    }
    
    static var platformWindowBackground: Color {
        #if canImport(AppKit)
        return Color(NSColor.windowBackgroundColor)
        #else
        return Color(UIColor.systemBackground)
        #endif
    }
}

// MARK: - Catalog Cache Structure
struct CatalogItem: Codable {
    let id: String
    let name: String
    let description: String?
    let categoryId: String?
    let categoryName: String?
    let variations: [CatalogVariation]
}

struct CatalogVariation: Codable {
    let id: String
    let name: String
    let itemId: String  // Parent ITEM id
    let price: Int?
}

// MARK: - Square API Configuration
struct SquareConfig {
    static var isSandboxMode: Bool {
        get { UserDefaults.standard.bool(forKey: "squareIsSandboxMode") }
        set { UserDefaults.standard.set(newValue, forKey: "squareIsSandboxMode") }
    }
    
    static var isReadOnlyMode: Bool {
        get { 
            // Check if value has been set before
            if UserDefaults.standard.object(forKey: "squareIsReadOnlyMode") == nil {
                // First launch - default to true (read-only)
                return true
            }
            return UserDefaults.standard.bool(forKey: "squareIsReadOnlyMode")
        }
        set { UserDefaults.standard.set(newValue, forKey: "squareIsReadOnlyMode") }
    }
    
    static var isDebugMode: Bool {
        get { UserDefaults.standard.bool(forKey: "squareIsDebugMode") }
        set { UserDefaults.standard.set(newValue, forKey: "squareIsDebugMode") }
    }
    
    // Station filtering
    static var stationFilter: String? {
        get { UserDefaults.standard.string(forKey: "squareStationFilter") }
        set { UserDefaults.standard.set(newValue, forKey: "squareStationFilter") }
    }
    
    static var isExpoStation: Bool {
        get { UserDefaults.standard.bool(forKey: "squareIsExpoStation") }
        set { UserDefaults.standard.set(newValue, forKey: "squareIsExpoStation") }
    }
    
    // NEW: Category filtering - stores array of selected categories
    static var selectedCategories: [String] {
        get { UserDefaults.standard.stringArray(forKey: "squareSelectedCategories") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "squareSelectedCategories") }
    }
    
    // NEW: Order state filter - which order states to show
    static var orderStates: [String] {
        get { 
            let stored = UserDefaults.standard.stringArray(forKey: "squareOrderStates")
            return stored?.isEmpty == false ? stored! : ["OPEN"]
        }
        set { UserDefaults.standard.set(newValue, forKey: "squareOrderStates") }
    }
    
    // NEW: Age filter in hours (0 = no filter, show all)
    static var maxOrderAgeHours: Int {
        get { 
            let stored = UserDefaults.standard.object(forKey: "squareMaxOrderAgeHours") as? Int
            return stored ?? 24  // Default to 24 hours for production use
        }
        set { UserDefaults.standard.set(newValue, forKey: "squareMaxOrderAgeHours") }
    }
    
    static var baseURL: String {
        isSandboxMode 
            ? "https://connect.squareupsandbox.com/v2"
            : "https://connect.squareup.com/v2"
    }
    
    // Sandbox credentials
    static var sandboxAccessToken: String {
        get { UserDefaults.standard.string(forKey: "squareSandboxAccessToken") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "squareSandboxAccessToken") }
    }
    
    static var sandboxLocationId: String {
        get { UserDefaults.standard.string(forKey: "squareSandboxLocationId") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "squareSandboxLocationId") }
    }
    
    // Production credentials
    static var productionAccessToken: String {
        get { UserDefaults.standard.string(forKey: "squareProductionAccessToken") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "squareProductionAccessToken") }
    }
    
    static var productionLocationId: String {
        get { UserDefaults.standard.string(forKey: "squareProductionLocationId") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "squareProductionLocationId") }
    }
    
    // Active credentials based on mode
    static var accessToken: String {
        isSandboxMode ? sandboxAccessToken : productionAccessToken
    }
    
    static var locationId: String {
        isSandboxMode ? sandboxLocationId : productionLocationId
    }
}

// MARK: - Available Categories
struct KitchenCategories {
    // Cached categories from Square
    static var cachedCategories: [SquareCategoryInfo] {
        get {
            if let data = UserDefaults.standard.data(forKey: "squareCachedCategories"),
               let categories = try? JSONDecoder().decode([SquareCategoryInfo].self, from: data) {
                return categories
            }
            return []
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: "squareCachedCategories")
            }
        }
    }
    
    // Get category names for display - ONLY from Square
    static var allCategories: [String] {
        return cachedCategories.map { $0.name }
    }
}

// MARK: - Square Category Model
struct SquareCategoryInfo: Codable, Identifiable {
    let id: String
    let name: String
    let isTopLevel: Bool
    
    enum CodingKeys: String, CodingKey {
        case id, name
        case isTopLevel = "is_top_level"
    }
}

// MARK: - Square API Models
struct SquareOrder: Codable {
    let id: String
    let locationId: String?
    let createdAt: String
    let state: String
    let lineItems: [SquareLineItem]?
    let fulfillments: [SquareFulfillment]?
    let metadata: [String: String]?
    let version: Int?
    let source: SquareSource?
    
    enum CodingKeys: String, CodingKey {
        case id, state, metadata, version, source
        case locationId = "location_id"
        case createdAt = "created_at"
        case lineItems = "line_items"
        case fulfillments
    }
}

struct SquareSource: Codable {
    let name: String?
}

struct SquareLineItem: Codable {
    let uid: String?
    let name: String
    let quantity: String
    let modifiers: [SquareModifier]?
    let catalogObjectId: String?
    let variationName: String?
    let metadata: [String: String]?  // Item-level metadata (for KDS completion tracking)
    
    enum CodingKeys: String, CodingKey {
        case uid, name, quantity, modifiers, metadata
        case catalogObjectId = "catalog_object_id"
        case variationName = "variation_name"
    }
}

struct SquareModifier: Codable {
    let name: String
}

struct SquareFulfillment: Codable {
    let uid: String?
    let type: String?
    let state: String?
    let pickupDetails: PickupDetails?
    
    struct PickupDetails: Codable {
        let recipient: Recipient?
        
        struct Recipient: Codable {
            let displayName: String?
            
            enum CodingKeys: String, CodingKey {
                case displayName = "display_name"
            }
        }
    }
    
    enum CodingKeys: String, CodingKey {
        case uid, type, state
        case pickupDetails = "pickup_details"
    }
}

struct SquareOrdersResponse: Codable {
    let orders: [SquareOrder]?
}

struct SquareUpdateResponse: Codable {
    let order: SquareOrder
}

// MARK: - Square API Service
class SquareAPIService {
    static let shared = SquareAPIService()
    private init() {
        loadCatalogCache()
    }
    
    // Comprehensive catalog cache
    private var catalogItems: [String: CatalogItem] = [:]  // itemId -> CatalogItem
    private var catalogVariations: [String: CatalogVariation] = [:]  // variationId -> CatalogVariation
    private var categories: [String: String] = [:]  // categoryId -> category name
    
    // Legacy category cache for backwards compatibility
    private var categoryCache: [String: String] = [:]
    
    private func loadCatalogCache() {
        // Load comprehensive catalog
        if let data = UserDefaults.standard.data(forKey: "catalogCacheV3") {
            if let items = try? JSONDecoder().decode([String: CatalogItem].self, from: data) {
                catalogItems = items
            }
        }
        if let data = UserDefaults.standard.data(forKey: "catalogVariationsV3") {
            if let variations = try? JSONDecoder().decode([String: CatalogVariation].self, from: data) {
                catalogVariations = variations
            }
        }
        if let data = UserDefaults.standard.data(forKey: "catalogCategoriesV3") {
            if let cats = try? JSONDecoder().decode([String: String].self, from: data) {
                categories = cats
            }
        }
        
        // Load legacy cache
        if let data = UserDefaults.standard.data(forKey: "categoryCacheV2"),
           let cache = try? JSONDecoder().decode([String: String].self, from: data) {
            categoryCache = cache
        }
        
        if SquareConfig.isDebugMode {
            print("📦 Loaded catalog cache: \(catalogItems.count) items, \(catalogVariations.count) variations, \(categories.count) categories")
        }
    }
    
    private func saveCatalogCache() {
        if let data = try? JSONEncoder().encode(catalogItems) {
            UserDefaults.standard.set(data, forKey: "catalogCacheV3")
        }
        if let data = try? JSONEncoder().encode(catalogVariations) {
            UserDefaults.standard.set(data, forKey: "catalogVariationsV3")
        }
        if let data = try? JSONEncoder().encode(categories) {
            UserDefaults.standard.set(data, forKey: "catalogCategoriesV3")
        }
    }
    
    private func saveCategoryCache() {
        if let data = try? JSONEncoder().encode(categoryCache) {
            UserDefaults.standard.set(data, forKey: "categoryCacheV2")
        }
    }
    
    // Get category for a catalog object (item or variation)
    func getCachedCategory(_ catalogObjectId: String) -> String? {
        // Check if it's a variation
        if let variation = catalogVariations[catalogObjectId],
           let item = catalogItems[variation.itemId] {
            return item.categoryName
        }
        
        // Check if it's an item
        if let item = catalogItems[catalogObjectId] {
            return item.categoryName
        }
        
        // Fallback to legacy cache
        if let cached = categoryCache[catalogObjectId] {
            return cached == "__NONE__" ? nil : cached
        }
        
        return nil
    }
    
    // Fetch entire catalog (items, variations, categories) - call once at startup
    func fetchEntireCatalog() async throws {
        if SquareConfig.isDebugMode {
            print("📚 Fetching entire catalog from Square...")
        }
        
        guard !SquareConfig.accessToken.isEmpty else {
            throw SquareAPIError.notConfigured
        }
        
        // Fetch all catalog objects in one call
        let url = URL(string: "\(SquareConfig.baseURL)/catalog/list")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(SquareConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("2024-12-18", forHTTPHeaderField: "Square-Version")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw SquareAPIError.requestFailed
        }
        
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let objects = json["objects"] as? [[String: Any]] else {
            if SquareConfig.isDebugMode {
                print("❌ Failed to parse catalog response")
            }
            return
        }
        
        if SquareConfig.isDebugMode {
            print("📦 Processing \(objects.count) catalog objects...")
        }
        
        var newItems: [String: CatalogItem] = [:]
        var newVariations: [String: CatalogVariation] = [:]
        var newCategories: [String: String] = [:]
        
        // First pass: collect categories
        for object in objects {
            guard let type = object["type"] as? String,
                  let id = object["id"] as? String else { continue }
            
            if type == "CATEGORY",
               let categoryData = object["category_data"] as? [String: Any],
               let name = categoryData["name"] as? String {
                newCategories[id] = name
            }
        }
        
        // Second pass: collect items with category names
        for object in objects {
            guard let type = object["type"] as? String,
                  let id = object["id"] as? String else { continue }
            
            if type == "ITEM",
               let itemData = object["item_data"] as? [String: Any],
               let name = itemData["name"] as? String {
                
                let description = itemData["description"] as? String
                var categoryId: String? = nil
                var categoryName: String? = nil
                
                // Get first category
                if let categories = itemData["categories"] as? [[String: Any]],
                   let firstCat = categories.first,
                   let catId = firstCat["id"] as? String {
                    categoryId = catId
                    categoryName = newCategories[catId]
                }
                
                // Get variations
                var variations: [CatalogVariation] = []
                if let variationsData = itemData["variations"] as? [[String: Any]] {
                    for varData in variationsData {
                        if let varId = varData["id"] as? String,
                           let varItemData = varData["item_variation_data"] as? [String: Any],
                           let varName = varItemData["name"] as? String {
                            
                            let price = (varItemData["price_money"] as? [String: Any])?["amount"] as? Int
                            let variation = CatalogVariation(id: varId, name: varName, itemId: id, price: price)
                            variations.append(variation)
                            newVariations[varId] = variation
                        }
                    }
                }
                
                let item = CatalogItem(
                    id: id,
                    name: name,
                    description: description,
                    categoryId: categoryId,
                    categoryName: categoryName,
                    variations: variations
                )
                newItems[id] = item
            }
        }
        
        // Update caches
        self.catalogItems = newItems
        self.catalogVariations = newVariations
        self.categories = newCategories
        saveCatalogCache()
        
        if SquareConfig.isDebugMode {
            print("✅ Catalog cached: \(newItems.count) items, \(newVariations.count) variations, \(newCategories.count) categories")
        }
    }
    
    func fetchCategoryName(catalogObjectId: String) async throws -> String? {
        // Check cache first
        if let cached = categoryCache[catalogObjectId] {
            return cached == "__NONE__" ? nil : cached
        }
        
        let url = URL(string: "\(SquareConfig.baseURL)/catalog/object/\(catalogObjectId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(SquareConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("2024-12-18", forHTTPHeaderField: "Square-Version")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                if SquareConfig.isDebugMode {
                    print("         ⚠️  No HTTP response")
                }
                return nil
            }
            
            if SquareConfig.isDebugMode {
                print("         📡 Catalog API response: \(httpResponse.statusCode)")
            }
            
            // Handle rate limiting
            if httpResponse.statusCode == 429 {
                if SquareConfig.isDebugMode {
                    print("         ⚠️  Rate limited - will retry later")
                }
                // Don't cache rate limit errors
                return nil
            }
            
            if !(200...299).contains(httpResponse.statusCode) {
                if SquareConfig.isDebugMode {
                    if let errorStr = String(data: data, encoding: .utf8) {
                        print("         ❌ API Error: \(errorStr)")
                    }
                }
                return nil
            }
            
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if SquareConfig.isDebugMode {
                    print("         📄 JSON keys: \(json.keys.joined(separator: ", "))")
                }
                
                if let object = json["object"] as? [String: Any] {
                    let objectType = object["type"] as? String ?? "unknown"
                    if SquareConfig.isDebugMode {
                        print("         📦 Object type: \(objectType)")
                    }
                    
                    // If it's an ITEM_VARIATION, get the parent item_id
                    if objectType == "ITEM_VARIATION" {
                        if let itemVariationData = object["item_variation_data"] as? [String: Any],
                           let itemId = itemVariationData["item_id"] as? String {
                            if SquareConfig.isDebugMode {
                                print("         🔗 Fetching parent ITEM: \(itemId)")
                            }
                            // Recursively fetch the parent ITEM
                            return try await fetchCategoryName(catalogObjectId: itemId)
                        }
                    }
                    // If it's an ITEM, get the categories array
                    else if objectType == "ITEM" {
                        if let itemData = object["item_data"] as? [String: Any],
                           let categories = itemData["categories"] as? [[String: Any]],
                           let firstCategory = categories.first,
                           let categoryId = firstCategory["id"] as? String {
                            if SquareConfig.isDebugMode {
                                print("         🏷️  Found category ID: \(categoryId) (from categories array)")
                            }
                            let categoryName = try await fetchCategoryNameById(categoryId)
                            // Cache the final result (including nil)
                            categoryCache[catalogObjectId] = categoryName ?? "__NONE__"
                            saveCategoryCache()
                            return categoryName
                        } else {
                            if SquareConfig.isDebugMode {
                                print("         ⚠️  ITEM has no categories array")
                            }
                            // Cache that this item has no category
                            categoryCache[catalogObjectId] = "__NONE__"
                            saveCategoryCache()
                        }
                    }
                }
            }
        } catch {
            if SquareConfig.isDebugMode {
                print("         💥 Network error: \(error.localizedDescription)")
            }
        }
        
        return nil
    }
    
    private func fetchCategoryNameById(_ categoryId: String) async throws -> String? {
        let url = URL(string: "\(SquareConfig.baseURL)/catalog/object/\(categoryId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(SquareConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("2024-12-18", forHTTPHeaderField: "Square-Version")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            return nil
        }
        
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let object = json["object"] as? [String: Any],
           let categoryData = object["category_data"] as? [String: Any],
           let name = categoryData["name"] as? String {
            categoryCache[categoryId] = name
            saveCategoryCache()
            return name
        }
        
        return nil
    }
    
    func fetchOrders() async throws -> [KitchenOrder] {
        if SquareConfig.isDebugMode {
            print("📡 Fetching orders from Square API...")
        }
        
        guard !SquareConfig.accessToken.isEmpty else {
            if SquareConfig.isDebugMode {
                print("❌ No access token configured")
            }
            throw SquareAPIError.notConfigured
        }
        
        if SquareConfig.isDebugMode {
            print("   URL: \(SquareConfig.baseURL)/orders/search")
            print("   Location: \(SquareConfig.locationId)")
            print("   🔍 REQUESTING ORDER STATES: \(SquareConfig.orderStates.joined(separator: ", "))")
        }
        
        let url = URL(string: "\(SquareConfig.baseURL)/orders/search")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(SquareConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2024-12-18", forHTTPHeaderField: "Square-Version")
        
        let searchBody: [String: Any] = [
            "location_ids": [SquareConfig.locationId],
            "query": [
                "filter": [
                    "state_filter": [
                        "states": SquareConfig.orderStates
                    ]
                ],
                "sort": [
                    "sort_field": "CREATED_AT",
                    "sort_order": "DESC"  // Changed from ASC - get newest orders first!
                ]
            ],
            "limit": 100
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: searchBody)
        
        if SquareConfig.isDebugMode {
            print("📤 Sending request...")
            if let bodyString = String(data: request.httpBody!, encoding: .utf8) {
                print("   Request body: \(bodyString)")
            }
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            if SquareConfig.isDebugMode {
                print("❌ Invalid response")
            }
            throw SquareAPIError.requestFailed
        }
        
        if SquareConfig.isDebugMode {
            print("📥 Response status: \(httpResponse.statusCode)")
        }
        
        if httpResponse.statusCode == 401 {
            if SquareConfig.isDebugMode {
                print("❌ Unauthorized - check access token")
            }
            throw SquareAPIError.unauthorized
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if SquareConfig.isDebugMode {
                print("❌ Request failed with status \(httpResponse.statusCode)")
                if let responseString = String(data: data, encoding: .utf8) {
                    print("   Response: \(responseString)")
                }
            }
            throw SquareAPIError.requestFailed
        }
        
        if SquareConfig.isDebugMode {
            print("✅ Got response, decoding...")
            
            // Log raw JSON of first order to see all available fields
            if let jsonObject = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let orders = jsonObject["orders"] as? [[String: Any]],
               let firstOrder = orders.first {
                print("🔍 RAW FIRST ORDER JSON:")
                print("   Order keys: \(firstOrder.keys.joined(separator: ", "))")
                
                if let lineItems = firstOrder["line_items"] as? [[String: Any]],
                   let firstItem = lineItems.first {
                    print("   First line item keys: \(firstItem.keys.joined(separator: ", "))")
                }
                
                // Check fulfillments - this might track item completion
                if let fulfillments = firstOrder["fulfillments"] as? [[String: Any]] {
                    print("   📦 ORDER HAS \(fulfillments.count) FULFILLMENTS:")
                    for (index, fulfillment) in fulfillments.enumerated() {
                        print("      Fulfillment \(index) keys: \(fulfillment.keys.joined(separator: ", "))")
                        print("      Fulfillment \(index) data: \(fulfillment)")
                    }
                } else {
                    print("   ⚠️ No fulfillments found")
                }
                
                // Check order-level metadata
                if let metadata = firstOrder["metadata"] as? [String: String] {
                    print("   📋 Order metadata: \(metadata)")
                } else {
                    print("   ⚠️ No order metadata")
                }
                
                // Check ticket_name
                if let ticketName = firstOrder["ticket_name"] as? String {
                    print("   🎫 Ticket name: \(ticketName)")
                }
                
                // Check tenders (payment info)
                if let tenders = firstOrder["tenders"] as? [[String: Any]] {
                    print("   💳 Has \(tenders.count) tenders")
                }
            }
        }
        let ordersResponse = try JSONDecoder().decode(SquareOrdersResponse.self, from: data)
        let rawOrderCount = ordersResponse.orders?.count ?? 0
        if SquareConfig.isDebugMode {
            print("📦 Raw orders from API: \(rawOrderCount)")
            
            // Count by Square state
            let states = ordersResponse.orders?.map { $0.state } ?? []
            let stateCounts = Dictionary(grouping: states, by: { $0 }).mapValues { $0.count }
            print("   📊 Square States returned:")
            for (state, count) in stateCounts.sorted(by: { $0.key < $1.key }) {
                print("      \(state): \(count)")
            }
        }
        
        var converted: [KitchenOrder] = []
        var filteredByAge = 0
        
        for squareOrder in (ordersResponse.orders ?? []) {
            // Track filtering reasons
            let createdAt = ISO8601DateFormatter().date(from: squareOrder.createdAt) ?? Date()
            
            // Check if would be filtered by age
            var wouldFilterByAge = false
            if SquareConfig.maxOrderAgeHours > 0 {
                let maxAge = TimeInterval(SquareConfig.maxOrderAgeHours * 3600)
                let cutoffDate = Date().addingTimeInterval(-maxAge)
                wouldFilterByAge = createdAt < cutoffDate
            }
            
            if let kitchenOrder = await convertSquareOrder(squareOrder) {
                converted.append(kitchenOrder)
            } else if wouldFilterByAge {
                filteredByAge += 1
            }
        }
        
        if SquareConfig.isDebugMode {
            let filteredCount = rawOrderCount - converted.count
            print("✅ Converted \(converted.count) orders successfully")
            if filteredCount > 0 {
                print("   ⚠️ \(filteredCount) orders filtered out")
                if filteredByAge > 0 {
                    print("      - \(filteredByAge) filtered by age (older than \(SquareConfig.maxOrderAgeHours)h)")
                }
            }
            
            // Count converted by status
            let statusCounts = Dictionary(grouping: converted, by: { $0.status.rawValue }).mapValues { $0.count }
            print("   📊 Converted order statuses:")
            for (status, count) in statusCounts.sorted(by: { $0.key < $1.key }) {
                print("      \(status): \(count)")
            }
        }
        
        return converted
    }
    
    func updateOrderStatus(squareOrderId: String, version: Int, status: OrderStatus) async throws {
        let url = URL(string: "\(SquareConfig.baseURL)/orders/\(squareOrderId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("Bearer \(SquareConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2024-12-18", forHTTPHeaderField: "Square-Version")
        
        let updateBody: [String: Any] = [
            "order": [
                "version": version,
                "location_id": SquareConfig.locationId,
                "metadata": [
                    "kds_status": status.rawValue,
                    "kds_updated_at": ISO8601DateFormatter().string(from: Date())
                ]
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: updateBody)
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw SquareAPIError.updateFailed
        }
    }
    
    private func convertSquareOrder(_ squareOrder: SquareOrder) async -> KitchenOrder? {
        // Try parsing with fractional seconds first
        let dateFormatterWithFractional = ISO8601DateFormatter()
        dateFormatterWithFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        
        // Fallback to without fractional seconds
        let dateFormatterWithoutFractional = ISO8601DateFormatter()
        dateFormatterWithoutFractional.formatOptions = [.withInternetDateTime]
        
        guard let createdAt = dateFormatterWithFractional.date(from: squareOrder.createdAt) 
                ?? dateFormatterWithoutFractional.date(from: squareOrder.createdAt) else {
            if SquareConfig.isDebugMode {
                print("⚠️ Failed to parse date: \(squareOrder.createdAt)")
            }
            return nil
        }
        
        // Filter by age if configured (0 = show all)
        if SquareConfig.maxOrderAgeHours > 0 {
            let maxAge = TimeInterval(SquareConfig.maxOrderAgeHours * 3600)
            let cutoffDate = Date().addingTimeInterval(-maxAge)
            
            if createdAt < cutoffDate {
                if SquareConfig.isDebugMode {
                    let hours = Int(Date().timeIntervalSince(createdAt) / 3600)
                    print("⏭️ FILTERED OUT (too old): Order \(squareOrder.id.suffix(6))")
                    print("   State: \(squareOrder.state), Age: \(hours)h, Max: \(SquareConfig.maxOrderAgeHours)h")
                    print("   Created: \(createdAt)")
                }
                return nil
            }
        }
        
        let kdsStatus = squareOrder.metadata?["kds_status"]
        let serverName = squareOrder.metadata?["server_name"]
        let tableNumber = squareOrder.metadata?["table_number"]
        
        if SquareConfig.isDebugMode {
            print("   🔍 Metadata keys: \(squareOrder.metadata?.keys.joined(separator: ", ") ?? "none")")
            if let server = serverName {
                print("      Server: \(server)")
            }
            if let table = tableNumber {
                print("      Table: \(table)")
            }
        }
        
        // Convert line items - fetch real categories from Square Catalog
        var items: [OrderItem] = []
        
        if let lineItems = squareOrder.lineItems {
            for lineItem in lineItems {
                let quantity = Int(lineItem.quantity) ?? 1
                var modifiers: [String] = []
                
                if let mods = lineItem.modifiers {
                    modifiers = mods.map { $0.name }
                }
                
                // Fetch the actual category from Square Catalog using the catalogObjectId
                var category: String? = nil
                if let catalogObjectId = lineItem.catalogObjectId {
                    // Check cache first
                    if let cached = SquareAPIService.shared.getCachedCategory(catalogObjectId) {
                        category = cached
                        if SquareConfig.isDebugMode {
                            print("      💾 Using cached category for '\(lineItem.name)': '\(category ?? "None")'")
                        }
                    } else {
                        if SquareConfig.isDebugMode {
                            print("      🔍 Fetching category for item '\(lineItem.name)' (catalog_object_id: \(catalogObjectId))")
                        }
                        // Fetch category from Square (this will be cached)
                        category = try? await fetchCategoryName(catalogObjectId: catalogObjectId)
                        if SquareConfig.isDebugMode {
                            if let cat = category {
                                print("         → Got category: '\(cat)'")
                            } else {
                                print("         → No category assigned in Square")
                            }
                        }
                    }
                } else {
                    if SquareConfig.isDebugMode {
                        print("      ⚠️  Item '\(lineItem.name)' has no catalog_object_id")
                    }
                }
                
                if SquareConfig.isDebugMode {
                    print("   📦 Item: \(lineItem.name) → Category: '\(category ?? "None")'")
                    if let itemMetadata = lineItem.metadata, !itemMetadata.isEmpty {
                        print("      Metadata: \(itemMetadata.keys.joined(separator: ", "))")
                    }
                }
                
                // Check if item was marked complete by Square KDS
                // Square KDS might use metadata like "kds_completed": "true" or similar
                var isCompleted = false
                if let itemMetadata = lineItem.metadata {
                    // Check various possible metadata keys Square KDS might use
                    if itemMetadata["kds_completed"] == "true" ||
                       itemMetadata["completed"] == "true" ||
                       itemMetadata["prepared"] == "true" {
                        isCompleted = true
                        if SquareConfig.isDebugMode {
                            print("      ✅ Item marked complete in Square")
                        }
                    }
                }
                
                let item = OrderItem(
                    name: lineItem.name,
                    quantity: quantity,
                    modifiers: modifiers,
                    category: category,
                    isCompleted: isCompleted
                )
                items.append(item)
            }
        }
        
        // Determine initial status from Square state and KDS metadata
        // Real completion check happens after merge with existing data
        let status: OrderStatus
        
        if squareOrder.state == "COMPLETED" {
            // Check if we have KDS metadata indicating it's not really done
            if let kdsStatus = kdsStatus, kdsStatus != "completed" {
                status = OrderStatus(rawValue: kdsStatus) ?? .inProgress
            } else {
                // Default: Square COMPLETED → potentially completed (will recheck after merge)
                status = .completed
            }
        } else if let kdsStatus = kdsStatus {
            status = OrderStatus(rawValue: kdsStatus) ?? .new
        } else {
            status = .new
        }
        
        if SquareConfig.isDebugMode {
            print("   Square State: '\(squareOrder.state)' → Initial KDS Status: '\(status.rawValue)'")
        }
        
        var customerName: String = "Order #\(squareOrder.id.suffix(6))"
        
        // Priority: 1) Table + Server, 2) Table only, 3) Server only, 4) Recipient, 5) Source, 6) Order ID
        if let table = tableNumber, let server = serverName {
            customerName = "Table \(table) - \(server)"
        }
        else if let table = tableNumber {
            customerName = "Table \(table)"
        }
        else if let server = serverName {
            customerName = server
        }
        else if let recipient = squareOrder.fulfillments?.first?.pickupDetails?.recipient?.displayName {
            customerName = recipient
        }
        else if let customerId = squareOrder.metadata?["customer_id"] {
            customerName = customerId
        }
        else if let referenceId = squareOrder.metadata?["reference_id"] {
            customerName = referenceId
        }
        else if let sourceName = squareOrder.source?.name {
            if !(sourceName.contains("Square") || sourceName.contains("POS")) {
                customerName = sourceName
            }
        }
        
        if SquareConfig.isDebugMode {
            print("✅ Converted order: \(squareOrder.id.suffix(6)) - \(customerName)")
            print("   Square State: \(squareOrder.state)")
            print("   KDS Status: \(status.rawValue)")
            print("   Items: \(items.count)")
            if let server = serverName {
                print("   Server: \(server)")
            }
            if let table = tableNumber {
                print("   Table: \(table)")
            }
        }
        
        return KitchenOrder(
            id: UUID(),
            orderNumber: String(squareOrder.id.suffix(6)),
            squareOrderId: squareOrder.id,
            squareVersion: squareOrder.version ?? 1,
            squareState: squareOrder.state,
            status: status,
            customerName: customerName,
            serverName: serverName,
            tableNumber: tableNumber,
            createdAt: createdAt,
            items: items
        )
    }
    

    
    // MARK: - Fetch Categories from Square Catalog
    func fetchCatalogCategories() async throws -> [SquareCategoryInfo] {
        if SquareConfig.isDebugMode {
            print("📁 Fetching categories from Square Catalog...")
        }
        
        guard !SquareConfig.accessToken.isEmpty else {
            throw SquareAPIError.notConfigured
        }
        
        let url = URL(string: "\(SquareConfig.baseURL)/catalog/list?types=CATEGORY")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(SquareConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("2024-12-18", forHTTPHeaderField: "Square-Version")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw SquareAPIError.requestFailed
        }
        
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let objects = json["objects"] as? [[String: Any]] {
            
            var categories: [SquareCategoryInfo] = []
            
            for obj in objects {
                guard obj["type"] as? String == "CATEGORY",
                      let id = obj["id"] as? String,
                      let categoryData = obj["category_data"] as? [String: Any],
                      let name = categoryData["name"] as? String else {
                    continue
                }
                
                let isTopLevel = categoryData["is_top_level"] as? Bool ?? false
                
                categories.append(SquareCategoryInfo(
                    id: id,
                    name: name,
                    isTopLevel: isTopLevel
                ))
            }
            
            // Sort by name for better display
            categories.sort { $0.name < $1.name }
            
            if SquareConfig.isDebugMode {
                print("✅ Found \(categories.count) categories:")
                for cat in categories {
                    let marker = cat.isTopLevel ? "📁" : "  📂"
                    print("   \(marker) \(cat.name)")
                }
            }
            
            return categories
        }
        
        return []
    }
}

enum SquareAPIError: Error, LocalizedError {
    case notConfigured
    case unauthorized
    case requestFailed
    case updateFailed
    
    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Square API not configured. Please add your credentials in Settings."
        case .unauthorized:
            return "Invalid Square API credentials. Check your Access Token."
        case .requestFailed:
            return "Failed to fetch orders from Square."
        case .updateFailed:
            return "Failed to update order status."
        }
    }
}

// MARK: - Models
struct OrderItem: Identifiable, Codable {
    let id: UUID
    let name: String
    let quantity: Int
    let modifiers: [String]
    let category: String?
    var isCompleted: Bool
    
    init(id: UUID = UUID(), name: String, quantity: Int, modifiers: [String] = [], category: String? = nil, isCompleted: Bool = false) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.modifiers = modifiers
        self.category = category
        self.isCompleted = isCompleted
    }
}

enum OrderStatus: String, Codable, CaseIterable {
    case new = "new"
    case inProgress = "in_progress"
    case ready = "ready"
    case completed = "completed"
    
    var displayName: String {
        switch self {
        case .new: return "NEW ORDERS"
        case .inProgress: return "IN PROGRESS"
        case .ready: return "READY"
        case .completed: return "COMPLETED"
        }
    }
    
    var color: Color {
        switch self {
        case .new: return .blue
        case .inProgress: return .orange
        case .ready: return .green
        case .completed: return .gray
        }
    }
    
    var backgroundColor: Color {
        switch self {
        case .new: return Color.blue.opacity(0.1)
        case .inProgress: return Color.orange.opacity(0.1)
        case .ready: return Color.green.opacity(0.1)
        case .completed: return Color.gray.opacity(0.1)
        }
    }
    
    var buttonText: String {
        switch self {
        case .new: return "START"
        case .inProgress: return "READY"
        case .ready: return "COMPLETE"
        case .completed: return "ARCHIVE"
        }
    }
}

struct KitchenOrder: Identifiable, Codable {
    let id: UUID
    let orderNumber: String
    let squareOrderId: String?
    let squareVersion: Int
    let squareState: String  // Square's actual state: OPEN, COMPLETED, CANCELED
    var status: OrderStatus  // Our KDS status
    let customerName: String
    let serverName: String?
    let tableNumber: String?
    let createdAt: Date
    var items: [OrderItem]
    
    init(id: UUID = UUID(), orderNumber: String, squareOrderId: String? = nil, squareVersion: Int = 1, squareState: String = "OPEN", status: OrderStatus, customerName: String, serverName: String? = nil, tableNumber: String? = nil, createdAt: Date, items: [OrderItem]) {
        self.id = id
        self.orderNumber = orderNumber
        self.squareOrderId = squareOrderId
        self.squareVersion = squareVersion
        self.squareState = squareState
        self.status = status
        self.customerName = customerName
        self.serverName = serverName
        self.tableNumber = tableNumber
        self.createdAt = createdAt
        self.items = items
    }
}

// MARK: - View Model
@MainActor
class KitchenDisplayViewModel: ObservableObject {
    @Published var orders: [KitchenOrder] = [] {
        didSet {
            if SquareConfig.isDebugMode {
                print("🔔 Orders updated: \(orders.count) total")
                let visible = orders.filter { shouldShowOrder($0) }.count
                print("   Visible after filtering: \(visible)")
            }
        }
    }
    @Published var currentTime = Date()
    @Published var isConnected = false
    @Published var lastSyncTime: Date?
    @Published var errorMessage: String?
    @Published var loadingState: LoadingState = .initializing
    @Published var loadingProgress: Double = 0.0
    @Published var loadingMessage: String = ""
    
    enum LoadingState {
        case initializing
        case loadingCatalog
        case loadingOrders
        case ready
        case error
    }
    
    private var timer: Timer?
    private var syncTimer: Timer?
    private let syncInterval: TimeInterval = 10.0
    
    init() {
        // Clear old cached orders that may have heuristic "General" categories
        UserDefaults.standard.removeObject(forKey: "cachedOrders")
        
        startTimer()
        startSyncTimer()
        
        // Check if credentials are configured
        let isConfigured = !SquareConfig.accessToken.isEmpty && !SquareConfig.locationId.isEmpty
        
        if !isConfigured {
            // Not configured - skip initialization and show ready state so user can access settings
            loadingState = .ready
            loadingMessage = "Please configure Square API credentials in Settings"
            errorMessage = "Square API not configured. Please add your credentials in Settings."
            isConnected = false
            
            if SquareConfig.isDebugMode {
                print("⚠️ Square API not configured - skipping initialization")
            }
            return
        }
        
        loadingState = .initializing
        loadingMessage = "Starting Kitchen Display System..."
        
        // Fetch entire catalog on startup (async, won't block UI)
        Task {
            do {
                loadingState = .loadingCatalog
                loadingMessage = "Loading menu items and categories..."
                loadingProgress = 0.0
                
                try await SquareAPIService.shared.fetchEntireCatalog()
                
                loadingProgress = 0.5
                loadingMessage = "Catalog loaded successfully"
                
                if SquareConfig.isDebugMode {
                    print("✅ Catalog loaded successfully")
                }
                
                // Small delay to show success message
                try await Task.sleep(nanoseconds: 500_000_000)
                
                loadingState = .loadingOrders
                loadingMessage = "Fetching orders..."
                loadingProgress = 0.7
                
                // Wait for first sync to complete
                await syncWithSquare()
                
                loadingProgress = 1.0
                loadingMessage = "Ready"
                loadingState = .ready
                
            } catch {
                loadingState = .ready  // Changed from .error to .ready so settings are accessible
                loadingMessage = "Failed to initialize: \(error.localizedDescription)"
                errorMessage = error.localizedDescription
                isConnected = false
                
                if SquareConfig.isDebugMode {
                    print("⚠️ Failed to load catalog: \(error.localizedDescription)")
                }
            }
        }
    }
    
    func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.currentTime = Date()
            }
        }
    }
    
    func startSyncTimer() {
        Task { await syncWithSquare() }
        
        syncTimer = Timer.scheduledTimer(withTimeInterval: syncInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.syncWithSquare()
            }
        }
    }
    
    func loadCachedOrders() {
        if let data = UserDefaults.standard.data(forKey: "cachedOrders"),
           let cached = try? JSONDecoder().decode([KitchenOrder].self, from: data) {
            self.orders = cached
        }
    }
    
    func saveCachedOrders() {
        if let data = try? JSONEncoder().encode(orders) {
            UserDefaults.standard.set(data, forKey: "cachedOrders")
        }
    }
    
    @MainActor
    func syncWithSquare() async {
        if SquareConfig.isDebugMode {
            print("🔄 Starting sync with Square...")
            print("   Base URL: \(SquareConfig.baseURL)")
            print("   Location ID: \(SquareConfig.locationId)")
            print("   Token length: \(SquareConfig.accessToken.count)")
        }
        
        do {
            let fetchedOrders = try await SquareAPIService.shared.fetchOrders()
            if SquareConfig.isDebugMode {
                print("✅ Fetched \(fetchedOrders.count) orders from Square")
            }
            
            var mergedOrders: [KitchenOrder] = []
            
            // Merge fetched orders with existing orders to preserve local state
            for fetchedOrder in fetchedOrders {
                if let existingOrder = orders.first(where: { $0.squareOrderId == fetchedOrder.squareOrderId }) {
                    // Preserve local modifications (status, item completion)
                    var updatedOrder = fetchedOrder
                    
                    // Preserve item completion states and categories
                    updatedOrder.items = fetchedOrder.items.map { fetchedItem in
                        if let existingItem = existingOrder.items.first(where: { $0.name == fetchedItem.name }) {
                            var mergedItem = fetchedItem
                            mergedItem.isCompleted = existingItem.isCompleted
                            // Preserve category if already fetched
                            if existingItem.category != nil && fetchedItem.category == nil {
                                mergedItem = OrderItem(
                                    id: mergedItem.id,
                                    name: mergedItem.name,
                                    quantity: mergedItem.quantity,
                                    modifiers: mergedItem.modifiers,
                                    category: existingItem.category,
                                    isCompleted: mergedItem.isCompleted
                                )
                            }
                            return mergedItem
                        }
                        return fetchedItem
                    }
                    
                    // NOW check if order should be completed based on actual item states
                    let hasIncompleteItems = updatedOrder.items.contains { !$0.isCompleted }
                    let allItemsComplete = !hasIncompleteItems
                    
                    if allItemsComplete {
                        // All items locally complete - mark as completed
                        updatedOrder.status = .completed
                        if SquareConfig.isDebugMode {
                            print("   ✅ Order \(fetchedOrder.orderNumber): All items complete locally, status=completed")
                        }
                    } else if updatedOrder.squareState == "COMPLETED" {
                        // Square says COMPLETED but we have incomplete items - keep as in-progress
                        updatedOrder.status = existingOrder.status == .completed ? .inProgress : existingOrder.status
                        if SquareConfig.isDebugMode {
                            print("   ℹ️ Order \(fetchedOrder.orderNumber): Square=COMPLETED but has incomplete items, status=\(updatedOrder.status.rawValue)")
                        }
                    } else {
                        // Use existing local status for non-completed orders with incomplete items
                        updatedOrder.status = existingOrder.status
                    }
                    
                    mergedOrders.append(updatedOrder)
                } else {
                    // New order - check if it should be completed based on Square state
                    var newOrder = fetchedOrder
                    
                    // For brand new orders, all items are isCompleted=false initially
                    // So if Square says COMPLETED, it means the order was paid but never seen in KDS
                    if newOrder.squareState == "COMPLETED" {
                        // Mark as completed since it's already done in Square
                        newOrder.status = .completed
                        if SquareConfig.isDebugMode {
                            print("   ℹ️ New order \(newOrder.orderNumber): Square=COMPLETED, marking as completed")
                        }
                    }
                    
                    mergedOrders.append(newOrder)
                }
            }
            
            if SquareConfig.isDebugMode {
                print("📊 Merged orders: \(mergedOrders.count)")
                print("📋 Order states being fetched: \(SquareConfig.orderStates)")
                print("🏷️  Category filter: \(SquareConfig.selectedCategories.isEmpty ? "None (showing all)" : SquareConfig.selectedCategories.joined(separator: ", "))")
                print("⏰ Age filter: \(SquareConfig.maxOrderAgeHours == 0 ? "Disabled (showing all)" : "Last \(SquareConfig.maxOrderAgeHours) hours")")
                
                // Count by status
                let newCount = mergedOrders.filter { $0.status == .new }.count
                let inProgressCount = mergedOrders.filter { $0.status == .inProgress }.count
                let readyCount = mergedOrders.filter { $0.status == .ready }.count
                let completedCount = mergedOrders.filter { $0.status == .completed }.count
                print("📈 Status breakdown: NEW=\(newCount), IN_PROGRESS=\(inProgressCount), READY=\(readyCount), COMPLETED=\(completedCount)")
                
                // Count by Square state
                let openSquareCount = mergedOrders.filter { $0.squareState == "OPEN" }.count
                let completedSquareCount = mergedOrders.filter { $0.squareState == "COMPLETED" }.count
                let canceledSquareCount = mergedOrders.filter { $0.squareState == "CANCELED" }.count
                print("📈 Square state breakdown: OPEN=\(openSquareCount), COMPLETED=\(completedSquareCount), CANCELED=\(canceledSquareCount)")
                
                // Show some sample orders
                print("📋 Sample orders:")
                for order in mergedOrders.prefix(3) {
                    let incompleteCount = order.items.filter { !$0.isCompleted }.count
                    let completeCount = order.items.filter { $0.isCompleted }.count
                    print("   \(order.orderNumber): squareState=\(order.squareState), status=\(order.status.rawValue), items=\(order.items.count) (complete:\(completeCount), incomplete:\(incompleteCount))")
                }
            }
            
            // Update UI properties (already on MainActor)
            self.orders = mergedOrders
            self.isConnected = true
            self.lastSyncTime = Date()
            self.errorMessage = nil
            
            saveCachedOrders()
            if SquareConfig.isDebugMode {
                print("💾 Orders saved to cache")
            }
            
        } catch {
            if SquareConfig.isDebugMode {
                print("❌ Sync error: \(error)")
            }
            // Update error state (already on MainActor)
            self.isConnected = false
            self.errorMessage = (error as? SquareAPIError)?.errorDescription ?? error.localizedDescription
        }
    }
    
    func moveOrder(_ order: KitchenOrder) {
        if SquareConfig.isReadOnlyMode {
            print("🔒 Read-only mode: Cannot modify orders")
            return
        }
        
        guard let index = orders.firstIndex(where: { $0.id == order.id }) else { return }
        
        let newStatus: OrderStatus
        switch orders[index].status {
        case .new:
            newStatus = .inProgress
        case .inProgress:
            newStatus = .ready
        case .ready:
            newStatus = .completed
        case .completed:
            // Archive/remove completed orders
            completeOrder(order)
            return
        }
        
        orders[index].status = newStatus
        saveCachedOrders()
        
        if let squareOrderId = order.squareOrderId {
            Task {
                do {
                    try await SquareAPIService.shared.updateOrderStatus(
                        squareOrderId: squareOrderId,
                        version: order.squareVersion,
                        status: newStatus
                    )
                } catch {
                    print("Failed to update Square: \(error)")
                }
            }
        }
    }
    
    func completeOrder(_ order: KitchenOrder) {
        if SquareConfig.isReadOnlyMode {
            print("🔒 Read-only mode: Cannot complete orders")
            return
        }
        
        orders.removeAll { $0.id == order.id }
        saveCachedOrders()
    }
    
    func toggleItemCompletion(_ order: KitchenOrder, itemId: UUID) {
        guard let orderIndex = orders.firstIndex(where: { $0.id == order.id }),
              let itemIndex = orders[orderIndex].items.firstIndex(where: { $0.id == itemId }) else {
            return
        }
        
        let itemName = orders[orderIndex].items[itemIndex].name
        let wasCompleted = orders[orderIndex].items[itemIndex].isCompleted
        orders[orderIndex].items[itemIndex].isCompleted.toggle()
        let nowCompleted = orders[orderIndex].items[itemIndex].isCompleted
        
        if SquareConfig.isDebugMode {
            print("🔄 Toggled '\(itemName)' in order \(orders[orderIndex].orderNumber): \(wasCompleted ? "complete" : "incomplete") → \(nowCompleted ? "complete" : "incomplete")")
        }
        
        // Check if all items are now complete
        let allItemsComplete = orders[orderIndex].items.allSatisfy { $0.isCompleted }
        
        if allItemsComplete {
            // All items complete - mark order as completed so it moves to Completed tab
            orders[orderIndex].status = .completed
            if SquareConfig.isDebugMode {
                print("✅ Order \(orders[orderIndex].orderNumber): All items completed, moving to Completed tab")
            }
        } else if orders[orderIndex].status == .completed {
            // Some items incomplete again - move back to open
            orders[orderIndex].status = .inProgress
            if SquareConfig.isDebugMode {
                print("↩️ Order \(orders[orderIndex].orderNumber): Item unmarked, moving back to Open tab")
            }
        }
        
        saveCachedOrders()
    }
    
    // Filter orders based on selected categories
    func shouldShowOrder(_ order: KitchenOrder) -> Bool {
        let selectedCategories = SquareConfig.selectedCategories
        
        if SquareConfig.isDebugMode {
            print("🎯 Filtering order \(order.orderNumber)")
            print("   Selected categories: \(selectedCategories.isEmpty ? "NONE (show all)" : selectedCategories.joined(separator: ", "))")
            print("   Order has \(order.items.count) items")
        }
        
        // If no categories selected, show all orders
        if selectedCategories.isEmpty {
            if SquareConfig.isDebugMode {
                print("🔍 No category filter - showing order \(order.orderNumber)")
            }
            return true
        }
        
        // Show order if it has at least one item matching selected categories
        // OR if ALL items have no category (likely drinks/misc items)
        let itemsWithCategories = order.items.filter { $0.category != nil && !$0.category!.isEmpty }
        
        // If order has NO categorized items at all, show it (drinks, etc.)
        if itemsWithCategories.isEmpty {
            if SquareConfig.isDebugMode {
                print("✅ Order \(order.orderNumber): No categorized items - showing (likely drinks/misc)")
            }
            return true
        }
        
        let hasMatchingItem = order.items.contains { item in
            guard let category = item.category, !category.isEmpty else {
                // Item has no category - don't include when filtering by categories
                if SquareConfig.isDebugMode {
                    print("   Order \(order.orderNumber): '\(item.name)' has no category - excluding from match")
                }
                return false
            }
            
            let matches = selectedCategories.contains(category)
            if SquareConfig.isDebugMode {
                if matches {
                    print("✅ Order \(order.orderNumber): '\(item.name)' matches category '\(category)'")
                } else {
                    print("   Order \(order.orderNumber): '\(item.name)' category '\(category)' not in filter")
                }
            }
            return matches
        }
        
        if SquareConfig.isDebugMode && !hasMatchingItem {
            print("❌ Order \(order.orderNumber) has no matching items")
        }
        
        return hasMatchingItem
    }
    
    // Filter items within an order based on selected categories
    func filteredItems(for order: KitchenOrder, showOnlyCompleted: Bool = false) -> [OrderItem] {
        let selectedCategories = SquareConfig.selectedCategories
        
        var items = order.items
        
        // Filter by completion state based on tab
        if showOnlyCompleted {
            // Completed tab: show only completed items (hide incomplete drinks, etc.)
            items = items.filter { $0.isCompleted }
        }
        // Open tab: show all items (completed will be greyed out in UI)
        
        // If no categories selected, return filtered items
        if selectedCategories.isEmpty {
            return items
        }
        
        // Show only items matching selected categories
        return items.filter { item in
            guard let category = item.category, !category.isEmpty else {
                // For items without categories (drinks, etc.)
                // Include them if no category filter, exclude if filtering
                return false
            }
            return selectedCategories.contains(category)
        }
    }
    
    func getElapsedTime(since date: Date) -> String {
        let elapsed = Int(currentTime.timeIntervalSince(date))
        let minutes = elapsed / 60
        let seconds = elapsed % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    func getTimeColor(since date: Date) -> Color {
        let minutes = Int(currentTime.timeIntervalSince(date)) / 60
        if minutes > 15 { return .red }
        if minutes > 10 { return .orange }
        return .primary
    }
}

// MARK: - Order Card View
struct CompactOrderCard: View {
    let order: KitchenOrder
    @ObservedObject var viewModel: KitchenDisplayViewModel
    let isCompleted: Bool
    @State private var isExpanded = false
    
    var statusColor: Color {
        if isCompleted { return .gray }
        switch order.status {
        case .new: return .red
        case .inProgress: return .orange
        case .ready: return .green
        case .completed: return .gray
        }
    }
    
    var elapsedMinutes: Int {
        Int(Date().timeIntervalSince(order.createdAt)) / 60
    }
    
    // Group items by course (based on modifiers or item name)
    var itemsByCourse: [(course: String, items: [OrderItem])] {
        // For orders that are COMPLETED in Square, show all items but treat them as complete
        // This handles orders that were paid but never tracked in KDS
        let shouldFilterCompleted = isCompleted && order.squareState != "COMPLETED"
        let items = viewModel.filteredItems(for: order, showOnlyCompleted: shouldFilterCompleted)
        var courses: [String: [OrderItem]] = [:]
        
        for item in items {
            // Try to detect course from modifiers or name
            let courseKey: String
            if item.modifiers.contains(where: { $0.lowercased().contains("course") }) {
                // Extract course number from modifier
                if let courseModifier = item.modifiers.first(where: { $0.lowercased().contains("course") }) {
                    courseKey = courseModifier
                } else {
                    courseKey = "Main"
                }
            } else {
                courseKey = "Straight fire"
            }
            
            courses[courseKey, default: []].append(item)
        }
        
        // Sort courses: "Straight fire" first, then numbered courses
        return courses.sorted { first, second in
            if first.key == "Straight fire" { return true }
            if second.key == "Straight fire" { return false }
            return first.key < second.key
        }.map { (course: $0.key, items: $0.value) }
    }
    
    var hasMultipleItems: Bool {
        let shouldFilterCompleted = isCompleted && order.squareState != "COMPLETED"
        return viewModel.filteredItems(for: order, showOnlyCompleted: shouldFilterCompleted).count > 4
    }
    
    // Check if item should appear completed (greyed out)
    // For Square COMPLETED orders in Completed tab, treat all items as complete
    func isItemComplete(_ item: OrderItem) -> Bool {
        if isCompleted && order.squareState == "COMPLETED" {
            return true  // Grey out all items in Completed tab for Square COMPLETED orders
        }
        return item.isCompleted  // Otherwise use actual completion state
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    // Table/Customer name
                    Text(order.customerName)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    // Time and order number
                    HStack(spacing: 6) {
                        Text(formatElapsedTime())
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.8))
                        
                        if let squareId = order.squareOrderId {
                            Text("•")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.5))
                            Text(squareId.suffix(6))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.white.opacity(0.7))
                        }
                    }
                }
                
                Spacer()
                
                // Server name (if available)
                if let server = order.serverName {
                    Text(server)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(4)
                }
            }
            .padding(10)
            .background(statusColor)
            
            // Items with scrolling or expansion
            if hasMultipleItems && !isExpanded {
                // Show first 4 items
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(itemsByCourse.prefix(1), id: \.course) { courseGroup in
                        CourseGroupView(
                            course: courseGroup.course,
                            items: Array(courseGroup.items.prefix(4)),
                            viewModel: viewModel,
                            order: order,
                            isCompleted: isCompleted
                        )
                    }
                }
                .background(Color.platformControlBackground)
                
                // View more button
                Button(action: { isExpanded = true }) {
                    HStack {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11))
                        Text("View more")
                            .font(.system(size: 13, weight: .medium))
                        
                        Spacer()
                        
                        let shouldFilterCompleted = isCompleted && order.squareState != "COMPLETED"
                        let remainingCount = viewModel.filteredItems(for: order, showOnlyCompleted: shouldFilterCompleted).count - 4
                        if remainingCount > 0 {
                            Image(systemName: "circle.fill")
                                .font(.system(size: 8))
                            Text("\(remainingCount)")
                                .font(.system(size: 12, weight: .semibold))
                        }
                    }
                    .foregroundColor(.blue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.05))
                }
                .buttonStyle(.plain)
            } else {
                // Show all items with scrolling
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(itemsByCourse, id: \.course) { courseGroup in
                            CourseGroupView(
                                course: courseGroup.course,
                                items: courseGroup.items,
                                viewModel: viewModel,
                                order: order,
                                isCompleted: isCompleted
                            )
                        }
                        
                        if itemsByCourse.isEmpty || itemsByCourse.flatMap({ $0.items }).isEmpty {
                            Text("No items to display")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                                .italic()
                                .padding(12)
                        }
                    }
                }
                .frame(maxHeight: isExpanded ? 300 : nil)
                .background(Color.platformControlBackground)
                
                if isExpanded {
                    Button(action: { isExpanded = false }) {
                        HStack {
                            Image(systemName: "chevron.up")
                                .font(.system(size: 11))
                            Text("View less")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.05))
                    }
                    .buttonStyle(.plain)
                }
            }
            
            // Footer actions (only for open orders)
            if !isCompleted {
                HStack(spacing: 10) {
                    if order.status != .ready {
                        Button(action: {
                            viewModel.moveOrder(order)
                        }) {
                            Text(order.status == .new ? "Start" : "Ready")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(order.status == .new ? Color.orange : Color.green)
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Button(action: {
                        // Recall/View ticket - could show full order details
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 12))
                            Text("Recall Ticket")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.08))
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(10)
                .background(Color.platformControlBackground)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
    }
    
    func formatElapsedTime() -> String {
        let minutes = elapsedMinutes
        let hours = minutes / 60
        let mins = minutes % 60
        
        if hours > 0 {
            return String(format: "%dh %02dm ago", hours, mins)
        } else {
            return String(format: "%dm ago", minutes)
        }
    }
}

struct CourseGroupView: View {
    let course: String
    let items: [OrderItem]
    @ObservedObject var viewModel: KitchenDisplayViewModel
    let order: KitchenOrder
    let isCompleted: Bool  // Whether this is in Completed tab
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Course header (if not "Straight fire")
            if course != "Straight fire" {
                Text(course)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.05))
            }
            
            // Items in this course
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 || course != "Straight fire" {
                    Divider()
                        .background(Color.secondary.opacity(0.15))
                }
                
                CompactItemRow(item: item, viewModel: viewModel, order: order, isCompleted: isCompleted)
            }
        }
    }
}

struct CompactItemRow: View {
    let item: OrderItem
    @ObservedObject var viewModel: KitchenDisplayViewModel
    let order: KitchenOrder
    let isCompleted: Bool  // Whether this is in Completed tab
    
    // Check if item should appear completed (greyed out)
    var shouldShowAsComplete: Bool {
        if isCompleted && order.squareState == "COMPLETED" {
            return true  // Grey out all items in Completed tab for Square COMPLETED orders
        }
        return item.isCompleted  // Otherwise use actual completion state
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Quantity
            Text("\(item.quantity)")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(shouldShowAsComplete ? .secondary : .primary)
                .frame(width: 24, alignment: .leading)
            
            // Item name and modifiers
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.system(size: 15))
                    .foregroundColor(shouldShowAsComplete ? .secondary : .primary)
                    .strikethrough(shouldShowAsComplete, color: .secondary)
                    .lineLimit(2)
                
                if !item.modifiers.isEmpty {
                    ForEach(item.modifiers, id: \.self) { modifier in
                        Text(modifier)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .strikethrough(shouldShowAsComplete, color: .secondary.opacity(0.6))
                            .italic()
                    }
                }
            }
            
            Spacer()
            
            // Category badge and checkbox
            HStack(spacing: 8) {
                if let category = item.category {
                    Text(category)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(shouldShowAsComplete ? Color.secondary.opacity(0.1) : Color.blue.opacity(0.15))
                        .foregroundColor(shouldShowAsComplete ? .secondary : .blue)
                        .cornerRadius(4)
                }
                
                Button(action: {
                    viewModel.toggleItemCompletion(order, itemId: item.id)
                }) {
                    Image(systemName: shouldShowAsComplete ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22))
                        .foregroundColor(shouldShowAsComplete ? .green : .secondary.opacity(0.4))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .opacity(shouldShowAsComplete ? 0.6 : 1.0)
    }
}

// MARK: - Legacy Order Card View (kept for backwards compatibility)
struct OrderCardView: View {
    let order: KitchenOrder
    @ObservedObject var viewModel: KitchenDisplayViewModel
    
    var body: some View {
        let itemsToShow = viewModel.filteredItems(for: order)
        
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(order.customerName)
                        .font(.system(size: 32, weight: .bold))
                    
                    Text(order.createdAt, style: .time)
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                    
                    Text("#\(order.orderNumber)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary.opacity(0.6))
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text(viewModel.getElapsedTime(since: order.createdAt))
                        .font(.system(size: 48, weight: .bold, design: .monospaced))
                        .foregroundColor(viewModel.getTimeColor(since: order.createdAt))
                    
                    Text("waiting")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
            }
            
            Divider()
            
            VStack(spacing: 8) {
                ForEach(itemsToShow) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(item.quantity)x")
                                .font(.system(size: 18, weight: .semibold))
                            Text(item.name)
                                .font(.system(size: 18, weight: .semibold))
                            Spacer()
                            
                            // Show category badge
                            if let category = item.category {
                                Text(category)
                                    .font(.system(size: 10, weight: .medium))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.blue.opacity(0.2))
                                    .foregroundColor(.blue)
                                    .cornerRadius(4)
                            }
                            
                            // Completion checkbox
                            Button(action: {
                                viewModel.toggleItemCompletion(order, itemId: item.id)
                            }) {
                                Image(systemName: item.isCompleted ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 20))
                                    .foregroundColor(item.isCompleted ? .green : .secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        
                        if !item.modifiers.isEmpty {
                            ForEach(item.modifiers, id: \.self) { modifier in
                                Text("• \(modifier)")
                                    .font(.system(size: 14))
                                    .foregroundColor(.secondary)
                                    .italic()
                                    .padding(.leading, 8)
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(item.isCompleted ? Color.green.opacity(0.1) : Color.platformControlBackground)
                    .cornerRadius(8)
                    .opacity(item.isCompleted ? 0.6 : 1.0)
                }
            }
            
            if SquareConfig.isReadOnlyMode {
                Text("READ-ONLY MODE")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.gray)
                    .cornerRadius(10)
            } else {
                Button(action: {
                    viewModel.moveOrder(order)
                }) {
                    Text(order.status.buttonText)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(order.status.color)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(order.status.backgroundColor)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(order.status.color, lineWidth: 2)
        )
        .shadow(radius: 4)
    }
}

// MARK: - Status Column View
struct StatusColumnView: View {
    let status: OrderStatus
    let orders: [KitchenOrder]
    @ObservedObject var viewModel: KitchenDisplayViewModel
    
    var body: some View {
        let filteredOrders = orders.filter { viewModel.shouldShowOrder($0) }
        
        VStack(spacing: 0) {
            HStack {
                Text(status.displayName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                
                Spacer()
                
                Text("\(filteredOrders.count)")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
            }
            .padding()
            .background(Color.black.opacity(0.8))
            
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(filteredOrders) { order in
                        OrderCardView(order: order, viewModel: viewModel)
                    }
                    
                    if filteredOrders.isEmpty {
                        Text("No orders")
                            .font(.system(size: 18))
                            .foregroundColor(.secondary)
                            .padding(.top, 40)
                    }
                }
                .padding()
            }
            .background(Color.platformWindowBackground.opacity(0.5))
        }
    }
}

// MARK: - Settings View
struct SettingsView: View {
    @Binding var sandboxToken: String
    @Binding var sandboxLocationId: String
    @Binding var productionToken: String
    @Binding var productionLocationId: String
    @Binding var isSandboxMode: Bool
    @Binding var isReadOnlyMode: Bool
    @Binding var isDebugMode: Bool
    @Binding var selectedCategories: [String]
    @Binding var orderStates: [String]
    @Binding var maxOrderAgeHours: Int
    @Environment(\.dismiss) var dismiss
    
    @State private var isLoadingCategories = false
    @State private var categoryLoadError: String?
    @State private var availableCategories: [String] = []
    
    // Available order states
    let availableOrderStates = [
        "OPEN",
        "COMPLETED",
        "CANCELED"
    ]
    
    // Age filter options
    let ageFilterOptions = [
        (0, "Show All (No Filter)"),
        (4, "Last 4 Hours"),
        (8, "Last 8 Hours"),
        (12, "Last 12 Hours"),
        (24, "Last 24 Hours"),
        (48, "Last 2 Days"),
        (72, "Last 3 Days")
    ]
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Warning if OPEN state not selected
                    if !orderStates.contains("OPEN") {
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                    .font(.system(size: 20))
                                Text("Warning: OPEN orders are not being fetched!")
                                    .font(.headline)
                                    .foregroundColor(.orange)
                            }
                            Text("Your KDS will not show any open orders. Add 'OPEN' to the Order State Filter below.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                            
                            Button("Show Open Orders") {
                                if !orderStates.contains("OPEN") {
                                    orderStates.append("OPEN")
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding()
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.orange, lineWidth: 2)
                        )
                    }
                    // Mode Toggles
                    VStack(spacing: 12) {
                        Toggle(isOn: $isSandboxMode) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Sandbox Mode")
                                    .font(.headline)
                                Text(isSandboxMode ? "Using Square Sandbox (Testing)" : "Using Square Production (Live)")
                                    .font(.caption)
                                    .foregroundColor(isSandboxMode ? .orange : .green)
                            }
                        }
                        .toggleStyle(.switch)
                        .padding()
                        .background(Color.platformControlBackground)
                        .cornerRadius(8)
                        
                        Toggle(isOn: $isReadOnlyMode) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Read-Only Mode")
                                    .font(.headline)
                                Text(isReadOnlyMode ? "🔒 View orders only - cannot modify" : "✏️ Can modify orders")
                                    .font(.caption)
                                    .foregroundColor(isReadOnlyMode ? .orange : .blue)
                            }
                        }
                        .toggleStyle(.switch)
                        .padding()
                        .background(Color.platformControlBackground)
                        .cornerRadius(8)
                        
                        Toggle(isOn: $isDebugMode) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Debug Logging")
                                    .font(.headline)
                                Text(isDebugMode ? "Console output enabled" : "Console output disabled")
                                    .font(.caption)
                                    .foregroundColor(isDebugMode ? .blue : .gray)
                            }
                        }
                        .toggleStyle(.switch)
                        .padding()
                        .background(Color.platformControlBackground)
                        .cornerRadius(8)
                    }
                    
                    Divider()
                    
                    // Age Filter Section
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Order Age Filter")
                                .font(.headline)
                            Text("Only show orders created within this time window")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Picker("Max Age", selection: $maxOrderAgeHours) {
                            ForEach(ageFilterOptions, id: \.0) { hours, label in
                                Text(label).tag(hours)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        
                        if maxOrderAgeHours == 0 {
                            Text("⚠️ Showing ALL orders regardless of age")
                                .font(.caption)
                                .foregroundColor(.orange)
                                .padding(.top, 4)
                        } else {
                            Text("💡 Only showing orders from last \(maxOrderAgeHours) hours")
                                .font(.caption)
                                .foregroundColor(.blue)
                                .padding(.top, 4)
                        }
                    }
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                    
                    Divider()
                    
                    // Order State Filter Section
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Order State Filter")
                                .font(.headline)
                            Text("Select which order states to display on this KDS")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        HStack {
                            Button(orderStates.count == availableOrderStates.count ? "Clear All" : "Select All") {
                                if orderStates.count == availableOrderStates.count {
                                    orderStates = ["OPEN"]  // Always keep at least OPEN
                                } else {
                                    orderStates = availableOrderStates
                                }
                            }
                            .buttonStyle(.bordered)
                            
                            Spacer()
                            
                            Text("Selected: \(orderStates.count) of \(availableOrderStates.count)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        VStack(spacing: 8) {
                            ForEach(availableOrderStates, id: \.self) { state in
                                Button(action: {
                                    if orderStates.contains(state) {
                                        // Don't allow removing the last state
                                        if orderStates.count > 1 {
                                            orderStates.removeAll { $0 == state }
                                        }
                                    } else {
                                        orderStates.append(state)
                                    }
                                }) {
                                    HStack {
                                        Image(systemName: orderStates.contains(state) ? 
                                              "checkmark.square.fill" : "square")
                                            .foregroundColor(orderStates.contains(state) ? 
                                                           .green : .secondary)
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(state)
                                                .font(.system(size: 14, weight: .semibold))
                                            Text(stateDescription(state))
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                    }
                                    .padding(10)
                                    .background(orderStates.contains(state) ? 
                                              Color.green.opacity(0.1) : 
                                              Color.platformControlBackground)
                                    .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        
                        Text("💡 OPEN = Active orders | COMPLETED = Fulfilled orders | CANCELED = Canceled orders")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                    
                    Divider()
                    
                    // Category Filter Section
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Station Category Filter")
                                    .font(.headline)
                                Text("Configure which item categories this station displays")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button(action: {
                                Task {
                                    await refreshCategories()
                                }
                            }) {
                                if isLoadingCategories {
                                    ProgressView()
                                        .scaleEffect(0.7)
                                        .frame(width: 16, height: 16)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                }
                                Text("Load from Square")
                            }
                            .disabled(isLoadingCategories || SquareConfig.accessToken.isEmpty)
                            .buttonStyle(.bordered)
                        }
                        
                        if let error = categoryLoadError {
                            Text("⚠️ \(error)")
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                        
                        if availableCategories.isEmpty {
                            VStack(spacing: 12) {
                                Text("No categories loaded")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                
                                if SquareConfig.accessToken.isEmpty {
                                    Text("💡 Enter your Square credentials above, then click 'Load from Square'")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                        .multilineTextAlignment(.center)
                                } else {
                                    Text("💡 Click 'Load from Square' to fetch your catalog categories")
                                        .font(.caption)
                                        .foregroundColor(.blue)
                                        .multilineTextAlignment(.center)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                        } else {
                            HStack {
                                Button(selectedCategories.isEmpty ? "Select All" : "Clear All") {
                                    if selectedCategories.isEmpty {
                                        selectedCategories = availableCategories
                                    } else {
                                        selectedCategories = []
                                    }
                                }
                                .buttonStyle(.bordered)
                                
                                Spacer()
                                
                                Text(selectedCategories.isEmpty ? 
                                     "Showing ALL orders (no filter)" : 
                                     "Showing \(selectedCategories.count) of \(availableCategories.count) categories")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            LazyVGrid(columns: [
                                GridItem(.flexible()),
                                GridItem(.flexible()),
                                GridItem(.flexible())
                            ], spacing: 8) {
                                ForEach(availableCategories, id: \.self) { category in
                                    Button(action: {
                                        if selectedCategories.contains(category) {
                                            selectedCategories.removeAll { $0 == category }
                                        } else {
                                            selectedCategories.append(category)
                                        }
                                    }) {
                                        HStack {
                                            Image(systemName: selectedCategories.contains(category) ? 
                                                  "checkmark.circle.fill" : "circle")
                                                .foregroundColor(selectedCategories.contains(category) ? 
                                                               .blue : .secondary)
                                            Text(category)
                                                .font(.system(size: 14))
                                            Spacer()
                                        }
                                        .padding(8)
                                        .background(selectedCategories.contains(category) ? 
                                                  Color.blue.opacity(0.1) : 
                                                  Color.platformControlBackground)
                                        .cornerRadius(6)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            
                            Text("💡 Leave empty to show ALL orders, or select specific categories for this station")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                        }
                    }
                    .padding()
                    .background(Color.purple.opacity(0.1))
                    .cornerRadius(8)
                    
                    Divider()
                    
                    // Sandbox Credentials
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Sandbox Credentials")
                            .font(.headline)
                            .foregroundColor(.orange)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Sandbox Access Token")
                                .font(.subheadline)
                            SecureField("EAAA...", text: $sandboxToken)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Sandbox Location ID")
                                .font(.subheadline)
                            TextField("V...", text: $sandboxLocationId)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                    
                    // Production Credentials
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Production Credentials")
                            .font(.headline)
                            .foregroundColor(.green)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Production Access Token")
                                .font(.subheadline)
                            SecureField("sq0atp-...", text: $productionToken)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Production Location ID")
                                .font(.subheadline)
                            TextField("L...", text: $productionLocationId)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                        }
                    }
                    .padding()
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(8)
                }
                .padding()
            }
            .navigationTitle("Square API Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        SquareConfig.isSandboxMode = isSandboxMode
                        SquareConfig.isReadOnlyMode = isReadOnlyMode
                        SquareConfig.isDebugMode = isDebugMode
                        SquareConfig.sandboxAccessToken = sandboxToken
                        SquareConfig.sandboxLocationId = sandboxLocationId
                        SquareConfig.productionAccessToken = productionToken
                        SquareConfig.productionLocationId = productionLocationId
                        SquareConfig.selectedCategories = selectedCategories
                        SquareConfig.orderStates = orderStates
                        SquareConfig.maxOrderAgeHours = maxOrderAgeHours
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .onAppear {
            // Load categories from cache or fetch from Square
            if !KitchenCategories.cachedCategories.isEmpty {
                availableCategories = KitchenCategories.cachedCategories.map { $0.name }
            } else if !SquareConfig.accessToken.isEmpty {
                // No cached categories, fetch from Square
                Task {
                    await refreshCategories()
                }
            }
        }
    }
    
    private func stateDescription(_ state: String) -> String {
        switch state {
        case "OPEN":
            return "Active orders waiting to be fulfilled"
        case "COMPLETED":
            return "Orders that have been fulfilled"
        case "CANCELED":
            return "Orders that were canceled"
        default:
            return state
        }
    }
    
    @MainActor
    private func refreshCategories() async {
        isLoadingCategories = true
        categoryLoadError = nil
        
        do {
            let categories = try await SquareAPIService.shared.fetchCatalogCategories()
            if !categories.isEmpty {
                KitchenCategories.cachedCategories = categories
                availableCategories = categories.map { $0.name }
                
                if SquareConfig.isDebugMode {
                    print("✅ Loaded \(categories.count) categories from Square:")
                    for cat in categories {
                        print("   - \(cat.name)")
                    }
                }
            } else {
                categoryLoadError = "No categories found in Square Catalog"
            }
        } catch {
            categoryLoadError = "Failed to load categories: \(error.localizedDescription)"
            
            if SquareConfig.isDebugMode {
                print("❌ Category load error: \(error)")
            }
        }
        
        isLoadingCategories = false
    }
}

// MARK: - Connection Status Bar
struct ConnectionStatusBar: View {
    @ObservedObject var viewModel: KitchenDisplayViewModel
    @State private var showSettings = false
    @State private var sandboxToken = SquareConfig.sandboxAccessToken
    @State private var sandboxLocationId = SquareConfig.sandboxLocationId
    @State private var productionToken = SquareConfig.productionAccessToken
    @State private var productionLocationId = SquareConfig.productionLocationId
    @State private var isSandboxMode = SquareConfig.isSandboxMode
    @State private var isReadOnlyMode = SquareConfig.isReadOnlyMode
    @State private var isDebugMode = SquareConfig.isDebugMode
    @State private var selectedCategories = SquareConfig.selectedCategories
    @State private var orderStates = SquareConfig.orderStates
    @State private var maxOrderAgeHours = SquareConfig.maxOrderAgeHours
    
    var body: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(viewModel.isConnected ? Color.green : Color.red)
                    .frame(width: 10, height: 10)
                
                Text(viewModel.isConnected ? "Connected" : "Disconnected")
                    .font(.system(size: 14))
                
                Text(SquareConfig.isSandboxMode ? "[SANDBOX]" : "[PRODUCTION]")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(SquareConfig.isSandboxMode ? .orange : .green)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.platformControlBackground)
                    .cornerRadius(4)
                
                if SquareConfig.isReadOnlyMode {
                    Text("[READ-ONLY]")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.platformControlBackground)
                        .cornerRadius(4)
                }
                
                if SquareConfig.isDebugMode {
                    Text("[DEBUG]")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.blue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.platformControlBackground)
                        .cornerRadius(4)
                }
                
                // NEW: Show active category filter
                if !SquareConfig.selectedCategories.isEmpty {
                    Text("[\(SquareConfig.selectedCategories.count) categories]")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.purple)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.platformControlBackground)
                        .cornerRadius(4)
                }
                
                if let lastSync = viewModel.lastSyncTime {
                    Text("• Synced \(timeAgo(lastSync))")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                if let error = viewModel.errorMessage {
                    Text("• \(error)")
                        .font(.system(size: 12))
                        .foregroundColor(.red)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            Button(action: {
                Task { await viewModel.syncWithSquare() }
            }) {
                Image(systemName: "arrow.clockwise")
                Text("Sync")
            }
            .buttonStyle(.bordered)
            
            Button(action: {
                sandboxToken = SquareConfig.sandboxAccessToken
                sandboxLocationId = SquareConfig.sandboxLocationId
                productionToken = SquareConfig.productionAccessToken
                productionLocationId = SquareConfig.productionLocationId
                isSandboxMode = SquareConfig.isSandboxMode
                isReadOnlyMode = SquareConfig.isReadOnlyMode
                isDebugMode = SquareConfig.isDebugMode
                selectedCategories = SquareConfig.selectedCategories
                orderStates = SquareConfig.orderStates
                maxOrderAgeHours = SquareConfig.maxOrderAgeHours
                showSettings = true
            }) {
                Image(systemName: "gear")
                Text("Settings")
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.platformWindowBackground.opacity(0.8))
        .sheet(isPresented: $showSettings) {
            SettingsView(
                sandboxToken: $sandboxToken,
                sandboxLocationId: $sandboxLocationId,
                productionToken: $productionToken,
                productionLocationId: $productionLocationId,
                isSandboxMode: $isSandboxMode,
                isReadOnlyMode: $isReadOnlyMode,
                isDebugMode: $isDebugMode,
                selectedCategories: $selectedCategories,
                orderStates: $orderStates,
                maxOrderAgeHours: $maxOrderAgeHours
            )
        }
    }
    
    func timeAgo(_ date: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "\(seconds)s ago" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        return "\(hours)h ago"
    }
}

// MARK: - Main View
struct KitchenDisplayView: View {
    @StateObject private var viewModel = KitchenDisplayViewModel()
    @State private var selectedTab: OrderTab = .open
    @State private var showSettings = false
    
    // Settings state
    @State private var sandboxToken = SquareConfig.sandboxAccessToken
    @State private var sandboxLocationId = SquareConfig.sandboxLocationId
    @State private var productionToken = SquareConfig.productionAccessToken
    @State private var productionLocationId = SquareConfig.productionLocationId
    @State private var isSandboxMode = SquareConfig.isSandboxMode
    @State private var isReadOnlyMode = SquareConfig.isReadOnlyMode
    @State private var isDebugMode = SquareConfig.isDebugMode
    @State private var selectedCategories = SquareConfig.selectedCategories
    @State private var orderStates = SquareConfig.orderStates
    @State private var maxOrderAgeHours = SquareConfig.maxOrderAgeHours
    
    enum OrderTab: String, CaseIterable {
        case open = "Open"
        case completed = "Completed"
    }
    
    var openCount: Int {
        viewModel.orders.filter { order in
            guard viewModel.shouldShowOrder(order) else { return false }
            return order.status != .completed
        }.count
    }
    
    var completedCount: Int {
        viewModel.orders.filter { order in
            guard viewModel.shouldShowOrder(order) else { return false }
            return order.status == .completed
        }.count
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Top Header Bar
            HStack(spacing: 16) {
                Button {
                    sandboxToken = SquareConfig.sandboxAccessToken
                    sandboxLocationId = SquareConfig.sandboxLocationId
                    productionToken = SquareConfig.productionAccessToken
                    productionLocationId = SquareConfig.productionLocationId
                    isSandboxMode = SquareConfig.isSandboxMode
                    isReadOnlyMode = SquareConfig.isReadOnlyMode
                    isDebugMode = SquareConfig.isDebugMode
                    selectedCategories = SquareConfig.selectedCategories
                    orderStates = SquareConfig.orderStates
                    maxOrderAgeHours = SquareConfig.maxOrderAgeHours
                    showSettings = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "gearshape.fill")
                        Text("Settings")
                    }
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .cornerRadius(10)
                }
                
                Spacer()
                
                VStack(spacing: 2) {
                    Text(viewModel.currentTime, style: .time)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.white)
                    
                    HStack(spacing: 4) {
                        Circle()
                            .fill(viewModel.isConnected ? Color.green : Color.red)
                            .frame(width: 8, height: 8)
                        Text(viewModel.isConnected ? "Connected" : "Disconnected")
                            .font(.system(size: 12))
                            .foregroundColor(.white)
                    }
                }
                
                Button {
                    Task { await viewModel.syncWithSquare() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 22))
                        .foregroundColor(.white)
                        .frame(width: 50, height: 50)
                }
            }
            .padding(20)
            .background(Color(red: 0.2, green: 0.2, blue: 0.2))
            .overlay(Rectangle().stroke(Color.green, lineWidth: 4))
            .layoutPriority(1)
            
            // Warning Banner
            if SquareConfig.accessToken.isEmpty || SquareConfig.locationId.isEmpty {
                Button {
                    sandboxToken = SquareConfig.sandboxAccessToken
                    sandboxLocationId = SquareConfig.sandboxLocationId
                    productionToken = SquareConfig.productionAccessToken
                    productionLocationId = SquareConfig.productionLocationId
                    isSandboxMode = SquareConfig.isSandboxMode
                    isReadOnlyMode = SquareConfig.isReadOnlyMode
                    isDebugMode = SquareConfig.isDebugMode
                    selectedCategories = SquareConfig.selectedCategories
                    orderStates = SquareConfig.orderStates
                    maxOrderAgeHours = SquareConfig.maxOrderAgeHours
                    showSettings = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text("Not Configured - Click Settings")
                            .fontWeight(.semibold)
                    }
                    .font(.system(size: 15))
                    .foregroundColor(.white)
                    .padding(.vertical, 12)
                }
                .frame(maxWidth: .infinity)
                .background(Color.red)
                .overlay(Rectangle().stroke(Color.orange, lineWidth: 4))
                .layoutPriority(1)
            }
            
            // Tabs Bar
            HStack(spacing: 16) {
                Button {
                    selectedTab = .open
                } label: {
                    Text("\(openCount) Open")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(selectedTab == .open ? .black : .white)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 12)
                        .background(selectedTab == .open ? Color.white : Color.clear)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                
                Button {
                    selectedTab = .completed
                } label: {
                    Text("Completed")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(selectedTab == .completed ? .black : .white)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 12)
                        .background(selectedTab == .completed ? Color.white : Color.clear)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                
                Spacer()
            }
            .padding(20)
            .background(Color(red: 0.2, green: 0.2, blue: 0.2))
            .overlay(Rectangle().stroke(Color.blue, lineWidth: 4))
            .layoutPriority(1)
            
            // Content
            TabContentView(viewModel: viewModel, selectedTab: selectedTab)
                .layoutPriority(0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) {
            SettingsView(
                sandboxToken: $sandboxToken,
                sandboxLocationId: $sandboxLocationId,
                productionToken: $productionToken,
                productionLocationId: $productionLocationId,
                isSandboxMode: $isSandboxMode,
                isReadOnlyMode: $isReadOnlyMode,
                isDebugMode: $isDebugMode,
                selectedCategories: $selectedCategories,
                orderStates: $orderStates,
                maxOrderAgeHours: $maxOrderAgeHours
            )
        }
    }
}

struct TabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(isSelected ? .black : .white.opacity(0.8))
                .padding(.horizontal, 32)
                .padding(.vertical, 10)
                .background(isSelected ? Color.white : Color.clear)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

struct LoadingOverlay: View {
    let state: KitchenDisplayViewModel.LoadingState
    let progress: Double
    let message: String
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                // Icon based on state
                if state == .error {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 64))
                        .foregroundColor(.red)
                } else {
                    ProgressView()
                        .scaleEffect(2.0)
                        .progressViewStyle(CircularProgressViewStyle(tint: .blue))
                }
                
                VStack(spacing: 12) {
                    Text(stateTitle)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                    
                    Text(message)
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    // Progress bar if we have progress
                    if progress > 0 && state != .error {
                        VStack(spacing: 8) {
                            ProgressView(value: progress)
                                .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                                .frame(width: 300)
                            
                            Text("\(Int(progress * 100))%")
                                .font(.system(size: 14, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding(48)
            .background(Color.platformControlBackground.opacity(0.98))
            .cornerRadius(16)
            .shadow(radius: 20)
        }
    }
    
    var stateTitle: String {
        switch state {
        case .initializing: return "Initializing..."
        case .loadingCatalog: return "Loading Catalog"
        case .loadingOrders: return "Loading Orders"
        case .ready: return "Ready"
        case .error: return "Error"
        }
    }
}

struct TabContentView: View {
    @ObservedObject var viewModel: KitchenDisplayViewModel
    let selectedTab: KitchenDisplayView.OrderTab
    
    var filteredOrders: [KitchenOrder] {
        let filtered = viewModel.orders.filter { order in
            guard viewModel.shouldShowOrder(order) else { return false }
            
            // Get items visible on this KDS (after category filtering)
            let visibleItems = viewModel.filteredItems(for: order, showOnlyCompleted: false)
            
            // If no items are visible after category filtering, don't show order
            if visibleItems.isEmpty {
                if SquareConfig.isDebugMode {
                    print("🚫 Order \(order.orderNumber): No items visible after category filter")
                }
                return false
            }
            
            switch selectedTab {
            case .open:
                // Show if ANY visible items are incomplete
                let hasIncompleteVisibleItems = visibleItems.contains { !$0.isCompleted }
                if SquareConfig.isDebugMode {
                    let incompleteCount = visibleItems.filter { !$0.isCompleted }.count
                    print("🔍 Open tab - Order \(order.orderNumber): \(incompleteCount)/\(visibleItems.count) visible items incomplete, showing=\(hasIncompleteVisibleItems)")
                }
                return hasIncompleteVisibleItems
                
            case .completed:
                // Show if ALL visible items are complete
                let allVisibleComplete = visibleItems.allSatisfy { $0.isCompleted }
                if SquareConfig.isDebugMode {
                    let completeCount = visibleItems.filter { $0.isCompleted }.count
                    print("🔍 Completed tab - Order \(order.orderNumber): \(completeCount)/\(visibleItems.count) visible items complete, showing=\(allVisibleComplete)")
                }
                return allVisibleComplete
            }
        }.sorted { $0.createdAt > $1.createdAt } // Newest first
        
        if SquareConfig.isDebugMode {
            print("📋 \(selectedTab == .open ? "Open" : "Completed") tab: showing \(filtered.count) orders")
        }
        
        return filtered
    }
    
    var body: some View {
        if filteredOrders.isEmpty {
            VStack(spacing: 24) {
                Spacer()
                
                Image(systemName: selectedTab == .open ? "tray" : "checkmark.circle")
                    .font(.system(size: 64))
                    .foregroundColor(.secondary.opacity(0.5))
                
                // Simple empty state message
                VStack(spacing: 8) {
                    Text(selectedTab == .open ? "No Open Orders" : "No Completed Orders")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(.white)
                    
                    Text(selectedTab == .open ? "Orders will appear here when they come in" : "Completed orders will appear here")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.7))
                }
                
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(white: 0.12))
        } else {
            ScrollView {
                LazyVGrid(columns: [
                    GridItem(.adaptive(minimum: 280, maximum: 340), spacing: 16, alignment: .top)
                ], alignment: .leading, spacing: 16) {
                    ForEach(filteredOrders) { order in
                        CompactOrderCard(order: order, viewModel: viewModel, isCompleted: selectedTab == .completed)
                            .frame(maxWidth: .infinity, alignment: .top)
                    }
                }
                .padding(16)
            }
            .background(Color(white: 0.12))
        }
    }
}

// MARK: - App Entry Point
@main
struct KitchenDisplayApp: App {
    var body: some Scene {
        WindowGroup {
            #if os(macOS)
            KitchenDisplayView()
                .frame(minWidth: 1600, minHeight: 800)
            #else
            KitchenDisplayView()
            #endif
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        #endif
    }
}

#Preview {
    KitchenDisplayView()
        .frame(width: 1800, height: 900)
}

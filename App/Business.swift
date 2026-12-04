import Foundation
import UIKit

// MARK: - Price catalog (from the J&J Workshop Event Rentals Price Sheet)

struct CatalogItem: Identifiable, Hashable {
    let id: String
    let category: String
    let name: String
    let detail: String
    let price: Double
    /// "" = flat price, otherwise "each", "per guest" or "per hour".
    let unit: String
    var compareAt: String = ""
}

enum Catalog {
    static let items: [CatalogItem] = [
        // Booths
        CatalogItem(id: "vgb-base", category: "Video Guest Book", name: "Video Guest Book", detail: "iPad video message booth in a picture frame, welcome video, private gallery with every message", price: 500, unit: ""),
        CatalogItem(id: "vgb-stickers", category: "Video Guest Book", name: "Guest-book sticker prints", detail: "Sticky-back photo prints for your guest book", price: 75, unit: ""),
        CatalogItem(id: "vgb-keepsake", category: "Video Guest Book", name: "Guest keepsake copies", detail: "Every guest takes a copy home (unlimited)", price: 100, unit: ""),
        CatalogItem(id: "vgb-keychain", category: "Video Guest Book", name: "Acrylic photo keychains", detail: "Up to 100 guests, attendant included", price: 350, unit: ""),
        CatalogItem(id: "pb-attended", category: "Photo Booth", name: "Photo Booth with prints", detail: "3–4 hours, attendant, 4x6 prints and digital sharing", price: 500, unit: ""),
        CatalogItem(id: "360-addon", category: "360 Spin Booth", name: "360 Add-on (with Telephone Booth)", detail: "2 hours", price: 350, unit: ""),
        CatalogItem(id: "360-standard", category: "360 Spin Booth", name: "360 Standard", detail: "2 hours, attendant, custom overlay, instant digital sharing", price: 550, unit: "", compareAt: "$995"),
        CatalogItem(id: "360-premium", category: "360 Spin Booth", name: "360 Premium", detail: "3 hours, custom music, props and online gallery link", price: 750, unit: "", compareAt: "$1,500"),
        CatalogItem(id: "360-hour", category: "360 Spin Booth", name: "360 extra hour", detail: "", price: 150, unit: "per hour"),
        CatalogItem(id: "mag-2", category: "Magazine Cover Booth", name: "Magazine Cover Booth", detail: "2 hours, attendant", price: 375, unit: ""),
        CatalogItem(id: "mag-3", category: "Magazine Cover Booth", name: "Magazine Cover Booth", detail: "3 hours, attendant", price: 475, unit: ""),
        CatalogItem(id: "mag-hour", category: "Magazine Cover Booth", name: "Magazine booth extra hour", detail: "", price: 100, unit: "per hour"),
        CatalogItem(id: "mag-addon", category: "Magazine Cover Booth", name: "Magazine booth add-on", detail: "Add-on to another booking, 2 hours", price: 250, unit: ""),
        CatalogItem(id: "agb-table", category: "Audio Guest Book", name: "Phone & Table", detail: "Vintage phone on a dressed cocktail table, drop-off only", price: 175, unit: "", compareAt: "$299"),
        CatalogItem(id: "agb-booth", category: "Audio Guest Book", name: "Telephone Booth", detail: "Drop-off, setup, pickup, custom greeting, SD card with every message", price: 275, unit: "", compareAt: "$299"),
        CatalogItem(id: "agb-bundle", category: "Audio Guest Book", name: "Telephone Booth + 360 Bundle", detail: "Telephone Booth with the 360 Add-on", price: 600, unit: "", compareAt: "$1,294"),
        // Food carts
        CatalogItem(id: "snack-setup", category: "Snack Cart", name: "Snack Cart setup & styling", detail: "Striped-canopy vendor cart", price: 100, unit: ""),
        CatalogItem(id: "snack-one", category: "Snack Cart", name: "Sweet Bar or Sour Bar", detail: "Store-bought and bakery treats", price: 3, unit: "per guest"),
        CatalogItem(id: "snack-combo", category: "Snack Cart", name: "Sweet & Sour Combo", detail: "Store-bought and bakery treats", price: 4, unit: "per guest"),
        CatalogItem(id: "pop-solo", category: "Popcorn Cart", name: "Popcorn Cart", detail: "2–3 hours, attendant, popcorn for up to 100 guests", price: 200, unit: ""),
        CatalogItem(id: "pop-addon", category: "Popcorn Cart", name: "Popcorn add-on to Snack Cart", detail: "Shares the snack cart's attendant", price: 125, unit: ""),
        // Rentals
        CatalogItem(id: "table", category: "Tables & Yard Games", name: "Cocktail table with cover", detail: "24\" folding table, spandex cover (up to 8)", price: 20, unit: "each"),
        CatalogItem(id: "game-jenga", category: "Tables & Yard Games", name: "Giant Jenga", detail: "", price: 40, unit: ""),
        CatalogItem(id: "game-c4", category: "Tables & Yard Games", name: "Giant Connect Four", detail: "", price: 40, unit: ""),
        CatalogItem(id: "game-cornhole", category: "Tables & Yard Games", name: "Cornhole", detail: "", price: 40, unit: ""),
        CatalogItem(id: "game-ring", category: "Tables & Yard Games", name: "Ring Toss", detail: "", price: 35, unit: ""),
        CatalogItem(id: "game-ttt", category: "Tables & Yard Games", name: "Giant Tic-Tac-Toe", detail: "", price: 35, unit: ""),
        CatalogItem(id: "game-4", category: "Tables & Yard Games", name: "Any 4 yard games", detail: "", price: 125, unit: ""),
        CatalogItem(id: "game-5", category: "Tables & Yard Games", name: "All 5 yard games", detail: "", price: 150, unit: ""),
        // Favors & decor
        CatalogItem(id: "favor-pair", category: "Favors & Decor", name: "Candle & soap favor pair", detail: "Custom labels, 50 minimum", price: 6.5, unit: "each"),
        CatalogItem(id: "favor-candle", category: "Favors & Decor", name: "1 oz candle favor", detail: "Custom labels, 50 minimum", price: 3.5, unit: "each"),
        CatalogItem(id: "favor-soap", category: "Favors & Decor", name: "Mini soap favor", detail: "Custom labels, 50 minimum", price: 3.5, unit: "each"),
        CatalogItem(id: "decor-set", category: "Favors & Decor", name: "Aisle & Table Decor set", detail: "Candelabras, vases and linens (no package)", price: 250, unit: ""),
        CatalogItem(id: "decor-free", category: "Favors & Decor", name: "Free decor with package", detail: "Candelabras, vases and linens while supplies last", price: 0, unit: ""),
        // Services
        CatalogItem(id: "off-1", category: "Wedding Officiant", name: "Officiant: Ceremony", detail: "Custom-written ceremony", price: 250, unit: ""),
        CatalogItem(id: "off-2", category: "Wedding Officiant", name: "Officiant: Ceremony + Rehearsal", detail: "Custom-written ceremony", price: 350, unit: ""),
        CatalogItem(id: "off-3", category: "Wedding Officiant", name: "Officiant: Ceremony + Rehearsal + Custom Vows", detail: "Custom-written ceremony", price: 450, unit: ""),
        CatalogItem(id: "stat-std", category: "Stationery", name: "Save-the-Dates", detail: "Flat-printed, custom design, envelopes, 50 minimum", price: 1.5, unit: "each"),
        CatalogItem(id: "stat-inv", category: "Stationery", name: "Invitations", detail: "Flat-printed, custom design, envelopes, 50 minimum", price: 2.5, unit: "each"),
        CatalogItem(id: "plan-day", category: "Event Planning", name: "Day-of Coordination", detail: "Planning meeting, then your timeline, vendors and setup on the day", price: 800, unit: ""),
        CatalogItem(id: "plan-partial", category: "Event Planning", name: "Partial Planning", detail: "Starts about two months out, includes rehearsal and the day", price: 1800, unit: ""),
    ]

    static var categories: [String] {
        var seen: [String] = []
        for i in items where !seen.contains(i.category) { seen.append(i.category) }
        return seen
    }

    static func items(in category: String) -> [CatalogItem] { items.filter { $0.category == category } }

    static func priceLabel(_ i: CatalogItem) -> String {
        i.unit.isEmpty ? Money.text(i.price) : "\(Money.text(i.price)) \(i.unit)"
    }
}

// MARK: - Event details (saved online with the event)

struct LineItem: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var category: String = ""
    var name: String = ""
    var detail: String = ""
    var unitPrice: Double = 0
    var quantity: Double = 1
    var total: Double { (unitPrice * quantity * 100).rounded() / 100 }

    init(id: String = UUID().uuidString, category: String = "", name: String = "", detail: String = "",
         unitPrice: Double = 0, quantity: Double = 1) {
        self.id = id; self.category = category; self.name = name; self.detail = detail
        self.unitPrice = unitPrice; self.quantity = quantity
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        detail = try c.decodeIfPresent(String.self, forKey: .detail) ?? ""
        unitPrice = try c.decodeIfPresent(Double.self, forKey: .unitPrice) ?? 0
        quantity = try c.decodeIfPresent(Double.self, forKey: .quantity) ?? 1
    }
}

struct Payment: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var date: String = DateText.iso(Date())
    var amount: Double = 0
    var method: String = "Zelle"
    var note: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? DateText.iso(Date())
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? 0
        method = try c.decodeIfPresent(String.self, forKey: .method) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

struct EventDetails: Codable, Equatable {
    // Client & event
    var clientNames = ""
    var phone = ""
    var email = ""
    var eventType = "Wedding"
    var startTime = ""
    var endTime = ""
    var venueName = ""
    var venueAddress = ""
    var venueContact = ""
    var guestCount = ""
    var setupTime = ""
    var dayOfContact = ""
    var dayOfPhone = ""
    var notes = ""
    var mediaOptOut = false
    // Invoice
    var items: [LineItem] = []
    var travelFee: Double = 0
    var discount: Double = 0
    var depositPercent: Double = 50
    var invoiceNumber = ""
    var payments: [Payment] = []
    // Contract
    var contractSignedAt = ""
    var contractSignedBy = ""
    var contractPath = ""
    var contractSentAt = ""
    var invoiceSentAt = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func s(_ k: CodingKeys) -> String { ((try? c.decodeIfPresent(String.self, forKey: k)) ?? nil) ?? "" }
        func n(_ k: CodingKeys, _ def: Double) -> Double { ((try? c.decodeIfPresent(Double.self, forKey: k)) ?? nil) ?? def }
        clientNames = s(.clientNames); phone = s(.phone); email = s(.email)
        eventType = s(.eventType); if eventType.isEmpty { eventType = "Wedding" }
        startTime = s(.startTime); endTime = s(.endTime)
        venueName = s(.venueName); venueAddress = s(.venueAddress); venueContact = s(.venueContact)
        guestCount = s(.guestCount); setupTime = s(.setupTime)
        dayOfContact = s(.dayOfContact); dayOfPhone = s(.dayOfPhone); notes = s(.notes)
        mediaOptOut = ((try? c.decodeIfPresent(Bool.self, forKey: .mediaOptOut)) ?? nil) ?? false
        items = ((try? c.decodeIfPresent([LineItem].self, forKey: .items)) ?? nil) ?? []
        travelFee = n(.travelFee, 0); discount = n(.discount, 0); depositPercent = n(.depositPercent, 50)
        invoiceNumber = s(.invoiceNumber)
        payments = ((try? c.decodeIfPresent([Payment].self, forKey: .payments)) ?? nil) ?? []
        contractSignedAt = s(.contractSignedAt); contractSignedBy = s(.contractSignedBy)
        contractPath = s(.contractPath); contractSentAt = s(.contractSentAt); invoiceSentAt = s(.invoiceSentAt)
    }

    var itemsTotal: Double { items.reduce(0) { $0 + $1.total } }
    var total: Double { max(0, ((itemsTotal + travelFee - discount) * 100).rounded() / 100) }
    var deposit: Double { ((total * depositPercent / 100) * 100).rounded() / 100 }
    var paid: Double { payments.reduce(0) { $0 + $1.amount } }
    var balance: Double { max(0, ((total - paid) * 100).rounded() / 100) }
    var isSigned: Bool { !contractSignedAt.isEmpty }

    /// Category names of the services booked (used to pick which contract terms to include).
    var bookedCategories: [String] {
        var seen: [String] = []
        for i in items where !i.category.isEmpty && !seen.contains(i.category) { seen.append(i.category) }
        return seen
    }

    var guestNumber: Double? { Double(guestCount.filter { $0.isNumber }) }

    func jsonObject() -> [String: Any] {
        guard let data = try? JSONEncoder().encode(self),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return obj
    }
}

/// One event as the J&J app sees it (vb_admin_events).
struct AdminEvent: Decodable, Identifiable, Equatable {
    var slug: String
    var upload_key: String
    var title: String
    var honoree: String
    var event_date: String?
    var sessions: Int
    var details: EventDetails
    var welcome_path: String?
    var welcome_kind: String?
    var id: String { slug }

    enum CodingKeys: String, CodingKey { case slug, upload_key, title, honoree, event_date, sessions, details, welcome_path, welcome_kind }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slug = try c.decode(String.self, forKey: .slug)
        upload_key = try c.decodeIfPresent(String.self, forKey: .upload_key) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        honoree = try c.decodeIfPresent(String.self, forKey: .honoree) ?? ""
        event_date = try c.decodeIfPresent(String.self, forKey: .event_date)
        sessions = ((try? c.decodeIfPresent(Int.self, forKey: .sessions)) ?? nil) ?? 0
        details = ((try? c.decodeIfPresent(EventDetails.self, forKey: .details)) ?? nil) ?? EventDetails()
        welcome_path = try c.decodeIfPresent(String.self, forKey: .welcome_path)
        welcome_kind = try c.decodeIfPresent(String.self, forKey: .welcome_kind)
    }

    var date: Date? { event_date.flatMap { DateText.parse($0) } }
    var dateText: String { DateText.long(event_date) }
    var hasWelcome: Bool { !(welcome_path ?? "").isEmpty }
    var displayClient: String { details.clientNames.isEmpty ? honoree : details.clientNames }
    /// Balance is due 14 days before the event.
    var balanceDueDate: Date? { date.flatMap { Calendar.current.date(byAdding: .day, value: -14, to: $0) } }
}

struct DocFile: Decodable, Identifiable {
    let name: String
    let path: String
    let created_at: String?
    var id: String { path }
}

// MARK: - Helpers

enum Money {
    private static let f: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "USD"
        f.locale = Locale(identifier: "en_US")
        return f
    }()
    static func text(_ v: Double) -> String { f.string(from: NSNumber(value: v)) ?? String(format: "$%.2f", v) }
    static func parse(_ s: String) -> Double {
        Double(s.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespaces)) ?? 0
    }
    static func qty(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%.2f", v)
    }
}

enum DateText {
    private static let isoF: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func iso(_ d: Date) -> String { isoF.string(from: d) }
    static func parse(_ s: String) -> Date? { isoF.date(from: String(s.prefix(10))) }
    static func long(_ s: String?) -> String {
        guard let s = s, let d = parse(s) else { return "" }
        return long(d)
    }
    static func long(_ d: Date) -> String {
        let f = DateFormatter(); f.dateStyle = .long
        return f.string(from: d)
    }
}

// MARK: - Admin API (needs the admin key from Settings)

enum AdminAPI {
    static var key: String { BoothSettings.shared.adminKey }

    /// JSON null for a missing value.
    static func orNull(_ s: String?) -> Any {
        if let s = s { return s }
        return NSNull()
    }

    static func events(_ done: @escaping (Result<[AdminEvent], Error>) -> Void) {
        API.rpc("vb_admin_events", ["p_admin_key": key], as: [AdminEvent].self, completion: done)
    }

    static func create(title: String, honoree: String, date: Date, pin: String,
                       _ done: @escaping (Result<[EventRow], Error>) -> Void) {
        let params: [String: Any] = ["p_admin_key": key, "p_title": title, "p_honoree": honoree,
                                     "p_event_date": DateText.iso(date), "p_host_pin": pin]
        API.rpc("vb_create_event", params, as: [EventRow].self, completion: done)
    }

    static func save(_ e: AdminEvent, _ done: @escaping (Error?) -> Void) {
        var params: [String: Any] = ["p_admin_key": key, "p_slug": e.slug, "p_title": e.title,
                                     "p_honoree": e.honoree, "p_details": e.details.jsonObject()]
        params["p_event_date"] = orNull(e.event_date)
        API.rpcVoid("vb_update_event", params, completion: done)
    }

    static func setHostPin(slug: String, pin: String, _ done: @escaping (Error?) -> Void) {
        API.rpcVoid("vb_set_host_pin", ["p_admin_key": key, "p_slug": slug, "p_pin": pin], completion: done)
    }

    static func archive(slug: String, _ done: @escaping (Error?) -> Void) {
        API.rpcVoid("vb_archive_event", ["p_admin_key": key, "p_slug": slug], completion: done)
    }

    /// Uploads a file for an event. kind: welcome_video, welcome_photo or doc. Returns the saved path.
    static func upload(slug: String, kind: String, file: URL, contentType: String, name: String = "",
                       _ done: @escaping (Result<String, Error>) -> Void) {
        let body: [String: Any] = ["action": "admin_upload", "admin_key": key, "slug": slug, "kind": kind,
                                   "name": name, "content_type": contentType]
        API.booth(body) { status, j in
            guard (200..<300).contains(status), let url = j["upload_url"] as? String, let path = j["path"] as? String else {
                done(.failure(APIError(message: (j["error"] as? String) ?? (status == 0 ? "No internet" : "Upload error \(status)"))))
                return
            }
            let type = (j["content_type"] as? String) ?? contentType
            API.put(file: file, to: url, contentType: type) { ok in
                ok ? done(.success(path)) : done(.failure(APIError(message: "Upload failed — check the internet and try again")))
            }
        }
    }

    static func setWelcome(slug: String, path: String?, kind: String?, _ done: @escaping (Error?) -> Void) {
        let body: [String: Any] = ["action": "admin_set_welcome", "admin_key": key, "slug": slug,
                                   "path": orNull(path), "kind": orNull(kind)]
        API.booth(body) { status, j in
            done((200..<300).contains(status) ? nil : APIError(message: (j["error"] as? String) ?? "Error \(status)"))
        }
    }

    static func listDocs(slug: String, _ done: @escaping (Result<[DocFile], Error>) -> Void) {
        API.booth(["action": "admin_list_docs", "admin_key": key, "slug": slug]) { status, j in
            guard (200..<300).contains(status), let files = j["files"],
                  let data = try? JSONSerialization.data(withJSONObject: files),
                  let list = try? JSONDecoder().decode([DocFile].self, from: data) else {
                done(.failure(APIError(message: (j["error"] as? String) ?? "Couldn't load documents")))
                return
            }
            done(.success(list))
        }
    }

    /// Downloads a saved PDF to a temporary file so it can be shared or previewed.
    static func downloadDoc(path: String, _ done: @escaping (Result<URL, Error>) -> Void) {
        API.booth(["action": "admin_doc_url", "admin_key": key, "path": path]) { status, j in
            guard (200..<300).contains(status), let s = j["url"] as? String, let url = URL(string: s) else {
                done(.failure(APIError(message: (j["error"] as? String) ?? "Couldn't open that file")))
                return
            }
            URLSession.shared.downloadTask(with: url) { tmp, resp, err in
                let name = (path as NSString).lastPathComponent
                let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
                var result: Result<URL, Error>
                if let tmp = tmp, err == nil {
                    try? FileManager.default.removeItem(at: dest)
                    do { try FileManager.default.moveItem(at: tmp, to: dest); result = .success(dest) }
                    catch { result = .failure(error) }
                } else {
                    result = .failure(err ?? APIError(message: "Download failed"))
                }
                DispatchQueue.main.async { done(result) }
            }.resume()
        }
    }
}

/// Keeps the event list for the main menu screens.
final class EventsStore: ObservableObject {
    static let shared = EventsStore()
    @Published var events: [AdminEvent] = []
    @Published var loading = false
    @Published var error = ""

    func refresh(_ then: (() -> Void)? = nil) {
        guard !BoothSettings.shared.adminKey.isEmpty else {
            error = "Add your admin key in Settings first."
            then?()
            return
        }
        loading = true
        AdminAPI.events { r in
            self.loading = false
            switch r {
            case .success(let list):
                self.events = list
                self.error = ""
                // Keep the booth's welcome video in step with what's saved online.
                let s = BoothSettings.shared
                if let cur = list.first(where: { $0.slug == s.eventSlug }) {
                    s.welcomePath = cur.welcome_path ?? ""
                    s.welcomeKind = cur.welcome_kind ?? ""
                    WelcomeCache.ensure(s.welcomePath)
                }
            case .failure(let e):
                self.error = e.localizedDescription
            }
            then?()
        }
    }

    func event(_ slug: String) -> AdminEvent? { events.first { $0.slug == slug } }

    func replace(_ e: AdminEvent) {
        if let i = events.firstIndex(where: { $0.slug == e.slug }) { events[i] = e }
    }

    var outstanding: Double { events.reduce(0) { $0 + $1.details.balance } }
}

// MARK: - Signature saved on this iPad (J&J side of contracts)

enum OwnerSignature {
    static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("owner-signature.png")
    }
    static var image: UIImage? { UIImage(contentsOfFile: url.path) }
    static func save(_ img: UIImage) { try? img.pngData()?.write(to: url) }
    static func clear() { try? FileManager.default.removeItem(at: url) }
}

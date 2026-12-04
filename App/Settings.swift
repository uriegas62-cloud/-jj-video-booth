import Foundation

enum Config {
    static let supabaseURL = URL(string: "https://prwpbaauvwibdtkwvsot.supabase.co")!
    static let publishableKey = "sb_publishable_ozRSk5bR2aPQlgXSGZ-eCA_GtDG6gdw"
    static let defaultGalleryBase = "https://jj-video-booth.netlify.app"
}

/// Everything the operator sets in the hidden settings screen. Saved on the iPad.
final class BoothSettings: ObservableObject {
    static let shared = BoothSettings()
    private let d = UserDefaults.standard

    // Event
    @Published var eventSlug: String { didSet { d.set(eventSlug, forKey: "eventSlug") } }
    @Published var uploadKey: String { didSet { d.set(uploadKey, forKey: "uploadKey") } }
    @Published var eventTitle: String { didSet { d.set(eventTitle, forKey: "eventTitle") } }
    @Published var honoree: String { didSet { d.set(honoree, forKey: "honoree") } }
    @Published var eventDateText: String { didSet { d.set(eventDateText, forKey: "eventDateText") } }
    @Published var adminKey: String { didSet { d.set(adminKey, forKey: "adminKey") } }
    @Published var galleryBase: String { didSet { d.set(galleryBase, forKey: "galleryBase") } }

    // Printer
    @Published var printerURL: String { didSet { d.set(printerURL, forKey: "printerURL") } }
    @Published var printerName: String { didSet { d.set(printerName, forKey: "printerName") } }
    @Published var autoPrint: Bool { didSet { d.set(autoPrint, forKey: "autoPrint") } }
    @Published var copies: Int { didSet { d.set(copies, forKey: "copies") } }
    @Published var allowGuestReprint: Bool { didSet { d.set(allowGuestReprint, forKey: "allowGuestReprint") } }

    // Booth
    @Published var videoSeconds: Int { didSet { d.set(videoSeconds, forKey: "videoSeconds") } }
    @Published var shots: Int { didSet { d.set(shots, forKey: "shots") } }
    @Published var countdownSeconds: Int { didSet { d.set(countdownSeconds, forKey: "countdownSeconds") } }
    @Published var hd1080: Bool { didSet { d.set(hd1080, forKey: "hd1080") } }
    @Published var settingsPin: String { didSet { d.set(settingsPin, forKey: "settingsPin") } }

    // Welcome video / photo for the current event (played before each guest records)
    @Published var welcomePath: String { didSet { d.set(welcomePath, forKey: "welcomePath") } }
    @Published var welcomeKind: String { didSet { d.set(welcomeKind, forKey: "welcomeKind") } }

    // J&J app (main menu, invoices, contracts)
    @Published var appPassword: String { didSet { d.set(appPassword, forKey: "appPassword") } }
    @Published var bizName: String { didSet { d.set(bizName, forKey: "bizName") } }
    @Published var bizOwner: String { didSet { d.set(bizOwner, forKey: "bizOwner") } }
    @Published var bizPhone: String { didSet { d.set(bizPhone, forKey: "bizPhone") } }
    @Published var bizEmail: String { didSet { d.set(bizEmail, forKey: "bizEmail") } }
    @Published var bizWebsite: String { didSet { d.set(bizWebsite, forKey: "bizWebsite") } }
    @Published var bizCity: String { didSet { d.set(bizCity, forKey: "bizCity") } }
    @Published var paymentNote: String { didSet { d.set(paymentNote, forKey: "paymentNote") } }
    @Published var nextInvoiceNumber: Int { didSet { d.set(nextInvoiceNumber, forKey: "nextInvoiceNumber") } }

    private init() {
        eventSlug = d.string(forKey: "eventSlug") ?? ""
        uploadKey = d.string(forKey: "uploadKey") ?? ""
        eventTitle = d.string(forKey: "eventTitle") ?? ""
        honoree = d.string(forKey: "honoree") ?? ""
        eventDateText = d.string(forKey: "eventDateText") ?? ""
        adminKey = d.string(forKey: "adminKey") ?? ""
        galleryBase = d.string(forKey: "galleryBase") ?? Config.defaultGalleryBase
        printerURL = d.string(forKey: "printerURL") ?? ""
        printerName = d.string(forKey: "printerName") ?? ""
        autoPrint = d.object(forKey: "autoPrint") as? Bool ?? true
        copies = d.object(forKey: "copies") as? Int ?? 1
        allowGuestReprint = d.object(forKey: "allowGuestReprint") as? Bool ?? false
        videoSeconds = d.object(forKey: "videoSeconds") as? Int ?? 30
        shots = d.object(forKey: "shots") as? Int ?? 3
        countdownSeconds = d.object(forKey: "countdownSeconds") as? Int ?? 3
        hd1080 = d.object(forKey: "hd1080") as? Bool ?? false
        settingsPin = d.string(forKey: "settingsPin") ?? "2580"
        welcomePath = d.string(forKey: "welcomePath") ?? ""
        welcomeKind = d.string(forKey: "welcomeKind") ?? ""
        appPassword = d.string(forKey: "appPassword") ?? "2580"
        bizName = d.string(forKey: "bizName") ?? "J&J Workshop"
        bizOwner = d.string(forKey: "bizOwner") ?? "Joseph Uriegas"
        bizPhone = d.string(forKey: "bizPhone") ?? "(210) 799-7339"
        bizEmail = d.string(forKey: "bizEmail") ?? "uriegas62@gmail.com"
        bizWebsite = d.string(forKey: "bizWebsite") ?? "jandjworkshop.com"
        bizCity = d.string(forKey: "bizCity") ?? "San Antonio, Texas"
        paymentNote = d.string(forKey: "paymentNote") ?? "Pay by Zelle, Cash App, card or cash. Put your invoice number in the payment note."
        nextInvoiceNumber = d.object(forKey: "nextInvoiceNumber") as? Int ?? 1001
    }

    var hasEvent: Bool { !eventSlug.isEmpty && !uploadKey.isEmpty }
    var honoreeOrGuest: String { honoree.isEmpty ? "the guest of honor" : honoree }

    private var base: String {
        var b = galleryBase.trimmingCharacters(in: .whitespacesAndNewlines)
        while b.hasSuffix("/") { b.removeLast() }
        return b
    }
    func guestLink(_ code: String) -> String { "\(base)/?s=\(code)" }
    var nightGalleryLink: String { "\(base)/?e=\(eventSlug)" }
    var hostGalleryLink: String { "\(base)/?e=\(eventSlug)&host=1" }

    func nightGalleryLink(for slug: String) -> String { "\(base)/?e=\(slug)" }
    func hostGalleryLink(for slug: String) -> String { "\(base)/?e=\(slug)&host=1" }

    /// Makes an event the one the booth runs for (uploads, print title, welcome video).
    func activate(slug: String, uploadKey: String, title: String, honoree: String, eventDate: String?,
                  welcomePath: String?, welcomeKind: String?) {
        eventSlug = slug
        self.uploadKey = uploadKey
        eventTitle = title
        self.honoree = honoree
        if let d = eventDate, let date = DateText.parse(d) {
            let out = DateFormatter(); out.dateStyle = .long
            eventDateText = out.string(from: date)
        }
        self.welcomePath = welcomePath ?? ""
        self.welcomeKind = welcomeKind ?? ""
        WelcomeCache.ensure(self.welcomePath)
    }

    func activate(_ e: AdminEvent) {
        activate(slug: e.slug, uploadKey: e.upload_key, title: e.title, honoree: e.honoree, eventDate: e.event_date,
                 welcomePath: e.welcome_path, welcomeKind: e.welcome_kind)
    }
}

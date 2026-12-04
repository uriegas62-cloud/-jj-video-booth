import SwiftUI

@main
struct JJVideoBoothApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}

enum BoothMode: String, Identifiable {
    case video, photo
    var id: String { rawValue }
    var title: String { self == .video ? "Video Booth" : "Photo Booth" }
}

/// Password screen -> main menu -> (booth when launched).
struct RootView: View {
    @State var unlocked = false
    @State var booth: BoothMode?
    @Environment(\.scenePhase) var phase

    var body: some View {
        Group {
            if let b = booth {
                ContentView(photoOnly: b == .photo, onExit: { booth = nil; unlocked = false })
                    .id(b)
            } else if !unlocked {
                LockView { unlocked = true }
            } else {
                HomeView(launch: { booth = $0 }, lock: { unlocked = false })
            }
        }
        .onChange(of: phase) { p in
            // Leaving the app locks the menu. A running booth stays up for guests.
            if p == .background && booth == nil { unlocked = false }
        }
    }
}

// MARK: - Lock screen

struct LockView: View {
    let onUnlock: () -> Void
    @ObservedObject var settings = BoothSettings.shared
    @State var entry = ""
    @State var wrong = false
    @FocusState var focused: Bool

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.dark, Color(red: 0.12, green: 0.09, blue: 0.07)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 26) {
                Spacer()
                Text("J&J WORKSHOP").font(.system(size: 22, weight: .semibold)).kerning(8).foregroundColor(Theme.gold)
                Text("Event Rentals").font(Theme.serifBold(64)).foregroundColor(Theme.cream)
                SecureField("Password", text: $entry)
                    .focused($focused)
                    .textContentType(.password)
                    .font(.title)
                    .multilineTextAlignment(.center)
                    .padding(18)
                    .frame(width: 380)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(wrong ? Color.red : Theme.gold.opacity(0.6), lineWidth: 2))
                    .onSubmit(tryUnlock)
                BigButton(title: "Unlock") { tryUnlock() }
                if wrong { Text("That password didn't work").foregroundColor(.red).font(.title3) }
                if settings.appPassword == "2580" {
                    Text("Starting password is 2580 — change it in Settings.")
                        .font(.callout).foregroundColor(Theme.cream.opacity(0.6))
                }
                Spacer()
                Spacer()
            }
            .padding(40)
        }
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { focused = true } }
    }

    private func tryUnlock() {
        if entry == settings.appPassword {
            wrong = false
            entry = ""
            onUnlock()
        } else {
            wrong = true
            entry = ""
        }
    }
}

// MARK: - Main menu

struct HomeView: View {
    let launch: (BoothMode) -> Void
    let lock: () -> Void
    @ObservedObject var settings = BoothSettings.shared
    @ObservedObject var store = EventsStore.shared
    @State var boothChoice: BoothMode?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    if settings.adminKey.isEmpty {
                        Label("Add your admin key in Settings so your events load.", systemImage: "key.fill")
                            .font(.headline).foregroundColor(.orange)
                    }
                    section("Booths")
                    LazyVGrid(columns: columns, spacing: 20) {
                        Button { boothChoice = .video } label: {
                            Tile(icon: "video.fill", title: "Video Booth", subtitle: "Video guest book + photo")
                        }
                        Button { boothChoice = .photo } label: {
                            Tile(icon: "camera.fill", title: "Photo Booth", subtitle: "Photos, prints and QR sharing")
                        }
                        Tile(icon: "arrow.triangle.2.circlepath.camera.fill", title: "360 Booth", subtitle: "Coming soon", dimmed: true)
                    }
                    .buttonStyle(.plain)
                    section("Business")
                    LazyVGrid(columns: columns, spacing: 20) {
                        NavigationLink { EventsListView(launch: launch) } label: {
                            Tile(icon: "photo.on.rectangle.angled", title: "Event Galleries",
                                 subtitle: "\(store.events.count) event\(store.events.count == 1 ? "" : "s") · links, clients, welcome")
                        }
                        NavigationLink { BillingListView(launch: launch) } label: {
                            Tile(icon: "doc.text.fill", title: "Invoices & Contracts",
                                 subtitle: store.outstanding > 0 ? "\(Money.text(store.outstanding)) still owed" : "Bill, sign and send")
                        }
                        NavigationLink { PriceSheetView() } label: {
                            Tile(icon: "tag.fill", title: "Price Sheet", subtitle: "Every service and price")
                        }
                        NavigationLink { AppSettingsView() } label: {
                            Tile(icon: "gearshape.fill", title: "Settings", subtitle: "Password, business info, printer")
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(36)
            }
            .background(Theme.dark.ignoresSafeArea())
            .navigationTitle("J&J Workshop")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { lock() } label: { Label("Lock", systemImage: "lock.fill") }
                }
            }
            .refreshable { store.refresh() }
        }
        .onAppear { store.refresh() }
        .sheet(item: $boothChoice) { mode in
            EventPickerSheet(mode: mode) { chosen in
                boothChoice = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { launch(chosen) }
            }
        }
    }

    private var columns: [GridItem] { [GridItem(.adaptive(minimum: 300), spacing: 20)] }

    private func section(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 15, weight: .semibold)).kerning(4).foregroundColor(Theme.gold)
    }
}

struct Tile: View {
    let icon: String
    let title: String
    let subtitle: String
    var dimmed = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: icon).font(.system(size: 40)).foregroundColor(Theme.gold)
            Spacer(minLength: 0)
            Text(title).font(Theme.serifBold(30)).foregroundColor(Theme.cream)
            Text(subtitle).font(.callout).foregroundColor(Theme.cream.opacity(0.7)).lineLimit(2).multilineTextAlignment(.leading)
        }
        .padding(26)
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)
        .background(Color.white.opacity(0.07))
        .cornerRadius(22)
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Theme.gold.opacity(0.35), lineWidth: 1))
        .opacity(dimmed ? 0.45 : 1)
    }
}

// MARK: - Choose which event the booth runs for

struct EventPickerSheet: View {
    let mode: BoothMode
    let start: (BoothMode) -> Void
    @ObservedObject var settings = BoothSettings.shared
    @ObservedObject var store = EventsStore.shared
    @Environment(\.dismiss) var dismiss
    @State var showNew = false

    var body: some View {
        NavigationStack {
            List {
                if settings.hasEvent {
                    Section("Current event") {
                        Button { start(mode) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(settings.eventTitle).font(.headline)
                                Text("\(settings.honoree) · \(settings.eventDateText)").font(.caption).foregroundColor(.secondary)
                                Text(settings.welcomePath.isEmpty ? "No welcome video" :
                                        (WelcomeCache.file(settings.welcomePath) == nil ? "Welcome \(settings.welcomeKind) downloading…" : "Welcome \(settings.welcomeKind) ready ✓"))
                                    .font(.caption).foregroundColor(Theme.gold)
                            }
                        }
                    }
                }
                Section("Pick an event") {
                    if store.loading && store.events.isEmpty { ProgressView() }
                    if !store.error.isEmpty { Text(store.error).foregroundColor(.orange) }
                    ForEach(store.events) { e in
                        Button {
                            settings.activate(e)
                            start(mode)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(e.title).font(.headline)
                                    Text("\(e.displayClient) · \(e.dateText)").font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                if e.slug == settings.eventSlug { Image(systemName: "checkmark.circle.fill").foregroundColor(.green) }
                            }
                        }
                    }
                    Button { showNew = true } label: { Label("New event", systemImage: "plus.circle.fill") }
                }
            }
            .navigationTitle("Start \(mode.title)")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .sheet(isPresented: $showNew) { NewEventView() }
        }
        .onAppear { if store.events.isEmpty { store.refresh() } }
    }
}

// MARK: - Settings

struct AppSettingsView: View {
    @ObservedObject var settings = BoothSettings.shared
    @State var newPassword = ""
    @State var passwordMsg = ""
    @State var showSignature = false
    @State var ownerSig: UIImage? = OwnerSignature.image
    @State var printerStatus = ""

    var body: some View {
        Form {
            Section {
                SecureField("New app password", text: $newPassword)
                Button("Change password") {
                    guard newPassword.count >= 4 else { passwordMsg = "Use at least 4 characters"; return }
                    settings.appPassword = newPassword
                    newPassword = ""
                    passwordMsg = "Password changed ✓"
                }
                if !passwordMsg.isEmpty { Text(passwordMsg).foregroundColor(Theme.gold) }
                TextField("Booth operator PIN", text: $settings.settingsPin).keyboardType(.numberPad)
            } header: { Text("Security") } footer: {
                Text("The app password opens this menu. The operator PIN opens booth settings during an event (hold the booth's top-right corner for 2 seconds).")
            }

            Section {
                SecureField("Admin key", text: $settings.adminKey)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Gallery website", text: $settings.galleryBase)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
            } header: { Text("Connection") } footer: {
                Text("The admin key lets this iPad see and edit your events, invoices and contracts.")
            }

            Section {
                TextField("Business name", text: $settings.bizName)
                TextField("Your name (signs contracts)", text: $settings.bizOwner)
                TextField("Phone", text: $settings.bizPhone).keyboardType(.phonePad)
                TextField("Email", text: $settings.bizEmail).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                TextField("Website", text: $settings.bizWebsite).textInputAutocapitalization(.never)
                TextField("City, state", text: $settings.bizCity)
                TextField("How clients pay (shows on invoices)", text: $settings.paymentNote, axis: .vertical)
                Stepper("Next invoice number: JJ-\(settings.nextInvoiceNumber)", value: $settings.nextInvoiceNumber, in: 1...999_999)
            } header: { Text("On your invoices and contracts") }

            Section {
                if let img = ownerSig {
                    Image(uiImage: img).resizable().scaledToFit().frame(height: 70)
                        .padding(8).background(Color.white).cornerRadius(8)
                } else {
                    Text("No signature saved yet").foregroundColor(.secondary)
                }
                Button(ownerSig == nil ? "Draw my signature" : "Redo my signature") { showSignature = true }
            } header: { Text("Your signature") } footer: {
                Text("Added to the J&J side of every contract your clients sign on this iPad.")
            }

            Section {
                LabeledContent("Printer", value: settings.printerName.isEmpty ? "None chosen" : settings.printerName)
                Button("Choose printer") {
                    PrinterService.shared.pick(current: settings.printerURL) { url, name in
                        if let url = url {
                            settings.printerURL = url
                            settings.printerName = name ?? "Printer"
                            printerStatus = "Saved ✓"
                        }
                    }
                }
                if !printerStatus.isEmpty { Text(printerStatus).foregroundColor(Theme.gold) }
            } header: { Text("Photo printer") } footer: {
                Text("Video length, photos per print, copies and test prints are in the booth settings (hold the booth's top-right corner).")
            }
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $showSignature) {
            OwnerSignatureSheet { img in
                OwnerSignature.save(img)
                ownerSig = img
            }
        }
    }
}

struct OwnerSignatureSheet: View {
    let save: (UIImage) -> Void
    @Environment(\.dismiss) var dismiss
    @State var strokes: [[CGPoint]] = []
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Sign with your finger or Apple Pencil").font(.headline)
                SignaturePad(strokes: $strokes, height: 260)
                Button("Clear") { strokes = [] }
                Spacer()
            }
            .padding(30)
            .navigationTitle("Your signature")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let img = SignaturePad.image(strokes) { save(img) }
                        dismiss()
                    }.disabled(SignaturePad.image(strokes) == nil)
                }
            }
        }
    }
}

// MARK: - Price sheet

struct PriceSheetView: View {
    @State var share: ShareFile?
    @State var working = false

    var body: some View {
        List {
            ForEach(Catalog.categories, id: \.self) { cat in
                Section(cat) {
                    ForEach(Catalog.items(in: cat)) { i in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(i.name).font(.headline)
                                if !i.detail.isEmpty { Text(i.detail).font(.caption).foregroundColor(.secondary) }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(i.price == 0 ? "Included" : Catalog.priceLabel(i)).bold().foregroundColor(Theme.gold)
                                if !i.compareAt.isEmpty { Text(i.compareAt).font(.caption).strikethrough().foregroundColor(.secondary) }
                            }
                        }
                    }
                }
            }
            Section("Good to know") {
                Text("Book any 2 services: free save-the-dates (up to 100). Book 3 or more: free invitations (up to 100). Regular prices only.")
                Text("Free decor (candelabras, vases, linens) with any package, while supplies last.")
                Text("Free travel within 20–30 miles, then a per-mile charge.")
            }
        }
        .navigationTitle("Price Sheet")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    working = true
                    HTMLPDF.file(Docs.priceSheet(), fileName: "J&J Workshop Price Sheet.pdf") { url in
                        working = false
                        if let url = url { share = ShareFile(items: [url]) }
                    }
                } label: {
                    if working { ProgressView() } else { Label("Send as PDF", systemImage: "square.and.arrow.up") }
                }
            }
        }
        .sheet(item: $share) { f in ActivityView(items: f.items) }
    }
}

// MARK: - Invoices & contracts overview

struct BillingListView: View {
    let launch: (BoothMode) -> Void
    @ObservedObject var store = EventsStore.shared

    var body: some View {
        List {
            Section {
                LabeledContent("Still owed", value: Money.text(store.outstanding))
                LabeledContent("Unsigned contracts", value: "\(store.events.filter { !$0.details.items.isEmpty && !$0.details.isSigned }.count)")
            }
            Section("Events") {
                if store.events.isEmpty { Text(store.loading ? "Loading…" : (store.error.isEmpty ? "No events yet" : store.error)).foregroundColor(.secondary) }
                ForEach(store.events) { e in
                    NavigationLink { EventDetailView(slug: e.slug, launch: launch) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(e.displayClient.isEmpty ? e.title : e.displayClient).font(.headline)
                                Text("\(e.title) · \(e.dateText)").font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 4) {
                                if e.details.total > 0 {
                                    Text(e.details.balance > 0 ? "\(Money.text(e.details.balance)) due" : "Paid ✓")
                                        .bold().foregroundColor(e.details.balance > 0 ? .orange : .green)
                                } else {
                                    Text("No invoice").foregroundColor(.secondary)
                                }
                                Text(e.details.isSigned ? "Contract signed ✓" : "Not signed")
                                    .font(.caption).foregroundColor(e.details.isSigned ? .green : .secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Invoices & Contracts")
        .refreshable { store.refresh() }
        .onAppear { store.refresh() }
    }
}

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

extension AdminEvent {
    init(blank slug: String) {
        self.slug = slug
        upload_key = ""
        title = ""
        honoree = ""
        event_date = nil
        sessions = 0
        details = EventDetails()
        welcome_path = nil
        welcome_kind = nil
    }
}

// MARK: - Event Galleries list

struct EventsListView: View {
    let launch: (BoothMode) -> Void
    @ObservedObject var store = EventsStore.shared
    @ObservedObject var settings = BoothSettings.shared
    @State var showNew = false
    @State var search = ""
    @State var archiveTarget: AdminEvent?

    var filtered: [AdminEvent] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return store.events }
        return store.events.filter {
            [$0.title, $0.honoree, $0.details.clientNames, $0.details.venueName].joined(separator: " ").lowercased().contains(q)
        }
    }

    var body: some View {
        List {
            if !store.error.isEmpty { Text(store.error).foregroundColor(.orange) }
            if store.events.isEmpty && store.loading { ProgressView() }
            ForEach(filtered) { e in
                NavigationLink { EventDetailView(slug: e.slug, launch: launch) } label: { EventRowView(e: e) }
                    .swipeActions {
                        Button("Archive") { archiveTarget = e }.tint(.orange)
                    }
            }
        }
        .searchable(text: $search, prompt: "Search events or clients")
        .navigationTitle("Event Galleries")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showNew = true } label: { Label("New event", systemImage: "plus.circle.fill") }
            }
        }
        .refreshable { store.refresh() }
        .onAppear { store.refresh() }
        .sheet(isPresented: $showNew) { NewEventView() }
        .confirmationDialog("Archive this event?", isPresented: Binding(get: { archiveTarget != nil }, set: { if !$0 { archiveTarget = nil } }),
                            titleVisibility: .visible) {
            Button("Archive", role: .destructive) {
                if let t = archiveTarget {
                    AdminAPI.archive(slug: t.slug) { _ in store.refresh() }
                }
                archiveTarget = nil
            }
        } message: {
            Text("It disappears from your lists and the booth. Its gallery links stop working. Videos and photos stay saved online.")
        }
    }
}

struct EventRowView: View {
    let e: AdminEvent
    @ObservedObject var settings = BoothSettings.shared
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(e.title).font(.headline)
                    if e.slug == settings.eventSlug {
                        Text("ON BOOTH").font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.gold).foregroundColor(Theme.dark).cornerRadius(4)
                    }
                }
                Text([e.displayClient, e.dateText, e.details.venueName].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundColor(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Label("\(e.sessions)", systemImage: "person.2.fill").font(.subheadline)
                if e.hasWelcome { Image(systemName: e.welcome_kind == "photo" ? "photo" : "video.fill").foregroundColor(Theme.gold) }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - New event

struct NewEventView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var store = EventsStore.shared
    @State var title = ""
    @State var honoree = ""
    @State var date = Date()
    @State var pin = String(Int.random(in: 1000...9999))
    @State var error = ""
    @State var working = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Event name (prints on photos) — e.g. Maria & Leo's Wedding", text: $title)
                    TextField("Who it's for — e.g. Maria & Leo", text: $honoree)
                    DatePicker("Event date", selection: $date, displayedComponents: .date)
                } header: { Text("Event") }
                Section {
                    TextField("Host PIN", text: $pin).keyboardType(.numberPad)
                } header: { Text("Gallery PIN") } footer: {
                    Text("The couple types this PIN to open their private gallery. Write it down. You can set a new one later.")
                }
                if !error.isEmpty { Text(error).foregroundColor(.red) }
            }
            .navigationTitle("New Event")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if working { ProgressView() } else {
                        Button("Create") { create() }
                            .disabled(title.isEmpty || honoree.isEmpty || pin.count < 4)
                    }
                }
            }
        }
    }

    private func create() {
        working = true
        error = ""
        AdminAPI.create(title: title, honoree: honoree, date: date, pin: pin) { r in
            working = false
            switch r {
            case .success(let list):
                if let created = list.first {
                    store.refresh {
                        // Save the PIN on the event so it can go in the message to the couple.
                        if var e = store.event(created.slug) {
                            e.details.notes = "Gallery PIN: \(pin)"
                            store.replace(e)
                            AdminAPI.save(e) { _ in }
                        }
                    }
                }
                dismiss()
            case .failure(let e):
                error = e.localizedDescription
            }
        }
    }
}

// MARK: - One event: everything in one place

struct EventDetailView: View {
    let slug: String
    let launch: (BoothMode) -> Void
    @ObservedObject var store = EventsStore.shared
    @ObservedObject var settings = BoothSettings.shared
    @State var e: AdminEvent
    @State var saving = false
    @State var status = ""

    // gallery
    @State var newPin = ""
    @State var pinStatus = ""
    // welcome
    @State var pickerItem: PhotosPickerItem?
    @State var welcomeStatus = ""
    @State var showRecorder = false
    @State var showPreview = false
    // invoice / contract
    @State var editingItem: LineItem?
    @State var editingPayment: Payment?
    @State var showCatalog = false
    @State var showSign = false
    @State var share: ShareFile?
    @State var docStatus = ""
    @State var docs: [DocFile] = []
    @State var docsLoading = false

    static let eventTypes = ["Wedding", "Quinceañera", "Sweet 16", "Birthday", "Anniversary", "Baby Shower",
                             "Graduation", "Corporate", "Holiday Party", "Other"]
    static let methods = ["Zelle", "Cash App", "Venmo", "Card", "Square", "Cash", "Check", "Other"]

    init(slug: String, launch: @escaping (BoothMode) -> Void) {
        self.slug = slug
        self.launch = launch
        _e = State(initialValue: EventsStore.shared.event(slug) ?? AdminEvent(blank: slug))
    }

    var saved: AdminEvent? { store.event(slug) }
    var dirty: Bool { saved.map { $0 != e } ?? false }

    var body: some View {
        Form {
            eventSection
            gallerySection
            welcomeSection
            clientSection
            invoiceSection
            paymentsSection
            contractSection
            documentsSection
        }
        .navigationTitle(e.title.isEmpty ? "Event" : e.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if saving { ProgressView() } else {
                    Button("Save") { save() }.bold().disabled(!dirty)
                }
            }
        }
        .onAppear {
            if let s = saved, !dirty { e = s }
            loadDocs()
        }
        .onDisappear { if dirty { save() } }
        .onChange(of: pickerItem) { item in handlePick(item) }
        .sheet(item: $editingItem) { item in
            LineItemEditor(item: item) { updated in
                if let updated = updated {
                    if let i = e.details.items.firstIndex(where: { $0.id == updated.id }) { e.details.items[i] = updated }
                    else { e.details.items.append(updated) }
                } else {
                    e.details.items.removeAll { $0.id == item.id }
                }
            }
        }
        .sheet(item: $editingPayment) { p in
            PaymentEditor(payment: p) { updated in
                if let updated = updated {
                    if let i = e.details.payments.firstIndex(where: { $0.id == updated.id }) { e.details.payments[i] = updated }
                    else { e.details.payments.append(updated) }
                } else {
                    e.details.payments.removeAll { $0.id == p.id }
                }
                save()
            }
        }
        .sheet(isPresented: $showCatalog) {
            CatalogPicker(guestCount: e.details.guestNumber) { item in e.details.items.append(item) }
        }
        .sheet(isPresented: $showSign) {
            ClientSignSheet(defaultName: e.displayClient) { clientSig, name, ownerSig in
                signContract(clientSig: clientSig, name: name, ownerSig: ownerSig)
            }
        }
        .sheet(item: $share) { f in ActivityView(items: f.items) }
        .sheet(isPresented: $showPreview) {
            if let path = e.welcome_path, let url = WelcomeCache.file(path) {
                WelcomePreview(url: url, isPhoto: e.welcome_kind == "photo")
            } else {
                Text("Still downloading — try again in a moment.").padding(40)
            }
        }
        .fullScreenCover(isPresented: $showRecorder) {
            VideoRecorder { url in
                showRecorder = false
                if let url = url { convertAndUpload(url) }
            }
            .ignoresSafeArea()
        }
    }

    // MARK: sections

    var dateBinding: Binding<Date> {
        Binding(get: { e.date ?? Date() }, set: { e.event_date = DateText.iso($0) })
    }

    var eventSection: some View {
        Section {
            TextField("Event name (prints on photos)", text: $e.title)
            TextField("Who it's for (couple's names)", text: $e.honoree)
            DatePicker("Event date", selection: dateBinding, displayedComponents: .date)
            LabeledContent("Guests through the booth", value: "\(e.sessions)")
            HStack(spacing: 14) {
                Button { run(.video) } label: {
                    Label("Run Video Booth", systemImage: "video.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).tint(Theme.gold)
                Button { run(.photo) } label: {
                    Label("Run Photo Booth", systemImage: "camera.fill").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered).tint(Theme.gold)
            }
            if !status.isEmpty { Text(status).foregroundColor(Theme.gold) }
        } header: { Text("Event") }
    }

    var gallerySection: some View {
        let host = settings.hostGalleryLink(for: e.slug)
        let guests = settings.nightGalleryLink(for: e.slug)
        return Section {
            linkRow("Couple's private gallery (needs PIN)", host)
            linkRow("Guests' gallery (photos only)", guests)
            if let url = URL(string: host) { Link(destination: url) { Label("Open the couple's gallery", systemImage: "safari") } }
            ShareLink(item: coupleMessage(host)) {
                Label("Send the gallery to the couple", systemImage: "paperplane.fill")
            }
            HStack {
                TextField("New PIN for the couple", text: $newPin).keyboardType(.numberPad)
                Button("Set PIN") {
                    let pin = newPin
                    pinStatus = "Saving…"
                    AdminAPI.setHostPin(slug: e.slug, pin: pin) { err in
                        if let err = err { pinStatus = err.localizedDescription; return }
                        pinStatus = "New PIN \(pin) saved ✓"
                        newPin = ""
                        setPinNote(pin)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(newPin.count < 4)
            }
            if !pinStatus.isEmpty { Text(pinStatus).foregroundColor(Theme.gold) }
        } header: { Text("Gallery & links") } footer: {
            Text("Every video message and photo lands in the couple's gallery, with a Download Everything button. The PIN is kept in this event's notes.")
        }
    }

    var welcomeSection: some View {
        Section {
            if e.hasWelcome {
                HStack {
                    Image(systemName: e.welcome_kind == "photo" ? "photo.fill" : "video.fill").foregroundColor(Theme.gold)
                    Text(e.welcome_kind == "photo" ? "Welcome photo saved" : "Welcome video saved")
                    Spacer()
                    Button(e.welcome_kind == "photo" ? "View" : "Watch") {
                        WelcomeCache.ensure(e.welcome_path ?? "") { _ in showPreview = true }
                    }
                    .buttonStyle(.borderless)
                }
            } else {
                Text("No welcome yet. Guests go straight to recording.").foregroundColor(.secondary)
            }
            PhotosPicker(selection: $pickerItem, matching: .any(of: [.images, .videos])) {
                Label("Choose a video or photo from Photos", systemImage: "photo.on.rectangle")
            }
            Button { showRecorder = true } label: { Label("Record a welcome video now", systemImage: "video.badge.plus") }
            if e.hasWelcome {
                Button(role: .destructive) { removeWelcome() } label: { Label("Remove welcome", systemImage: "trash") }
            }
            if !welcomeStatus.isEmpty { Text(welcomeStatus).foregroundColor(Theme.gold) }
        } header: { Text("Welcome video or photo") } footer: {
            Text("Plays on the booth before each guest records. A video plays all the way through; a photo shows with a Continue button.")
        }
    }

    var clientSection: some View {
        Section {
            TextField("Client name(s)", text: $e.details.clientNames)
            TextField("Phone", text: $e.details.phone).keyboardType(.phonePad)
            TextField("Email", text: $e.details.email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
            Picker("Event type", selection: $e.details.eventType) {
                ForEach(Self.eventTypes, id: \.self) { Text($0).tag($0) }
            }
            TextField("Start time (e.g. 6:00 PM)", text: $e.details.startTime)
            TextField("End time (e.g. 11:00 PM)", text: $e.details.endTime)
            TextField("Venue name", text: $e.details.venueName)
            TextField("Venue address", text: $e.details.venueAddress)
            TextField("Venue contact and phone", text: $e.details.venueContact)
            TextField("Expected guest count", text: $e.details.guestCount).keyboardType(.numberPad)
            TextField("Setup access time", text: $e.details.setupTime)
            TextField("Day-of point of contact", text: $e.details.dayOfContact)
            TextField("Their phone", text: $e.details.dayOfPhone).keyboardType(.phonePad)
            Toggle("Opted out of social media use", isOn: $e.details.mediaOptOut)
            TextField("Notes", text: $e.details.notes, axis: .vertical).lineLimit(2...6)
        } header: { Text("Client & event info") }
    }

    var invoiceSection: some View {
        Section {
            ForEach(e.details.items) { item in
                Button { editingItem = item } label: {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name).foregroundColor(.primary)
                            Text("\(Money.qty(item.quantity)) × \(Money.text(item.unitPrice))\(item.detail.isEmpty ? "" : " · " + item.detail)")
                                .font(.caption).foregroundColor(.secondary).lineLimit(2)
                        }
                        Spacer()
                        Text(Money.text(item.total)).foregroundColor(.primary)
                    }
                }
            }
            .onDelete { e.details.items.remove(atOffsets: $0) }
            Button { showCatalog = true } label: { Label("Add from price sheet", systemImage: "plus.circle.fill") }
            Button { editingItem = LineItem() } label: { Label("Add a custom item", systemImage: "square.and.pencil") }
            HStack {
                Text("Travel fee")
                Spacer()
                TextField("$0", value: $e.details.travelFee, format: .currency(code: "USD"))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 140)
            }
            HStack {
                Text("Discount")
                Spacer()
                TextField("$0", value: $e.details.discount, format: .currency(code: "USD"))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 140)
            }
            Stepper("Retainer at signing: \(Money.qty(e.details.depositPercent))%", value: $e.details.depositPercent, in: 0...100, step: 5)
            LabeledContent("Total", value: Money.text(e.details.total)).font(.headline)
            LabeledContent("Retainer due at signing", value: Money.text(e.details.deposit))
            LabeledContent("Balance due", value: Money.text(e.details.balance) +
                           (e.balanceDueDate.map { " by \(DateText.long($0))" } ?? ""))
            Button { makeInvoice() } label: { Label("Create & send invoice (PDF)", systemImage: "paperplane.fill").bold() }
                .disabled(e.details.items.isEmpty)
            if !e.details.invoiceSentAt.isEmpty {
                Text("Last invoice made \(DateText.long(e.details.invoiceSentAt))").font(.caption).foregroundColor(.secondary)
            }
        } header: {
            Text(e.details.invoiceNumber.isEmpty ? "Invoice" : "Invoice \(e.details.invoiceNumber)")
        } footer: {
            Text("Tap a line to change the price or quantity. Swipe left to remove it.")
        }
    }

    var paymentsSection: some View {
        Section {
            ForEach(e.details.payments) { p in
                Button { editingPayment = p } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(DateText.long(p.date)).foregroundColor(.primary)
                            Text([p.method, p.note].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        Text(Money.text(p.amount)).foregroundColor(.green)
                    }
                }
            }
            .onDelete { e.details.payments.remove(atOffsets: $0) }
            Button {
                var p = Payment()
                p.amount = e.details.paid == 0 ? e.details.deposit : e.details.balance
                editingPayment = p
            } label: { Label("Record a payment", systemImage: "dollarsign.circle.fill") }
            LabeledContent("Paid so far", value: Money.text(e.details.paid))
        } header: { Text("Payments") }
    }

    var contractSection: some View {
        Section {
            if e.details.isSigned {
                Label("Signed by \(e.details.contractSignedBy) on \(DateText.long(e.details.contractSignedAt))", systemImage: "checkmark.seal.fill")
                    .foregroundColor(.green)
            } else {
                Label("Not signed yet", systemImage: "signature").foregroundColor(.secondary)
            }
            if e.details.items.isEmpty {
                Text("Add the services in the invoice first. They fill in Section 2 of the contract.").foregroundColor(.orange)
            }
            Button { makeContract() } label: { Label("Send contract to review (PDF)", systemImage: "doc.text") }
                .disabled(e.details.items.isEmpty)
            Button { showSign = true } label: { Label("Sign on this iPad", systemImage: "pencil.and.outline").bold() }
                .disabled(e.details.items.isEmpty)
            if !e.details.contractPath.isEmpty {
                Button { openDoc(e.details.contractPath) } label: { Label("Open the signed contract", systemImage: "doc.richtext") }
            }
        } header: { Text("Contract") } footer: {
            Text("Built from your J&J Workshop Event Services Agreement, with only the terms for the services booked. Have a Texas attorney look it over once before using it with clients.")
        }
    }

    var documentsSection: some View {
        Section {
            if docsLoading { ProgressView() }
            if docs.isEmpty && !docsLoading { Text("No saved PDFs yet").foregroundColor(.secondary) }
            ForEach(docs) { d in
                Button { openDoc(d.path) } label: {
                    HStack {
                        Image(systemName: "doc.fill").foregroundColor(Theme.gold)
                        Text(d.name).foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "square.and.arrow.up").foregroundColor(.secondary)
                    }
                }
            }
            if !docStatus.isEmpty { Text(docStatus).foregroundColor(Theme.gold) }
        } header: { Text("Saved invoices & contracts") } footer: {
            Text("Every invoice and contract you make is saved online here, so you can pull it up from any iPad.")
        }
    }

    func linkRow(_ label: String, _ link: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).bold()
                Text(link).font(.caption).foregroundColor(.secondary).textSelection(.enabled)
            }
            Spacer()
            Button { UIPasteboard.general.string = link; status = "Link copied ✓" } label: { Image(systemName: "doc.on.doc") }
                .buttonStyle(.borderless)
        }
    }

    // MARK: actions

    func coupleMessage(_ link: String) -> String {
        let names = e.displayClient.isEmpty ? "" : " \(e.displayClient)"
        let pinLine = currentPin().map { "Your PIN is \($0)." } ?? "Use the PIN I sent you to open it."
        return "Hi\(names)! Your video messages and photos from \(e.title) are ready 💛\n\(link)\n\(pinLine) You can watch everything there and tap Download Everything to keep it all.\n— \(settings.bizName)"
    }

    func currentPin() -> String? {
        guard let r = e.details.notes.range(of: "Gallery PIN: ") else { return nil }
        let pin = e.details.notes[r.upperBound...].prefix { $0.isNumber || $0.isLetter }
        return pin.isEmpty ? nil : String(pin)
    }

    func setPinNote(_ pin: String) {
        var lines = e.details.notes.components(separatedBy: "\n").filter { !$0.hasPrefix("Gallery PIN: ") }
        lines.insert("Gallery PIN: \(pin)", at: 0)
        e.details.notes = lines.filter { !$0.isEmpty }.joined(separator: "\n")
        save()
    }

    func save(_ then: (() -> Void)? = nil) {
        let snapshot = e
        saving = true
        AdminAPI.save(snapshot) { err in
            saving = false
            if let err = err {
                status = "Couldn't save: \(err.localizedDescription)"
            } else {
                store.replace(snapshot)
                if settings.eventSlug == snapshot.slug {
                    settings.eventTitle = snapshot.title
                    settings.honoree = snapshot.honoree
                    if let d = snapshot.date { settings.eventDateText = DateText.long(d) }
                }
                status = "Saved ✓"
            }
            then?()
        }
    }

    func run(_ mode: BoothMode) {
        if dirty { save() }
        settings.activate(e)
        launch(mode)
    }

    // welcome
    func handlePick(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        pickerItem = nil
        welcomeStatus = "Getting it ready…"
        let isVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
        if isVideo {
            _ = item.loadTransferable(type: PickedMovie.self) { result in
                DispatchQueue.main.async {
                    if case .success(let picked) = result, let movie = picked { convertAndUpload(movie.url) }
                    else { welcomeStatus = "Couldn't open that video" }
                }
            }
        } else {
            _ = item.loadTransferable(type: Data.self) { result in
                DispatchQueue.main.async {
                    if case .success(let loaded) = result, let data = loaded, let img = UIImage(data: data), let url = MediaPrep.jpeg(img) {
                        uploadWelcome(url, kind: "photo")
                    } else {
                        welcomeStatus = "Couldn't open that photo"
                    }
                }
            }
        }
    }

    func convertAndUpload(_ src: URL) {
        welcomeStatus = "Preparing the video…"
        MediaPrep.mp4(src) { out in
            guard let out = out else { welcomeStatus = "Couldn't convert that video"; return }
            uploadWelcome(out, kind: "video")
        }
    }

    func uploadWelcome(_ file: URL, kind: String) {
        let slug = e.slug
        welcomeStatus = "Uploading the welcome \(kind)…"
        AdminAPI.upload(slug: slug, kind: kind == "photo" ? "welcome_photo" : "welcome_video", file: file,
                        contentType: kind == "photo" ? "image/jpeg" : "video/mp4") { r in
            switch r {
            case .failure(let err):
                welcomeStatus = err.localizedDescription
            case .success(let path):
                WelcomeCache.store(file, as: path)
                AdminAPI.setWelcome(slug: slug, path: path, kind: kind) { err in
                    if let err = err { welcomeStatus = err.localizedDescription; return }
                    setWelcomeLocally(path: path, kind: kind)
                    welcomeStatus = "Welcome \(kind) saved ✓"
                }
            }
        }
    }

    func removeWelcome() {
        welcomeStatus = "Removing…"
        AdminAPI.setWelcome(slug: e.slug, path: nil, kind: nil) { err in
            if let err = err { welcomeStatus = err.localizedDescription; return }
            setWelcomeLocally(path: nil, kind: nil)
            welcomeStatus = "Removed"
        }
    }

    func setWelcomeLocally(path: String?, kind: String?) {
        e.welcome_path = path
        e.welcome_kind = kind
        if var s = store.event(e.slug) {
            s.welcome_path = path
            s.welcome_kind = kind
            store.replace(s)
        }
        if settings.eventSlug == e.slug {
            settings.welcomePath = path ?? ""
            settings.welcomeKind = kind ?? ""
        }
    }

    // documents
    func ensureInvoiceNumber() {
        if e.details.invoiceNumber.isEmpty {
            e.details.invoiceNumber = "JJ-\(settings.nextInvoiceNumber)"
            settings.nextInvoiceNumber += 1
        }
    }

    func makeInvoice() {
        ensureInvoiceNumber()
        e.details.invoiceSentAt = DateText.iso(Date())
        save()
        let name = Docs.safeFileName("Invoice \(e.details.invoiceNumber) \(e.displayClient)") + ".pdf"
        docStatus = "Making the invoice…"
        HTMLPDF.file(Docs.invoice(e), fileName: name) { url in
            guard let url = url else { docStatus = "Couldn't make the PDF"; return }
            docStatus = ""
            share = ShareFile(items: [url])
            AdminAPI.upload(slug: e.slug, kind: "doc", file: url, contentType: "application/pdf", name: name) { _ in loadDocs() }
        }
    }

    func makeContract() {
        ensureInvoiceNumber()
        e.details.contractSentAt = DateText.iso(Date())
        save()
        let name = Docs.safeFileName("Contract \(e.displayClient) \(e.dateText)") + ".pdf"
        docStatus = "Making the contract…"
        HTMLPDF.file(Docs.contract(e, clientSignature: nil, clientSigner: e.displayClient, ownerSignature: nil, signedDate: nil),
                     fileName: name) { url in
            guard let url = url else { docStatus = "Couldn't make the PDF"; return }
            docStatus = ""
            share = ShareFile(items: [url])
        }
    }

    func signContract(clientSig: UIImage, name: String, ownerSig: UIImage?) {
        ensureInvoiceNumber()
        let now = Date()
        let html = Docs.contract(e, clientSignature: clientSig, clientSigner: name,
                                 ownerSignature: ownerSig ?? OwnerSignature.image, signedDate: now)
        let fileName = Docs.safeFileName("Signed Contract \(e.displayClient) \(DateText.iso(now))") + ".pdf"
        e.details.contractSignedAt = DateText.iso(now)
        e.details.contractSignedBy = name
        docStatus = "Saving the signed contract…"
        HTMLPDF.file(html, fileName: fileName) { url in
            guard let url = url else { docStatus = "Couldn't make the PDF"; save(); return }
            AdminAPI.upload(slug: e.slug, kind: "doc", file: url, contentType: "application/pdf", name: fileName) { r in
                switch r {
                case .success(let path):
                    e.details.contractPath = path
                    docStatus = "Signed contract saved ✓"
                case .failure(let err):
                    docStatus = "Signed, but the upload failed: \(err.localizedDescription). Share it now to keep a copy."
                }
                save()
                loadDocs()
                share = ShareFile(items: [url])
            }
        }
    }

    func loadDocs() {
        guard !settings.adminKey.isEmpty else { return }
        docsLoading = true
        AdminAPI.listDocs(slug: slug) { r in
            docsLoading = false
            if case .success(let list) = r { docs = list }
        }
    }

    func openDoc(_ path: String) {
        docStatus = "Opening…"
        AdminAPI.downloadDoc(path: path) { r in
            switch r {
            case .success(let url): docStatus = ""; share = ShareFile(items: [url])
            case .failure(let err): docStatus = err.localizedDescription
            }
        }
    }
}

// MARK: - Editors

struct LineItemEditor: View {
    @State var item: LineItem
    let done: (LineItem?) -> Void
    @Environment(\.dismiss) var dismiss

    init(item: LineItem, done: @escaping (LineItem?) -> Void) {
        _item = State(initialValue: item)
        self.done = done
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Service", text: $item.name)
                TextField("Details (optional)", text: $item.detail, axis: .vertical)
                HStack {
                    Text("Price")
                    Spacer()
                    TextField("$0", value: $item.unitPrice, format: .currency(code: "USD"))
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 160)
                }
                HStack {
                    Text("Quantity")
                    Spacer()
                    TextField("1", value: $item.quantity, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 160)
                }
                LabeledContent("Line total", value: Money.text(item.total)).font(.headline)
                Section {
                    Button("Remove this item", role: .destructive) { done(nil); dismiss() }
                }
            }
            .navigationTitle(item.name.isEmpty ? "New item" : item.name)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { done(item); dismiss() }.disabled(item.name.isEmpty)
                }
            }
        }
    }
}

struct PaymentEditor: View {
    @State var payment: Payment
    let done: (Payment?) -> Void
    @Environment(\.dismiss) var dismiss

    init(payment: Payment, done: @escaping (Payment?) -> Void) {
        _payment = State(initialValue: payment)
        self.done = done
    }

    var dateBinding: Binding<Date> {
        Binding(get: { DateText.parse(payment.date) ?? Date() }, set: { payment.date = DateText.iso($0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    Text("Amount")
                    Spacer()
                    TextField("$0", value: $payment.amount, format: .currency(code: "USD"))
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 160)
                }
                DatePicker("Date", selection: dateBinding, displayedComponents: .date)
                Picker("Method", selection: $payment.method) {
                    ForEach(EventDetailView.methods, id: \.self) { Text($0).tag($0) }
                }
                TextField("Note (optional)", text: $payment.note)
                Section {
                    Button("Delete this payment", role: .destructive) { done(nil); dismiss() }
                }
            }
            .navigationTitle("Payment")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { done(payment); dismiss() }.disabled(payment.amount <= 0)
                }
            }
        }
    }
}

struct CatalogPicker: View {
    let guestCount: Double?
    let add: (LineItem) -> Void
    @Environment(\.dismiss) var dismiss
    @State var added: [String: Int] = [:]

    var body: some View {
        NavigationStack {
            List {
                ForEach(Catalog.categories, id: \.self) { cat in
                    Section(cat) {
                        ForEach(Catalog.items(in: cat)) { i in
                            Button { pick(i) } label: {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(i.name).foregroundColor(.primary)
                                        if !i.detail.isEmpty { Text(i.detail).font(.caption).foregroundColor(.secondary) }
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing) {
                                        Text(i.price == 0 ? "Included" : Catalog.priceLabel(i)).foregroundColor(Theme.gold)
                                        if let n = added[i.id] { Text("Added ×\(n)").font(.caption).foregroundColor(.green) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add from price sheet")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func pick(_ i: CatalogItem) {
        var qty: Double = 1
        if i.unit == "per guest" { qty = guestCount ?? 100 }
        else if i.unit == "each" && (i.category == "Favors & Decor" || i.category == "Stationery") { qty = max(50, guestCount ?? 50) }
        add(LineItem(category: i.category, name: i.name, detail: i.detail, unitPrice: i.price, quantity: qty))
        added[i.id, default: 0] += 1
    }
}

struct ClientSignSheet: View {
    let defaultName: String
    let sign: (UIImage, String, UIImage?) -> Void
    @Environment(\.dismiss) var dismiss
    @State var name = ""
    @State var strokes: [[CGPoint]] = []
    @State var ownerStrokes: [[CGPoint]] = []
    @State var agreed = false
    let ownerSaved = OwnerSignature.image

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Client signature").font(.title2.bold())
                    TextField("Full name", text: $name)
                        .font(.title3).padding(14).background(Color.white.opacity(0.08)).cornerRadius(10)
                    SignaturePad(strokes: $strokes)
                    Button("Clear signature") { strokes = [] }
                    Toggle("I've read the agreement and agree to its terms, including the payment and cancellation terms.", isOn: $agreed)
                    if ownerSaved == nil {
                        Divider()
                        Text("Your signature (J&J Workshop)").font(.title2.bold())
                        Text("Saved on this iPad for next time.").font(.caption).foregroundColor(.secondary)
                        SignaturePad(strokes: $ownerStrokes, height: 180)
                        Button("Clear") { ownerStrokes = [] }
                    }
                }
                .padding(30)
            }
            .navigationTitle("Sign Contract")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sign") {
                        guard let img = SignaturePad.image(strokes) else { return }
                        var owner: UIImage? = nil
                        if ownerSaved == nil, let o = SignaturePad.image(ownerStrokes) {
                            OwnerSignature.save(o)
                            owner = o
                        }
                        sign(img, name.trimmingCharacters(in: .whitespaces), owner)
                        dismiss()
                    }
                    .bold()
                    .disabled(!agreed || name.trimmingCharacters(in: .whitespaces).isEmpty || SignaturePad.image(strokes) == nil)
                }
            }
            .onAppear { if name.isEmpty { name = defaultName } }
        }
        .interactiveDismissDisabled()
    }
}

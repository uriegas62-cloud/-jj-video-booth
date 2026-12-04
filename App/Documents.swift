import SwiftUI
import UIKit
import WebKit

// MARK: - HTML -> letter-size PDF

/// Renders an HTML string into a paginated US Letter PDF.
final class HTMLPDF: NSObject, WKNavigationDelegate {
    private static var running: [HTMLPDF] = []
    private var web: WKWebView?
    private var done: ((Data?) -> Void)?

    static func render(_ html: String, completion: @escaping (Data?) -> Void) {
        let job = HTMLPDF()
        running.append(job)
        job.start(html) { data in
            completion(data)
            running.removeAll { $0 === job }
        }
    }

    /// Renders and writes the PDF to a temporary file named `fileName`.
    static func file(_ html: String, fileName: String, completion: @escaping (URL?) -> Void) {
        render(html) { data in
            guard let data = data else { completion(nil); return }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
            try? FileManager.default.removeItem(at: url)
            do { try data.write(to: url); completion(url) } catch { completion(nil) }
        }
    }

    private func start(_ html: String, done: @escaping (Data?) -> Void) {
        self.done = done
        let w = WKWebView(frame: CGRect(x: -2000, y: 0, width: 612, height: 792))
        w.navigationDelegate = self
        w.isOpaque = false
        w.alpha = 0.01
        PrinterService.topView()?.addSubview(w)
        web = w
        w.loadHTMLString(html, baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.makePDF(webView) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finish(nil) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { finish(nil) }

    private func makePDF(_ w: WKWebView) {
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(w.viewPrintFormatter(), startingAtPageAt: 0)
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        renderer.setValue(NSValue(cgRect: page), forKey: "paperRect")
        renderer.setValue(NSValue(cgRect: page.insetBy(dx: 42, dy: 46)), forKey: "printableRect")
        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, page, nil)
        let pages = renderer.numberOfPages
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: pages))
        for i in 0..<pages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: i, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        finish(pages > 0 ? data as Data : nil)
    }

    private func finish(_ data: Data?) {
        web?.removeFromSuperview()
        web = nil
        let d = done
        done = nil
        d?(data)
    }
}

// MARK: - Share sheet

struct ShareFile: Identifiable {
    let id = UUID()
    let items: [Any]
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - Signature pad

struct SignaturePad: View {
    @Binding var strokes: [[CGPoint]]
    var height: CGFloat = 220

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.white
            Path { p in
                for s in strokes {
                    guard let first = s.first else { continue }
                    p.move(to: first)
                    if s.count == 1 { p.addLine(to: CGPoint(x: first.x + 0.5, y: first.y + 0.5)) }
                    for pt in s.dropFirst() { p.addLine(to: pt) }
                }
            }
            .stroke(Color.black, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            Rectangle().fill(Color.gray.opacity(0.5)).frame(height: 1).padding(.horizontal, 24).padding(.bottom, 44)
            Text("Sign above the line").font(.caption).foregroundColor(.gray).padding(.leading, 24).padding(.bottom, 20)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.4)))
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { v in
                    if v.translation == .zero || strokes.isEmpty { strokes.append([v.location]) }
                    else { strokes[strokes.count - 1].append(v.location) }
                }
                .onEnded { _ in strokes.append([]) }
        )
    }

    /// Renders the strokes as a transparent PNG-ready image, cropped to the ink.
    static func image(_ strokes: [[CGPoint]]) -> UIImage? {
        let pts = strokes.flatMap { $0 }
        guard pts.count > 3 else { return nil }
        let minX = pts.map(\.x).min()!, maxX = pts.map(\.x).max()!
        let minY = pts.map(\.y).min()!, maxY = pts.map(\.y).max()!
        let pad: CGFloat = 8
        let size = CGSize(width: max(20, maxX - minX + pad * 2), height: max(20, maxY - minY + pad * 2))
        let fmt = UIGraphicsImageRendererFormat()
        fmt.opaque = false
        fmt.scale = 2
        return UIGraphicsImageRenderer(size: size, format: fmt).image { _ in
            let path = UIBezierPath()
            path.lineWidth = 3
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            for s in strokes {
                guard let f = s.first else { continue }
                path.move(to: CGPoint(x: f.x - minX + pad, y: f.y - minY + pad))
                for p in s.dropFirst() { path.addLine(to: CGPoint(x: p.x - minX + pad, y: p.y - minY + pad)) }
            }
            UIColor.black.setStroke()
            path.stroke()
        }
    }
}

// MARK: - Document HTML

enum Docs {
    static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    static func bullets(_ lines: [String]) -> String {
        var out = ""
        for l in lines { out += "<li>" + esc(l) + "</li>" }
        return out
    }

    static func img(_ image: UIImage?, height: Int) -> String {
        guard let data = image?.pngData() else { return "" }
        return "<img src=\"data:image/png;base64,\(data.base64EncodedString())\" style=\"height:\(height)px\">"
    }

    static func safeFileName(_ s: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " -_."))
        let cleaned = String(s.unicodeScalars.filter { allowed.contains($0) }).trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? "Document" : String(cleaned.prefix(70))
    }

    static let css = """
    <style>
    body { font-family: -apple-system, Helvetica, Arial, sans-serif; font-size: 11pt; color: #1d1a17; line-height: 1.4; }
    h1 { font-family: Georgia, serif; font-size: 24pt; margin: 0 0 2px; font-weight: normal; }
    h2 { font-family: Georgia, serif; font-size: 14pt; margin: 18px 0 6px; border-bottom: 1px solid #c9a96e; padding-bottom: 3px; }
    h3 { font-size: 11pt; margin: 12px 0 4px; }
    .muted { color: #6b6158; }
    .gold { color: #9c7a3c; }
    table { width: 100%; border-collapse: collapse; margin: 6px 0; }
    th { text-align: left; font-size: 9.5pt; text-transform: uppercase; letter-spacing: .5px; color: #6b6158; border-bottom: 1.5px solid #1d1a17; padding: 5px 6px; }
    td { padding: 6px; border-bottom: 1px solid #e4ddd3; vertical-align: top; }
    td.num, th.num { text-align: right; white-space: nowrap; }
    .totals td { border: none; padding: 3px 6px; }
    .totals .big td { font-size: 13pt; font-weight: bold; border-top: 1.5px solid #1d1a17; padding-top: 6px; }
    ul { margin: 4px 0 6px; padding-left: 18px; }
    li { margin: 2px 0; }
    .head { display: flex; justify-content: space-between; align-items: flex-start; }
    .box { background: #f6f1ea; border-radius: 6px; padding: 10px 12px; margin: 10px 0; }
    .sig td { border: none; padding: 4px 6px; }
    .sigline { border-bottom: 1px solid #1d1a17; height: 54px; vertical-align: bottom; }
    .strike { text-decoration: line-through; color: #9a9088; font-size: 9.5pt; }
    .small { font-size: 9pt; }
    .avoid { page-break-inside: avoid; }
    </style>
    """

    static func businessBlock(_ b: BoothSettings) -> String {
        let lines = [b.bizCity, b.bizPhone, b.bizEmail, b.bizWebsite].filter { !$0.isEmpty }.map(esc)
        return "<div style=\"text-align:right\"><b>\(esc(b.bizName))</b><br><span class=\"muted\">\(lines.joined(separator: "<br>"))</span></div>"
    }

    static func itemsTable(_ d: EventDetails) -> String {
        var rows = ""
        for i in d.items {
            let detail = i.detail.isEmpty ? "" : "<br><span class=\"muted small\">\(esc(i.detail))</span>"
            rows += "<tr><td>\(esc(i.name))\(detail)</td><td class=\"num\">\(Money.qty(i.quantity))</td><td class=\"num\">\(Money.text(i.unitPrice))</td><td class=\"num\">\(Money.text(i.total))</td></tr>"
        }
        if d.items.isEmpty { rows = "<tr><td colspan=\"4\" class=\"muted\">No services added yet</td></tr>" }
        return "<table><tr><th>Service</th><th class=\"num\">Qty</th><th class=\"num\">Price</th><th class=\"num\">Amount</th></tr>\(rows)</table>"
    }

    static func totalsTable(_ d: EventDetails, dueDate: Date?) -> String {
        var t = "<table class=\"totals\" style=\"width:55%;margin-left:45%\">"
        t += "<tr><td>Services</td><td class=\"num\">\(Money.text(d.itemsTotal))</td></tr>"
        if d.travelFee > 0 { t += "<tr><td>Travel</td><td class=\"num\">\(Money.text(d.travelFee))</td></tr>" }
        if d.discount > 0 { t += "<tr><td>Discount</td><td class=\"num\">−\(Money.text(d.discount))</td></tr>" }
        t += "<tr class=\"big\"><td>Total</td><td class=\"num\">\(Money.text(d.total))</td></tr>"
        t += "<tr><td>Retainer (\(Money.qty(d.depositPercent))%, due at signing)</td><td class=\"num\">\(Money.text(d.deposit))</td></tr>"
        for p in d.payments {
            t += "<tr><td class=\"muted\">Paid \(esc(DateText.long(p.date)))\(p.method.isEmpty ? "" : " · " + esc(p.method))</td><td class=\"num\">−\(Money.text(p.amount))</td></tr>"
        }
        let due = dueDate.map { " (due \(DateText.long($0)))" } ?? ""
        t += "<tr class=\"big\"><td>Balance\(due)</td><td class=\"num\">\(Money.text(d.balance))</td></tr></table>"
        return t
    }

    // MARK: invoice
    static func invoice(_ e: AdminEvent) -> String {
        let b = BoothSettings.shared
        let d = e.details
        let client = [d.clientNames.isEmpty ? e.honoree : d.clientNames, d.phone, d.email].filter { !$0.isEmpty }.map(esc)
        let eventLine = [e.title, e.dateText, d.venueName].filter { !$0.isEmpty }.map(esc).joined(separator: " · ")
        let status = d.balance <= 0 && d.total > 0 ? "<span style=\"color:#2e7d32;font-weight:bold\">PAID IN FULL</span>" : ""
        return """
        <html><head><meta charset="utf-8">\(css)</head><body>
        <div class="head"><div><h1>Invoice</h1><div class="gold"><b>\(esc(d.invoiceNumber))</b></div>
        <div class="muted">Issued \(DateText.long(Date()))</div>\(status)</div>\(businessBlock(b))</div>
        <div class="box"><b>Bill to</b><br>\(client.joined(separator: "<br>"))<br><br><b>Event</b><br>\(eventLine)</div>
        \(itemsTable(d))
        \(totalsTable(d, dueDate: e.balanceDueDate))
        <h2>Payment</h2>
        <ul>
        <li>A non-refundable retainer of \(Money.qty(d.depositPercent))% of the total is due when you sign. Your date is held once it's received.</li>
        <li>The remaining balance is due 14 days before the event. Bookings made within 14 days of the event are paid in full when signed.</li>
        \(b.paymentNote.isEmpty ? "" : "<li>\(esc(b.paymentNote))</li>")
        </ul>
        <p class="muted small">Thank you for booking with \(esc(b.bizName))! Questions? \(esc(b.bizPhone)) · \(esc(b.bizEmail))</p>
        </body></html>
        """
    }

    // MARK: contract
    static func contract(_ e: AdminEvent, clientSignature: UIImage?, clientSigner: String, ownerSignature: UIImage?, signedDate: Date?) -> String {
        let b = BoothSettings.shared
        let d = e.details
        func row(_ k: String, _ v: String) -> String { "<tr><td style=\"width:38%\" class=\"muted\">\(k)</td><td>\(esc(v))</td></tr>" }
        let time = [d.startTime, d.endTime].filter { !$0.isEmpty }.joined(separator: " – ")
        let venueContact = d.venueContact
        let dayOf = [d.dayOfContact, d.dayOfPhone].filter { !$0.isEmpty }.joined(separator: ", ")
        let signedOn = signedDate.map { DateText.long($0) } ?? ""
        let booked = d.bookedCategories
        let termsFor = booked.isEmpty ? Terms.sections.map { $0.0 } : booked
        var serviceTerms = ""
        for (name, lines) in Terms.sections where termsFor.contains(name) {
            serviceTerms += "<div class=\"avoid\"><h3>\(esc(name))</h3><ul>" + bullets(lines) + "</ul></div>"
        }
        let paymentList = bullets(Terms.payment)
        let venueList = bullets(Terms.venue)
        let liabilityList = bullets(Terms.liability)
        let optOut = d.mediaOptOut ? "☒ The client has opted out." : "☐ Opt out"
        let packageNote = booked.contains("Favors & Decor") || d.items.count > 1 ?
            "<p class=\"small muted\">Free stationery applies only to services booked at regular prices, not bundle prices. Officiating and event planning can't be booked for the same event unless an assistant coordinator is available.</p>" : ""
        return """
        <html><head><meta charset="utf-8">\(css)</head><body>
        <div class="head"><div><h1>Event Services Agreement</h1><div class="muted">\(esc(e.title))\(e.dateText.isEmpty ? "" : " · " + esc(e.dateText))</div></div>\(businessBlock(b))</div>
        <p>This agreement sets out the services \(esc(b.bizName)) will provide for the client's event, what they cost, and what each side is responsible for.</p>
        <h2>1. Parties and event details</h2>
        <p>This agreement is between <b>\(esc(b.bizName))</b> ("we", "us"), \(esc(b.bizCity)), \(esc(b.bizWebsite)), and the client named below ("you").</p>
        <table>
        \(row("Client name(s)", d.clientNames.isEmpty ? e.honoree : d.clientNames))
        \(row("Phone", d.phone))\(row("Email", d.email))\(row("Event type", d.eventType))
        \(row("Event date", e.dateText))\(row("Event start and end time", time))
        \(row("Venue name", d.venueName))\(row("Venue address", d.venueAddress))
        \(row("Venue contact and phone", venueContact))\(row("Expected guest count", d.guestCount))
        \(row("Setup access time", d.setupTime))
        </table>
        <h2>2. Services booked</h2>
        <p class="small muted">Prices are current as of this agreement's date.</p>
        \(itemsTable(d))
        \(totalsTable(d, dueDate: e.balanceDueDate))
        \(packageNote)
        <h2>3. Payment, cancellation and rescheduling</h2>
        <ul>\(paymentList)</ul>
        <h2>4. Venue, client responsibilities and safety</h2>
        <ul>\(venueList)
        <li><b>Point of contact.</b> The person we can go to with questions on the day: \(dayOf.isEmpty ? "____________________" : esc(dayOf)).</li></ul>
        <h2>5. Service-specific terms</h2>
        \(serviceTerms)
        <h2>6. Liability, media and general terms</h2>
        <ul>\(liabilityList)
        <li><b>Photos and media.</b> We may use photos and videos from your event for our website and social media. \(optOut)</li>
        <li><b>Whole agreement.</b> This document is the full agreement. Changes must be in writing and agreed by both sides.</li>
        <li><b>Governing law.</b> This agreement follows Texas law, and any dispute will be handled in Bexar County, Texas.</li></ul>
        <div class="avoid">
        <h2>7. Signatures</h2>
        <p>By signing, both sides agree to the terms above.</p>
        <table class="sig">
        <tr><td></td><td><b>Client</b></td><td><b>\(esc(b.bizName))</b></td></tr>
        <tr><td class="muted">Name</td><td>\(esc(clientSigner))</td><td>\(esc(b.bizOwner))</td></tr>
        <tr><td class="muted">Signature</td><td class="sigline">\(img(clientSignature, height: 50))</td><td class="sigline">\(img(ownerSignature, height: 50))</td></tr>
        <tr><td class="muted">Date</td><td>\(esc(signedOn))</td><td>\(esc(signedOn))</td></tr>
        </table>
        </div>
        </body></html>
        """
    }

    // MARK: price sheet
    static func priceSheet() -> String {
        let b = BoothSettings.shared
        var body = ""
        for cat in Catalog.categories {
            let rows = Catalog.items(in: cat).filter { $0.price > 0 }.map { i -> String in
                let compare = i.compareAt.isEmpty ? "" : " <span class=\"strike\">\(esc(i.compareAt))</span>"
                let detail = i.detail.isEmpty ? "" : "<br><span class=\"muted small\">\(esc(i.detail))</span>"
                return "<tr><td>\(esc(i.name))\(detail)</td><td class=\"num\"><b>\(esc(Catalog.priceLabel(i)))</b>\(compare)</td></tr>"
            }.joined()
            body += "<div class=\"avoid\"><h2>\(esc(cat))</h2><table>\(rows)</table></div>"
        }
        return """
        <html><head><meta charset="utf-8">\(css)</head><body>
        <div class="head"><div><h1>Event Rentals</h1><div class="muted">Prices as of \(DateText.long(Date()))</div></div>\(businessBlock(b))</div>
        \(body)
        <div class="avoid"><h2>Bundles &amp; extras</h2><ul>
        <li><b>Book any 2 services:</b> free save-the-dates (up to 100). <b>Book 3 or more:</b> free invitations (up to 100). Regular prices only; can't be combined with bundle pricing.</li>
        <li><b>Free decor with any package:</b> aisle candelabras, centerpiece vases and black or maroon linens, while supplies last.</li>
        <li>Snack cart pricing is per guest. Favors and stationery have a 50-piece minimum.</li>
        <li>Free travel within 20–30 miles, with a per-mile charge beyond that.</li>
        </ul></div>
        </body></html>
        """
    }
}

// MARK: - Contract terms (from the J&J Workshop Event Services Agreement)

enum Terms {
    static let payment = [
        "Retainer. A non-refundable retainer of 50% of the total is due when you sign. Your date is not held until we receive it.",
        "Balance. The remaining balance is due 14 days before the event. Bookings made within 14 days of the event are paid in full when signed.",
        "Late payment. If the balance isn't paid on time, we may cancel the booking and keep the retainer.",
        "Extra time. Extra hours added on the day are billed at the hourly rate for that service, paid before the extra time starts.",
        "Cancellation by you. Cancel in writing. More than 30 days before the event, we keep the retainer only. 30 days or less before the event, the full total is owed.",
        "Rescheduling. You may move your date once at no charge if you tell us at least 30 days ahead and we're available. The retainer moves to the new date. If we're not available, it's treated as a cancellation.",
        "Cancellation by us. If we have to cancel for any reason within our control, we refund everything you've paid.",
        "Events we can't control. If severe weather, a venue closure, an emergency or other events outside either side's control stop the event, we'll work with you on a new date first. If no new date works, we refund payments minus any supplies already bought for your event.",
    ]

    static let venue = [
        "Venue approval. You confirm the venue allows our equipment, and for the snack and popcorn carts, food service. Any venue fees or permits are your responsibility.",
        "Space and power. You provide a flat, level, indoor or covered space for each setup and a working outlet within 25 feet for booths and the popcorn cart. The 360 booth needs about a 10 by 10 foot area, and the magazine booth about 8 by 15 feet, including room for the camera.",
        "Access. You give us access to the setup area at least 1 hour before the event start and 1 hour after the end for teardown.",
        "Outdoor events. We may pause or move any setup if there is rain, high wind, or heat that could damage equipment or hurt guests. Time lost this way isn't refunded.",
        "Guest safety. The 360 platform holds up to 6 people at a time. Guests must follow the attendant's instructions. We may stop service to anyone who is acting unsafely or appears intoxicated.",
        "Children. Children must be supervised by an adult at all setups, and may not operate the popcorn machine.",
    ]

    static let liability = [
        "Equipment damage. You're responsible for damage to our equipment caused by you or your guests, beyond normal wear. Repair or replacement cost will be billed to you.",
        "Equipment failure. If our equipment fails and we can't fix it on site, we'll refund a fair share of that service based on the time lost. This is the full extent of our responsibility for equipment failure.",
        "Limit of liability. Our total liability under this agreement is limited to the amount you paid us.",
        "Injury. Guests use the booths, platforms and carts at their own risk. You agree to hold us harmless for injuries caused by guests ignoring safety instructions or by conditions at the venue.",
        "Audio and video messages. Guest messages belong to you. We delete our copies 30 days after delivery.",
    ]

    /// (category, terms) — only the categories booked are printed on the contract.
    static let sections: [(String, [String])] = [
        ("Video Guest Book", [
            "Guests record short video messages on our iPad booth, which plays your welcome video or photo first. Send it to us, or record it with us, at least 7 days before the event.",
            "Your names, date and colors must be approved at least 14 days before the event.",
            "After the event you get a private gallery link and PIN with every video message and photo, with a download-all button. Please download everything within 30 days.",
            "Printed stickers, keepsake copies and keychains are only included when listed in Section 2.",
        ]),
        ("Photo Booth", [
            "An attendant runs the booth for the booked hours. Booked time starts at the agreed start time, even if guests begin later.",
            "Guests get their photos on the day by QR code or email, and prints when printing is included.",
            "All photos from the event are shared with you in a private online gallery.",
        ]),
        ("360 Spin Booth", [
            "An attendant runs the booth for the booked hours. Booked time starts at the agreed start time, even if guests begin later.",
            "Custom overlays and music must be approved by you at least 14 days before the event.",
            "Videos are shared with guests on the day. Premium packages also get an online gallery link within 7 days.",
        ]),
        ("Magazine Cover Booth", [
            "An attendant runs the booth and the iPad for the booked hours. Guests don't operate the iPad.",
            "Photos are digital only, with no prints. Guests get their photos on the day by text message, email or QR code.",
            "Your cover title, names and lettering must be approved at least 14 days before the event. We don't use trademarked magazine names.",
            "All photos from the event are sent to you within 7 days.",
        ]),
        ("Audio Guest Book", [
            "These are drop-off setups with no attendant. We set up before the event and collect the equipment afterward.",
            "Send us your greeting recording, or record it with us, at least 7 days before the event.",
            "Your messages are delivered to you on the event's SD card, unedited, within 7 days. The card is yours to keep. We keep a backup copy for 30 days, then delete it.",
            "You're responsible for the phone, booth and table while they're at your event.",
        ]),
        ("Snack Cart", [
            "Snacks are store-bought, sealed or bakery-made items. Nothing is made in-house.",
            "Your menu is final 14 days before the event. Any suggestion you add replaces one menu item, so the cart stays the same size and price.",
            "Pricing is per guest. If your final guest count goes up, the per-guest rate applies to the new count.",
            "Allergies: snacks may contain or touch nuts, gluten, dairy, soy and other allergens. Guests with allergies choose what they eat at their own risk. We'll put out an allergen notice sign.",
        ]),
        ("Popcorn Cart", [
            "An attendant runs the popcorn machine at all times. Guests may not operate it.",
            "The machine uses hot oil and a hot kettle. Keep a clear area around the cart.",
        ]),
        ("Tables & Yard Games", [
            "These are drop-off rentals with no attendant. We set up before the event and collect everything afterward.",
            "You're responsible for the tables, covers and games while they're at your event. Lost or broken pieces are billed at replacement cost.",
            "Guests play yard games at their own risk. Children must be supervised by an adult.",
            "Covers stained beyond normal cleaning may be charged a $15 cleaning fee each.",
        ]),
        ("Favors & Decor", [
            "Favor orders need at least 50 pieces. Names, date, scent and quantity are final 30 days before the event.",
            "Favors are delivered with your other services or ready for pickup the week of the event.",
            "Candles should never be left burning unattended. Soap ingredients are listed on each label for guests with sensitivities.",
            "Free decor comes with any package while supplies last, reserved in the order bookings are made.",
            "Decor is collected with our other equipment. Lost or damaged pieces are billed at replacement cost.",
        ]),
        ("Wedding Officiant", [
            "Every package includes a custom-written ceremony. You'll approve the final script at least 14 days before the wedding.",
            "You're responsible for getting a valid Texas marriage license and giving it to the officiant before the ceremony. The officiant will complete and return it as Texas law requires.",
            "Rehearsals are up to 1 hour, held the day before or the day of the wedding, in the San Antonio area.",
        ]),
        ("Stationery", [
            "Stationery is flat-printed in-house: no layers, foil, embossing or specialty paper.",
            "We'll send a digital proof. Once you approve it, you're responsible for any errors in names, dates or details.",
            "Orders are ready about 2 weeks after proof approval. Rush orders depend on availability.",
        ]),
        ("Event Planning", [
            "Day-of Coordination includes one planning meeting before the event and running the timeline, vendors and setup on the day.",
            "Partial Planning starts about two months before the event and includes confirming vendors, building the timeline, running the rehearsal and the day.",
            "We coordinate other vendors but aren't responsible for their work, products or no-shows. Their contracts are between you and them.",
        ]),
    ]
}
